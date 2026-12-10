import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/platform/generated/mobile_platform_api.dart';
import 'package:gainer_mobile/data/services/platform/gps_track_platform.dart';
import 'package:gainer_mobile/data/services/platform/pigeon_gps_track_platform.dart';

PlatformGpsTrackStatus status({
  String authorization = 'whenInUse',
  bool precise = true,
  int? latestAt,
  List<int> offsets = const [1000, 2000],
  List<int> latitudes = const [0, 90],
  List<int> longitudes = const [0, 0],
  List<int?> altitudes = const [null, 12],
}) => PlatformGpsTrackStatus(
  sessionId: 'session',
  authorization: authorization,
  preciseLocation: precise,
  paused: false,
  horizontalAccuracyMeters: 6,
  speedMetersPerSecond: 2.5,
  latestAtUtcEpochMilliseconds: latestAt,
  pointCount: 7,
  fromIndex: 5,
  offsetsMs: offsets,
  latitudesE6: latitudes,
  longitudesE6: longitudes,
  altitudesDm: altitudes,
);

void main() {
  test('maps points, indices and the last location', () {
    final at = DateTime.utc(2026, 12, 9, 18, 0, 5);
    final mapped = PigeonGpsTrackPlatform.statusOf(
      status(latestAt: at.millisecondsSinceEpoch),
    );
    expect(mapped.sessionId, 'session');
    expect(mapped.authorization, LocationAuthorization.whenInUse);
    expect(mapped.pointCount, 7);
    expect(mapped.fromIndex, 5);
    expect(mapped.points.map((point) => point.offsetMs), [1000, 2000]);
    expect(mapped.points.last.latitudeE6, 90);
    expect(mapped.points.first.altitudeDm, isNull);
    expect(mapped.points.last.altitudeDm, 12);
    expect(mapped.location?.atUtc, at);
    expect(mapped.location?.atUtc.isUtc, isTrue);
    expect(mapped.location?.horizontalAccuracyMeters, 6);
    expect(mapped.location?.speedMetersPerSecond, 2.5);
  });

  test('without a location time there is no location', () {
    expect(PigeonGpsTrackPlatform.statusOf(status()).location, isNull);
  });

  test('an approximate location counts as reduced accuracy', () {
    expect(
      PigeonGpsTrackPlatform.statusOf(status(precise: false)).authorization,
      LocationAuthorization.reducedAccuracy,
    );
    expect(
      PigeonGpsTrackPlatform.statusOf(
        status(authorization: 'denied', precise: false),
      ).authorization,
      LocationAuthorization.denied,
    );
  });

  test('unknown authorizations count as denied', () {
    expect(
      LocationAuthorization.fromWire('later'),
      LocationAuthorization.denied,
    );
    expect(LocationAuthorization.always.allowsTrack, isTrue);
    expect(LocationAuthorization.reducedAccuracy.allowsTrack, isFalse);
    expect(LocationAuthorization.notDetermined.allowsTrack, isFalse);
  });

  test('columns of different length give no points', () {
    expect(
      PigeonGpsTrackPlatform.statusOf(status(latitudes: const [0])).points,
      isEmpty,
    );
  });
}
