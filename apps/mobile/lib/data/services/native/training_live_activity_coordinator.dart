import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../data/repositories/training/training_preferences.dart';
import '../../../domain/models/timer/rest_timer_state.dart';
import '../../../domain/models/training/previous_values.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../../domain/models/training/workout_rules.dart';
import '../../../ui/features/training/active_workout_controller.dart';
import '../../../ui/features/training/rest_timer_controller.dart';
import '../platform/live_set_platform.dart';
import '../platform/platform_ports.dart';
import 'watch_set_values.dart';
import 'workout_history_cache.dart';
import 'workout_set_commands.dart';

/// Hält genau eine Live Activity für das aktive Training des Kontos. Sie zeigt
/// Trainingszeit, Pausenstatus und bei Freigabe Titel, Übung, Satzposition und
/// den Zielwert des nächsten Satzes aus dem Vorwert sowie die Bedienzeile mit
/// seinen Startwerten (#1188).
///
/// Die Activity wird nur bei Änderungen des Zustands aktualisiert, nicht jede
/// Sekunde: die Zeiten rendert das System aus den Zielzeitpunkten. Ist Live
/// Activities deaktiviert, meldet die Plattform `false`; danach bleibt die
/// Activity dieses Kontos aus, und der In-App-Timer läuft unverändert weiter.
class TrainingLiveActivityCoordinator {
  TrainingLiveActivityCoordinator({
    required this.activeWorkout,
    required this.platform,
    required this.preferences,
    required this.isSessionActive,
    this.enabled = true,
    DateTime Function()? clock,
    this.setCommands,
  }) : _clock = clock ?? DateTime.now;

  /// Gültigkeit ohne Pause: iOS markiert die Activity danach als veraltet.
  static const _trainingValidity = Duration(hours: 8);
  static const _retryDelay = Duration(seconds: 30);

  final ActiveWorkoutController activeWorkout;
  final LiveActivityPlatform platform;
  final bool Function() isSessionActive;

  /// Trainingseinstellungen des Kontos. Die Detailfreigabe und die Gewichtseinheit
  /// kommen von dort und werden bei Änderungen sofort übernommen.
  final TrainingPreferences preferences;

  /// Konfigurationsflag. `false` schaltet die Integration vollständig ab.
  final bool enabled;
  final DateTime Function() _clock;

  /// Tagebuch des Kontos für die Vorwerte und Änderungszeiten der Sätze. Fehlt
  /// es, gibt es weder Zielwert noch Bedienzeile.
  final WorkoutSetCommands? setCommands;

  /// Verlauf für die Vorwerte; null ohne [setCommands].
  late final WorkoutHistoryCache? _history = switch (setCommands) {
    final sets? => WorkoutHistoryCache(sets.training),
    null => null,
  };

  RestTimerController? _timer;
  bool _activated = false;
  bool _disposed = false;

  /// Nach einem fehlgeschlagenen Start wird erst ab diesem Zeitpunkt erneut
  /// versucht, damit Timer-Ticks die Plattform nicht dauernd anfragen.
  DateTime? _retryNotBefore;
  AppLifecycleListener? _lifecycle;
  bool _cleanupPending = false;
  int _requestSeq = 0;
  Future<void> _queue = Future<void>.value();

  /// Activity des Trainings, das zuletzt gestartet wurde, und ihr Zustand.
  String? _sessionId;
  LiveActivityState? _sent;

  /// Startet die Beobachtung. Aufrufen, nachdem das aktive Training geladen wurde,
  /// damit die Bereinigung veralteter Activities kein gültiges Training trifft.
  /// Liest vorher die Detailfreigabe; schlägt das Lesen fehl, gilt „aus“.
  Future<void> activate() async {
    if (!enabled || _disposed || _activated) return;
    _activated = true;
    _cleanupPending = activeWorkout.lastLoadError == null;
    try {
      await preferences.read();
    } catch (_) {}
    if (_disposed) return;
    activeWorkout.addListener(_onChanged);
    preferences.liveActivityDetails.addListener(_onChanged);
    preferences.weightUnit.addListener(_onChanged);
    _attachTimer();
    _lifecycle = AppLifecycleListener(onResume: resync);
    activeWorkout.openLiveActivitySettings = () => _call(platform.openSettings);
    _request();
    unawaited(_refreshEnabled());
  }

  /// Liest, ob Live Activities erlaubt sind, und meldet es dem Training. Ein
  /// Lesefehler gilt als erlaubt, damit kein falscher Hinweis erscheint.
  Future<void> _refreshEnabled() async {
    var enabled = true;
    try {
      enabled = await platform.isEnabled();
    } catch (_) {}
    if (_disposed) return;
    activeWorkout.liveActivitiesOff.value = !enabled;
  }

  /// Gleicht die Activity erneut ab, etwa wenn die App wieder in den
  /// Vordergrund kommt: iOS kann sie inzwischen beendet haben, z. B. nach einem
  /// App-Update, und ein früherer Startfehler soll nicht dauerhaft gelten.
  void resync() {
    if (_disposed || !_activated) return;
    _retryNotBefore = null;
    _sent = null;
    _request();
    unawaited(_refreshEnabled());
  }

  /// Ob die Karte „Satz erledigt“ anbietet: nur mit Detailfreigabe.
  bool get offersSetControls =>
      !_disposed && _activated && preferences.liveActivityDetails.value;

  /// Sendet den aktuellen Stand in jedem Fall und wartet darauf, etwa nach
  /// „Satz erledigt“ auf der Karte (#1188).
  Future<void> refresh() {
    if (_disposed || !_activated) return Future<void>.value();
    _retryNotBefore = null;
    _sent = null;
    _request();
    return _queue;
  }

  void _onChanged() {
    _attachTimer();
    _request();
  }

  /// Der Pausentimer wird je Training neu gebaut; dem neuen Timer folgen wir.
  void _attachTimer() {
    final timer = activeWorkout.restTimer;
    if (identical(timer, _timer)) return;
    _timer?.removeListener(_onChanged);
    _timer = timer;
    timer?.addListener(_onChanged);
  }

  /// Serialisiert Plattformaufrufe. Eine ältere Anfrage wird verworfen, sobald
  /// eine neuere existiert; die neuere liest den aktuellen Zustand selbst.
  void _request() {
    if (_disposed) return;
    final request = ++_requestSeq;
    _queue = _queue.then((_) => _apply(request)).catchError((Object _) {});
  }

  Future<void> _apply(int request) async {
    if (_disposed || request != _requestSeq) return;
    final retryAt = _retryNotBefore;
    if (retryAt != null && _clock().isBefore(retryAt)) return;
    if (!isSessionActive()) return;

    final workout = activeWorkout.active;
    if (workout == null || !workout.isActive) {
      await _endWithoutActiveWorkout();
      return;
    }

    if (_sessionId != null && _sessionId != workout.workoutId) {
      await _endOwned();
    }
    if (preferences.liveActivityDetails.value) {
      await _history?.load(workout);
      if (_disposed) return;
    }
    final state = _stateFor(workout);
    if (state == _sent) return;
    if (!await _push(state) && _restEndedMeanwhile(state)) {
      _retryNotBefore = null;
      await _apply(request);
    }
  }

  /// Hat die Pause ihr Ende auf dem Weg zu iOS erreicht, lehnt iOS [state] ab.
  /// Der nächste Stand enthält kein Ziel mehr und geht deshalb sofort hinaus;
  /// andere Fehler warten [_retryDelay] ab.
  bool _restEndedMeanwhile(LiveActivityState state) {
    final target = state.timerTargetAtUtc;
    return target != null && _isReached(target, _clock());
  }

  Future<void> _endWithoutActiveWorkout() async {
    if (_sessionId != null) {
      await _endOwned();
    } else if (_cleanupPending) {
      _cleanupPending = false;
      await _call(platform.endAll);
    }
  }

  /// Ob iOS [target] als erreicht ablehnt; es vergleicht ganze Millisekunden.
  static bool _isReached(DateTime target, DateTime now) =>
      target.millisecondsSinceEpoch <= now.millisecondsSinceEpoch;

  LiveActivityState _stateFor(Workout workout) {
    final timer = _timer;
    final timerState = timer?.state;
    final now = _clock().toUtc();
    final runningTo = timerState?.phase == RestTimerPhase.running
        ? timerState?.targetAtUtc
        : null;
    // Hielt iOS die App an, stand der Sekundentakt still: Der Timer gilt noch
    // als laufend, obwohl die Pause vorbei ist (#1208).
    final reached = runningTo != null && _isReached(runningTo, now);
    final targetAt = reached ? null : runningTo;
    final phase = reached
        ? RestTimerPhase.expired
        : timerState?.phase ?? RestTimerPhase.ready;
    // Läuft die Pause, ist sie nach ihrem Ende überholt. Sonst gilt die
    // Trainingsgültigkeit, auch im pausierten und abgelaufenen Zustand.
    final staleAt = targetAt ?? now.add(_trainingValidity);
    return LiveActivityState(
      sessionId: workout.workoutId,
      timerPhase: phase,
      startedAtUtc: workout.startedAtUtc.toUtc(),
      timerTargetAtUtc: targetAt,
      pausedRemainingSeconds: phase == RestTimerPhase.paused
          ? timerState?.pausedRemainingSeconds
          : null,
      restDurationSeconds: timerState == null
          ? null
          : _restDurationFor(timerState, phase, now),
      staleAtUtc: staleAt,
      detail: preferences.liveActivityDetails.value
          ? _detailFor(workout)
          : null,
    );
  }

  /// Dauer der Pause für den Fortschrittsbalken; ohne laufende oder pausierte
  /// Pause `null`. Nie kürzer als die Basisdauer.
  int? _restDurationFor(
    RestTimerState timer,
    RestTimerPhase phase,
    DateTime now,
  ) => switch (phase) {
    RestTimerPhase.running => math.max(
      timer.baseDurationSeconds,
      timer.remainingSecondsAt(now),
    ),
    RestTimerPhase.paused => math.max(
      timer.baseDurationSeconds,
      timer.pausedRemainingSeconds ?? 0,
    ),
    _ => null,
  };

  /// Übung des nächsten offenen Satzes; ist keiner offen, die letzte Übung.
  /// Ein Satz mit laufender Eingabe bleibt offen, bis sie abgeschlossen ist
  /// (#816).
  LiveActivityDetail? _detailFor(Workout workout) {
    final blocks = workout.exercises;
    if (blocks.isEmpty) return null;
    final open = nextOpenSet(workout, pendingSetId: activeWorkout.pendingSetId);
    final block = open?.block ?? blocks.last;
    final setIndex = open?.position ?? math.max(block.sets.length, 1);
    final previous = _previousSet(workout, block, setIndex - 1);
    return LiveActivityDetail(
      title: workout.title,
      exerciseName: block.exerciseNameSnapshot,
      setIndex: setIndex,
      setCount: math.max(block.sets.length, 1),
      exercise: (index: blocks.indexOf(block) + 1, count: blocks.length),
      targetText: _targetText(previous, block.exerciseTypeSnapshot),
      controls: open == null
          ? _controlsWithoutOpenSet(workout)
          : _entryFor(workout, block, setIndex - 1, previous),
    );
  }

  LiveSetControls? _controlsWithoutOpenSet(Workout workout) =>
      workout.exercises.any((block) => block.sets.isNotEmpty)
      ? const LiveSetsDone()
      : null;

  /// Bedienzeile für den offenen Satz mit denselben Startwerten wie auf der
  /// Uhr, nie mit einem Vorschlag (#1188).
  LiveSetControls? _entryFor(
    Workout workout,
    WorkoutBlock block,
    int index,
    LoggedSet? previous,
  ) {
    final changes = setCommands?.changes;
    if (changes == null) return null;
    changes.observe(workout);
    final setId = block.sets[index].setId;
    return LiveSetEntry(
      setId: setId,
      input: watchSetInput(
        block: block,
        index: index,
        previous: previous,
        unit: preferences.weightUnit.value,
        changedAt: changes.changedAt(setId),
      ),
    );
  }

  /// Vorwert des Satzes [index] von [block]; ohne Vorwert `null`.
  LoggedSet? _previousSet(Workout workout, WorkoutBlock block, int index) {
    final previous = previousValuesFor(
      workout,
      _history?.workouts ?? const [],
    )[block.workoutExerciseId];
    return previous == null || index >= previous.length
        ? null
        : previous[index];
  }

  /// Zielwert aus dem Vorwert; ohne Vorwert `null`.
  String? _targetText(LoggedSet? previous, ExerciseKind kind) {
    if (previous == null) return null;
    final target = targetSetText(previous, kind, preferences.weightUnit.value);
    return target == null ? null : 'Ziel $target';
  }

  /// Sendet [state]; false, wenn die Plattform ihn nicht übernommen hat.
  Future<bool> _push(LiveActivityState state) async {
    final sessionId = _sessionId;
    var shown = false;
    await _call(() async {
      var ok = sessionId == null
          ? await platform.start(state: state)
          : await platform.update(state: state);
      // Die Activity kann vom Nutzer oder vom System entfernt worden sein.
      if (!ok && sessionId != null) {
        ok = await platform.start(state: state);
      }
      if (!ok) {
        _sent = null;
        _retryNotBefore = _clock().add(_retryDelay);
        return;
      }
      _retryNotBefore = null;
      _sessionId = state.sessionId;
      _sent = state;
      shown = true;
    });
    return shown;
  }

  Future<void> _endOwned() async {
    final sessionId = _sessionId;
    if (sessionId == null) return;
    _sessionId = null;
    _sent = null;
    await _call(() => platform.end(sessionId));
  }

  /// Fehler der Plattform sind optional: der nächste Zustandswechsel versucht es erneut.
  Future<void> _call(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {}
  }

  /// Beendet die Activity beim Abmelden oder Kontowechsel. `endAll` räumt auch
  /// Activities auf, die dieser Lauf nicht kennt, etwa nach einem Prozessende.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    activeWorkout.removeListener(_onChanged);
    preferences.liveActivityDetails.removeListener(_onChanged);
    preferences.weightUnit.removeListener(_onChanged);
    _timer?.removeListener(_onChanged);
    _timer = null;
    _lifecycle?.dispose();
    _lifecycle = null;
    await _queue;
    if (!_activated) return;
    _sessionId = null;
    _sent = null;
    await _call(platform.endAll);
  }
}
