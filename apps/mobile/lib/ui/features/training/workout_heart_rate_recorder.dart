import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../../data/repositories/cardio/cardio_preferences.dart';
import '../../../data/repositories/training/workout_heart_rate_drafts.dart';
import '../../../data/services/platform/platform_ports.dart';
import '../../../domain/models/timer/rest_timer_sound.dart';
import '../../../domain/models/training/workout_heart_rate.dart';
import '../../../domain/models/training/workout_heart_rate_draft.dart';
import '../../../domain/models/training/workout_model.dart';

/// Zeichnet den Puls eines aktiven Krafttrainings auf (#804), solange
/// „Puls im Krafttraining aufzeichnen“ an ist.
///
/// Liest im Vordergrund jede Sekunde `readStatus(cursor)` der nativen
/// Überwachung und verdichtet die Messwerte zu 5-s-Werten. Läuft keine
/// Überwachung, startet er eine eigene mit der Workout-ID, ohne Alarm, Live
/// Activity und Sprache, sofern eine Quelle gemerkt ist. Hält eine andere
/// Überwachung den Monitor (Cardio, Ruhemessung), liest er deren Puffer mit
/// eigenem Cursor mit und beendet sie nie. Der Entwurf liegt höchstens alle
/// [persistInterval] und beim Wechsel in den Hintergrund in den Metadaten;
/// im Hintergrund puffert die native Seite weiter.
class WorkoutHeartRateRecorder {
  WorkoutHeartRateRecorder({
    required this.workout,
    required this.platform,
    required this.drafts,
    required this.preferences,
    this.monitorBusy,
    this.autoPoll = true,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  static const pollInterval = Duration(seconds: 1);
  static const persistInterval = Duration(seconds: 15);

  /// Uhrwerte erreichen das iPhone bis zu 60 s spät (#803). So lange bleibt
  /// ein Intervall ohne Messwert offen, damit späte Werte noch zählen.
  static const lateSampleWindow = Duration(seconds: 60);

  /// Sequenz jenseits aller Werte: Der Status kommt ohne Messwerte.
  static const _statusOnly = 1 << 30;

  /// Das aktive Training beim Anlegen; Start und gespeicherte Reihe zählen.
  final Workout workout;
  final HeartRatePlatform platform;
  final WorkoutHeartRateDrafts drafts;
  final CardioPreferences preferences;

  /// True, solange eine andere Funktion den Monitor gleich übernimmt (etwa
  /// eine startende Cardio-Einheit). Dann startet der Recorder nichts.
  final bool Function()? monitorBusy;

  /// Zyklische Abfrage; Tests schalten sie aus und rufen [poll] selbst auf.
  final bool autoPoll;
  final DateTime Function() _clock;

  String get workoutId => workout.workoutId;

  WorkoutHeartRateDraft? _draft;
  Timer? _timer;
  AppLifecycleListener? _lifecycle;
  bool _foreground = true;
  bool _ended = false;
  bool _dirty = false;

  /// Einschalten wartet auf einen lesbaren Status (siehe [_beginNow]).
  bool _beginPending = false;
  DateTime? _lastPersistAt;
  Future<void>? _pollInFlight;

  /// Laufender Entwurf; null bei ausgeschaltetem Schalter oder nach dem Ende.
  WorkoutHeartRateDraft? get draft => _draft;

  /// Ob die zyklische Abfrage läuft.
  @visibleForTesting
  bool get polling => _timer != null;

  /// Liest Schalter und Entwurf und beginnt die Abfrage. Ein Entwurf eines
  /// anderen Trainings ist verwaist und wird verworfen.
  Future<void> load() async {
    final state = WidgetsBinding.instance.lifecycleState;
    _foreground = state == null || state == AppLifecycleState.resumed;
    _lifecycle ??= AppLifecycleListener(onStateChange: _onLifecycle);
    preferences.recordsStrengthHeartRate.addListener(_onSwitch);
    final enabled = await preferences.readStrengthHeartRate();
    final stored = await drafts.read();
    if (_ended) return;
    if (!enabled) {
      if (stored != null) await drafts.clear();
      return;
    }
    if (stored?.workoutId == workoutId) {
      _draft = stored;
    } else {
      await _begin();
    }
    _syncTimer();
    await poll();
  }

  /// Fragt einmal ab; parallele Aufrufe teilen sich einen Lauf.
  Future<void> poll() {
    final running = _pollInFlight;
    if (running != null) return running;
    final future = _pollOnce().whenComplete(() => _pollInFlight = null);
    _pollInFlight = future;
    return future;
  }

  /// Reihe für das beendete Training; null ohne Entwurf oder ohne einen
  /// einzigen Messwert. Dann behält das Training seine gespeicherte Reihe.
  WorkoutHeartRate? seriesFor(Workout finished) => _draft?.seriesFor(finished);

  /// Beendet die Aufzeichnung (Training beendet, verworfen oder nicht mehr
  /// aktiv): Entwurf weg, eigene Überwachung beendet, Abfrage aus.
  Future<void> end() async {
    if (_ended) return;
    _ended = true;
    _stopListening();
    await _discard();
  }

  /// Hält die Abfrage an, sichert den Entwurf und beendet die eigene
  /// Überwachung (Abmelden, Kontowechsel), wie die Cardio-Einheit. Beim
  /// nächsten [load] desselben Kontos startet sie neu; Werte dazwischen fehlen.
  Future<void> close() async {
    if (_ended) return;
    _ended = true;
    _stopListening();
    final draft = _draft;
    await _persist(force: true);
    if (draft?.monitorSessionId == workoutId) await _stopOwn();
  }

  void _stopListening() {
    _timer?.cancel();
    _timer = null;
    _lifecycle?.dispose();
    _lifecycle = null;
    preferences.recordsStrengthHeartRate.removeListener(_onSwitch);
  }

  /// Neuer Entwurf ab dem Trainingsstart. Mit [running] steht der Cursor am
  /// Ende des Puffers einer schon laufenden Überwachung, damit deren Werte
  /// von vor dem Einschalten nicht zählen.
  Future<void> _begin({HeartRateStatus? running}) async {
    var draft = WorkoutHeartRateDraft.start(
      workoutId: workoutId,
      startedAtUtc: workout.startedAtUtc,
      stored: workout.heartRate,
    );
    final session = running?.monitoringSessionId;
    if (running != null && session != null) {
      draft = draft.copyWith(
        buckets: draft.buckets.withCursor(running.lastSequence),
        monitorSessionId: () => session,
      );
    }
    _draft = draft;
    _dirty = true;
    await _persist(force: true);
  }

  /// Einschalten im laufenden Training: Aufgezeichnet wird ab jetzt. Ohne
  /// Status ist offen, ob ein fremder Puffer läuft; dann versucht es der
  /// nächste Poll erneut, statt Werte von vor dem Einschalten zu übernehmen.
  Future<void> _beginNow() async {
    final HeartRateStatus running;
    try {
      running = await platform.readStatus(_statusOnly);
    } on Object {
      _beginPending = true;
      return;
    }
    _beginPending = false;
    if (_ended ||
        _draft != null ||
        !preferences.recordsStrengthHeartRate.value) {
      return;
    }
    await _begin(running: running);
  }

  Future<void> _discard() async {
    final draft = _draft;
    _draft = null;
    _dirty = false;
    try {
      await drafts.clear();
    } on Object {
      // Ein verwaister Entwurf fällt beim nächsten Laden weg.
    }
    if (draft?.monitorSessionId == workoutId) await _stopOwn();
  }

  Future<void> _pollOnce() async {
    final draft = _draft;
    if (_ended) return;
    if (draft == null) {
      if (_beginPending && preferences.recordsStrengthHeartRate.value) {
        await _beginNow();
      }
      return;
    }
    try {
      final status = await platform.readStatus(draft.buckets.lastSequence);
      if (_ended || !identical(_draft, draft)) return;
      await _apply(draft, status);
    } on Object {
      // Bluetooth aus oder nicht erlaubt: Das Training läuft ohne Puls weiter.
    }
  }

  Future<void> _apply(
    WorkoutHeartRateDraft draft,
    HeartRateStatus status,
  ) async {
    final session = status.monitoringSessionId;
    if (session == null) return _startOwn(draft, status);
    if (session != draft.monitorSessionId ||
        status.lastSequence < draft.buckets.lastSequence) {
      // Andere oder neu gestartete Überwachung: ihr Puffer beginnt bei 1.
      _draft = draft.copyWith(
        buckets: draft.buckets.withCursor(0),
        monitorSessionId: () => session,
      );
      _dirty = true;
      return _persist();
    }
    final name = status.sensorName;
    _draft = draft.copyWith(
      buckets: draft.buckets.fold(
        status.samples,
        nowUtc: _clock().toUtc().subtract(lateSampleWindow),
      ),
      sensorName: name == null ? null : () => name,
    );
    _dirty = true;
    await _persist();
  }

  /// Startet eine eigene Überwachung, wenn eine Quelle gemerkt ist und
  /// niemand sonst den Monitor gleich übernimmt.
  Future<void> _startOwn(
    WorkoutHeartRateDraft draft,
    HeartRateStatus status,
  ) async {
    if (status.sensorId == null || (monitorBusy?.call() ?? false)) return;
    await platform.startMonitoring(
      HeartRateMonitoringConfig(
        sessionId: workoutId,
        title: workout.title,
        startedAtUtc: workout.startedAtUtc,
        soundId: RestTimerSound.defaultId,
        alertsEnabled: false,
        liveActivityEnabled: false,
        warmupSeconds: 0,
      ),
    );
    if (_ended || !identical(_draft, draft)) {
      // Schalter aus, Training vorbei oder abgemeldet, während der Start lief:
      // Die eben gestartete Überwachung gehört niemandem mehr.
      if (_ended || _draft == null) await _stopOwn();
      return;
    }
    _draft = draft.copyWith(
      buckets: draft.buckets.withCursor(0),
      monitorSessionId: () => workoutId,
    );
    _dirty = true;
    await _persist(force: true);
  }

  Future<void> _stopOwn() async {
    try {
      await platform.stopMonitoring(workoutId);
    } on Object {
      // Ein Rest nativ endet mit dem nächsten Start.
    }
  }

  /// Sichert den Entwurf, ohne [force] höchstens alle [persistInterval].
  /// Wirft nie: Ein Schreibfehler lässt den Entwurf für den nächsten Versuch
  /// offen.
  Future<void> _persist({bool force = false}) async {
    final draft = _draft;
    if (draft == null || !(force || _dirty)) return;
    final now = _clock();
    final last = _lastPersistAt;
    if (!force && last != null && now.difference(last) < persistInterval) {
      return;
    }
    _lastPersistAt = now;
    _dirty = false;
    try {
      await drafts.write(draft);
    } on Object {
      // Der Entwurf läuft im Speicher weiter; ein späteres Speichern holt ihn nach.
      _dirty = true;
    }
  }

  /// Aus: Entwurf weg. An: neuer Entwurf ab jetzt, Intervalle davor bleiben 0.
  void _onSwitch() {
    if (_ended) return;
    final enabled = preferences.recordsStrengthHeartRate.value;
    if (!enabled) _beginPending = false;
    _syncTimer();
    if (enabled == (_draft != null)) return;
    if (enabled) {
      unawaited(_beginNow().then((_) => poll()));
    } else {
      unawaited(_discard());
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
    final needed =
        autoPoll &&
        _foreground &&
        !_ended &&
        preferences.recordsStrengthHeartRate.value;
    if (!needed) {
      _timer?.cancel();
      _timer = null;
      return;
    }
    _timer ??= Timer.periodic(pollInterval, (_) => unawaited(poll()));
  }
}

/// Baut je aktivem Training einen [WorkoutHeartRateRecorder] und räumt einen
/// verwaisten Entwurf ohne aktives Training ab.
class WorkoutHeartRateRecorderFactory {
  const WorkoutHeartRateRecorderFactory({
    required this.platform,
    required this.drafts,
    required this.preferences,
    this.monitorBusy,
    this.clock,
  });

  final HeartRatePlatform platform;
  final WorkoutHeartRateDrafts drafts;
  final CardioPreferences preferences;
  final bool Function()? monitorBusy;
  final DateTime Function()? clock;

  WorkoutHeartRateRecorder create(Workout workout) => WorkoutHeartRateRecorder(
    workout: workout,
    platform: platform,
    drafts: drafts,
    preferences: preferences,
    monitorBusy: monitorBusy,
    clock: clock,
  );

  /// Verwirft den Entwurf eines Trainings, das nicht mehr aktiv ist, und
  /// beendet dessen eigene Überwachung.
  Future<void> discardStale() async {
    try {
      final stale = await drafts.read();
      if (stale == null) return;
      await drafts.clear();
      if (stale.monitorSessionId == stale.workoutId) {
        await platform.stopMonitoring(stale.workoutId);
      }
    } on Object {
      // Ein Rest fällt beim nächsten Laden weg.
    }
  }
}
