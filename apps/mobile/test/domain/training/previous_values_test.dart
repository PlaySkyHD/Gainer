import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/previous_values.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';

import 'training_fixtures.dart';

// previousValuesFor selbst prüft die gemeinsame Fixture
// (previous_values_fixture_test.dart); hier bleiben Anwenden und Anzeige.
void main() {
  test(
    'applying previous values fills only empty fields and never inserts zero',
    () {
      final training = Workout(
        workoutId: 'now',
        title: 'Push',
        startedAtUtc: DateTime.utc(2026, 10, 17, 18),
        previousValueSource: PreviousValueSource.exercise,
        exercises: [
          block('bench', benchPress, [
            loggedSet('empty'),
            loggedSet('own-weight', kg: 80),
            loggedSet('third'),
          ]),
        ],
      );
      final previous = {
        'bench': [
          loggedSet('p1', kg: 100, reps: 8),
          loggedSet('p2', kg: 105, reps: 6),
          null,
        ],
      };

      final filled = applyPreviousValues(training, previous);
      final sets = filled.exercises.single.sets;

      expect(sets[0].weightKg, 100);
      expect(sets[0].repetitions, 8);
      expect(sets[1].weightKg, 80, reason: 'own value stays');
      expect(sets[1].repetitions, 6);
      expect(sets[2].weightKg, isNull, reason: 'no previous value stays empty');
      expect(sets[2].repetitions, isNull);
    },
  );

  test('„zuletzt …“ wie in der Satzzeile, ohne Vorwert null', () {
    const both = LoggedSet(setId: 'p', weightKg: 82.5, repetitions: 8);
    expect(
      previousSetText(both, ExerciseKind.strength, WeightUnit.kg),
      '82,5 × 8',
    );
    expect(
      previousSetText(both, ExerciseKind.bodyweightOnly, WeightUnit.kg),
      '8 Wdh.',
    );
    expect(
      previousSetText(
        const LoggedSet(setId: 'p', weightKg: 20),
        ExerciseKind.assisted,
        WeightUnit.lbs,
      ),
      '44,09 lbs',
    );
    expect(previousSetText(null, ExerciseKind.strength, WeightUnit.kg), isNull);
    expect(
      previousSetText(
        const LoggedSet(setId: 'p'),
        ExerciseKind.strength,
        WeightUnit.kg,
      ),
      isNull,
    );
  });
}
