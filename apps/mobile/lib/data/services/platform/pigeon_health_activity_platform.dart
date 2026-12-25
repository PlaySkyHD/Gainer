import 'dart:typed_data';

import 'generated/health_activity_api.dart';
import 'health_activity_platform.dart';

/// Führt den Apple-Health-Import über die eigene Pigeon-API
/// (`pigeons/health_activity_api.dart`).
class PigeonHealthActivityPlatform implements HealthActivityPlatform {
  PigeonHealthActivityPlatform({HealthActivityApi? api})
    : _api = api ?? HealthActivityApi();

  final HealthActivityApi _api;

  /// Die Tage gelten in der Gerätezeitzone, wie `DateTime.toLocal()` in Dart:
  /// Swift nutzt `TimeZone.current`, weil Dart keine IANA-Kennung kennt.
  @override
  Future<List<HealthActivityDaySample>> readDailyActivity({
    required DateTime fromUtc,
    required DateTime toUtc,
  }) async {
    final days = await _api.readDailyActivity(
      fromUtc.toUtc().millisecondsSinceEpoch,
      toUtc.toUtc().millisecondsSinceEpoch,
      null,
    );
    return [
      for (final day in days)
        HealthActivityDaySample(
          localDate: day.localDate,
          steps: day.steps,
          activeEnergyKcal: day.activeEnergyKcal,
        ),
    ];
  }

  @override
  Future<HealthRecoveryReading> readRecovery({
    required DateTime fromUtc,
    required DateTime toUtc,
  }) async {
    final data = await _api.readRecovery(
      fromUtc.toUtc().millisecondsSinceEpoch,
      toUtc.toUtc().millisecondsSinceEpoch,
    );
    return HealthRecoveryReading(
      nights: [
        for (final night in data.nights)
          HealthNight(
            localDate: night.localDate,
            bedtimeUtc: _utc(night.bedtimeUtcEpochMilliseconds),
            wakeUtc: _utc(night.wakeUtcEpochMilliseconds),
            fromGainer: night.fromGainer,
          ),
      ],
      restingHeartRates: _samples(data.restingHeartRates),
      heartRateVariabilities: _samples(data.heartRateVariabilities),
    );
  }

  static List<HealthRecoverySample> _samples(
    List<HealthActivityRecoverySample> samples,
  ) => [
    for (final sample in samples)
      HealthRecoverySample(
        startUtc: _utc(sample.startUtcEpochMilliseconds),
        endUtc: _utc(sample.endUtcEpochMilliseconds),
        value: sample.value,
      ),
  ];

  static DateTime _utc(int milliseconds) =>
      DateTime.fromMillisecondsSinceEpoch(milliseconds, isUtc: true);

  @override
  Future<HealthWorkoutBatch> readWorkouts({
    Uint8List? anchor,
    required DateTime sinceUtc,
  }) async {
    final batch = await _api.readWorkouts(
      anchor,
      sinceUtc.toUtc().millisecondsSinceEpoch,
    );
    return HealthWorkoutBatch(
      workouts: [for (final workout in batch.workouts) _workout(workout)],
      anchor: batch.anchor,
    );
  }

  static HealthWorkout _workout(HealthActivityWorkout workout) => HealthWorkout(
    uuid: workout.uuid.toLowerCase(),
    kind: HealthWorkoutKind.fromWire(workout.activityKind),
    activityTypeRawValue: workout.activityTypeRawValue,
    isIndoor: workout.isIndoor,
    startUtc: DateTime.fromMillisecondsSinceEpoch(
      workout.startUtcEpochMilliseconds,
      isUtc: true,
    ),
    endUtc: DateTime.fromMillisecondsSinceEpoch(
      workout.endUtcEpochMilliseconds,
      isUtc: true,
    ),
    distanceKm: workout.distanceKm,
    activeEnergyKcal: workout.activeEnergyKcal,
    sourceName: workout.sourceName,
    sourceBundleIdentifier: workout.sourceBundleIdentifier,
    fromThisApp: workout.fromThisApp,
    syncIdentifier: workout.syncIdentifier,
    heartRate: [
      for (final point in workout.heartRate)
        HealthHeartRatePoint(
          offset: Duration(milliseconds: point.offsetMilliseconds),
          bpm: point.bpm,
        ),
    ],
  );
}
