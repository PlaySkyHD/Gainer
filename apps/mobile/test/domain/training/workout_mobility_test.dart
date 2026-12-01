import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/exercise_catalog_model.dart';
import 'package:gainer_mobile/domain/models/training/muscle_volume.dart';
import 'package:gainer_mobile/domain/models/training/muscles.dart';
import 'package:gainer_mobile/domain/models/training/training_statistics.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/domain/models/training/workout_validation.dart';

// Block „Dehnen & Mobilität“: Modell, Gesamtdauer, Grenzen und Nachweis, dass
// die Einträge keine Kennzahl ändern (Issue #423).

MobilityEntry _entry(String id, {int seconds = 30, bool perSide = false}) =>
    MobilityEntry(
      mobilityEntryId: id,
      mobilityExerciseId: 'mob-$id',
      durationSeconds: seconds,
      perSide: perSide,
    );

final _bench = CatalogExercise(
  id: 'bench',
  name: 'Bankdrücken',
  exerciseType: ExerciseKind.strength,
  primaryMuscles: const [Muscle.chest],
  secondaryMuscles: const [Muscle.triceps],
  isBase: false,
);

Workout _workout({List<MobilityEntry> mobility = const []}) => Workout(
  workoutId: 'w-1',
  title: 'Push',
  startedAtUtc: DateTime.utc(2026, 11, 30, 17),
  endedAtUtc: DateTime.utc(2026, 11, 30, 18),
  previousValueSource: PreviousValueSource.exercise,
  exercises: [
    WorkoutBlock(
      workoutExerciseId: 'b-1',
      sourceExerciseId: 'bench',
      exerciseNameSnapshot: 'Bankdrücken',
      exerciseTypeSnapshot: ExerciseKind.strength,
      sets: const [
        LoggedSet(setId: 's-1', weightKg: 60, repetitions: 10),
        LoggedSet(setId: 's-2', weightKg: 60, repetitions: 10),
      ],
    ),
  ],
  mobilityEntries: mobility,
);

void main() {
  group('MobilityEntry', () {
    test('liest und schreibt das Wire-Format', () {
      const json = {
        'mobilityEntryId': 'me-1',
        'mobilityExerciseId': 'mob-1',
        'durationSeconds': 45,
        'perSide': true,
      };
      final entry = MobilityEntry.fromJson(json);

      expect(entry.toJson(), json);
      expect(entry, MobilityEntry.fromJson(json));
      expect(entry.hashCode, MobilityEntry.fromJson(json).hashCode);
      expect(entry.copyWith(durationSeconds: 60).durationSeconds, 60);
      expect(entry.copyWith(durationSeconds: 60), isNot(entry));
    });

    test('Training ohne Feld liest eine leere Liste und schreibt sie', () {
      final json = _workout().toJson()..remove('mobilityEntries');
      final workout = Workout.fromJson(json);

      expect(workout.mobilityEntries, isEmpty);
      expect(workout.toJson()['mobilityEntries'], isEmpty);
    });

    test('Einträge gehören zu Gleichheit, copyWith und Reihenfolge', () {
      final a = _entry('a');
      final b = _entry('b', perSide: true);
      final workout = _workout(mobility: [a, b]);

      expect(Workout.fromJson(workout.toJson()), workout);
      expect(workout, isNot(_workout(mobility: [b, a])));
      expect(workout.copyWith(mobilityEntries: const []).mobilityEntries, []);
      expect(workout.copyWith(title: 'Pull').mobilityEntries, [a, b]);
    });
  });

  group('Gesamtdauer', () {
    test('„je Seite“ zählt doppelt', () {
      expect(
        mobilityTotalSeconds([
          _entry('a', seconds: 60, perSide: true),
          _entry('b'),
        ]),
        150,
      );
    });

    test('ganze Minuten, kaufmännisch gerundet, mindestens 1', () {
      int minutes(int seconds) =>
          mobilityTotalMinutes([_entry('a', seconds: seconds)]);

      expect(minutes(5), 1);
      expect(minutes(89), 1);
      expect(minutes(90), 2);
      expect(
        mobilityTotalMinutes([
          for (var i = 0; i < 6; i++) _entry('$i', seconds: 70),
        ]),
        7,
      );
    });

    test('Dauer wird auf 5 bis 1.800 s begrenzt', () {
      expect(clampMobilityDuration(-10), 5);
      expect(clampMobilityDuration(45), 45);
      expect(clampMobilityDuration(1815), 1800);
    });
  });

  group('validateWorkout', () {
    Map<String, String> errors(List<MobilityEntry> entries) {
      try {
        validateWorkout(_workout(mobility: entries));
        return const {};
      } on WorkoutValidationException catch (error) {
        return error.fields;
      }
    }

    test('nimmt gültige Einträge an, auch dieselbe Übung zweimal', () {
      final first = _entry('a', seconds: 5);
      final second = MobilityEntry(
        mobilityEntryId: 'b',
        mobilityExerciseId: first.mobilityExerciseId,
        durationSeconds: 1800,
        perSide: true,
      );

      expect(errors([first, second]), isEmpty);
    });

    test('lehnt Dauer außerhalb von 5 bis 1.800 s ab', () {
      expect(
        errors([_entry('a', seconds: 3), _entry('b', seconds: 1801)]).keys,
        [
          'mobilityEntries[0].durationSeconds',
          'mobilityEntries[1].durationSeconds',
        ],
      );
    });

    test('lehnt mehr als 50 Einträge und doppelte IDs ab', () {
      expect(
        errors([for (var i = 0; i < 51; i++) _entry('$i')]).keys,
        contains('mobilityEntries'),
      );
      expect(
        errors([_entry('a'), _entry('a')]).keys,
        contains('mobilityEntries[1].mobilityEntryId'),
      );
    });
  });

  group('Kennzahlen ohne Mobilitätseinträge', () {
    final mobility = [
      _entry('a', seconds: 60, perSide: true),
      _entry('b'),
      _entry('c', seconds: 90),
    ];

    test('Muskelvolumen bleibt gleich', () {
      MuscleVolume volume(Workout workout) => MuscleVolume.fromWorkouts(
        [workout],
        {'bench': _bench},
        fromUtc: DateTime.utc(2026, 11, 24),
        toUtc: DateTime.utc(2026, 12, 1),
      );

      final without = volume(_workout());
      final withMobility = volume(_workout(mobility: mobility));

      for (final muscle in Muscle.values) {
        expect(withMobility.setsFor(muscle), without.setsFor(muscle));
      }
      expect(withMobility.setsFor(Muscle.chest), 2);
      expect(
        withMobility.exercisesWithoutMuscles,
        without.exercisesWithoutMuscles,
      );
    });

    test('Volumen, Satzanzahl und Wiederholungen bleiben gleich', () {
      TrainingSummary summary(Workout workout) => summarizeTraining(
        workout,
        history: [workout],
        checkIns: const [],
        catalog: [_bench],
      );

      final without = summary(_workout());
      final withMobility = summary(_workout(mobility: mobility));

      expect(withMobility.volumeKg, without.volumeKg);
      expect(withMobility.volumeKg, 1200);
      expect(withMobility.setCount, without.setCount);
      expect(withMobility.totalRepetitions, without.totalRepetitions);
      expect(withMobility.duration, without.duration);
    });
  });
}
