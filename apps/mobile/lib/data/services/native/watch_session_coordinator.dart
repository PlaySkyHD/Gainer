import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../../data/repositories/health/health_authorization.dart';
import '../../../data/repositories/training/training_log_repository.dart';
import '../../../domain/models/cardio/cardio_zones.dart';
import '../../../domain/models/timer/rest_timer_state.dart';
import '../../../domain/models/training/previous_values.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../../domain/models/training/workout_rules.dart';
import '../../../ui/features/cardio/cardio_session_controller.dart';
import '../../../ui/features/training/active_workout_controller.dart';
import '../../../ui/features/training/rest_timer_controller.dart';
import '../platform/platform_ports.dart';
import '../platform/watch_platform.dart';
import 'watch_set_values.dart';
import 'watch_value_throttle.dart';
import 'workout_set_commands.dart';

/// Wege in die App, die ein Befehl der Uhr öffnet: die Live-Ansicht der
/// Cardio-Einheit (Rückfrage bei kurzer Einheit) und das Training
/// (Fehlwerte-Dialog beim Beenden).
typedef WatchAppNavigation = ({
  void Function()? cardio,
  void Function(String workoutId)? workout,
});

/// Spiegelt die laufende Einheit des Kontos auf der Apple Watch und führt die
/// Befehle der Uhr aus.
///
/// Vorrang hat eine Cardio-Einheit, dann ihre Erholung, dann eine Ruhemessung,
/// dann das aktive Training. Der Zustand geht nur bei Änderungen an die Uhr.
/// Ist die Uhr die gemerkte Pulsquelle, startet die Watch-App einmal je neuer
/// Einheit; die Uhr selbst startet nie eine Einheit.
///
/// Befehle tragen die Session-ID ihrer Einheit. Passt sie nicht zur laufenden
/// Einheit (oder „Satz erledigt“ nicht zum nächsten offenen Satz), wird der
/// Befehl verworfen. Den Nutzer leitet die App wie immer aus der aktiven
/// Kontositzung ab, nie aus der Nachricht der Uhr.
class WatchSessionCoordinator implements WatchMeasurementLink {
  WatchSessionCoordinator({
    required this.platform,
    required this.cardio,
    required this.activeWorkout,
    required this.training,
    required this.heartRate,
    required this.authorization,
    required this.readZones,
    required this.isSessionActive,
    this.open = (cardio: null, workout: null),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  /// Nach einem fehlgeschlagenen Start der Watch-App erst so spät erneut.
  static const _startRetryDelay = Duration(minutes: 1);

  /// Zeitraum, aus dem die Ruhemessung den jüngsten SDNN-Wert übernimmt.
  static const sdnnWindow = Duration(hours: 24);

  final WatchPlatform platform;
  final CardioSessionController cardio;
  final ActiveWorkoutController activeWorkout;
  final TrainingLogRepository training;
  final HeartRatePlatform heartRate;

  /// Die gemeinsame Health-Anfrage beim Start der Ruhemessung (HRV lesen).
  final HealthAuthorization authorization;

  /// Pulszonen 1–5 aus den Cardio-Einstellungen.
  final Future<List<CardioZone>> Function() readZones;
  final bool Function() isSessionActive;

  /// Öffnet Cardio-Einheit oder Training in der App.
  final WatchAppNavigation open;
  final DateTime Function() _clock;

  bool _activated = false;
  bool _disposed = false;
  AppLifecycleListener? _lifecycle;
  StreamSubscription<void>? _commandSubscription;
  RestTimerController? _timer;
  ValueListenable<double?>? _energy;
  late final _values = WatchValueThrottle(onDue: _request, clock: _clock);

  /// „Satz erledigt“ mit Werten und Änderungszeiten. Das Konto setzt vor
  /// [activate] die Instanz, die sich Uhr und Live-Aktivität teilen (#1188).
  late WorkoutSetCommands setCommands = WorkoutSetCommands(
    training: training,
    activeWorkout: activeWorkout,
    clock: _clock,
  );
  int _requestSeq = 0;
  Future<void> _queue = Future<void>.value();
  WatchState? _sent;

  /// Einheiten, für die die Watch-App gestartet wurde, und letzte Versuche.
  final Set<String> _started = {};
  final Map<String, DateTime> _startAttempts = {};

  /// Laufende Ruhemessung mit der Uhr.
  String? _measurementId;

  /// Zonen der laufenden Cardio-Einheit, einmal je Einheit gelesen.
  String? _zonesFor;
  List<WatchZone> _zones = const [];

  /// Tagebuch ohne das aktive Training, einmal je Training gelesen.
  String? _historyFor;
  List<Workout> _history = const [];

  bool _draining = false;
  bool _drainAgain = false;

  /// Zuletzt an die Uhr gesendeter Zustand; null vor dem ersten Senden.
  WatchState? get sentState => _sent;

  /// Startet Beobachtung und Befehlsempfang. Aufrufen, nachdem Cardio-Entwurf
  /// und aktives Training geladen sind.
  void activate() {
    if (_activated || _disposed) return;
    _activated = true;
    cardio.watchMeasurement = this;
    cardio.addListener(_onChanged);
    activeWorkout.addListener(_onChanged);
    training.preferences.weightUnit.addListener(_onChanged);
    _attachTimer();
    _attachEnergy();
    _commandSubscription = platform.commandsAvailable.listen(
      (_) => unawaited(drainCommands()),
    );
    _lifecycle = AppLifecycleListener(onResume: resync);
    _request();
    unawaited(drainCommands());
  }

  /// Sendet den Zustand erneut und holt liegengebliebene Befehle, etwa bei
  /// der Rückkehr in die App.
  void resync() {
    if (_disposed || !_activated) return;
    _sent = null;
    _startAttempts.clear();
    _request();
    unawaited(drainCommands());
  }

  void _onChanged() {
    _attachTimer();
    _attachEnergy();
    _request();
  }

  void _attachTimer() {
    final timer = activeWorkout.restTimer;
    if (identical(timer, _timer)) return;
    _timer?.removeListener(_onChanged);
    _timer = timer;
    timer?.addListener(_onChanged);
  }

  /// Hört auf die gezählte Uhrenergie des aktiven Trainings.
  void _attachEnergy() {
    final workoutId = activeWorkout.active?.workoutId;
    final energy = workoutId == null
        ? null
        : activeWorkout.watchEnergyFor(workoutId);
    if (identical(energy, _energy)) return;
    _energy?.removeListener(_onChanged);
    _energy = energy;
    energy?.addListener(_onChanged);
  }

  /// Serialisiert Plattformaufrufe; eine neuere Anfrage überholt ältere.
  void _request() {
    if (_disposed || !_activated) return;
    final request = ++_requestSeq;
    _queue = _queue.then((_) => _apply(request)).catchError((Object _) {});
  }

  /// Wartet, bis alle angefragten Abgleiche gelaufen sind (Tests).
  Future<void> settle() => _queue;

  Future<void> _apply(int request) async {
    if (_disposed || request != _requestSeq || !isSessionActive()) return;
    final state = await _currentState();
    if (_disposed || request != _requestSeq || !isSessionActive()) return;
    if (state != _sent) {
      try {
        await platform.updateState(state);
        _sent = state;
      } on Object {
        _sent = null;
      }
    }
    await _maybeStart(state);
  }

  // Zustand

  Future<WatchState> _currentState() async {
    final draft = cardio.active;
    if (draft != null) {
      final zones = await _zonesForSession(draft.sessionId);
      final values = _values.values(draft.sessionId, (
        energyKcal: cardio.liveWatchMetrics?.energyKcal,
        distanceMeters: cardio.liveMeasuredDistanceMeters,
      ));
      return WatchState(
        kind: WatchSessionKind.cardio,
        sessionId: draft.sessionId,
        title: draft.activityType.label,
        startedAtUtc: draft.startedAtUtc.toUtc(),
        zones: zones,
        pausedAtUtc: draft.pausedAtUtc?.toUtc(),
        pausedSeconds: draft.pausedSeconds,
        activeEnergyKcal: values.energyKcal,
        distanceMeters: values.distanceMeters,
      );
    }
    final recovery = cardio.recovery;
    if (recovery != null) {
      return WatchState(
        kind: WatchSessionKind.recovery,
        sessionId: recovery.sessionId,
        title: 'Erholung',
        startedAtUtc: recovery.endedAtUtc.toUtc(),
      );
    }
    final measurement = _measurementId;
    if (measurement != null) {
      return WatchState(
        kind: WatchSessionKind.measurement,
        sessionId: measurement,
        title: 'Ruhemessung',
      );
    }
    final workout = activeWorkout.active;
    if (workout != null && workout.isActive) {
      await _loadHistory(workout.workoutId);
      return _strengthState(workout);
    }
    return WatchState.idle;
  }

  Future<List<WatchZone>> _zonesForSession(String sessionId) async {
    if (_zonesFor == sessionId) return _zones;
    try {
      _zones = [
        for (final zone in await readZones())
          WatchZone(
            number: zone.number,
            lowerBpm: zone.lowBpm,
            upperBpm: zone.highBpm,
          ),
      ];
    } on Object {
      _zones = const [];
    }
    _zonesFor = sessionId;
    return _zones;
  }

  Future<void> _loadHistory(String workoutId) async {
    if (_historyFor == workoutId) return;
    try {
      _history = [
        for (final candidate in await training.readDiary())
          if (candidate.workoutId != workoutId) candidate,
      ];
    } on Object {
      _history = const [];
    }
    _historyFor = workoutId;
  }

  WatchState _strengthState(Workout workout) {
    setCommands.changes.observe(workout);
    final set = _setState(workout);
    final hasSets = workout.exercises.any((block) => block.sets.isNotEmpty);
    final values = _values.values(workout.workoutId, (
      energyKcal: activeWorkout.watchEnergyFor(workout.workoutId)?.value,
      distanceMeters: null,
    ));
    return WatchState(
      kind: WatchSessionKind.strength,
      sessionId: workout.workoutId,
      title: workout.title,
      startedAtUtc: workout.startedAtUtc.toUtc(),
      set: set,
      rest: _restState(),
      hasSets: hasSets,
      allSetsDone: hasSets && set == null,
      activeEnergyKcal: values.energyKcal,
    );
  }

  /// Nächster offener Satz mit Satzpunkten seiner Übung. Punkte, offener Satz
  /// und Übungswechsel nutzen dieselbe laufende Eingabe (#816).
  WatchSetState? _setState(Workout workout) {
    final open = _openSet(workout);
    if (open == null) return null;
    final previous = open.previous;
    final block = open.block;
    final pending = activeWorkout.pendingSetId;
    final lastBlockId = lastRecordedBlockId(workout, pendingSetId: pending);
    return WatchSetState(
      exerciseName: block.exerciseNameSnapshot,
      setLabel: 'Satz ${open.position} von ${open.count}',
      setId: open.set.setId,
      canComplete: open.completable,
      position: open.position,
      count: open.count,
      done: [
        for (final set in block.sets)
          countsAsRecorded(
            set,
            block.exerciseTypeSnapshot,
            pendingSetId: pending,
          ),
      ],
      targetText: previous == null
          ? null
          : targetSetText(
              watchPrevious(previous, block.exerciseTypeSnapshot),
              block.exerciseTypeSnapshot,
              training.preferences.weightUnit.value,
            ),
      isWarmup: open.set.setType == SetType.warmup,
      nextIsNewExercise:
          lastBlockId != null && lastBlockId != block.workoutExerciseId,
      input: watchSetInput(
        block: block,
        index: open.position - 1,
        previous: previous,
        unit: training.preferences.weightUnit.value,
        changedAt: setCommands.changes.changedAt(open.set.setId),
      ),
    );
  }

  /// Nächster offener Satz mit Vorwert und ob die Vorwerte ihn vollständig
  /// machen (wie ein Tipp auf den Satzstatus).
  ({
    WorkoutBlock block,
    LoggedSet set,
    int position,
    int count,
    LoggedSet? previous,
    bool completable,
  })?
  _openSet(Workout workout) {
    // Ein Satz mit laufender Eingabe auf dem iPhone bleibt offen, bis sie
    // abgeschlossen ist (#816).
    final open = nextOpenSet(workout, pendingSetId: activeWorkout.pendingSetId);
    if (open == null) return null;
    final index = open.position - 1;
    final set = open.block.sets[index];
    final previousSets = previousValuesFor(
      workout,
      _history,
    )[open.block.workoutExerciseId];
    final previous = previousSets == null || index >= previousSets.length
        ? null
        : previousSets[index];
    final completable =
        previous != null &&
        isSetRecorded(
          withPreviousValues(set, previous),
          open.block.exerciseTypeSnapshot,
        );
    return (
      block: open.block,
      set: set,
      position: open.position,
      count: open.count,
      previous: previous,
      completable: completable,
    );
  }

  WatchRestState? _restState() {
    final state = _timer?.state;
    if (state == null) return null;
    return switch (state.phase) {
      RestTimerPhase.running => WatchRestState(
        endsAtUtc: state.targetAtUtc?.toUtc(),
      ),
      RestTimerPhase.paused => WatchRestState(
        pausedRemainingSeconds: state.pausedRemainingSeconds,
      ),
      _ => null,
    };
  }

  // Start der Watch-App

  Future<void> _maybeStart(WatchState state) async {
    final sessionId = state.sessionId;
    final kind = switch (state.kind) {
      WatchSessionKind.cardio => WatchWorkoutKind.cardio,
      WatchSessionKind.strength => WatchWorkoutKind.strength,
      WatchSessionKind.measurement => WatchWorkoutKind.measurement,
      WatchSessionKind.idle || WatchSessionKind.recovery => null,
    };
    if (kind == null || sessionId == null || _started.contains(sessionId)) {
      return;
    }
    final lastAttempt = _startAttempts[sessionId];
    if (lastAttempt != null &&
        _clock().difference(lastAttempt) < _startRetryDelay) {
      return;
    }
    if (!await _watchIsSource(kind)) return;
    _startAttempts[sessionId] = _clock();
    try {
      final started = await platform.startWorkout(
        kind,
        activityType: kind == WatchWorkoutKind.cardio
            ? cardio.active?.activityType.wireName
            : null,
      );
      if (started) _started.add(sessionId);
    } on Object {
      // Ohne Uhr läuft die Einheit wie bisher weiter; später erneut.
    }
  }

  /// Die Uhr ist die gemerkte Pulsquelle. Die Ruhemessung meldet sich nur mit
  /// der Uhr als Quelle an.
  Future<bool> _watchIsSource(WatchWorkoutKind kind) async {
    switch (kind) {
      case WatchWorkoutKind.measurement:
        return true;
      case WatchWorkoutKind.cardio:
        return cardio.active?.sensorId == appleWatchSensorId ||
            cardio.usesWatch;
      case WatchWorkoutKind.strength:
        try {
          // Eine Sequenz jenseits aller Werte liefert keine Messwerte.
          final status = await heartRate.readStatus(1 << 30);
          return status.sensorId == appleWatchSensorId;
        } on Object {
          return false;
        }
    }
  }

  // Befehle

  /// Holt und führt die Befehle der Uhr aus, nacheinander.
  Future<void> drainCommands() async {
    if (!_activated || _disposed || !isSessionActive()) return;
    if (_draining) {
      _drainAgain = true;
      return;
    }
    _draining = true;
    try {
      do {
        _drainAgain = false;
        final List<WatchCommand> commands;
        try {
          commands = await platform.takeCommands();
        } on Object {
          return;
        }
        for (final command in commands) {
          if (_disposed || !isSessionActive()) return;
          await _execute(command);
        }
      } while (_drainAgain && !_disposed);
    } finally {
      _draining = false;
    }
  }

  Future<void> _execute(WatchCommand command) async {
    try {
      switch (command.type) {
        case WatchCommandType.end:
          await setCommands.run(
            command.sessionId,
            () => _end(command.sessionId),
          );
        case WatchCommandType.completeSet:
          // Vorwerte vorher lesen: Ab der Wahl zwischen Screen und ViewModel
          // darf der Befehl nicht mehr warten (`WorkoutSetCommands.run`).
          if (activeWorkout.active?.workoutId == command.sessionId) {
            await _loadHistory(command.sessionId);
          }
          await setCommands.run(command.sessionId, () => _completeSet(command));
        case WatchCommandType.pause:
          // Fremde Session-ID oder unpassender Zustand: der Controller ändert
          // nichts.
          await cardio.pauseFromWatch(command.sessionId);
        case WatchCommandType.resume:
          await cardio.resumeFromWatch(command.sessionId);
        case WatchCommandType.adjustRest:
          await _adjustRest(command);
        case WatchCommandType.endRest:
          await _restTimerFor(command.sessionId)?.close();
      }
    } on Object {
      // Ein gescheiterter Befehl ändert nichts; die Uhr zeigt weiter den
      // Zustand des iPhones.
    }
  }

  Future<void> _end(String sessionId) async {
    if (cardio.active?.sessionId == sessionId) {
      final result = await cardio.endFromWatch(sessionId);
      if (result == CardioWatchEndResult.askOnPhone) open.cardio?.call();
      return;
    }
    final workout = activeWorkout.active;
    if (workout == null ||
        !workout.isActive ||
        workout.workoutId != sessionId ||
        cardio.isBusy) {
      return;
    }
    // Ein offener Screen oder fehlende Werte: Der Screen fragt wie beim Tipp
    // auf „Beenden“. Er übernimmt die Anfrage erst, wenn die Shell ihn nach
    // vorn geholt hat; sonst schlösse das Nach-vorn-Holen den Dialog wieder.
    if (activeWorkout.screenFor(sessionId) != null ||
        missingValueSets(workout).isNotEmpty) {
      activeWorkout.requestFinish(sessionId);
      open.workout?.call(sessionId);
      return;
    }
    await setCommands.withViewModel(
      sessionId,
      (model) => model.requestFinish(),
    );
  }

  Future<void> _completeSet(WatchCommand command) async {
    final workout = activeWorkout.active;
    if (workout == null ||
        !workout.isActive ||
        workout.workoutId != command.sessionId ||
        cardio.isBusy) {
      return;
    }
    final values = command.values;
    if (values != null) {
      await setCommands.complete(workout.workoutId, command.setId, values);
      return;
    }
    final open = _openSet(workout);
    if (open == null || open.set.setId != command.setId || !open.completable) {
      return;
    }
    final blockId = open.block.workoutExerciseId;
    final setId = open.set.setId;
    final screen = activeWorkout.screenFor(workout.workoutId);
    if (screen != null) {
      await screen.applyPreviousValues(blockId, setId);
      return;
    }
    await setCommands.withViewModel(
      workout.workoutId,
      // Die Uhr zeigt die Werte vom letzten Mal und übernimmt genau diese.
      (model) => model.applyPreviousValues(blockId, setId, lastTime: true),
    );
  }

  /// „−15 s“/„+15 s“ wie die Tasten des Pausentimers; andere Verschiebungen
  /// verwirft das iPhone.
  Future<void> _adjustRest(WatchCommand command) async {
    final delta = command.deltaSeconds;
    if (delta == null || delta.abs() != watchRestStepSeconds) return;
    await _restTimerFor(command.sessionId)?.adjust(delta);
  }

  /// Pausentimer des aktiven Trainings [sessionId], wenn er läuft oder steht;
  /// sonst null, und der Befehl ändert nichts.
  RestTimerController? _restTimerFor(String sessionId) {
    final workout = activeWorkout.active;
    final timer = activeWorkout.restTimer;
    if (workout == null ||
        !workout.isActive ||
        workout.workoutId != sessionId ||
        cardio.isBusy ||
        timer == null ||
        timer.workoutId != sessionId) {
      return null;
    }
    return switch (timer.phase) {
      RestTimerPhase.running || RestTimerPhase.paused => timer,
      RestTimerPhase.ready || RestTimerPhase.expired => null,
    };
  }

  // Ruhemessung

  @override
  Future<void> beginMeasurement(String sessionId) async {
    try {
      await authorization.request();
    } on Object {
      // Ohne Berechtigung fehlt nur die HRV; der Ruhepuls zählt weiter.
    }
    if (_disposed) return;
    _measurementId = sessionId;
    _request();
  }

  @override
  void endMeasurement(String sessionId) {
    if (_measurementId != sessionId) return;
    _measurementId = null;
    _request();
  }

  @override
  Future<int?> readRecentSdnnMs() async {
    final reading = await platform.readLatestHeartRateVariability(
      since: _clock().toUtc().subtract(sdnnWindow),
    );
    final value = reading?.sdnnMs;
    if (value == null || !value.isFinite) return null;
    return value.round().clamp(1, 300);
  }

  /// Beendet die Sitzung der Uhr beim Abmelden oder Kontowechsel.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    if (identical(cardio.watchMeasurement, this)) {
      cardio.watchMeasurement = null;
    }
    cardio.removeListener(_onChanged);
    activeWorkout.removeListener(_onChanged);
    training.preferences.weightUnit.removeListener(_onChanged);
    _timer?.removeListener(_onChanged);
    _timer = null;
    _energy?.removeListener(_onChanged);
    _energy = null;
    _values.dispose();
    _lifecycle?.dispose();
    _lifecycle = null;
    await _commandSubscription?.cancel();
    _commandSubscription = null;
    await _queue;
    if (!_activated || _sent == null || _sent == WatchState.idle) return;
    try {
      await platform.updateState(WatchState.idle);
    } on Object {
      // Die Uhr bietet dann selbst „Schließen“ an.
    }
  }
}
