import '../training/watch_metrics.dart';
import 'cardio_draft.dart';
import 'cardio_finish.dart';
import 'cardio_session.dart';
import 'gps_track.dart';

/// Outdoor-Einheit, die die Apple Watch selbst aufgezeichnet hat (#845), wie
/// `GainerWatchRecording` (Swift) sie als JSON überträgt. Daraus entsteht
/// dieselbe Einheit wie bei einer Aufzeichnung am iPhone.
class WatchRecording {
  WatchRecording({
    required this.id,
    required this.activityType,
    required ({DateTime startedAtUtc, DateTime endedAtUtc}) span,
    required this.pauses,
    required this.track,
    required this.heartRate,
    ({double? activeEnergyKcal, double? distanceMeters}) totals = (
      activeEnergyKcal: null,
      distanceMeters: null,
    ),
  }) : startedAtUtc = span.startedAtUtc,
       endedAtUtc = span.endedAtUtc,
       activeEnergyKcal = totals.activeEnergyKcal,
       distanceMeters = totals.distanceMeters;

  static const schemaVersion = 1;

  /// Wie `sanitize` im Repository: länger als 24 h ist keine Einheit.
  static const maxDuration = Duration(hours: 24);

  static final _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  );

  /// Session-ID in Kleinbuchstaben.
  final String id;
  final CardioActivityType activityType;
  final DateTime startedAtUtc;
  final DateTime endedAtUtc;
  final List<CardioPause> pauses;

  /// Null ohne Strecke („Ohne Strecke starten“ oder kein Punkt).
  final GpsTrack? track;

  /// Pulsproben `(Versatz in ms ab Start, bpm)`.
  final List<({int offsetMs, int bpm})> heartRate;
  final double? activeEnergyKcal;

  /// Distanz der Workout-Sitzung; gilt nur ohne Strecke.
  final double? distanceMeters;

  /// ID einer Eingangsdatei, auch wenn der Rest unlesbar ist; null ohne.
  static String? idOf(Object? decoded) {
    if (decoded is! Map<String, dynamic>) return null;
    final id = decoded['id'];
    if (id is! String) return null;
    final lower = id.toLowerCase();
    return _uuid.hasMatch(lower) ? lower : null;
  }

  /// Null bei fremdem Schema, offener oder unplausibler Aufzeichnung.
  static WatchRecording? tryParse(Object? decoded) {
    try {
      return _parse(decoded);
    } on FormatException {
      return null;
    } on ArgumentError {
      return null;
    } on TypeError {
      return null;
    }
  }

  static WatchRecording? _parse(Object? decoded) {
    final id = idOf(decoded);
    if (id == null) return null;
    final json = decoded! as Map<String, dynamic>;
    if (json['schemaVersion'] != schemaVersion) return null;
    final activityType = CardioActivityType.tryFromWireName(
      json['activityType'],
    );
    final startedMs = json['startedAtMs'];
    final endedMs = json['endedAtMs'];
    if (activityType == null ||
        !activityType.supportsGps ||
        startedMs is! int ||
        endedMs is! int) {
      return null;
    }
    final started = DateTime.fromMillisecondsSinceEpoch(startedMs, isUtc: true);
    final ended = DateTime.fromMillisecondsSinceEpoch(endedMs, isUtc: true);
    final duration = ended.difference(started);
    if (duration <= Duration.zero || duration > maxDuration) return null;
    final pauses = [
      for (final pause in (json['pauses'] as List?) ?? const [])
        CardioPause(
          startOffsetSeconds: ((pause as List)[0] as num).toInt(),
          endOffsetSeconds: (pause[1] as num).toInt(),
        ),
    ];
    if (!CardioPause.isValidList(pauses, duration.inSeconds)) return null;
    return WatchRecording(
      id: id,
      activityType: activityType,
      span: (startedAtUtc: started, endedAtUtc: ended),
      pauses: pauses,
      track: _track(json, duration.inMilliseconds),
      heartRate: [
        for (final sample in (json['heartRate'] as List?) ?? const [])
          (
            offsetMs: ((sample as List)[0] as num).toInt(),
            bpm: (sample[1] as num).toInt(),
          ),
      ],
      totals: (
        activeEnergyKcal: _number(json['activeEnergyKcal']),
        distanceMeters: _number(json['distanceMeters']),
      ),
    );
  }

  /// Punkte bis zum Ende; null ohne Strecke oder ohne Punkt.
  static GpsTrack? _track(Map<String, dynamic> json, int endOffsetMs) {
    if (json['trackRecorded'] != true) return null;
    final track = GpsTrack.fromJson(json);
    final points = track.points.where(
      (point) => point.offsetMs >= 0 && point.offsetMs <= endOffsetMs,
    );
    return points.isEmpty ? null : GpsTrack(points);
  }

  static double? _number(Object? value) =>
      value is num && value.isFinite && value >= 0 ? value.toDouble() : null;

  /// Die beendete Einheit wie am iPhone: Puls je Intervall, Strecke
  /// ausgedünnt mit Splits und Höhe, Energie der Uhr.
  ({CardioSession saved, GpsTrack? track}) toSession({
    required String sensorName,
  }) {
    var draft = CardioDraft(
      sessionId: id,
      activityType: activityType,
      startedAtUtc: startedAtUtc,
      warmupSeconds: 0,
      sensorName: sensorName,
      pauses: pauses,
      watchMetrics: WatchMetrics(
        sinceUtc: endedAtUtc,
        energyKcal: activeEnergyKcal,
        distanceMeters: distanceMeters,
      ),
    );
    var sequence = 0;
    draft = CardioBucketer.fold(draft, [
      for (final sample in heartRate)
        if (sample.offsetMs >= 0)
          CardioSample(
            sequence: ++sequence,
            atUtc: startedAtUtc.add(Duration(milliseconds: sample.offsetMs)),
            bpm: sample.bpm,
          ),
    ], nowUtc: endedAtUtc);
    return CardioFinish.build(draft, endedAtUtc, track: track);
  }
}
