import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/workout_heart_rate.dart';
import 'package:gainer_mobile/domain/models/training/workout_heart_rate_analysis.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';

/// Rechnet die gemeinsamen Fälle von App und Server nach
/// (`contracts/fixtures/workout-heart-rate.json`).
void main() {
  final fixture = jsonDecode(
    File('../../contracts/fixtures/workout-heart-rate.json').readAsStringSync(),
  ) as Map<String, Object?>;

  for (final raw in fixture['cases']! as List<Object?>) {
    final testCase = raw! as Map<String, Object?>;
    test(testCase['name']! as String, () {
      final analysis = WorkoutHeartRateAnalysis.of(_workout(testCase));
      final expected = testCase['expected'] as Map<String, Object?>?;
      if (expected == null) {
        expect(analysis, isNull);
        return;
      }
      expect(analysis, isNotNull);
      expect(analysis!.averageBpm, expected['averageBpm']);
      expect(analysis.maxBpm, expected['maxBpm']);
      expect(analysis.averageRecovery60Bpm, expected['averageRecovery60Bpm']);
      final sets = expected['sets']! as List<Object?>;
      expect(analysis.sets, hasLength(sets.length));
      for (var i = 0; i < sets.length; i++) {
        final set = sets[i]! as Map<String, Object?>;
        final actual = analysis.sets[i];
        final label = set['setId'];
        expect(actual.setId, set['setId'], reason: '$label');
        expect(actual.startBpm, set['startBpm'], reason: '$label start');
        expect(actual.peakBpm, set['peakBpm'], reason: '$label peak');
        expect(actual.riseBpm, set['riseBpm'], reason: '$label rise');
        expect(
          actual.recovery60Bpm,
          set['recovery60Bpm'],
          reason: '$label recovery',
        );
        expect(actual.note?.name, set['note'], reason: '$label note');
      }
      for (final raw in expected['exercises']! as List<Object?>) {
        final exercise = raw! as Map<String, Object?>;
        final id = exercise['workoutExerciseId']! as String;
        final actual = analysis.forExercise(id)!;
        expect(actual.averageStartBpm, exercise['averageStartBpm'], reason: id);
        expect(actual.averagePeakBpm, exercise['averagePeakBpm'], reason: id);
        expect(actual.averageRiseBpm, exercise['averageRiseBpm'], reason: id);
        expect(
          actual.averageRecovery60Bpm,
          exercise['averageRecovery60Bpm'],
          reason: id,
        );
      }
    });
  }

  test('Mittel runden ab ,5 vom Nullpunkt weg', () {
    expect(roundedMean([-1, -2]), -2);
    expect(roundedMean([1, 2]), 2);
    expect(roundedMean([1, 1, 2, 1]), 1);
    expect(roundedMean([-1, null, -1, -2, -1]), -1);
    expect(roundedMean(const <int?>[null]), isNull);
  });

  test('sanitized klemmt die Reihe in die Grenzen des Servers', () {
    final clamped = WorkoutHeartRate(
      sampleIntervalSeconds: 0,
      heartRateBpm: List.filled(86_402, 251),
      sensorName: '   ',
    ).sanitized();
    expect(clamped.sampleIntervalSeconds, 1);
    expect(clamped.heartRateBpm, hasLength(86_401));
    expect(clamped.heartRateBpm.toSet(), {0});
    expect(clamped.sensorName, isNull);
    expect(clamped.hasSignal, isFalse);
    final kept = WorkoutHeartRate(
      heartRateBpm: const [25, 250, 0],
      sensorName: 'x' * 120,
    ).sanitized();
    expect(kept.heartRateBpm, [25, 250, 0]);
    expect(kept.sensorName, 'x' * 100);
  });

  test('ein verschobener Start lässt die Werte an ihrer Uhrzeit', () {
    final series = WorkoutHeartRate(
      heartRateBpm: const [100, 110, 120],
      sensorName: 'Polar H10',
    );
    List<int> moved(int seconds) =>
        series.withStartMovedBy(Duration(seconds: seconds)).heartRateBpm;

    expect(moved(0), [100, 110, 120]);
    expect(moved(4), [100, 110, 120]);
    expect(moved(5), [110, 120]);
    expect(moved(-7), [0, 100, 110, 120]);
    expect(moved(-10), [0, 0, 100, 110, 120]);
    expect(moved(15), isEmpty);
    expect(
      series.withStartMovedBy(const Duration(seconds: 10)).hasSignal,
      isTrue,
    );
    expect(
      series.withStartMovedBy(const Duration(seconds: 15)).hasSignal,
      isFalse,
    );
    expect(series.withStartMovedBy(Duration.zero).sensorName, 'Polar H10');
  });
}

Workout _workout(Map<String, Object?> testCase) => Workout(
  workoutId: '00000000-0000-4000-8000-000000000001',
  title: testCase['name']! as String,
  startedAtUtc: DateTime.parse(testCase['startedAtUtc']! as String),
  previousValueSource: PreviousValueSource.exercise,
  heartRate: testCase['heartRateBpm'] == null
      ? null
      : WorkoutHeartRate(
          sampleIntervalSeconds: testCase['sampleIntervalSeconds']! as int,
          heartRateBpm: (testCase['heartRateBpm']! as List<Object?>)
              .cast<int>(),
        ),
  exercises: [
    for (final exercise
        in (testCase['exercises']! as List<Object?>)
            .cast<Map<String, Object?>>())
      WorkoutBlock(
        workoutExerciseId: exercise['workoutExerciseId']! as String,
        sourceExerciseId: '00000000-0000-4000-8000-0000000000ff',
        exerciseNameSnapshot: 'Übung',
        exerciseTypeSnapshot: ExerciseKind.strength,
        sets: [
          for (final set
              in (exercise['sets']! as List<Object?>)
                  .cast<Map<String, Object?>>())
            LoggedSet(
              setId: set['setId']! as String,
              repetitions: 8,
              completedAtUtc: set['completedAtUtc'] == null
                  ? null
                  : DateTime.parse(set['completedAtUtc']! as String),
            ),
        ],
      ),
  ],
);
