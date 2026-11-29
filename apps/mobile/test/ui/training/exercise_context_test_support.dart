import 'package:gainer_mobile/domain/models/training/exercise_catalog_model.dart';
import 'package:gainer_mobile/domain/models/training/muscles.dart';
import 'package:gainer_mobile/domain/models/training/training_plan_model.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';

import 'training_test_support.dart';

/// Heute in den Kontext-Tests (Mittwoch).
final contextNow = DateTime.utc(2026, 11, 25, 9);

typedef ContextScenario = ({
  CatalogExercise pulldown,
  CatalogExercise pullup,
  CatalogExercise curl,
});

Future<CatalogExercise> _exercise(
  TrainingHarness harness,
  String name,
  List<Muscle> primary,
  List<Muscle> secondary,
  String equipment,
) => harness.repository.createCustomExercise(
  CatalogExercise(
    id: harness.repository.newId(),
    name: name,
    exerciseType: ExerciseKind.strength,
    equipment: equipment,
    primaryMuscles: primary,
    secondaryMuscles: secondary,
    isBase: false,
  ),
);

/// Latzug stagniert seit fünf Einheiten bei 60 kg × 10 und hat in der zweiten
/// Hälfte der 3 Monate weniger Sätze (4 statt 2 je Einheit). Klimmzug und
/// Curls stehen nur im Katalog; Latzug steht im Plan „Zug“.
Future<ContextScenario> seedContextScenario(TrainingHarness harness) async {
  harness.now = contextNow;
  final pulldown = await _exercise(
    harness,
    'Latzug',
    [Muscle.lats],
    [Muscle.biceps],
    'Kabelzug',
  );
  final pullup = await _exercise(
    harness,
    'Klimmzug',
    [Muscle.lats],
    [Muscle.biceps],
    'Klimmzugstange',
  );
  final curl = await _exercise(
    harness,
    'Curls',
    [Muscle.biceps],
    const [],
    'Kurzhantel',
  );
  await harness.repository.createPlan(
    TrainingPlanModel(
      planId: harness.repository.newId(),
      name: 'Zug',
      previousValueSource: PreviousValueSource.exercise,
      entries: [
        PlanEntry(
          entryId: harness.repository.newId(),
          exerciseId: pulldown.id,
          warmupSets: 1,
          workingSets: 3,
        ),
      ],
    ),
  );
  for (final (index, (daysAgo, sets)) in const [
    (70, 4),
    (60, 4),
    (50, 4),
    (30, 2),
    (20, 2),
    (10, 2),
  ].indexed) {
    final start = contextNow
        .subtract(Duration(days: daysAgo))
        .add(const Duration(hours: 8));
    await harness.seedWorkout(
      title: 'Rücken',
      start: start,
      end: start.add(const Duration(hours: 1)),
      blocks: [
        WorkoutBlock(
          workoutExerciseId: 'ctx-$index',
          sourceExerciseId: pulldown.id,
          exerciseNameSnapshot: pulldown.name,
          exerciseTypeSnapshot: ExerciseKind.strength,
          sets: [
            for (var set = 0; set < sets; set++)
              LoggedSet(
                setId: 'ctx-$index-$set',
                weightKg: 60,
                repetitions: 10,
              ),
          ],
        ),
      ],
    );
  }
  harness.now = contextNow;
  return (pulldown: pulldown, pullup: pullup, curl: curl);
}
