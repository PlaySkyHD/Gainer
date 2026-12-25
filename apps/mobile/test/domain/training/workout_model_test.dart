import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/exercise_catalog_model.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';

/// Vertragsbeispiel aus /tmp/gainer-contracts.md, ergänzt um die lokalen Felder
/// `deletedAtUtc`, `sortOrder` und `isArchived`, die `toJson` immer schreibt,
/// sowie Satzzeit und Pulsreihe (#804).
const Map<String, Object?> contractWorkoutJson = {
  'workoutId': 'w-1',
  'title': 'Push',
  'notes': 'Schulter zwickt',
  'startedAtUtc': '2026-10-17T18:00:00.000Z',
  'endedAtUtc': '2026-10-17T19:05:00.000Z',
  'previousValueSource': 'plan',
  'sourcePlanId': 'plan-1',
  'sourceWorkoutId': null,
  'exercises': [
    {
      'workoutExerciseId': 'we-1',
      'sourceExerciseId': 'base-bench',
      'exerciseNameSnapshot': 'Bankdrücken',
      'exerciseTypeSnapshot': 'strength',
      'notes': null,
      'supersetId': 'ss-1',
      'sets': [
        {
          'setId': 's-1',
          'setType': 'warmup',
          'weightKg': 60.0,
          'repetitions': 10,
          'rir': null,
          'notes': null,
          'completedAtUtc': null,
          'durationSeconds': null,
          'distanceMeters': null,
        },
        {
          'setId': 's-2',
          'setType': 'normal',
          'weightKg': 100.0,
          'repetitions': 8,
          'rir': 2,
          'notes': 'sauber',
          'completedAtUtc': '2026-10-17T18:10:00.000Z',
          'durationSeconds': null,
          'distanceMeters': null,
        },
        {
          'setId': 's-3',
          'setType': 'dropset',
          'weightKg': null,
          'repetitions': null,
          'rir': null,
          'notes': null,
          'completedAtUtc': null,
          'durationSeconds': null,
          'distanceMeters': null,
        },
      ],
    },
  ],
  'mobilityEntries': [
    {
      'mobilityEntryId': 'me-1',
      'mobilityExerciseId': 'mob-hamstring',
      'durationSeconds': 30,
      'perSide': true,
    },
  ],
  'cardioBlocks': [
    {
      'cardioBlockId': 'cb-1',
      'placement': 'before',
      'kind': 'warmup',
      'activityType': 'Elliptical',
      'targetMinutes': 5,
      'intensity': 'locker',
      'completed': true,
      'target': null,
    },
  ],
  'deletedAtUtc': null,
  'heartRate': {
    'sampleIntervalSeconds': 5,
    'heartRateBpm': [98, 0, 148],
    'sensorName': 'Polar H10',
  },
  'energyKcal': 223.0,
  'energyMethod': 'met',
  'energyAlgorithm': 'unit-energy-v1',
};

void main() {
  group('Workout JSON', () {
    test('round-trips the contract example exactly', () {
      final workout = Workout.fromJson(contractWorkoutJson);

      expect(workout.toJson(), equals(contractWorkoutJson));
      expect(workout.exercises.single.sets.map((set) => set.setType), [
        SetType.warmup,
        SetType.normal,
        SetType.dropset,
      ]);
    });

    test('Dauer und Strecke bleiben beim Lesen und Schreiben erhalten', () {
      final json = {
        ...const LoggedSet(setId: 's', weightKg: 32).toJson(),
        'durationSeconds': 45,
        'distanceMeters': 40,
      };
      final set = LoggedSet.fromJson(json);

      expect(set.toJson(), json);
      expect((set.durationSeconds, set.distanceMeters), (45, 40));
      // Änderungen an anderen Feldern verlieren beide nicht.
      expect(set.copyWith(notes: () => 'eng').measured, set.measured);
      expect(set, isNot(const LoggedSet(setId: 's', weightKg: 32)));
    });

    test('reads unknown set types as normal sets', () {
      final set = LoggedSet.fromJson({
        'setId': 's',
        'setType': 'superset-future-type',
      });

      expect(set.setType, SetType.normal);
    });

    test('rejects unknown exercise types instead of reinterpreting them', () {
      expect(
        () => WorkoutBlock.fromJson({
          'workoutExerciseId': 'we',
          'sourceExerciseId': 'x',
          'exerciseNameSnapshot': 'Cardio',
          'exerciseTypeSnapshot': 'future-type',
          'sets': <Object?>[],
        }),
        throwsFormatException,
      );
    });
  });

  group('Workout state and value semantics', () {
    final start = DateTime.utc(2026, 10, 17, 18);

    test('isActive is true only without end and without deletion', () {
      final active = Workout(
        workoutId: 'w',
        title: 'T',
        startedAtUtc: start,
        previousValueSource: PreviousValueSource.exercise,
      );

      expect(active.isActive, isTrue);
      expect(
        active
            .copyWith(endedAtUtc: () => start.add(const Duration(hours: 1)))
            .isActive,
        isFalse,
      );
      expect(active.copyWith(deletedAtUtc: () => start).isActive, isFalse);
    });

    test('nested lists are unmodifiable', () {
      final workout = Workout.fromJson(contractWorkoutJson);

      expect(
        () => workout.exercises.add(workout.exercises.single),
        throwsUnsupportedError,
      );
      expect(
        () => workout.exercises.single.sets.clear(),
        throwsUnsupportedError,
      );
    });

    test('categoryIds of an older local copy are ignored', () {
      final exercise = CatalogExercise.fromJson({
        'id': 'custom-1',
        'name': 'Landmine Press',
        'exerciseType': 'strength',
        'categoryIds': ['shoulders'],
        'isBase': false,
      });

      expect(exercise.toJson(), isNot(contains('categoryIds')));
    });
  });
}
