import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../../data/repositories/cardio/cardio_repository.dart';
import '../../../data/repositories/training/training_preferences.dart';
import '../../../data/services/platform/platform_ports.dart';
import '../../../data/services/platform/watch_platform.dart';
import '../../../domain/models/cardio/cardio_analysis.dart';
import '../../../domain/models/cardio/cardio_draft.dart';
import '../../../domain/models/cardio/cardio_finish.dart';
import '../../../domain/models/cardio/cardio_session.dart';
import '../../../domain/models/cardio/cardio_template.dart';
import '../../../domain/models/cardio/gps_track.dart';
import '../../../domain/models/training/unit_energy.dart';
import '../../../domain/models/training/watch_metrics.dart';
import 'cardio_track_recorder.dart';

export 'cardio_track_recorder.dart';

/// Ergebnis von „Beenden“ auf der Apple Watch.
enum CardioWatchEndResult {
  /// Die Einheit ist gespeichert; die Erholung läuft ggf.
  saved,

  /// Kürzer als [CardioSessionController.minimumSaveDuration]: Die
  /// Live-Ansicht stellt die übliche Frage.
  askOnPhone,

  /// Keine laufende Einheit mit dieser Session-ID.
  ignored,
}

/// Beim Beenden war die Einheit schon gespeichert und ist inzwischen gelöscht.
/// Der Entwurf ist aufgeräumt; es wird nichts gespeichert und keine Erholung
/// gemessen.
class CardioSessionDeletedException implements Exception {
  const CardioSessionDeletedException();
}

/// Start mit Strecke ohne passende Standortfreigabe (#823): nicht „Beim
/// Verwenden“ oder „Immer“, oder ohne „Genauer Standort“. Es wurde nichts
/// gestartet; das Start-Sheet zeigt den Hinweis und bietet „Ohne Strecke
/// starten“ an.
class CardioLocationPermissionException implements Exception {
  const CardioLocationPermissionException(this.authorization);

  final LocationAuthorization authorization;

  /// Nur „Genauer Standort“ fehlt.
  bool get reducedAccuracy =>
      authorization == LocationAuthorization.reducedAccuracy;

  @override
  String toString() => 'Standort nicht freigegeben ($authorization).';
}

/// Erholungsphase nach dem Beenden: 60 s weiter messen, um den Pulsabfall zu
/// bestimmen. Die Einheit ist dann schon gespeichert.
class CardioRecovery {
  CardioRecovery({
    required this.sessionId,
    required this.endedAtUtc,
    required this.startBpm,
    required this.config,
    this.fromBlock = false,
  });

  /// Dauer der angezeigten Erholung.
  static const duration = Duration(seconds: 60);

  /// Fenster für den Endwert: 55 bis 65 s nach dem Beenden.
  static const windowStart = Duration(seconds: 55);
  static const windowEnd = Duration(seconds: 65);

  /// Fenster für den Startwert: die letzten 10 s vor dem Beenden.
  static const startWindow = Duration(seconds: 10);

  final String sessionId;
  final DateTime endedAtUtc;

  /// Mittel der Rohwerte der letzten 10 s vor dem Beenden.
  final int startBpm;
  final HeartRateMonitoringConfig config;

  /// Die Einheit wurde aus einem Cardio-Block gestartet (#1186).
  final bool fromBlock;
  int lastSequence = 0;
  final List<CardioSample> samples = [];
}

/// Besitzt die laufende Cardio-Einheit eines Kontos: Entwurf, Abfrage der
/// nativen Überwachung, Verdichtung zu 5-s-Werten und Abschluss.
///
/// Die native Seite puffert Messwerte und alarmiert auch bei gesperrtem Display.
/// Dart fragt im Vordergrund jede Sekunde ([pollInterval]) per
/// `readStatus(lastSequence)`, verdichtet die neuen Messwerte und sichert den
/// Entwurf höchstens alle [persistInterval] sowie beim Verlassen des
/// Vordergrunds. Im Hintergrund ruht die Abfrage, außer die Einheit zeichnet
/// eine Strecke auf (#823): Dann fragt sie weiter jede Sekunde ab, damit
/// Auto-Pause, Kilometeransage und Uhrdistanz bei gesperrtem Display wirken.
class CardioSessionController extends ChangeNotifier {
  CardioSessionController({
    required this.repository,
    required this.platform,
    required this.notifications,
    required this.trainingPreferences,
    this.liveActivityEnabled = true,
    this.pollInterval = const Duration(seconds: 1),
    this.persistInterval = const Duration(seconds: 5),
    this.signalTimeout = const Duration(seconds: 10),
    this.scanDuration = const Duration(seconds: 5),
    this.autoPoll = true,
    this.watchPlatform,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    final state = WidgetsBinding.instance.lifecycleState;
    _foreground = state == null || state == AppLifecycleState.resumed;
    _lifecycle = AppLifecycleListener(onStateChange: _onLifecycle);
  }

  /// Unter dieser Dauer fragt die App, ob die Einheit verworfen werden soll.
  static const minimumSaveDuration = Duration(seconds: 60);

  final CardioRepository repository;
  final HeartRatePlatform platform;
  final TimerNotificationPlatform notifications;
  final TrainingPreferences trainingPreferences;

  /// Live Activity für die Einheit zulassen (Systemschalter prüft Swift).
  final bool liveActivityEnabled;

  /// Öffnet die App-Einstellungen (Bluetooth erlauben); setzt der Aufrufer.
  Future<void> Function()? openSettings;

  /// Nach dem Speichern einer beendeten Einheit; setzt das Konto (automatisches
  /// Sichern in Apple Health). Fehler darin brechen [finish] nie ab.
  Future<void> Function()? onSessionFinished;
  final Duration pollInterval;
  final Duration persistInterval;

  /// Nach dieser Zeit ohne Messwert gilt der Puls als „kein Signal“.
  final Duration signalTimeout;
  final Duration scanDuration;
  final DateTime Function() _clock;

  /// Zyklische Abfrage; Tests schalten sie aus und rufen [poll] selbst auf.
  final bool autoPoll;

  /// Apple Watch als Pulsquelle; null ohne Watch-Unterstützung (nur Gurt).
  final WatchPlatform? watchPlatform;

  /// Ruhemessung mit der Uhr; setzt der Watch-Coordinator des Kontos.
  WatchMeasurementLink? watchMeasurement;

  /// GPS-Aufzeichnung (#823); setzt das Konto. Ohne zeichnet keine Einheit
  /// eine Strecke auf.
  GpsTrackPlatform? gpsPlatform;

  /// Kopie der Strecke der laufenden Einheit; null ohne Strecke.
  CardioTrackRecorder? _track;

  /// Wartende Aufrufe von [finish]: Solange einer wartet, löst die Abfrage
  /// keine Auto-Pause aus (sie würde hinter dem Beenden auf die Abfrage
  /// warten, die das Beenden abwartet).
  int _finishesQueued = 0;
  WatchAvailability _watchAvailability = WatchAvailability.none;

  /// „Beenden“ der Uhr bei einer kurzen Einheit wartet auf die Live-Ansicht.
  bool _finishRequested = false;

  AppLifecycleListener? _lifecycle;
  bool _foreground = true;
  bool _disposed = false;

  /// Laufende Abfrage; weitere Aufrufe warten auf sie statt parallel zu lesen.
  Future<void>? _pollInFlight;

  /// Offene [watch]-Aufrufe (Start-Sheet, HRV-Messung darüber …).
  int _watchers = 0;

  /// Ende des Entwurf-Lesens im letzten [load].
  Completer<void>? _restoring;

  /// Nach Start oder Rückkehr in die App einmal prüfen, ob die Live Activity
  /// fehlt, und sie dann erneut starten.
  bool _liveActivityCheckPending = false;
  bool _notificationPermissionAsked = false;
  Timer? _timer;
  DateTime? _lastPersistAt;
  bool _dirty = false;

  CardioDraft? _active;
  CardioRecovery? _recovery;

  /// Rohwerte der letzten Minute und, in einer Pause, des Erholungsfensters um
  /// den Pausenbeginn; für Start- und Endwert der Erholung.
  final List<CardioSample> _recent = [];
  HeartRateStatus _status = const HeartRateStatus();
  CardioAnalysis? _analysis;
  List<HeartRateSensor> _sensors = const [];
  bool _scanning = false;
  BluetoothProblem? _bluetoothException;

  /// Laufende Einheit oder null.
  CardioDraft? get active => _active;
  bool get isRunning => _active != null;

  /// Ist die laufende Einheit pausiert?
  bool get isPaused => _active?.isPaused ?? false;

  /// Seit wann die laufende Pause dauert; null ohne Pause.
  Duration? get pausedFor {
    final at = _active?.pausedAtUtc;
    if (at == null) return null;
    final value = _clock().difference(at);
    return value.isNegative ? Duration.zero : value;
  }

  /// Erholungsphase nach dem Beenden oder null.
  CardioRecovery? get recovery => _recovery;
  bool get isRecovering => _recovery != null;

  /// Verbleibende Zeit der Erholung (60 s abwärts, nie negativ).
  Duration get recoveryRemaining {
    final recovery = _recovery;
    if (recovery == null) return Duration.zero;
    final left =
        CardioRecovery.duration - _clock().difference(recovery.endedAtUtc);
    return left.isNegative ? Duration.zero : left;
  }

  /// Müsste die Erholung nach dem Beenden der pausierten Einheit noch weiter
  /// messen? Dann fragt die Live-Ansicht vorher nach. False ohne Pause, ohne
  /// Puls vor der Pause oder wenn das Fenster seit Pausenbeginn vorbei ist.
  bool get pausedRecoveryPending {
    final at = _active?.pausedAtUtc;
    return at != null &&
        _clock().difference(at) < CardioRecovery.windowEnd &&
        _recoveryStartBpm(at) != null;
  }

  /// Belegt der Controller den Gurt (Einheit oder Erholung)? Dann kann keine
  /// andere Messung (HRV) laufen.
  bool get isBusy => isRunning || isRecovering;

  /// Aktueller Puls; null ohne Gurt, ohne Messwert oder nach
  /// [signalTimeout] ohne neuen Messwert.
  int? get liveBpm {
    final bpm = _status.latestBpm;
    if (bpm == null || bpm <= 0) return null;
    final at = _status.latestAtUtc;
    if (at != null && _clock().difference(at) > signalTimeout) return null;
    return bpm;
  }

  /// Zielbereichsstatus: der native Stand, sonst aus [liveBpm] und Zielbereich
  /// abgeleitet. Ohne Einheit [HeartRateZoneState.none].
  HeartRateZoneState get zoneState {
    final draft = _active;
    if (draft == null) return HeartRateZoneState.none;
    final bpm = liveBpm;
    if (bpm == null) {
      return _status.connectionState == HeartRateConnectionState.idle &&
              _status.latestBpm == null
          ? HeartRateZoneState.none
          : HeartRateZoneState.noSignal;
    }
    final zone = currentZone;
    if (zone == null) return HeartRateZoneState.none;
    if (bpm < zone.lowBpm) return HeartRateZoneState.below;
    if (bpm > zone.highBpm) return HeartRateZoneState.above;
    return HeartRateZoneState.inZone;
  }

  /// Gilt der Zielbereich einer Vorlage? Dann wechselt er je Phase.
  bool get hasTemplate => _active?.phases.isNotEmpty ?? false;

  /// Zielbereich zum jetzigen Zeitpunkt: bei einer Vorlage der Bereich der
  /// laufenden Phase (nach der letzten Phase keiner), sonst der feste.
  CardioTargetZone? get currentZone {
    final draft = _active;
    if (draft == null) return null;
    if (draft.phases.isEmpty) return draft.targetZone;
    return currentPhase?.zone;
  }

  /// Laufende Phase einer Vorlage; null ohne Vorlage oder nach der letzten
  /// Phase. Rein aus der Zeit seit Start berechnet, Swift kündigt sie an.
  CardioPhase? get currentPhase {
    final draft = _active;
    if (draft == null || draft.phases.isEmpty) return null;
    return CardioPhase.at(draft.phases, elapsed.inSeconds);
  }

  /// Nullbasierter Index der laufenden Phase; null wie bei [currentPhase].
  int? get phaseIndex {
    final phase = currentPhase;
    return phase == null ? null : _active!.phases.indexOf(phase);
  }

  int get phaseCount => _active?.phases.length ?? 0;

  /// Nächste Phase nach der laufenden; null bei der letzten.
  CardioPhase? get nextPhase {
    final index = phaseIndex;
    final draft = _active;
    if (index == null || draft == null || index + 1 >= draft.phases.length) {
      return null;
    }
    return draft.phases[index + 1];
  }

  /// Restzeit der laufenden Phase; null ohne laufende Phase.
  Duration? get phaseRemaining {
    final phase = currentPhase;
    if (phase == null) return null;
    final left = Duration(seconds: phase.endOffsetSeconds) - elapsed;
    return left.isNegative ? Duration.zero : left;
  }

  /// Aktive Zeit bis zur Zieldauer (#1186), nach dem Erreichen null Sekunden;
  /// null ohne Zieldauer.
  Duration? get targetRemaining {
    final seconds = _active?.targetSeconds;
    if (seconds == null) return null;
    final left = Duration(seconds: seconds) - elapsed;
    return left.isNegative ? Duration.zero : left;
  }

  /// Alle Phasen der Vorlage sind vorbei; die Einheit läuft ohne Ziel weiter.
  bool get templateFinished {
    final draft = _active;
    if (draft == null || draft.phases.isEmpty) return false;
    return elapsed.inSeconds >= draft.phases.last.endOffsetSeconds;
  }

  HeartRateConnectionState get connectionState => _status.connectionState;
  HeartRateBluetoothState get bluetoothState => _status.bluetoothState;

  /// Grund, warum Bluetooth nicht nutzbar ist; null, wenn nichts bekannt ist.
  BluetoothProblem? get bluetoothProblem => switch (_status.bluetoothState) {
    HeartRateBluetoothState.poweredOff => BluetoothProblem.poweredOff,
    HeartRateBluetoothState.unauthorized => BluetoothProblem.unauthorized,
    HeartRateBluetoothState.unsupported => BluetoothProblem.unsupported,
    _ => _bluetoothException,
  };

  /// Gemerkter oder verbundener Gurt.
  String? get sensorId => _status.sensorId ?? _active?.sensorId;
  String? get sensorName => _status.sensorName ?? _active?.sensorName;
  int? get batteryPercent => _status.batteryPercent;

  /// Ob die Apple Watch die gemerkte Pulsquelle ist.
  bool get usesWatch => sensorId == appleWatchSensorId;

  /// Zuletzt gelesene Verfügbarkeit der Apple Watch.
  WatchAvailability get watchAvailability => _watchAvailability;

  /// Liest, ob eine Uhr gekoppelt und die Watch-App installiert ist. Fehler
  /// gelten als „keine Uhr“.
  Future<void> refreshWatchAvailability() async {
    final platform = watchPlatform;
    if (platform == null) return;
    WatchAvailability next;
    try {
      next = await platform.readAvailability();
    } on Object {
      next = WatchAvailability.none;
    }
    if (_disposed) return;
    final changed =
        next.isReady != _watchAvailability.isReady ||
        next.supported != _watchAvailability.supported;
    _watchAvailability = next;
    if (changed) notifyListeners();
  }

  /// Wählt die Apple Watch als Pulsquelle.
  Future<bool> connectWatch() => connect(appleWatchSensorId);

  /// „Beenden“ von der Uhr für die Einheit [sessionId]: ab
  /// [minimumSaveDuration] speichern ohne Nachfrage, darunter wartet die
  /// Anfrage auf die Live-Ansicht ([takeFinishRequest]). Eine andere
  /// Session-ID ändert nichts. Fehler beim Speichern reicht der Aufruf weiter.
  Future<CardioWatchEndResult> endFromWatch(String sessionId) async {
    final draft = _active;
    if (draft == null || draft.sessionId != sessionId) {
      return CardioWatchEndResult.ignored;
    }
    if (elapsed >= minimumSaveDuration) {
      await finish();
      return CardioWatchEndResult.saved;
    }
    _finishRequested = true;
    notifyListeners();
    return CardioWatchEndResult.askOnPhone;
  }

  /// True einmal nach „Beenden“ der Uhr bei einer kurzen Einheit; die
  /// Live-Ansicht stellt dann die übliche Frage.
  bool takeFinishRequest() {
    final requested = _finishRequested && _active != null;
    _finishRequested = false;
    return requested;
  }

  /// Aktive Zeit der laufenden Einheit: seit Start ohne Pausen; steht in
  /// einer Pause still.
  Duration get elapsed {
    final draft = _active;
    if (draft == null) return Duration.zero;
    return draft.activeDurationAt(_clock());
  }

  /// Pausiert die laufende Einheit. Ohne laufende Einheit, in einer Pause oder
  /// während der Erholung ändert der Aufruf nichts und liefert false. Pause,
  /// Fortsetzen und Beenden laufen nacheinander, ein Doppeltipp wirkt einmal.
  Future<bool> pause() => _serialized(_pauseNow);

  /// Setzt eine pausierte Einheit fort; sonst false ohne Änderung.
  Future<bool> resume() => _serialized(_resumeNow);

  /// „Pause“ von der Uhr für die Einheit [sessionId]; eine andere Session-ID
  /// oder ein unpassender Zustand ändert nichts.
  Future<bool> pauseFromWatch(String sessionId) =>
      _active?.sessionId == sessionId ? pause() : Future.value(false);

  /// „Fortsetzen“ von der Uhr für die Einheit [sessionId]; wie
  /// [pauseFromWatch].
  Future<bool> resumeFromWatch(String sessionId) =>
      _active?.sessionId == sessionId ? resume() : Future.value(false);

  Future<void> _pauseChain = Future<void>.value();

  Future<T> _serialized<T>(Future<T> Function() action) {
    final result = _pauseChain.then((_) => action());
    _pauseChain = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  /// [auto]: von der Auto-Pause (#823); sie beginnt jetzt, nicht
  /// rückwirkend.
  Future<bool> _pauseNow({bool auto = false}) async {
    final draft = _active;
    if (draft == null || draft.isPaused || _recovery != null) return false;
    var at = _roundToSecond(_clock());
    // Eine Pause beginnt frühestens eine Sekunde nach dem Start (Server:
    // 0 < Beginn).
    final earliest = draft.startedAtUtc.add(const Duration(seconds: 1));
    if (at.isBefore(earliest)) at = earliest;
    return _applyPauseState(
      draft.copyWith(
        pausedAtUtc: () => at,
        track: draft.track.copyWith(autoPaused: auto),
      ),
    );
  }

  /// [auto]: von der Auto-Pause; setzt nur eine automatische Pause fort.
  Future<bool> _resumeNow({bool auto = false}) async {
    final draft = _active;
    final pausedAt = draft?.pausedAtUtc;
    if (draft == null || pausedAt == null) return false;
    if (auto && !draft.autoPaused) return false;
    final start = pausedAt.difference(draft.startedAtUtc).inSeconds;
    final end = _roundToSecond(_clock())
        .difference(draft.startedAtUtc)
        .inSeconds;
    final pauses = end > start
        ? [
            ...draft.pauses,
            CardioPause(startOffsetSeconds: start, endOffsetSeconds: end),
          ]
        : draft.pauses;
    return _applyPauseState(
      draft.copyWith(
        pauses: pauses,
        pausedAtUtc: () => null,
        track: draft.track.copyWith(autoPaused: false),
      ),
    );
  }

  /// Übernimmt den neuen Pausenzustand, sichert den Entwurf sofort und meldet
  /// ihn der GPS-Aufzeichnung und der nativen Überwachung (Alarm, Ansagen,
  /// Live Activity). Scheitert das Sichern, bleibt der vorige Zustand und der
  /// Fehler geht an den Aufrufer.
  Future<bool> _applyPauseState(CardioDraft next) async {
    final previous = _active;
    _active = next;
    _analysis = _analysisOf(next);
    notifyListeners();
    try {
      await _persist(force: true);
    } on Object {
      _active = previous;
      if (previous != null) _analysis = _analysisOf(previous);
      if (!_disposed) notifyListeners();
      rethrow;
    }
    await _pauseTrack(next);
    try {
      await platform.updateMonitoring(await _config(next));
    } on BluetoothUnavailableException catch (error) {
      _bluetoothException = error.problem;
    } on Object {
      // Der Zustand ist gesichert; die native Seite übernimmt ihn mit der
      // nächsten Konfiguration.
    }
    if (!_disposed) notifyListeners();
    return true;
  }

  /// Meldet Pause und Fortsetzen dem GPS-Recorder; in der Pause nimmt er
  /// keine Punkte an. Die Auto-Pause misst danach neu.
  Future<void> _pauseTrack(CardioDraft next) async {
    final track = _track;
    if (track == null || track.sessionId != next.sessionId) return;
    track.autoPause.reset();
    try {
      await track.setPaused(next.isPaused);
    } on Object {
      // Die Pause ist gesichert; ein Neustart des Recorders übernimmt sie.
    }
  }

  /// Ø, Max und Zeit im Zielbereich der laufenden Einheit (ohne HRV).
  CardioAnalysis? get currentAnalysis => _analysis;

  /// Körperwerte am Starttag der laufenden Einheit (#820).
  ({String sessionId, UnitEnergyPerson person})? _energyPerson;

  /// Aus dem Puls geschätzte Energie der laufenden Einheit (#820); null ohne
  /// Puls, ohne Körperwerte oder bei zu wenig Pulswerten. In der Pause steht
  /// der Wert, weil aktive Zeit und Pulsreihe dort enden.
  UnitEnergyValue? get liveEnergy {
    final draft = _active;
    final known = _energyPerson;
    if (draft == null || known == null || known.sessionId != draft.sessionId) {
      return null;
    }
    final (:series, :pauses) = _liveSeries(draft);
    final energy = UnitEnergy.resolve(
      kind: draft.activityType.wireName,
      activeSeconds: elapsed.inMilliseconds / 1000,
      person: known.person,
      cardio: UnitEnergyCardio(
        sampleIntervalSeconds: draft.sampleIntervalSeconds,
        heartRateBpm: series,
        pauses: pauses,
      ),
    );
    return energy.method == UnitEnergyMethod.heartRate ? energy : null;
  }

  /// Gezählte Energie und Distanz der Apple Watch für die laufende Einheit
  /// (#831); null, solange die Uhr keine Energie geliefert hat. In der Pause
  /// zählt nichts dazu, der Wert bleibt stehen.
  WatchMetrics? get liveWatchMetrics {
    final metrics = _active?.watchMetrics;
    return metrics?.energyKcal == null ? null : metrics;
  }

  /// Gemessene Distanz der laufenden Einheit in Metern nach derselben
  /// Rangfolge wie beim Speichern: Strecke (#823) vor Uhr (#831); null ohne
  /// Messung. Für die Uhr (#821).
  double? get liveMeasuredDistanceMeters {
    final draft = _active;
    if (draft == null) return null;
    final track = _liveRecorder;
    if (track != null && !track.timeline.isEmpty) {
      return track.timeline.totalMeters;
    }
    final km = _measuredDistanceKm(draft);
    return km == null ? null : km * 1000;
  }

  /// Bietet die Sportart „Strecke aufzeichnen“ an? Nur mit GPS (iOS) und
  /// für Gehen, Laufen, Wandern und Rad draußen.
  bool canRecordTrack(CardioActivityType type) =>
      gpsPlatform != null && type.supportsGps;

  /// Zeichnet die laufende Einheit eine Strecke auf?
  bool get recordsTrack => _active?.trackRecording ?? false;

  /// Hat die Auto-Pause die laufende Einheit pausiert?
  bool get isAutoPaused => isPaused && (_active?.autoPaused ?? false);

  /// Seit wann die automatische Pause dauert („Automatisch pausiert · seit
  /// m:ss“); null ohne automatische Pause.
  Duration? get autoPausedFor => isAutoPaused ? pausedFor : null;

  /// GPS-Zustand oben rechts; null ohne Strecke.
  GpsSignal? get gpsSignal {
    if (!recordsTrack) return null;
    return _liveRecorder?.signal(_clock()) ?? GpsSignal.searching;
  }

  /// Distanz, Tempo, Ø-Tempo, letzter Kilometer und GPS-Zustand; null ohne
  /// Strecke.
  CardioTrackLive? get liveTrack =>
      _liveRecorder?.live(nowUtc: _clock(), active: elapsed, paused: isPaused);

  /// Punkte der laufenden Strecke ab Index [from] für die Karte (neue Punkte
  /// nachzeichnen: `from` = bisher gezeichnete Punkte); leer ohne Strecke.
  List<GpsTrackPoint> liveTrackPoints([int from = 0]) =>
      _liveRecorder?.pointsFrom(from) ?? const [];

  /// Indizes der Punkte, mit denen nach einer Pause ein neues Segment
  /// beginnt (keine Linie über die Pause).
  List<int> get liveTrackSegmentStarts =>
      _liveRecorder?.timeline.segmentStarts ?? const [];

  /// Standortfreigabe ohne Dialog; null ohne GPS.
  Future<LocationAuthorization?> readLocationAuthorization() async =>
      gpsPlatform?.locationAuthorization();

  CardioTrackRecorder? get _liveRecorder {
    final track = _track;
    final draft = _active;
    if (track == null || draft == null || !draft.trackRecording) return null;
    return track.sessionId == draft.sessionId ? track : null;
  }

  /// Ergebnis der letzten Suche.
  List<HeartRateSensor> get sensors => _sensors;
  bool get isScanning => _scanning;

  /// Live Activities sind in den iOS-Einstellungen aus, während eine Einheit
  /// läuft. Die Live-Ansicht zeigt dann einen Hinweis mit Weg in die
  /// Einstellungen ([openSettings]).
  bool get liveActivitiesOff =>
      isRunning &&
      _status.monitoringSessionId == _active?.sessionId &&
      _status.liveActivityState == CardioLiveActivityState.disabled;

  /// Läuft die zyklische Abfrage gerade?
  @visibleForTesting
  bool get hasPollTimer => _timer != null;

  /// Fertig, sobald [load] den Entwurf gelesen hat; sofort fertig ohne [load].
  /// Ein Kaltstart über die Live Activity wartet darauf, bevor er [isRunning]
  /// prüft.
  Future<void> get restored => _restoring?.future ?? Future<void>.value();

  /// Stellt eine laufende Einheit aus dem Entwurf wieder her. Hat die native
  /// Seite die Überwachung verloren, startet sie neu; ein gemerkter Gurt wird
  /// wieder verbunden. Eine Strecke liest die erste Abfrage ab Index 0 aus dem
  /// nativen Puffer und startet den Recorder bei Bedarf mit derselben Einheit
  /// neu. Ist die Einheit schon gespeichert (Abbruch zwischen Speichern und
  /// Entwurf löschen), werden Entwurf und GPS-Puffer verworfen.
  Future<void> load() async {
    final restoring = _restoring = Completer<void>();
    try {
      await _load(restoring);
    } finally {
      if (!restoring.isCompleted) restoring.complete();
    }
  }

  Future<void> _load(Completer<void> restoring) async {
    var draft = await repository.readDraft();
    if (draft != null && await repository.hasSession(draft.sessionId)) {
      await _clearDraftQuietly();
      await _stopNative(draft.sessionId);
      await _endTrack(draft, discard: true);
      draft = null;
    }
    if (_disposed) return;
    _active = draft;
    _track = draft == null ? null : _recorderFor(draft);
    // Auto-Pause liest die Einstellung aus `preferences.outdoor`.
    if (_track != null) unawaited(_readOutdoorQuietly());
    restoring.complete();
    if (draft == null) {
      _analysis = null;
      notifyListeners();
      return;
    }
    _analysis = _analysisOf(draft);
    _liveActivityCheckPending = true;
    notifyListeners();
    unawaited(_loadEnergyPerson(draft));
    await poll();
    final current = _active;
    if (current != null &&
        current.sensorId != null &&
        _status.connectionState == HeartRateConnectionState.idle) {
      await _connectQuietly(current.sensorId!);
    }
    _syncTimer();
  }

  /// Startet eine Einheit. Läuft schon eine, wird diese zurückgegeben.
  /// [zone] und [warmupSeconds] gelten für die Einheit; [sensor] wird verbunden,
  /// sonst bleibt der gemerkte Gurt. Mit [template] werden dessen Phasen in bpm
  /// aufgelöst (Zonen aus den Einstellungen) und [zone] entfällt: die Einheit
  /// hat dann keinen festen Zielbereich. Fehlen Zonen, wirft der Aufruf
  /// [CardioTemplateResolutionException], ohne etwas zu starten.
  ///
  /// [recordTrack] zeichnet bei GPS-fähigen Sportarten die Strecke auf
  /// (#823) und merkt die Wahl je Sportart; null startet ohne Strecke, weil
  /// die Freigabe fehlt, und merkt nichts: Das ist keine Wahl des Nutzers. Vorher fragt der Aufruf die
  /// Standortfreigabe an (Dialog nur, solange sie nicht entschieden ist).
  /// Fehlt sie oder „Genauer Standort“, wirft er
  /// [CardioLocationPermissionException], ohne etwas zu starten.
  ///
  /// [block] ist der Cardio-Block, aus dem die Einheit startet (#1186): Er
  /// gibt die Zieldauer vor und gilt mit dem Speichern als erledigt. Die
  /// Vorbelegung von „Cardio starten“ bleibt dabei, wie sie war.
  Future<CardioDraft> start({
    CardioActivityType activityType = CardioActivityType.indoorCycling,
    CardioTemplate? template,
    CardioTargetZone? zone,
    int warmupSeconds = 180,
    HeartRateSensor? sensor,
    bool? recordTrack = false,
    CardioBlockLink? block,
  }) {
    final running = _active;
    if (running != null) return Future.value(running);
    // Ein zweiter Start, solange der erste noch speichert (Doppeltipp),
    // bekommt dieselbe Einheit statt einen zweiten Entwurf.
    return _starting ??= _startNow(
      activityType: activityType,
      template: template,
      zone: zone,
      warmupSeconds: warmupSeconds,
      sensor: sensor,
      track: (
        record: recordTrack ?? false,
        remember: recordTrack != null && block == null,
      ),
      block: block,
    ).whenComplete(() => _starting = null);
  }

  Future<CardioDraft>? _starting;

  Future<CardioDraft> _startNow({
    required CardioActivityType activityType,
    CardioTemplate? template,
    CardioTargetZone? zone,
    required int warmupSeconds,
    HeartRateSensor? sensor,
    required ({bool record, bool remember}) track,
    CardioBlockLink? block,
  }) async {
    if (zone != null && !zone.isValid) {
      throw ArgumentError.value(zone, 'zone', 'Ungültiger Zielbereich.');
    }
    final phases = template == null
        ? const <CardioPhase>[]
        : await _resolvePhases(template);
    final withTrack = track.record && canRecordTrack(activityType);
    if (withTrack) await _requireLocation(gpsPlatform!);
    if (_recovery != null) await skipRecovery();
    final draft = CardioDraft(
      sessionId: repository.newSessionId(),
      activityType: activityType,
      startedAtUtc: _roundToSecond(_clock()),
      targetZone: template == null ? zone : null,
      templateName: template?.name.trim(),
      phases: phases,
      warmupSeconds: warmupSeconds.clamp(0, 600),
      sensorId: sensor?.id ?? _status.sensorId,
      sensorName: sensor?.name ?? _status.sensorName,
      track: withTrack
          ? const CardioDraftTrack(recording: true)
          : CardioDraftTrack.none,
      block: block,
    );
    await repository.writeDraft(draft);
    _active = draft;
    _analysis = _analysisOf(draft);
    _lastPersistAt = _clock();
    _dirty = false;
    notifyListeners();
    unawaited(_loadEnergyPerson(draft));
    await _askNotificationPermissionOnce();
    try {
      await platform.startMonitoring(await _config(draft));
    } on BluetoothUnavailableException catch (error) {
      _bluetoothException = error.problem;
    } on Object {
      _active = null;
      _analysis = null;
      await repository.clearDraft();
      notifyListeners();
      rethrow;
    }
    if (sensor != null) await _connectQuietly(sensor.id);
    await _startTrack(draft);
    unawaited(_rememberDraft(draft, templateId: template?.id));
    if (track.remember && canRecordTrack(activityType)) {
      unawaited(_rememberTrackChoice(activityType, track.record));
    }
    notifyListeners();
    _syncTimer();
    return draft;
  }

  /// Fragt die Standortfreigabe an (Dialog nur bei `notDetermined`) und wirft
  /// [CardioLocationPermissionException], wenn sie für eine Strecke nicht
  /// reicht.
  Future<void> _requireLocation(GpsTrackPlatform gps) async {
    var authorization = await gps.locationAuthorization();
    if (authorization == LocationAuthorization.notDetermined) {
      authorization = await gps.requestLocationPermission();
    }
    if (!authorization.allowsTrack) {
      throw CardioLocationPermissionException(authorization);
    }
  }

  CardioTrackRecorder? _recorderFor(CardioDraft draft) {
    final gps = gpsPlatform;
    if (gps == null || !draft.trackRecording) return null;
    return CardioTrackRecorder(
      platform: gps,
      sessionId: draft.sessionId,
      activityType: draft.activityType,
      startedAtUtc: draft.startedAtUtc,
    );
  }

  /// Startet die GPS-Aufzeichnung der neuen Einheit. Scheitert der Start,
  /// versucht ihn jede Abfrage erneut; ohne Punkte speichert [finish] die
  /// Einheit ohne Strecke.
  Future<void> _startTrack(CardioDraft draft) async {
    final track = _track = _recorderFor(draft);
    if (track == null) return;
    unawaited(_readOutdoorQuietly());
    try {
      await track.start(paused: draft.isPaused);
    } on Object {
      // Die nächste Abfrage startet den Recorder neu.
    }
  }

  /// Lädt die Einstellungen für draußen (Auto-Pause) in
  /// `repository.preferences.outdoor`.
  Future<void> _readOutdoorQuietly() async {
    try {
      await repository.preferences.readOutdoor();
    } on Object {
      // Ohne gelesene Einstellung bleibt Auto-Pause aus (Standard).
    }
  }

  Future<void> _rememberTrackChoice(
    CardioActivityType type,
    bool enabled,
  ) async {
    try {
      await repository.preferences.writeTrackRecording(type, enabled);
    } on Object {
      // Vorbelegung ist optional.
    }
  }

  /// Löst die Phasen der Vorlage mit den Zonen der Einstellungen in bpm auf.
  Future<List<CardioPhase>> _resolvePhases(CardioTemplate template) async {
    final error = template.validate();
    if (error != null) throw ArgumentError.value(template, 'template', error);
    final prefs = await repository.preferences.read();
    final phases = template.resolve(prefs.zones);
    if (!CardioPhase.isValidList(phases)) {
      throw const CardioTemplateResolutionException(
        'Die Pulszonen ergeben für diese Vorlage keinen gültigen Zielbereich '
        '(${CardioTargetZone.minBpm} bis ${CardioTargetZone.maxBpm} bpm). '
        'Maximalpuls und Ruhepuls in den Cardio-Einstellungen prüfen.',
      );
    }
    return phases;
  }

  Future<void> _askNotificationPermissionOnce() async {
    if (_notificationPermissionAsked) return;
    _notificationPermissionAsked = true;
    try {
      await notifications.requestPermission();
    } on Object {
      // Ohne Erlaubnis läuft die Einheit weiter, nur ohne Alarm.
    }
  }

  /// Startet mit den zuletzt genutzten Werten: zuletzt genutzte Vorlage, sonst
  /// letzter Zielbereich und Aufwärmzeit, Strecke wie zuletzt für die
  /// Sportart gewählt. Dasselbe wie „Starten“ im Start-Sheet ohne Änderungen.
  /// Wirft wie [start].
  Future<CardioDraft> startWithLastValues() async {
    final prefs = await repository.preferences.read();
    final outdoor = await repository.preferences.readOutdoor();
    final template = await repository.preferences.templates.find(
      prefs.lastTemplateId,
    );
    return start(
      activityType: prefs.lastActivityType,
      template: template,
      zone: template == null ? prefs.lastZone : null,
      warmupSeconds: prefs.warmupSeconds,
      recordTrack: outdoor.recordsTrack(prefs.lastActivityType),
    );
  }

  /// Ändert den Zielbereich der laufenden Einheit; null entfernt ihn. Bei einer
  /// Vorlage nicht möglich (wirft [StateError]): die Phasen bestimmen den
  /// Bereich, die Oberfläche sperrt die Änderung und erklärt das. Native
  /// Alarmierung und Anzeige gelten sofort, die gespeicherte Einheit enthält
  /// den zuletzt gesetzten Bereich.
  Future<void> updateZone(CardioTargetZone? zone) async {
    final draft = _active;
    if (draft == null) throw StateError('Es läuft keine Cardio-Einheit.');
    if (draft.phases.isNotEmpty) {
      throw StateError(
        'Bei einer Vorlage bestimmen die Phasen den Zielbereich.',
      );
    }
    if (zone != null && !zone.isValid) {
      throw ArgumentError.value(zone, 'zone', 'Ungültiger Zielbereich.');
    }
    final next = draft.copyWith(targetZone: () => zone);
    _active = next;
    _analysis = _analysisOf(next);
    notifyListeners();
    await _persist(force: true);
    try {
      await platform.updateMonitoring(await _config(next));
    } on BluetoothUnavailableException catch (error) {
      _bluetoothException = error.problem;
    }
    if (next.block == null) {
      unawaited(_rememberStart(zone: zone, warmupSeconds: next.warmupSeconds));
    }
  }

  /// Beendet die Einheit und speichert sie. Gibt die gespeicherte Einheit
  /// zurück. Die Rückfrage bei unter 60 s (verwerfen oder speichern) stellt der
  /// Aufrufer vor dem Aufruf, siehe [discard]. Ohne [measureRecovery] bleibt
  /// die Einheit ohne Erholungswerte.
  Future<CardioSession> finish({bool measureRecovery = true}) {
    _finishesQueued++;
    return _serialized(() async {
      final draft = _active;
      if (draft == null) {
        throw StateError('Es läuft keine Cardio-Einheit.');
      }
      return _finishNow(draft, measureRecovery: measureRecovery);
    }).whenComplete(() => _finishesQueued--);
  }

  Future<CardioSession> _finishNow(
    CardioDraft draft, {
    required bool measureRecovery,
  }) async {
    _timer?.cancel();
    _timer = null;
    // Eine laufende Abfrage zuerst abwarten, dann frisch lesen. Scheitert das
    // Lesen, reichen die bisherigen Werte; Beenden bleibt möglich.
    await _settlePoll();
    try {
      await poll();
    } on Object {
      // Ohne die letzten Messwerte speichern.
    }
    final current = _active;
    if (current == null || current.sessionId != draft.sessionId) {
      throw StateError('Die Cardio-Einheit wurde inzwischen beendet.');
    }
    // In einer Pause endet die Einheit zum Pausenbeginn; die offene Pause
    // wird nicht gespeichert.
    var endedAt = current.pausedAtUtc ?? _roundToSecond(_clock());
    if (!endedAt.isAfter(current.startedAtUtc)) {
      endedAt = current.startedAtUtc.add(const Duration(seconds: 1));
    }
    final (:saved, :track) = _finishedSession(current, endedAt);
    try {
      final stored = await _saveOrExisting(saved, track);
      // Ab hier gilt die Einheit als beendet: keine Abfrage schreibt den
      // Entwurf mehr zurück.
      _active = null;
      _analysis = null;
      _dirty = false;
      await _settlePoll();
      await _clearDraftQuietly();
      await _endTrack(current, discard: true);
      if (stored == null) {
        // Schon gespeichert und inzwischen gelöscht: nicht wiederbeleben und
        // keine Erholung auf einer gelöschten Einheit.
        await _stopNative(current.sessionId);
        if (!_disposed) notifyListeners();
        throw const CardioSessionDeletedException();
      }
      _notifySessionFinished();
      if (measureRecovery && await _recoverAfter(current, stored)) {
        notifyListeners();
        return stored;
      }
      await _stopNative(current.sessionId);
      notifyListeners();
      return stored;
    } finally {
      // Ein Zurückkehren in die App während der awaits kann den Timer neu
      // angelegt haben; er richtet sich nach dem Zustand danach.
      _syncTimer();
    }
  }

  /// Beginnt die Erholung nach dem Speichern; false, wenn nichts mehr zu
  /// messen ist (kein Puls, Fenster schon vorbei oder Fehler der nativen
  /// Seite). Beim Beenden in der Pause zählt die Erholung ab Pausenbeginn: Die
  /// Pulswerte seitdem gehören dazu; liegt er länger zurück als das Fenster,
  /// wird sofort ausgewertet.
  Future<bool> _recoverAfter(CardioDraft current, CardioSession stored) async {
    final endedAt = stored.endedAtUtc;
    final startBpm = _recoveryStartBpm(endedAt);
    if (startBpm == null) return false;
    final recovery = CardioRecovery(
      sessionId: current.sessionId,
      endedAtUtc: endedAt,
      startBpm: startBpm,
      fromBlock: current.block != null,
      config: HeartRateMonitoringConfig(
        sessionId: current.sessionId,
        title: current.activityType.label,
        startedAtUtc: current.startedAtUtc,
        soundId: trainingPreferences.timerSoundId.value,
        // Erholung: kein Alarm, keine Zone, keine Live Activity.
        alertsEnabled: false,
        liveActivityEnabled: false,
      ),
    );
    recovery.samples.addAll(
      _recent.where((sample) => sample.atUtc.isAfter(endedAt)),
    );
    if (_clock().difference(endedAt) >= CardioRecovery.windowEnd) {
      _recent.clear();
      await _saveRecovery(recovery);
      return false;
    }
    return _beginRecovery(recovery);
  }

  /// Die zu speichernde Einheit und ihre Strecke (#823): Punkte nach dem
  /// Ende verworfen, auf [GpsTrack.maxPoints] ausgedünnt; Distanz, Höhe,
  /// Splits und Bestzeiten aus der ausgedünnten Strecke. Ohne Punkt ohne
  /// Strecke mit der Uhrdistanz.
  ({CardioSession saved, GpsTrack? track}) _finishedSession(
    CardioDraft current,
    DateTime endedAt,
  ) => CardioFinish.build(
    current,
    endedAt,
    track: _trackUntil(current, endedAt),
    sensorName: _status.sensorName,
  );

  /// Gelesene Punkte bis zum Ende; null ohne Strecke.
  GpsTrack? _trackUntil(CardioDraft current, DateTime endedAt) {
    final recorder = _track;
    if (recorder == null || recorder.sessionId != current.sessionId) {
      return null;
    }
    final endOffsetMs = endedAt.difference(current.startedAtUtc).inMilliseconds;
    return recorder.trackUntil(endOffsetMs);
  }

  /// Gemessene Distanz der Uhr in km (#831); null ohne. Mit Strecke (#823)
  /// gilt stattdessen die GPS-Distanz.
  static double? _measuredDistanceKm(CardioDraft draft) =>
      [draft.watchMetrics?.distanceKm].nonNulls.firstOrNull;

  /// Zählt einen Stand der Uhr für diese Einheit (#831); fremde oder veraltete
  /// Stände ändern nichts.
  static CardioDraft _countWatch(
    CardioDraft draft,
    WatchMetricsReading? reading,
  ) {
    if (reading == null || reading.sessionId != draft.sessionId) return draft;
    final previous = draft.watchMetrics;
    final next = (previous ?? WatchMetrics.start(draft.startedAtUtc)).count(
      reading,
      activeShare: draft.activeShare,
    );
    return next == previous ? draft : draft.copyWith(watchMetrics: next);
  }

  /// Läuft im Hintergrund; ein Fehler (Apple Health) erreicht [finish] nicht.
  void _notifySessionFinished() {
    final callback = onSessionFinished;
    if (callback == null) return;
    unawaited(Future<void>.sync(callback).catchError((Object _) {}));
  }

  /// Speichert die Einheit. Gibt es sie schon (Abbruch zwischen Speichern und
  /// Entwurf löschen), gilt sie als gespeichert und es bleibt nur Aufräumen.
  /// Null, wenn sie schon gespeichert und inzwischen gelöscht ist.
  Future<CardioSession?> _saveOrExisting(
    CardioSession session,
    GpsTrack? track,
  ) async {
    try {
      return await repository.saveFinished(session, track: track);
    } on CardioSessionExistsException {
      return repository.readSession(session.sessionId);
    }
  }

  /// Mittel der Rohwerte der letzten 10 s vor [endedAtUtc]; null ohne Werte.
  int? _recoveryStartBpm(DateTime endedAtUtc) => _meanBpm(
    _recent,
    from: endedAtUtc.subtract(CardioRecovery.startWindow),
    to: endedAtUtc.add(const Duration(seconds: 1)),
  );

  Future<bool> _beginRecovery(CardioRecovery recovery) async {
    try {
      await platform.updateMonitoring(recovery.config);
    } on Object {
      return false;
    }
    recovery.lastSequence = _status.lastSequence;
    _recovery = recovery;
    _syncTimer();
    return true;
  }

  /// Bricht die Erholung ab; die Einheit bleibt ohne Erholungswerte.
  Future<void> skipRecovery() async {
    final recovery = _recovery;
    if (recovery == null) return;
    _recovery = null;
    _recent.clear();
    _syncTimer();
    notifyListeners();
    await _stopNative(recovery.sessionId);
  }

  Future<void> _pollRecovery() async {
    final recovery = _recovery;
    if (recovery == null) return;
    try {
      final status = await platform.readStatus(recovery.lastSequence);
      if (_disposed || !identical(_recovery, recovery)) return;
      _status = status;
      _bluetoothException = null;
      if (status.monitoringSessionId != recovery.sessionId) {
        // Native Überwachung weg (App beendet): Erholung ohne Werte beenden.
        await _finishRecovery(recovery, save: false);
        return;
      }
      for (final sample in status.samples) {
        if (sample.sequence > recovery.lastSequence) {
          recovery.lastSequence = sample.sequence;
          recovery.samples.add(sample);
        }
      }
      final elapsed = _clock().difference(recovery.endedAtUtc);
      if (elapsed >= CardioRecovery.windowEnd) {
        await _finishRecovery(recovery, save: true);
        return;
      }
      if (!_disposed) notifyListeners();
    } on BluetoothUnavailableException catch (error) {
      _bluetoothException = error.problem;
      if (!_disposed) notifyListeners();
    }
  }

  /// Schließt die Erholung ab; [save] sichert den Pulsabfall.
  Future<void> _finishRecovery(
    CardioRecovery recovery, {
    required bool save,
  }) async {
    _recovery = null;
    _recent.clear();
    _syncTimer();
    if (save) await _saveRecovery(recovery);
    await _stopNative(recovery.sessionId);
    if (!_disposed) notifyListeners();
  }

  /// Sichert den Pulsabfall. Der Endwert ist der Mittelwert der Rohwerte
  /// 55–65 s nach dem Ende; ohne Werte in diesem Fenster bleibt die Einheit
  /// ohne Erholung.
  Future<void> _saveRecovery(CardioRecovery recovery) async {
    final endBpm = _meanBpm(
      recovery.samples,
      from: recovery.endedAtUtc.add(CardioRecovery.windowStart),
      to: recovery.endedAtUtc.add(CardioRecovery.windowEnd),
      inclusiveEnd: true,
    );
    if (endBpm == null) return;
    try {
      await repository.saveRecovery(
        recovery.sessionId,
        startBpm: recovery.startBpm,
        endBpm: endBpm,
      );
    } on Object {
      // Die Einheit ist gespeichert; ohne Erholungswerte.
    }
  }

  /// Verwirft die laufende Einheit ohne zu speichern. Wirft nicht: Scheitert
  /// das Löschen des Entwurfs, erscheint die Einheit beim nächsten [load]
  /// wieder und lässt sich erneut verwerfen.
  Future<void> discard() async {
    final draft = _active;
    if (draft == null) return;
    _timer?.cancel();
    _timer = null;
    _active = null;
    _analysis = null;
    _dirty = false;
    // Eine laufende Abfrage könnte den Entwurf sonst nach dem Löschen sichern.
    await _settlePoll();
    await _clearDraftQuietly();
    await _stopNative(draft.sessionId);
    await _endTrack(draft, discard: true);
    if (!_disposed) notifyListeners();
  }

  /// Beendet die GPS-Aufzeichnung der Einheit [draft], falls sie eine
  /// Strecke aufzeichnet; [discard] löscht auch den nativen Puffer. Wirft
  /// nicht: Ein übrig gebliebener Puffer verfällt nativ nach 48 h.
  Future<void> _endTrack(CardioDraft draft, {required bool discard}) async {
    final sessionId = draft.sessionId;
    if (_track?.sessionId == sessionId) _track = null;
    final gps = gpsPlatform;
    if (gps == null || !draft.trackRecording) return;
    try {
      await gps.stopGpsTrack(sessionId);
      if (discard) await gps.discardGpsTrack(sessionId);
    } on Object {
      // Siehe oben.
    }
  }

  /// Wartet auf eine laufende Abfrage; ihre Fehler gelten hier nicht.
  Future<void> _settlePoll() async {
    final running = _pollInFlight;
    if (running == null) return;
    try {
      await running;
    } on Object {
      // Die Abfrage meldet ihre Fehler ihrem eigenen Aufrufer.
    }
  }

  Future<void> _clearDraftQuietly() async {
    try {
      await repository.clearDraft();
    } on Object {
      // Ein übrig gebliebener Entwurf einer gespeicherten Einheit verwirft
      // der nächste [load]; einer verworfenen lässt sich erneut verwerfen.
    }
  }

  /// Sucht Pulsgurte. Bei Bluetooth-Problemen bleibt die Liste leer und
  /// [bluetoothProblem] nennt den Grund; es wird keine Suche gestartet.
  Future<List<HeartRateSensor>> scan() async {
    if (_scanning) return _sensors;
    _scanning = true;
    _bluetoothException = null;
    notifyListeners();
    try {
      _sensors = await platform.scan(scanDuration);
    } on BluetoothUnavailableException catch (error) {
      _bluetoothException = error.problem;
      _sensors = const [];
    } finally {
      _scanning = false;
      if (!_disposed) notifyListeners();
    }
    return _sensors;
  }

  /// Verbindet und merkt den Gurt. False bei unbekanntem Gurt oder Bluetooth-
  /// Problem.
  Future<bool> connect(String sensorId) async {
    _bluetoothException = null;
    try {
      final ok = await platform.connect(sensorId);
      final name = _sensors.where((s) => s.id == sensorId).firstOrNull?.name;
      final draft = _active;
      if (ok && draft != null) {
        _active = draft.copyWith(
          sensorId: () => sensorId,
          sensorName: () => name ?? draft.sensorName,
        );
        _dirty = true;
      }
      await refreshStatus();
      return ok;
    } on BluetoothUnavailableException catch (error) {
      _bluetoothException = error.problem;
      notifyListeners();
      return false;
    }
  }

  /// Trennt und vergisst den gemerkten Gurt.
  Future<void> forget() async {
    try {
      await platform.disconnect();
    } on BluetoothUnavailableException catch (error) {
      _bluetoothException = error.problem;
    }
    final draft = _active;
    if (draft != null) {
      _active = draft.copyWith(sensorId: () => null, sensorName: () => null);
      _dirty = true;
    }
    _status = const HeartRateStatus();
    await refreshStatus();
  }

  /// Liest den Gurtstatus außerhalb einer Einheit (Start-Sheet). Mit [watch]
  /// fragt der Controller im Vordergrund weiter jede Sekunde, bis jeder
  /// [watch] sein [stopWatching] hat. Gezählt, damit ein zweiter Beobachter
  /// (HRV-Messung über dem Start-Sheet) beim Schließen den ersten nicht stoppt.
  Future<void> watch() async {
    _watchers++;
    unawaited(refreshWatchAvailability());
    await refreshStatus();
    _syncTimer();
  }

  void stopWatching() {
    if (_watchers > 0) _watchers--;
    _syncTimer();
  }

  bool get _previewing => _watchers > 0;

  /// Liest den Status einmal und aktualisiert Anzeige (ohne Verdichtung).
  Future<void> refreshStatus() async {
    if (_active != null) return poll();
    try {
      _status = await platform.readStatus(0);
      _bluetoothException = null;
    } on BluetoothUnavailableException catch (error) {
      _bluetoothException = error.problem;
    }
    if (!_disposed) notifyListeners();
  }

  /// Eine Abfrage der nativen Überwachung: neue Messwerte lesen, verdichten,
  /// Entwurf ggf. sichern. Startet die native Überwachung neu, wenn sie die
  /// Einheit nicht (mehr) kennt. Öffentlich für Tests und für Aufrufer, die
  /// beim Zurückkehren in die App sofort aktualisieren wollen. Läuft schon eine
  /// Abfrage, wartet der Aufruf auf sie.
  Future<void> poll() {
    final running = _pollInFlight;
    if (running != null) return running;
    late final Future<void> future;
    future = _pollOnce().whenComplete(() {
      if (identical(_pollInFlight, future)) _pollInFlight = null;
    });
    _pollInFlight = future;
    return future;
  }

  Future<void> _pollOnce() async {
    final draft = _active;
    if (draft == null) return _pollRecovery();
    try {
      await _pollHeartRate(draft);
    } finally {
      await _pollTrack(draft.sessionId);
    }
  }

  Future<void> _pollHeartRate(CardioDraft draft) async {
    try {
      final sequence = draft.lastSequence;
      final status = await platform.readStatus(sequence);
      final current = _active;
      if (_disposed ||
          current == null ||
          current.sessionId != draft.sessionId) {
        return;
      }
      _status = status;
      _bluetoothException = null;
      _remember(status.samples);
      final counted = _countWatch(current, status.watchMetrics);
      if (status.monitoringSessionId != current.sessionId) {
        // Native Überwachung weg (App beendet): mit dem Entwurf neu starten.
        // Sequenzen beginnen dort wieder bei 1.
        _active = counted.copyWith(lastSequence: 0);
        // Der Neustart startet auch die Live Activity neu.
        _liveActivityCheckPending = false;
        await platform.startMonitoring(await _config(_active!));
        _dirty = true;
        _afterUpdate();
        await _persist(force: true);
        return;
      }
      if (status.lastSequence < sequence) {
        // Native Sequenz zurückgesetzt: neu ab 0 lesen.
        _active = counted.copyWith(lastSequence: 0);
        _dirty = true;
        _afterUpdate();
        return;
      }
      var next = CardioBucketer.fold(counted, status.samples, nowUtc: _clock());
      if (status.sensorName != null && status.sensorName != next.sensorName) {
        next = next.copyWith(
          sensorId: () => status.sensorId ?? next.sensorId,
          sensorName: () => status.sensorName,
        );
      }
      _dirty =
          _dirty ||
          status.samples.isNotEmpty ||
          next.buckets.length != current.buckets.length ||
          next.sensorName != current.sensorName ||
          next.watchMetrics != current.watchMetrics;
      _active = next;
      _afterUpdate();
      await _persist();
      await _retryLiveActivity(status);
    } on BluetoothUnavailableException catch (error) {
      _bluetoothException = error.problem;
      if (!_disposed) notifyListeners();
    }
  }

  /// Liest neue GPS-Punkte der Einheit [sessionId], löst Auto-Pause und
  /// Kilometeransage aus. Wirft nicht: Fehlt GPS kurz, liest die nächste
  /// Abfrage weiter.
  Future<void> _pollTrack(String sessionId) async {
    final track = _liveRecorder;
    if (track == null || track.sessionId != sessionId) return;
    try {
      await track.poll(() => _active);
      if (_disposed || !identical(_liveRecorder, track)) return;
      await _autoPause(track);
      await _announceKilometers(track);
    } on Object {
      // Siehe oben.
    }
    if (!_disposed) notifyListeners();
  }

  /// Auto-Pause (#823) nach Design 7; aus, solange ein [finish] wartet.
  Future<void> _autoPause(CardioTrackRecorder track) async {
    final draft = _active;
    if (draft == null || _finishesQueued > 0) return;
    final action = track.autoPause.next(
      fix: track.location,
      nowUtc: _clock(),
      state: (paused: draft.isPaused, autoPaused: draft.autoPaused),
      enabled: repository.preferences.outdoor.value.autoPauseEnabled,
    );
    switch (action) {
      case CardioAutoPauseAction.pause:
        await _serialized(() => _pauseNow(auto: true));
      case CardioAutoPauseAction.resume:
        await _serialized(() => _resumeNow(auto: true));
      case CardioAutoPauseAction.none:
        break;
    }
  }

  /// Merkt jeden neuen vollen Kilometer im Entwurf (höchstens einmal, auch
  /// nach einem Neustart) und sagt ihn mit eingeschalteten Sprachansagen an;
  /// in der Pause nicht.
  Future<void> _announceKilometers(CardioTrackRecorder track) async {
    final draft = _active;
    final kilometer = track.fullKilometers;
    if (draft == null || kilometer <= draft.announcedKilometers) return;
    _active = draft.copyWith(
      track: draft.track.copyWith(announcedKilometers: kilometer),
    );
    await _persist(force: true);
    if (draft.isPaused) return;
    final prefs = await repository.preferences.read();
    final text = track.announcement(kilometer, heartRateBpm: liveBpm);
    if (!prefs.voiceEnabled || text == null) return;
    await track.platform.speakCardioAnnouncement(text);
  }

  /// Fehlt die Live Activity, obwohl sie erlaubt ist (beim Start waren Live
  /// Activities aus oder iOS hat sie beendet), startet die native Seite sie
  /// über die unveränderte Konfiguration neu. Nur einmal nach [load] und nach
  /// jeder Rückkehr in die App, damit ein dauerhafter Fehler nicht jede
  /// Sekunde anfragt.
  Future<void> _retryLiveActivity(HeartRateStatus status) async {
    if (!_liveActivityCheckPending) return;
    _liveActivityCheckPending = false;
    final draft = _active;
    if (!liveActivityEnabled ||
        draft == null ||
        status.liveActivityState != CardioLiveActivityState.missing) {
      return;
    }
    try {
      await platform.updateMonitoring(await _config(draft));
    } on Object {
      // Die Einheit läuft ohne Live Activity weiter; nächster Versuch beim
      // nächsten Zurückkehren in die App.
    }
  }

  /// Merkt Rohwerte der letzten Minute (aufsteigend nach Zeit). In einer Pause
  /// bleiben auch die Werte um den Pausenbeginn, die [_recoverAfter] braucht.
  void _remember(List<CardioSample> samples) {
    for (final sample in samples) {
      if (_recent.isEmpty || sample.atUtc.isAfter(_recent.last.atUtc)) {
        _recent.add(sample);
      }
    }
    final cutoff = _clock().subtract(const Duration(minutes: 1));
    final pausedAt = _active?.pausedAtUtc;
    final keepFrom = pausedAt?.subtract(CardioRecovery.startWindow);
    final keepTo = pausedAt?.add(CardioRecovery.windowEnd);
    _recent.removeWhere((sample) {
      final at = sample.atUtc;
      if (!at.isBefore(cutoff)) return false;
      if (keepFrom == null || keepTo == null) return true;
      return at.isBefore(keepFrom) || at.isAfter(keepTo);
    });
  }

  void _afterUpdate() {
    final draft = _active;
    if (draft != null) _analysis = _analysisOf(draft);
    if (!_disposed) notifyListeners();
  }

  Future<void> _persist({bool force = false}) async {
    final draft = _active;
    if (draft == null || !(force || _dirty)) return;
    final now = _clock();
    final last = _lastPersistAt;
    if (!force && last != null && now.difference(last) < persistInterval) {
      return;
    }
    _lastPersistAt = now;
    _dirty = false;
    await repository.writeDraft(draft);
  }

  CardioAnalysis _analysisOf(CardioDraft draft) {
    final (:series, :pauses) = _liveSeries(draft);
    return CardioAnalysis.fromSeries(
      heartRateBpm: series,
      sampleIntervalSeconds: draft.sampleIntervalSeconds,
      zone: draft.targetZone,
      phases: draft.phases,
      pauses: pauses,
      activeDuration: elapsed,
    );
  }

  /// Pulsreihe mit offenem Intervall und Pausen der laufenden Einheit; die
  /// offene Pause reicht bis hinter das letzte Intervall.
  ({List<int> series, List<CardioPause> pauses}) _liveSeries(
    CardioDraft draft,
  ) {
    final open = CardioBucketer.openBucketMean(draft);
    final series = [...draft.buckets, ?open];
    final pausedAt = draft.pausedAtUtc;
    return (
      series: series,
      pauses: [
        ...draft.pauses,
        if (pausedAt != null)
          CardioPause(
            startOffsetSeconds: pausedAt
                .difference(draft.startedAtUtc)
                .inSeconds,
            endOffsetSeconds: (series.length + 1) * draft.sampleIntervalSeconds,
          ),
      ],
    );
  }

  /// Liest die Körperwerte am Starttag für die Live-Energie. Ohne Quelle oder
  /// bei einem Lesefehler fehlt nur die Energie-Kachel.
  Future<void> _loadEnergyPerson(CardioDraft draft) async {
    final source = repository.energyPeople;
    if (source == null) return;
    try {
      final person = await source.personAt(draft.startedAtUtc);
      if (_disposed || _active?.sessionId != draft.sessionId) return;
      _energyPerson = (sessionId: draft.sessionId, person: person);
      notifyListeners();
    } on Object {
      // Ohne Körperwerte keine Live-Energie; Speichern schätzt erneut.
    }
  }

  Future<HeartRateMonitoringConfig> _config(CardioDraft draft) async {
    final prefs = await repository.preferences.read();
    return HeartRateMonitoringConfig(
      sessionId: draft.sessionId,
      title: draft.activityType.label,
      startedAtUtc: draft.startedAtUtc,
      soundId: trainingPreferences.timerSoundId.value,
      // Bei einer Vorlage gelten die Phasen; der feste Bereich entfällt.
      zoneLowBpm: draft.targetZone?.lowBpm,
      zoneHighBpm: draft.targetZone?.highBpm,
      warmupSeconds: draft.warmupSeconds,
      // Ohne Gurt gibt es keinen Puls und damit auch keinen Signalverlust-Alarm.
      alertsEnabled: prefs.alertsEnabled && draft.sensorId != null,
      liveActivityEnabled: liveActivityEnabled,
      phases: draft.phases,
      voiceEnabled: prefs.voiceEnabled,
      voiceIntervalMinutes: prefs.voiceEnabled ? prefs.voiceIntervalMinutes : 0,
      pausedSeconds: draft.pausedSeconds,
      pausedAtUtc: draft.pausedAtUtc,
      targetDurationSeconds: draft.targetSeconds,
    );
  }

  /// Die aktuelle ID der Vorlage: Lief die Übernahme der Gerätevorlagen
  /// (#837) nach dem Öffnen des Start-Sheets, trägt sie eine neue ID.
  String? _currentTemplateId(String? id) =>
      id == null ? null : repository.preferences.templates.currentId(id);

  /// Merkt die Werte einer frei gestarteten Einheit. Ein Start aus einem
  /// Cardio-Block (#1186) lässt die Vorbelegung unverändert.
  Future<void> _rememberDraft(CardioDraft draft, {String? templateId}) async {
    if (draft.block != null) return;
    await _rememberStart(
      activityType: draft.activityType,
      zone: draft.targetZone,
      templateId: templateId,
      warmupSeconds: draft.warmupSeconds,
    );
  }

  /// Merkt Vorlage bzw. Zielbereich und Aufwärmzeit für den nächsten Start.
  /// Eine freie Einheit löscht die gemerkte Vorlage, eine Vorlage lässt den
  /// letzten Zielbereich unverändert.
  Future<void> _rememberStart({
    CardioActivityType? activityType,
    CardioTargetZone? zone,
    String? templateId,
    required int warmupSeconds,
  }) async {
    try {
      await repository.preferences.update(
        (current) => current.copyWith(
          lastZoneLow: zone?.lowBpm,
          lastZoneHigh: zone?.highBpm,
          warmupSeconds: warmupSeconds,
          lastTemplateId: () => _currentTemplateId(templateId),
          lastActivityType: activityType,
        ),
      );
    } on Object {
      // Vorbelegung ist optional.
    }
  }

  Future<void> _connectQuietly(String sensorId) async {
    try {
      await platform.connect(sensorId);
      await poll();
    } on BluetoothUnavailableException catch (error) {
      _bluetoothException = error.problem;
    } on Object {
      // Der Gurt verbindet sich nativ selbst neu.
    }
  }

  Future<void> _stopNative(String sessionId) async {
    try {
      await platform.stopMonitoring(sessionId);
    } on Object {
      // Die Einheit ist gespeichert; ein Rest nativ endet mit dem nächsten Start.
    }
  }

  void _onLifecycle(AppLifecycleState state) {
    final foreground = state == AppLifecycleState.resumed;
    if (foreground == _foreground) return;
    _foreground = foreground;
    if (foreground) {
      // Live Activities können inzwischen in den Einstellungen an sein.
      _liveActivityCheckPending = true;
      _syncTimer();
      unawaited(poll());
    } else {
      // Mit Strecke fragt die Abfrage auch im Hintergrund weiter ab.
      _syncTimer();
      unawaited(_persist(force: true));
    }
  }

  /// Im Hintergrund fragt nur eine Einheit mit Strecke weiter ab; die
  /// Standortaktualisierung hält die App dort wach.
  bool get _pollsInBackground => _liveRecorder != null;

  void _syncTimer() {
    final needed =
        autoPoll &&
        (_foreground || _pollsInBackground) &&
        !_disposed &&
        (isRunning || isRecovering || _previewing);
    if (!needed) {
      _timer?.cancel();
      _timer = null;
      return;
    }
    _timer ??= Timer.periodic(pollInterval, (_) {
      if (isRunning || isRecovering) {
        unawaited(poll());
      } else if (_previewing) {
        unawaited(refreshStatus());
      }
    });
  }

  /// Sichert den Entwurf, hält die Abfrage an und beendet die native
  /// Überwachung und die GPS-Aufzeichnung (Abmelden). Beim nächsten [load]
  /// startet beides wieder.
  Future<void> close() async {
    _timer?.cancel();
    _timer = null;
    final draft = _active;
    if (draft != null) {
      await _persist(force: true);
      await _stopNative(draft.sessionId);
      // Der Puffer bleibt; der nächste [load] zeichnet weiter.
      await _endTrack(draft, discard: false);
    }
    final recovery = _recovery;
    if (recovery != null) {
      _recovery = null;
      await _stopNative(recovery.sessionId);
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _timer?.cancel();
    _timer = null;
    _lifecycle?.dispose();
    _lifecycle = null;
    super.dispose();
  }
}

/// Mittel der gültigen Werte (25–250 bpm) im Zeitfenster; null ohne Werte.
int? _meanBpm(
  List<CardioSample> samples, {
  required DateTime from,
  required DateTime to,
  bool inclusiveEnd = false,
}) {
  var sum = 0;
  var count = 0;
  for (final sample in samples) {
    final before = sample.atUtc.isBefore(from);
    final after = inclusiveEnd
        ? sample.atUtc.isAfter(to)
        : !sample.atUtc.isBefore(to);
    if (before || after || sample.bpm < 25 || sample.bpm > 250) continue;
    sum += sample.bpm;
    count++;
  }
  return count == 0 ? null : (sum / count).round();
}

DateTime _roundToSecond(DateTime value) {
  final utc = value.toUtc();
  return DateTime.utc(
    utc.year,
    utc.month,
    utc.day,
    utc.hour,
    utc.minute,
    utc.second,
  );
}
