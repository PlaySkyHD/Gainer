import '../../../data/services/platform/gps_track_platform.dart';
import '../../../domain/models/cardio/cardio_draft.dart';
import '../../../domain/models/cardio/cardio_session.dart';
import '../../../domain/models/cardio/gps_track.dart';
import '../../core/german_date_time.dart';

export '../../../data/services/platform/gps_track_platform.dart'
    show GpsLocationFix, GpsTrackPlatform, LocationAuthorization;

/// GPS-Zustand der laufenden Einheit (#823), oben rechts in der
/// Live-Ansicht.
enum GpsSignal {
  /// Ohne Ort, mit Ort älter als 10 s oder ungenauer als 25 m.
  searching('GPS sucht …'),

  /// Genauigkeit über 10 bis 25 m.
  weak('GPS schwach'),

  /// Genauigkeit höchstens 10 m.
  good('GPS gut');

  const GpsSignal(this.label);

  /// Anzeige- und VoiceOver-Text.
  final String label;

  static const staleAfter = Duration(seconds: 10);
  static const searchingAboveMeters = 25.0;
  static const goodUpToMeters = 10.0;

  static GpsSignal of(GpsLocationFix? fix, DateTime nowUtc) {
    final accuracy = fix?.horizontalAccuracyMeters;
    if (fix == null ||
        accuracy == null ||
        accuracy < 0 ||
        nowUtc.difference(fix.atUtc) > staleAfter ||
        accuracy > searchingAboveMeters) {
      return GpsSignal.searching;
    }
    return accuracy <= goodUpToMeters ? GpsSignal.good : GpsSignal.weak;
  }
}

/// Der zuletzt volle Kilometer der Strecke.
class CardioLastKilometer {
  const CardioLastKilometer({
    required this.kilometer,
    required this.seconds,
    this.speedKmh,
  });

  /// Nummer des Kilometers, ab 1.
  final int kilometer;

  /// Aktive Sekunden des Kilometers wie in den Splits (zugleich das Tempo
  /// in s/km).
  final int seconds;

  /// Ø-Geschwindigkeit des Kilometers in km/h; nur auf dem Rad.
  final double? speedKmh;
}

/// Live-Werte einer Einheit mit Strecke für die Seite „Werte“.
class CardioTrackLive {
  const CardioTrackLive({
    required this.distanceMeters,
    required this.isCycling,
    required this.signal,
    required this.pointCount,
    this.current,
    this.average,
    this.lastKilometer,
  });

  /// Distanz der Strecke (Pausen zählen nicht).
  final double distanceMeters;

  /// Rad draußen: Tempo in km/h statt s/km.
  final bool isCycling;
  final GpsSignal signal;

  /// Bisher gelesene Punkte; wächst, sobald neue Punkte für die Karte da
  /// sind.
  final int pointCount;

  /// Tempo aktuell: zu Fuß s/km der letzten 200 m, auf dem Rad km/h der
  /// letzten 10 s. Null in der Pause, im Stand (kein Punkt seit 10 s) oder
  /// zu Fuß vor 200 m.
  final double? current;

  /// Ø-Tempo über die aktive Zeit, zu Fuß s/km (ab 200 m), auf dem Rad km/h.
  final double? average;

  /// Zuletzt voller Kilometer; null vor dem ersten.
  final CardioLastKilometer? lastKilometer;
}

/// Was die Auto-Pause nach einer Abfrage tun soll.
enum CardioAutoPauseAction { none, pause, resume }

/// Auto-Pause (#823): pausiert, wenn die Geschwindigkeit 8 s ununterbrochen
/// unter der Grenze liegt (zu Fuß 0,6 m/s, Rad 1,5 m/s), und setzt eine
/// selbst ausgelöste Pause fort, sobald sie 3 s ununterbrochen darüber liegt.
/// Eine Pause von Hand setzt sie nie fort.
class CardioAutoPause {
  CardioAutoPause({required this.isCycling});

  static const pauseAfter = Duration(seconds: 8);
  static const resumeAfter = Duration(seconds: 3);

  /// Nur so junge Orte zählen; sonst gilt die Geschwindigkeit 0.
  static const freshFor = Duration(seconds: 3);
  static const walkingThresholdMetersPerSecond = 0.6;
  static const cyclingThresholdMetersPerSecond = 1.5;

  final bool isCycling;
  DateTime? _slowSince;
  DateTime? _fastSince;

  double get thresholdMetersPerSecond => isCycling
      ? cyclingThresholdMetersPerSecond
      : walkingThresholdMetersPerSecond;

  /// Geschwindigkeit des letzten Orts, wenn er höchstens 3 s alt ist und
  /// iOS eine gültige liefert, sonst 0.
  static double effectiveSpeed(GpsLocationFix? fix, DateTime nowUtc) {
    final speed = fix?.speedMetersPerSecond;
    if (fix == null || speed == null || speed < 0) return 0;
    return nowUtc.difference(fix.atUtc) <= freshFor ? speed : 0;
  }

  /// Entscheidung zum Zeitpunkt [nowUtc]. [paused] und [autoPaused] sind der
  /// Zustand der Einheit; ohne [enabled] passiert nichts.
  CardioAutoPauseAction next({
    required GpsLocationFix? fix,
    required DateTime nowUtc,
    required ({bool paused, bool autoPaused}) state,
    required bool enabled,
  }) {
    if (!enabled || (state.paused && !state.autoPaused)) {
      reset();
      return CardioAutoPauseAction.none;
    }
    final speed = effectiveSpeed(fix, nowUtc);
    if (state.paused) {
      _slowSince = null;
      return _resumeAfterFast(speed > thresholdMetersPerSecond, nowUtc);
    }
    _fastSince = null;
    return _pauseAfterSlow(speed < thresholdMetersPerSecond, nowUtc);
  }

  CardioAutoPauseAction _pauseAfterSlow(bool slow, DateTime nowUtc) {
    if (!slow) {
      _slowSince = null;
      return CardioAutoPauseAction.none;
    }
    final since = _slowSince ??= nowUtc;
    if (nowUtc.difference(since) < pauseAfter) {
      return CardioAutoPauseAction.none;
    }
    _slowSince = null;
    return CardioAutoPauseAction.pause;
  }

  CardioAutoPauseAction _resumeAfterFast(bool fast, DateTime nowUtc) {
    if (!fast) {
      _fastSince = null;
      return CardioAutoPauseAction.none;
    }
    final since = _fastSince ??= nowUtc;
    if (nowUtc.difference(since) < resumeAfter) {
      return CardioAutoPauseAction.none;
    }
    _fastSince = null;
    return CardioAutoPauseAction.resume;
  }

  /// Vergisst laufende Messungen, etwa nach einer Pause von Hand.
  void reset() {
    _slowSince = null;
    _fastSince = null;
  }
}

/// Texte der Kilometeransage (#823).
abstract final class CardioKilometerAnnouncement {
  /// Zu Fuß „Kilometer 3, 5:12 pro Kilometer, Puls 152.“ (Puls ohne Signal
  /// weggelassen), auf dem Rad „Kilometer 10, 28 km/h.“. Null ohne
  /// messbare Zeit.
  static String? text({
    required int kilometer,
    required int seconds,
    required bool isCycling,
    int? heartRateBpm,
  }) {
    if (seconds <= 0) return null;
    if (isCycling) {
      final speed = (3600 / seconds).round();
      return 'Kilometer $kilometer, $speed km/h.';
    }
    final pace = formatGermanClockDuration(Duration(seconds: seconds));
    final pulse = heartRateBpm == null ? '' : ', Puls $heartRateBpm';
    return 'Kilometer $kilometer, $pace pro Kilometer$pulse.';
  }
}

/// Kopie der Strecke einer laufenden Einheit aus dem nativen Puffer (#823):
/// liest die Punkte ab dem nächsten Index, merkt den letzten Ort und startet
/// den Recorder mit derselben Einheit neu, wenn er nicht (mehr) aufzeichnet.
class CardioTrackRecorder {
  CardioTrackRecorder({
    required this.platform,
    required this.sessionId,
    required this.activityType,
    required this.startedAtUtc,
  }) : autoPause = CardioAutoPause(isCycling: activityType.isCycling);

  final GpsTrackPlatform platform;
  final String sessionId;
  final CardioActivityType activityType;
  final DateTime startedAtUtc;
  final CardioAutoPause autoPause;

  final GpsTrackTimeline _timeline = _emptyTimeline();
  int _nativeIndex = 0;
  int _lastOffsetMs = -1;
  GpsLocationFix? _location;

  static GpsTrackTimeline _emptyTimeline() =>
      GpsTrackTimeline(GpsTrack(const []), const []);

  /// Bisher gelesene Punkte mit Segmenten, aktiver Zeit und Distanz.
  GpsTrackTimeline get timeline => _timeline;

  /// Letzter Ort des Recorders; null ohne.
  GpsLocationFix? get location => _location;

  bool get isCycling => activityType.isCycling;

  /// Höchster voller Kilometer der Strecke.
  int get fullKilometers => _timeline.totalMeters ~/ 1000;

  /// Startet die Aufzeichnung (auch nach einem Neustart mit demselben
  /// Puffer).
  Future<void> start({required bool paused}) => platform.startGpsTrack(
    sessionId: sessionId,
    activityType: activityType,
    startedAtUtc: startedAtUtc,
    paused: paused,
  );

  Future<void> setPaused(bool paused) => paused
      ? platform.pauseGpsTrack(sessionId)
      : platform.resumeGpsTrack(sessionId);

  /// Liest neue Punkte. [current] liefert den Entwurf nach dem Lesen (seine
  /// Pausen trennen die Segmente); gehört er nicht mehr zu dieser Einheit,
  /// bleibt die Kopie unverändert. Zeichnet der Recorder nicht für diese
  /// Einheit auf, startet er sie neu (Pause wie im Entwurf) und lädt dabei
  /// ihren Puffer. Passt der Puffer nicht mehr zur Kopie (kürzer oder
  /// Lücke), liest sie ab 0 und übernimmt nur Punkte nach dem letzten
  /// bekannten. True, wenn neue Punkte dazukamen.
  Future<bool> poll(CardioDraft? Function() current) async {
    var status = await platform.readGpsTrack(sessionId, _nativeIndex);
    if (status.pointCount < _nativeIndex || status.fromIndex > _nativeIndex) {
      _nativeIndex = 0;
      status = await platform.readGpsTrack(sessionId, 0);
    }
    final draft = current();
    if (draft == null || draft.sessionId != sessionId) return false;
    _location = status.location ?? _location;
    final added = _take(status, draft.pauses);
    if (status.sessionId != sessionId) await start(paused: draft.isPaused);
    return added;
  }

  bool _take(GpsTrackStatus status, List<CardioPause> pauses) {
    final delivered = status.points
        .skip(_nativeIndex - status.fromIndex)
        .toList();
    _nativeIndex += delivered.length;
    final fresh = [
      for (final point in delivered)
        if (point.offsetMs > _lastOffsetMs) point,
    ];
    if (fresh.isEmpty) return false;
    _timeline.append(fresh, pauses);
    _lastOffsetMs = fresh.last.offsetMs;
    return true;
  }

  /// Gelesene Punkte ab Index [from] (für das Nachzeichnen der Karte).
  List<GpsTrackPoint> pointsFrom(int from) => _timeline.pointsFrom(from);

  /// Gelesene Punkte bis einschließlich [endOffsetMs] ab Start.
  GpsTrack trackUntil(int endOffsetMs) => GpsTrack(
    _timeline.points.where((point) => point.offsetMs <= endOffsetMs),
  );

  GpsSignal signal(DateTime nowUtc) => GpsSignal.of(_location, nowUtc);

  /// Live-Werte zum Zeitpunkt [nowUtc] bei aktiver Dauer [active].
  CardioTrackLive live({
    required DateTime nowUtc,
    required Duration active,
    required bool paused,
  }) {
    final meters = _timeline.totalMeters;
    final activeSeconds = active.inMilliseconds / 1000;
    final nowOffsetMs = nowUtc.difference(startedAtUtc).inMilliseconds;
    return CardioTrackLive(
      distanceMeters: meters,
      isCycling: isCycling,
      signal: signal(nowUtc),
      pointCount: _timeline.length,
      current: isCycling
          ? GpsLiveTempo.speedKmh(
              _timeline,
              nowOffsetMs: nowOffsetMs,
              paused: paused,
            )
          : GpsLiveTempo.paceSecondsPerKm(
              _timeline,
              nowOffsetMs: nowOffsetMs,
              paused: paused,
            ),
      average: isCycling
          ? GpsLiveTempo.averageSpeedKmh(meters, activeSeconds)
          : GpsLiveTempo.averagePaceSecondsPerKm(meters, activeSeconds),
      lastKilometer: lastKilometer(),
    );
  }

  /// Zuletzt voller Kilometer; null vor dem ersten.
  CardioLastKilometer? lastKilometer() {
    final kilometer = fullKilometers;
    if (kilometer < 1) return null;
    final seconds = _timeline.kilometerSeconds(kilometer);
    if (seconds == null) return null;
    return CardioLastKilometer(
      kilometer: kilometer,
      seconds: seconds,
      speedKmh: isCycling && seconds > 0 ? 3600 / seconds : null,
    );
  }

  /// Ansage für den Kilometer [kilometer]; null ohne messbare Zeit.
  String? announcement(int kilometer, {int? heartRateBpm}) {
    final seconds = _timeline.kilometerSeconds(kilometer);
    if (seconds == null) return null;
    return CardioKilometerAnnouncement.text(
      kilometer: kilometer,
      seconds: seconds,
      isCycling: isCycling,
      heartRateBpm: heartRateBpm,
    );
  }
}
