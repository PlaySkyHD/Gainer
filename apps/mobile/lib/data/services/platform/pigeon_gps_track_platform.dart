import '../../../domain/models/cardio/cardio_session.dart';
import '../../../domain/models/cardio/gps_track.dart';
import 'generated/mobile_platform_api.dart';
import 'gps_track_platform.dart';

/// [GpsTrackPlatform] über die Pigeon-API (`GpsTrackRecorder.swift`).
class PigeonGpsTrackPlatform implements GpsTrackPlatform {
  PigeonGpsTrackPlatform({MobilePlatformApi? api})
    : _api = api ?? MobilePlatformApi();

  final MobilePlatformApi _api;

  @override
  Future<LocationAuthorization> requestLocationPermission() async =>
      LocationAuthorization.fromWire(await _api.requestLocationPermission());

  @override
  Future<LocationAuthorization> locationAuthorization() async =>
      LocationAuthorization.fromWire(await _api.locationAuthorization());

  @override
  Future<void> startGpsTrack({
    required String sessionId,
    required CardioActivityType activityType,
    required DateTime startedAtUtc,
    required bool paused,
  }) => _api.startGpsTrack(
    sessionId,
    activityType.wireName,
    startedAtUtc.toUtc().millisecondsSinceEpoch,
    paused,
  );

  @override
  Future<void> pauseGpsTrack(String sessionId) => _api.pauseGpsTrack(sessionId);

  @override
  Future<void> resumeGpsTrack(String sessionId) =>
      _api.resumeGpsTrack(sessionId);

  @override
  Future<void> stopGpsTrack(String sessionId) => _api.stopGpsTrack(sessionId);

  @override
  Future<void> discardGpsTrack(String sessionId) =>
      _api.discardGpsTrack(sessionId);

  @override
  Future<GpsTrackStatus> readGpsTrack(String sessionId, int fromIndex) async =>
      statusOf(await _api.readGpsTrack(sessionId, fromIndex));

  @override
  Future<void> speakCardioAnnouncement(String text) =>
      _api.speakCardioAnnouncement(text);

  /// Übersetzt den Pigeon-Stand; ohne „Genauer Standort“ gilt eine Freigabe
  /// als [LocationAuthorization.reducedAccuracy]. Ungleich lange Spalten
  /// ergeben keine Punkte.
  static GpsTrackStatus statusOf(PlatformGpsTrackStatus status) {
    var authorization = LocationAuthorization.fromWire(status.authorization);
    if (authorization.allowsTrack && !status.preciseLocation) {
      authorization = LocationAuthorization.reducedAccuracy;
    }
    final latest = status.latestAtUtcEpochMilliseconds;
    return GpsTrackStatus(
      sessionId: status.sessionId,
      authorization: authorization,
      paused: status.paused,
      pointCount: status.pointCount,
      fromIndex: status.fromIndex,
      points: _points(status),
      location: latest == null
          ? null
          : GpsLocationFix(
              atUtc: DateTime.fromMillisecondsSinceEpoch(latest, isUtc: true),
              horizontalAccuracyMeters: status.horizontalAccuracyMeters,
              speedMetersPerSecond: status.speedMetersPerSecond,
            ),
    );
  }

  static List<GpsTrackPoint> _points(PlatformGpsTrackStatus status) {
    final length = status.offsetsMs.length;
    if (status.latitudesE6.length != length ||
        status.longitudesE6.length != length ||
        status.altitudesDm.length != length) {
      return const [];
    }
    return [
      for (var i = 0; i < length; i++)
        GpsTrackPoint(
          offsetMs: status.offsetsMs[i],
          latitudeE6: status.latitudesE6[i],
          longitudeE6: status.longitudesE6[i],
          altitudeDm: status.altitudesDm[i],
        ),
    ];
  }
}
