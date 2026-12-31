import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/exercise_catalog_model.dart';
import 'package:gainer_mobile/domain/models/training/previous_values.dart';
import 'package:gainer_mobile/domain/models/training/training_import_draft.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';

import '../../ui/training/training_plans_test_support.dart';
import '../../ui/training/training_test_support.dart';

void main() {
  late TrainingHarness harness;

  setUp(() async {
    harness = await TrainingHarness.create(now: DateTime(2026, 12, 31, 18));
  });
  tearDown(() => harness.dispose());

  ImportedSet set(double kg, int reps) => ImportedSet.read(
    type: SetType.normal,
    weight: kg,
    unit: WeightUnit.kg,
    repetitions: reps,
  );

  /// Zwei Pläne mit derselben neuen eigenen Übung und je einem Training; das
  /// jüngere „Pull“ ist 20 kg leichter.
  TrainingImport twoPlans() {
    final own = CatalogExercise(
      id: harness.repository.newId(),
      name: 'Zercher Squat',
      exerciseType: ExerciseKind.strength,
      isBase: false,
    );
    return TrainingImportDraft(
      plans: [
        for (final (id, name) in ['Push', 'Pull'].indexed)
          ImportedPlan(
            id: id,
            name: name,
            time: ImportedWorkoutTime(day: LocalDay(2026, 12, 21 + id)),
            exercises: [
              ImportedExercise(
                nameInImage: 'Zercher',
                exercise: own,
                sets: [set(80 - 20.0 * id, 8), set(77.5 - 20 * id, 7)],
              ),
            ],
          ),
      ],
    ).build(harness.repository.newId, known: const {});
  }

  Future<void> expectNothingSaved() async {
    expect(await harness.repository.readPlans(), isEmpty);
    expect(await harness.repository.readDiary(), isEmpty);
    expect(await harness.repository.readExercises(), isEmpty);
    expect(await harness.store.readOutbox(), isEmpty);
  }

  test('sendet Übungen vor Plänen vor Trainings', () async {
    await harness.repository.importTraining(twoPlans());

    final outbox = await harness.store.readOutbox();
    expect(outbox.map((entry) => entry.aggregateType), [
      'custom-exercise',
      'training-plan',
      'training-plan',
      'workout',
      'workout',
    ]);
  });

  for (final (type, n) in [
    ('custom-exercise', 1),
    ('training-plan', 2),
    ('workout', 2),
  ]) {
    test('scheitert $type Nr. $n, ist nichts gespeichert', () async {
      await harness.database.customStatement('''
        CREATE TRIGGER fail_insert BEFORE INSERT ON local_outbox
        WHEN NEW.aggregate_type = '$type' AND
          (SELECT COUNT(*) FROM local_outbox
            WHERE aggregate_type = '$type') = ${n - 1}
        BEGIN SELECT RAISE(ABORT, 'kaputt'); END''');
      final import = twoPlans();
      await expectLater(
        harness.repository.importTraining(import),
        throwsA(anything),
      );
      await expectNothingSaved();

      await harness.database.customStatement('DROP TRIGGER fail_insert');
      await harness.repository.importTraining(import);
      expect(await harness.repository.readPlans(), hasLength(2));
    });
  }

  test('ein Doppeltipp speichert einmal', () async {
    final import = twoPlans();
    await Future.wait([
      harness.repository.importTraining(import),
      harness.repository.importTraining(import),
    ]);
    expect(await harness.repository.readPlans(), hasLength(2));
    expect(await harness.repository.readDiary(), hasLength(2));
  });

  test('ein laufendes oder künftiges Training wird abgelehnt', () async {
    final import = twoPlans();
    harness.now = DateTime(2026, 12, 21, 12, 30);
    await expectLater(
      harness.repository.importTraining(import),
      throwsStateError,
    );
    await expectNothingSaved();
  });

  test('Bestehendes bleibt; neue Pläne stehen am Ende, und ihr Start zeigt '
      'die Werte als Vorwerte', () async {
    final bench = await seedExercise(harness, name: 'Bankdrücken');
    final own = await seedPlan(
      harness,
      name: 'Push',
      entries: [planEntry(harness, exerciseId: bench.id)],
    );
    await seedFinishedFromPlan(harness, own, DateTime(2026, 12, 1, 12));
    final before = (await harness.repository.readDiary()).single.toJson();
    // Ein laufendes Training stört den Import nicht.
    harness.now = DateTime(2026, 12, 31, 18);
    final running = await seedActiveWorkout(harness, 'Läuft');

    await harness.repository.importTraining(twoPlans());

    final plans = await harness.repository.readPlans();
    expect(plans.map((plan) => plan.name), ['Push', 'Push', 'Pull']);
    expect(plans.first.toJson(), own.toJson());
    final diary = await harness.repository.readDiary();
    expect(diary, hasLength(4));
    expect(
      diary.firstWhere((w) => w.sourcePlanId == own.planId).toJson(),
      before,
    );
    expect(
      diary.firstWhere((w) => w.workoutId == running.workoutId).isActive,
      isTrue,
    );

    await harness.repository.deleteWorkout(running.workoutId);
    // Jeder Plan zeigt sein eigenes Training, auch das ältere.
    for (final (plan, expected) in [
      (plans[1], [(80.0, 8), (77.5, 7)]),
      (plans[2], [(60.0, 8), (57.5, 7)]),
    ]) {
      final started = await harness.repository.startFromPlan(plan.planId);
      final values = previousValuesFor(
        started,
        await harness.repository.readDiary(),
      );
      expect([
        for (final set in values[started.exercises.single.workoutExerciseId]!)
          (set?.weightKg, set?.repetitions),
      ], expected);
      await harness.repository.deleteWorkout(started.workoutId);
    }
  });
}
