import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/domain/models/training/training_trends.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';

/// Donnerstag; die laufende Woche beginnt Montag, 23. November 2026.
final _today = LocalDay(2026, 11, 26);

DailyCheckIn _checkIn(String date, double kg) => DailyCheckIn(
  localDate: date,
  weightKg: kg,
  caloriesKcal: null,
  proteinGrams: null,
  carbohydrateGrams: null,
  fatGrams: null,
  steps: null,
  sleepMinutes: null,
  createdAtUtc: '2026-01-01T00:00:00Z',
  updatedAtUtc: '2026-01-01T00:00:00Z',
);

TrainingTrends _compute(
  List<WorkoutTrendEntry> entries, {
  TrendPeriod period = TrendPeriod.fourWeeks,
  List<DailyCheckIn> checkIns = const [],
}) => TrainingTrends.compute(
  entries,
  checkIns: checkIns,
  period: period,
  today: _today,
);

void main() {
  test('Körpergewicht: Durchschnitt je Woche, Lücken bleiben leer', () {
    final trends = _compute(
      const [],
      checkIns: [
        _checkIn('2026-11-03', 82),
        _checkIn('2026-11-04', 81),
        _checkIn('2026-11-25', 80.5),
        _checkIn('2026-10-20', 90),
        _checkIn('kein-datum', 70),
      ],
    );

    expect(trends.series[TrendMetric.bodyweight], [81.5, null, null, 80.5]);
    expect(trends.latestBodyweightKg, 80.5);
    expect(trends.isEmpty, isFalse);
  });

  test('Einträge aus Trainings übernehmen Dauer und Satzsummen', () {
    final workout = Workout(
      workoutId: 'w1',
      title: 'Push',
      startedAtUtc: DateTime.utc(2026, 11, 24, 17),
      endedAtUtc: DateTime.utc(2026, 11, 24, 18, 15),
      previousValueSource: PreviousValueSource.exercise,
      exercises: [
        WorkoutBlock(
          workoutExerciseId: 'we1',
          sourceExerciseId: 'bench',
          exerciseNameSnapshot: 'Bankdrücken',
          exerciseTypeSnapshot: ExerciseKind.strength,
          sets: [
            const LoggedSet(
              setId: 's0',
              setType: SetType.warmup,
              weightKg: 40,
              repetitions: 10,
            ),
            const LoggedSet(setId: 's1', weightKg: 80, repetitions: 8),
            const LoggedSet(setId: 's2', weightKg: 80, repetitions: 6),
          ],
        ),
      ],
    );

    final entries = workoutTrendEntries(
      [workout],
      checkIns: const [],
      catalog: const [],
      includeWarmups: false,
      dayOf: (utc) => LocalDay.of(utc),
    );

    expect(entries, hasLength(1));
    expect(entries.single.day, LocalDay(2026, 11, 24));
    expect(entries.single.duration, const Duration(minutes: 75));
    expect(entries.single.setCount, 2);
    expect(entries.single.repetitions, 14);
    expect(entries.single.volumeKg, 1120);

    final withWarmups = workoutTrendEntries(
      [workout],
      checkIns: const [],
      catalog: const [],
      includeWarmups: true,
      dayOf: (utc) => LocalDay.of(utc),
    );
    expect(withWarmups.single.setCount, 3);
    expect(withWarmups.single.volumeKg, 1520);
  });
}
