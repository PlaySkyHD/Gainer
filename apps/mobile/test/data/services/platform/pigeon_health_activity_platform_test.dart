import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/platform/generated/health_activity_api.dart';
import 'package:gainer_mobile/data/services/platform/health_activity_platform.dart';
import 'package:gainer_mobile/data/services/platform/pigeon_health_activity_platform.dart';

class _FakeHealthActivityApi extends HealthActivityApi {
  bool available = true;
  int authorizationRequests = 0;
  final dailyCalls = <(int, int, String?)>[];
  final workoutCalls = <(Uint8List?, int)>[];
  List<HealthActivityDayData> days = [];
  HealthActivityWorkoutBatch batch = HealthActivityWorkoutBatch(workouts: []);

  @override
  Future<bool> requestActivityImportAuthorization() async {
    authorizationRequests++;
    return available;
  }

  @override
  Future<List<HealthActivityDayData>> readDailyActivity(
    int fromUtcEpochMilliseconds,
    int toUtcEpochMilliseconds,
    String? timeZoneId,
  ) async {
    dailyCalls.add((
      fromUtcEpochMilliseconds,
      toUtcEpochMilliseconds,
      timeZoneId,
    ));
    return days;
  }

  @override
  Future<HealthActivityWorkoutBatch> readWorkouts(
    Uint8List? anchor,
    int sinceUtcEpochMilliseconds,
  ) async {
    workoutCalls.add((anchor, sinceUtcEpochMilliseconds));
    return batch;
  }
}

void main() {
  late _FakeHealthActivityApi api;
  late PigeonHealthActivityPlatform platform;

  setUp(() {
    api = _FakeHealthActivityApi();
    platform = PigeonHealthActivityPlatform(api: api);
  });

  test('fragt die Berechtigung an und meldet fehlendes Apple Health', () async {
    expect(await platform.requestAuthorization(), isTrue);
    api.available = false;
    expect(await platform.requestAuthorization(), isFalse);
    expect(api.authorizationRequests, 2);
  });

  test('liest Tage in UTC-Millisekunden mit Gerätezeitzone', () async {
    api.days = [
      HealthActivityDayData(localDate: '2026-11-28', steps: 8432.6),
      HealthActivityDayData(localDate: '2026-11-29', activeEnergyKcal: 210.5),
    ];
    final from = DateTime.utc(2026, 11, 27, 23);
    final to = DateTime.utc(2026, 11, 29, 12);

    final days = await platform.readDailyActivity(fromUtc: from, toUtc: to);

    expect(api.dailyCalls.single, (
      from.millisecondsSinceEpoch,
      to.millisecondsSinceEpoch,
      null,
    ));
    expect(days, hasLength(2));
    expect(days.first.localDate, '2026-11-28');
    expect(days.first.steps, 8432.6);
    expect(days.first.activeEnergyKcal, isNull);
    expect(days.last.steps, isNull);
    expect(days.last.activeEnergyKcal, 210.5);
  });

  test('übersetzt Workouts, Puls und Anker', () async {
    final anchor = Uint8List.fromList([1, 2, 3]);
    api.batch = HealthActivityWorkoutBatch(
      anchor: Uint8List.fromList([4, 5]),
      workouts: [
        HealthActivityWorkout(
          uuid: 'C0000000-0000-4000-8000-000000000001',
          activityTypeRawValue: 13,
          activityKind: 'cycling',
          isIndoor: true,
          startUtcEpochMilliseconds: DateTime.utc(
            2026,
            11,
            28,
            7,
          ).millisecondsSinceEpoch,
          endUtcEpochMilliseconds: DateTime.utc(
            2026,
            11,
            28,
            7,
            45,
          ).millisecondsSinceEpoch,
          durationSeconds: 2700,
          distanceKm: 21.4,
          activeEnergyKcal: 410,
          sourceName: 'Apple Watch',
          sourceBundleIdentifier: 'com.apple.health.1',
          fromThisApp: false,
          syncIdentifier: 'sync-1',
          heartRate: [
            HealthActivityHeartRatePoint(offsetMilliseconds: 0, bpm: 101),
            HealthActivityHeartRatePoint(offsetMilliseconds: 5500, bpm: 120.5),
          ],
        ),
        HealthActivityWorkout(
          uuid: 'c0000000-0000-4000-8000-000000000002',
          activityTypeRawValue: 24,
          activityKind: 'other',
          isIndoor: false,
          startUtcEpochMilliseconds: 0,
          endUtcEpochMilliseconds: 1000,
          durationSeconds: 1,
          sourceName: 'Gainer',
          sourceBundleIdentifier: 'de.gainer.app',
          fromThisApp: true,
          heartRate: [],
        ),
      ],
    );
    final since = DateTime.utc(2026, 10, 25, 12);

    final batch = await platform.readWorkouts(anchor: anchor, sinceUtc: since);

    expect(api.workoutCalls.single.$1, anchor);
    expect(api.workoutCalls.single.$2, since.millisecondsSinceEpoch);
    expect(batch.anchor, [4, 5]);
    final cycling = batch.workouts.first;
    expect(cycling.uuid, 'c0000000-0000-4000-8000-000000000001');
    expect(cycling.kind, HealthWorkoutKind.cycling);
    expect(cycling.activityTypeRawValue, 13);
    expect(cycling.isIndoor, isTrue);
    expect(cycling.startUtc, DateTime.utc(2026, 11, 28, 7));
    expect(cycling.startUtc.isUtc, isTrue);
    expect(cycling.duration, const Duration(minutes: 45));
    expect(cycling.distanceKm, 21.4);
    expect(cycling.activeEnergyKcal, 410);
    expect(cycling.sourceName, 'Apple Watch');
    expect(cycling.syncIdentifier, 'sync-1');
    expect(cycling.fromThisApp, isFalse);
    expect(cycling.heartRate.last.offset, const Duration(milliseconds: 5500));
    expect(cycling.heartRate.last.bpm, 120.5);
    final own = batch.workouts.last;
    expect(own.kind, HealthWorkoutKind.other);
    expect(own.fromThisApp, isTrue);
    expect(own.distanceKm, isNull);
  });
}
