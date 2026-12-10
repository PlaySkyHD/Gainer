import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../../data/repositories/training/workout_watch_metrics_drafts.dart';
import '../../../data/services/platform/platform_ports.dart';
import '../../../domain/models/training/watch_metrics.dart';
import '../../../domain/models/training/workout_model.dart';

/// Zählt die aktive Energie der Apple Watch in einem aktiven Krafttraining
/// (#831), unabhängig von „Puls im Krafttraining aufzeichnen“.
///
/// Liest im Vordergrund alle [pollInterval] den Status ohne Messwerte und
/// zählt Stände der Uhr mit der Workout-ID nach der Zählregel aus `cardio`
/// (ohne Pausen). Der Zwischenstand liegt höchstens alle [persistInterval]
/// und beim Wechsel in den Hintergrund in den Metadaten; die Uhr summiert im
/// Hintergrund weiter, der nächste Stand holt die Lücke nach. Den Beginn
/// eines fortgesetzten Trainings sichert `TrainingLogRepository.resumeWorkout`:
/// Uhrenergie zählt ab ihrem Wert weiter, eine Schätzung oder eingetragene
/// Energie bleibt beim Beenden. Ein Stand von vor dem Fortsetzen gilt nur als
/// Ausgangsstand, weil das iPhone den letzten Stand vor dem Ende weiter meldet
/// und die Uhr ihre Sitzung weiterführen kann.
class WorkoutWatchEnergyRecorder {
  WorkoutWatchEnergyRecorder({
    required this.workout,
    required this.platform,
    required this.drafts,
    this.autoPoll = true,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  static const pollInterval = Duration(seconds: 5);
  static const persistInterval = Duration(seconds: 15);

  /// Sequenz jenseits aller Werte: Der Status kommt ohne Messwerte.
  static const _statusOnly = 1 << 30;

  /// Das aktive Training beim Anlegen.
  final Workout workout;
  final HeartRatePlatform platform;
  final WorkoutWatchMetricsDrafts drafts;

  /// Zyklische Abfrage; Tests schalten sie aus und rufen [poll] selbst auf.
  final bool autoPoll;
  final DateTime Function() _clock;

  String get workoutId => workout.workoutId;

  late WatchMetrics _metrics = WatchMetrics.start(workout.startedAtUtc);

  /// Die Uhr misst nur den Teil nach dem Fortsetzen; die Energie davor stammt
  /// nicht von ihr und bleibt beim Beenden.
  bool _keepEnergy = false;

  /// Fortgesetztes Training ohne gezählten Stand: Stände bis zum Fortsetzen
  /// gehören zum Abschnitt davor und gelten nur als Ausgangsstand.
  DateTime? _countFrom;
  final ValueNotifier<double?> _energyKcal = ValueNotifier(null);
  Timer? _timer;
  AppLifecycleListener? _lifecycle;
  bool _foreground = true;
  bool _ended = false;
  bool _dirty = false;
  DateTime? _lastPersistAt;
  Future<void>? _pollInFlight;

  /// Gezählte Energie in kcal für den Kopf des Trainings; null, solange die
  /// Uhr in diesem Training keine Energie geliefert hat.
  ValueListenable<double?> get energyKcal => _energyKcal;

  /// Liest den Zwischenstand und beginnt die Abfrage. Ein Stand eines anderen
  /// Trainings ist verwaist und wird verworfen.
  Future<void> load() async {
    final state = WidgetsBinding.instance.lifecycleState;
    _foreground = state == null || state == AppLifecycleState.resumed;
    _lifecycle ??= AppLifecycleListener(onStateChange: _onLifecycle);
    final loadedAt = _clock();
    final stored = await drafts.read();
    if (_ended) return;
    if (stored?.workoutId == workoutId) {
      _adopt(stored!);
      _publish();
    } else {
      if (stored != null) await _clearQuietly();
      if (workout.energy.method != null) await _startResumed(loadedAt);
    }
    _syncTimer();
    await poll();
  }

  void _adopt(WorkoutWatchMetricsDraft draft) {
    _metrics = draft.metrics;
    _keepEnergy = draft.keepEnergy;
    // Gesicherter Beginn eines fortgesetzten Trainings ohne Stand.
    _countFrom = _metrics.hasReading ? null : _metrics.sinceUtc;
  }

  /// Rückfall, falls der Beginn beim Fortsetzen fehlt: Das Training trägt
  /// schon Energie und zählt ab [resumedAt] weiter. Der Beginn wird sofort
  /// gesichert, damit nach einem App-Neustart ein Stand der neuen Uhrsitzung
  /// vor dem nächsten Laden nicht als Ausgangsstand verloren geht.
  Future<void> _startResumed(DateTime resumedAt) async {
    if (_ended) return;
    _adopt(resumedWatchMetricsDraft(workout, resumedAt));
    _dirty = true;
    await _persist(force: true);
  }

  /// Fragt einmal ab; parallele Aufrufe teilen sich einen Lauf.
  Future<void> poll() {
    final running = _pollInFlight;
    if (running != null) return running;
    final future = _pollOnce().whenComplete(() => _pollInFlight = null);
    _pollInFlight = future;
    return future;
  }

  /// Energie für das Beenden nach einer letzten Abfrage, auf ganze kcal; null,
  /// wenn die Uhr in diesem Training keine Energie geliefert hat oder nur den
  /// Teil nach dem Fortsetzen kennt und die Energie davor nicht von ihr
  /// stammt. Dann bleibt die Energie des Trainings, wie sie ist.
  Future<double?> energyForFinish() async {
    await poll();
    return _delivered && !_keepEnergy ? _metrics.roundedEnergyKcal : null;
  }

  /// Beendet die Zählung (Training beendet, verworfen oder nicht mehr aktiv):
  /// Zwischenstand weg, Abfrage aus.
  Future<void> end() async {
    if (_ended) return;
    _ended = true;
    _stopListening();
    _energyKcal.value = null;
    await _clearQuietly();
  }

  /// Hält die Abfrage an und sichert den Zwischenstand (Abmelden,
  /// Kontowechsel). Beim nächsten [load] desselben Kontos zählt er weiter.
  Future<void> close() async {
    if (_ended) return;
    _ended = true;
    _stopListening();
    await _persist(force: true);
  }

  bool get _delivered =>
      _metrics.lastEnergySum != null && _metrics.energyKcal != null;

  void _publish() =>
      _energyKcal.value = _delivered ? _metrics.energyKcal : null;

  Future<void> _pollOnce() async {
    if (_ended) return;
    final WatchMetricsReading? reading;
    try {
      reading = (await platform.readStatus(_statusOnly)).watchMetrics;
    } on Object {
      // Ohne Status zählt der nächste Stand der Uhr die Lücke mit.
      return;
    }
    if (_ended || reading == null || reading.sessionId != workoutId) return;
    final countFrom = _countFrom;
    final WatchMetrics next;
    if (countFrom != null && !reading.atUtc.isAfter(countFrom)) {
      next = _metrics.baseline(reading);
    } else {
      _countFrom = null;
      // Krafttraining hat keine Pausen: Jeder Zuwachs zählt ganz.
      next = _metrics.count(reading, activeShare: (_, _) => 1);
    }
    if (next == _metrics) return;
    // Der erste Stand sichert sofort, auch nach dem gesicherten Beginn eines
    // fortgesetzten Trainings.
    final first = !_metrics.hasReading;
    _metrics = next;
    _dirty = true;
    _publish();
    await _persist(force: first);
  }

  void _stopListening() {
    _timer?.cancel();
    _timer = null;
    _lifecycle?.dispose();
    _lifecycle = null;
  }

  Future<void> _clearQuietly() async {
    _dirty = false;
    try {
      await drafts.clear();
    } on Object {
      // Ein verwaister Stand fällt beim nächsten Laden weg.
    }
  }

  /// Sichert den Zwischenstand, ohne [force] höchstens alle
  /// [persistInterval]. Wirft nie: Ein Schreibfehler lässt ihn für den
  /// nächsten Versuch offen.
  Future<void> _persist({bool force = false}) async {
    if (!_dirty) return;
    final now = _clock();
    final last = _lastPersistAt;
    if (!force && last != null && now.difference(last) < persistInterval) {
      return;
    }
    _lastPersistAt = now;
    _dirty = false;
    try {
      await drafts.write((
        workoutId: workoutId,
        metrics: _metrics,
        keepEnergy: _keepEnergy,
      ));
    } on Object {
      _dirty = true;
    }
  }

  void _onLifecycle(AppLifecycleState state) {
    final foreground = state == AppLifecycleState.resumed;
    if (foreground == _foreground) return;
    _foreground = foreground;
    _syncTimer();
    if (foreground) {
      unawaited(poll());
    } else {
      unawaited(_persist(force: true));
    }
  }

  void _syncTimer() {
    if (!autoPoll || !_foreground || _ended) {
      _timer?.cancel();
      _timer = null;
      return;
    }
    _timer ??= Timer.periodic(pollInterval, (_) => unawaited(poll()));
  }
}

/// Baut je aktivem Training einen [WorkoutWatchEnergyRecorder] und räumt einen
/// verwaisten Zwischenstand ohne aktives Training ab.
class WorkoutWatchEnergyRecorderFactory {
  const WorkoutWatchEnergyRecorderFactory({
    required this.platform,
    required this.drafts,
    this.autoPoll = true,
    this.clock,
  });

  final HeartRatePlatform platform;
  final WorkoutWatchMetricsDrafts drafts;
  final bool autoPoll;
  final DateTime Function()? clock;

  WorkoutWatchEnergyRecorder create(Workout workout) =>
      WorkoutWatchEnergyRecorder(
        workout: workout,
        platform: platform,
        drafts: drafts,
        autoPoll: autoPoll,
        clock: clock,
      );

  /// Verwirft den Zwischenstand eines Trainings, das nicht mehr aktiv ist.
  Future<void> discardStale() async {
    try {
      await drafts.clear();
    } on Object {
      // Ein Rest fällt beim nächsten Laden weg.
    }
  }
}
