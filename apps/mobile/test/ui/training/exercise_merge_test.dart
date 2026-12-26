import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/exercise_catalog_model.dart';
import 'package:gainer_mobile/domain/models/training/training_plan_model.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/exercise_merge_sheet.dart';
import 'package:gainer_mobile/ui/features/training/exercise_statistics_view_model.dart';
import 'package:gainer_mobile/ui/features/training/workout_view_model.dart';

import 'exercise_catalog_test_support.dart';
import 'training_plans_test_support.dart';
import 'training_test_support.dart';

const _source = CatalogExercise(
  id: '00000000-0000-4000-8000-0000000000b1',
  name: 'Bankdrücken LH',
  exerciseType: ExerciseKind.strength,
  isBase: false,
);

/// Legt die eigene Quellübung mit Serverstand an, verwendet in einem Training und einem Plan.
Future<void> _seedSource(CatalogHarness harness) async {
  await harness.seedServer('custom-exercise', _source.id, {
    ..._source.toJson(),
    'isArchived': false,
  });
  await seedFinishedWorkout(
    harness,
    exerciseId: _source.id,
    exerciseName: _source.name,
    weightKg: 80,
    repetitions: 8,
  );
  await harness.repository.createPlan(
    TrainingPlanModel(
      planId: harness.repository.newId(),
      name: 'Push',
      previousValueSource: PreviousValueSource.exercise,
      entries: [
        PlanEntry(entryId: harness.repository.newId(), exerciseId: _source.id),
      ],
    ),
  );
}

void main() {
  group('Zusammenführen', () {
    late CatalogHarness harness;

    setUp(() async {
      harness = await CatalogHarness.create();
    });

    tearDown(() => harness.dispose());

    test('Trainings und Pläne zählen danach für das Ziel, die Quelle ist archiviert', () async {
      await _seedSource(harness);

      await harness.repository.mergeExercises(
        sourceExerciseId: _source.id,
        targetExerciseId: 'base-bench',
      );

      final everything = await harness.repository.readExercises(
        includeArchived: true,
      );
      expect(
        everything.singleWhere((item) => item.id == _source.id).isArchived,
        isTrue,
      );
      final diary = await harness.repository.readDiary();
      final block = diary.single.exercises.single;
      expect(block.sourceExerciseId, 'base-bench');
      expect(block.exerciseNameSnapshot, 'Bankdrücken LH');
      final plans = await harness.repository.readPlans();
      expect(plans.single.entries.single.exerciseId, 'base-bench');

      final statistics = ExerciseStatisticsViewModel(
        repository: harness.repository,
        exerciseId: 'base-bench',
      );
      addTearDown(statistics.dispose);
      await statistics.load();
      expect(statistics.sessions, hasLength(1));
    });

    test('ein Zusammenführen mit der Quelle als Ziel wird abgelehnt', () async {
      await _seedSource(harness);

      expect(
        () => harness.repository.mergeExercises(
          sourceExerciseId: _source.id,
          targetExerciseId: _source.id,
        ),
        throwsStateError,
      );
    });
  });

  group('Zusammenführen im laufenden Training (#1208)', () {
    late CatalogHarness harness;
    late ActiveWorkoutController active;
    late WorkoutViewModel model;

    setUp(() async {
      harness = await CatalogHarness.create();
      await _seedSource(harness);
      // Jünger als das Training der Quelle: Es liefert danach die Vorwerte.
      await seedFinishedWorkout(
        harness,
        exerciseId: baseBench.id,
        exerciseName: baseBench.name,
        start: DateTime.utc(2026, 10, 12, 18),
        weightKg: 95,
        repetitions: 5,
      );
      harness.now = DateTime.utc(2026, 10, 17, 9);
      final repository = harness.repository;
      final started = await repository.startEmpty();
      await repository.saveWorkout(
        started.copyWith(
          exercises: [
            WorkoutBlock(
              workoutExerciseId: 'block',
              sourceExerciseId: _source.id,
              exerciseNameSnapshot: _source.name,
              exerciseTypeSnapshot: ExerciseKind.strength,
              sets: const [
                LoggedSet(setId: 's1'),
                LoggedSet(setId: 's2'),
              ],
            ),
          ],
        ),
      );
      active = ActiveWorkoutController(repository);
      await active.load();
      model = WorkoutViewModel(
        repository: repository,
        activeWorkout: active,
        workoutId: started.workoutId,
      );
      await model.load();
    });

    tearDown(() async {
      model.dispose();
      active.dispose();
      await harness.dispose();
    });

    /// Lässt [run] laufen, während der lokale Speicher das Schreiben ablehnt.
    Future<void> whileSavesFail(Future<Object?> Function() run) async {
      await harness.database.customStatement(
        'CREATE TRIGGER block_save BEFORE UPDATE ON local_resources '
        "BEGIN SELECT RAISE(ABORT, 'voll'); END",
      );
      await run();
      await harness.database.customStatement('DROP TRIGGER block_save');
      expect(model.hasUnsavedChanges, isTrue);
    }

    Future<void> merge() async {
      await harness.repository.mergeExercises(
        sourceExerciseId: _source.id,
        targetExerciseId: baseBench.id,
      );
      await model.refreshExercises(_source.id, mergedInto: baseBench.id);
    }

    Future<WorkoutBlock> stored() async =>
        (await harness.repository.readActiveWorkout())!.exercises.single;

    test(
      'der Screen zeigt die Vorwerte des Ziels und speichert dort',
      () async {
        expect(model.previousValues['block']!.first!.weightKg, 80);

        await merge();

        final previous = model.previousValues['block']!.first!;
        expect((previous.weightKg, previous.repetitions), (95, 5));
        expect(active.active!.exercises.single.sourceExerciseId, baseBench.id);

        await model.applyPreviousValues('block', 's1');
        final block = await stored();
        expect(block.sourceExerciseId, baseBench.id);
        expect(block.sets.first.weightKg, 95);
      },
    );

    test('eine ungespeicherte Eingabe zieht auf das Ziel um', () async {
      await whileSavesFail(() => model.applyPreviousValues('block', 's1'));

      await merge();

      expect(model.hasUnsavedChanges, isFalse);
      final block = await stored();
      expect(block.sourceExerciseId, baseBench.id);
      expect(block.sets.first.weightKg, 80);
    });

    test('ein ungespeicherter Übungstausch bleibt beim Bearbeiten der neuen '
        'Übung', () async {
      await whileSavesFail(
        () => model.edit(
          (workout) => workout.copyWith(
            exercises: [
              workout.exercises.single.copyWith(sourceExerciseId: 'other'),
            ],
          ),
        ),
      );

      await model.refreshExercises('other');

      expect((await stored()).sourceExerciseId, 'other');
    });

    test('ein noch nie gespeicherter Block zieht mit um', () async {
      await whileSavesFail(
        () => model.edit(
          (workout) => workout.copyWith(
            exercises: [
              workout.exercises.single.copyWith(workoutExerciseId: 'new'),
            ],
          ),
        ),
      );

      await merge();

      final block = await stored();
      expect(
        (block.workoutExerciseId, block.sourceExerciseId),
        ('new', baseBench.id),
      );
    });

    test(
      'ein Speichern vor der Übernahme schreibt die Quelle nicht zurück',
      () async {
        await harness.repository.mergeExercises(
          sourceExerciseId: _source.id,
          targetExerciseId: baseBench.id,
        );
        await model.applyPreviousValues('block', 's1');
        expect((await stored()).sourceExerciseId, _source.id);

        await model.refreshExercises(_source.id, mergedInto: baseBench.id);

        final block = await stored();
        expect(block.sourceExerciseId, baseBench.id);
        expect(block.sets.first.weightKg, 80);
      },
    );

    test('ein Lesefehler danach schreibt die Quelle nicht zurück', () async {
      await harness.repository.mergeExercises(
        sourceExerciseId: _source.id,
        targetExerciseId: baseBench.id,
      );
      await harness.database.customStatement(
        'ALTER TABLE local_resources RENAME TO hidden_resources',
      );
      await model.refreshExercises(_source.id, mergedInto: baseBench.id);
      await harness.database.customStatement(
        'ALTER TABLE hidden_resources RENAME TO local_resources',
      );

      expect(model.previousValues['block']!.first!.weightKg, 95);
      await model.applyPreviousValues('block', 's1');
      final block = await stored();
      expect(block.sourceExerciseId, baseBench.id);
      expect(block.sets.first.weightKg, 95);
    });
  });

  testWidgets('Bestätigung führt die Zusammenführung aus', (tester) async {
    usePhoneSize(tester);
    final harness = await tester.runAsync(CatalogHarness.create);
    if (harness == null) throw StateError('Harness nicht erstellt.');
    addTearDown(() => tester.runAsync(harness.dispose));
    await tester.runAsync(() => _seedSource(harness));

    String? merged;
    await tester.pumpWidget(
      catalogHost(
        buildRoute: (_) => Builder(
          builder: (context) => CupertinoPageScaffold(
            child: Center(
              child: CupertinoButton(
                key: const ValueKey('merge-under-test'),
                onPressed: () async {
                  merged = await mergeExerciseInto(
                    context,
                    repository: harness.repository,
                    source: _source,
                    target: baseBench,
                  );
                },
                child: const Text('Zusammenführen'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('open-under-test')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('merge-under-test')));
    await settle(tester);

    expect(
      find.text(
        '„Bankdrücken LH“ wird in „Bankdrücken“ zusammengeführt. Trainings und Pläne zählen danach zu „Bankdrücken“, „Bankdrücken LH“ wird archiviert.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Zusammenführen').last);
    await settle(tester);

    expect(merged, baseBench.id);
    final archived = await tester.runAsync(
      () => harness.repository
          .readExercises(includeArchived: true)
          .then((all) => all.singleWhere((item) => item.id == _source.id)),
    );
    expect(archived!.isArchived, isTrue);
  });

  testWidgets('Abbrechen lässt die Quelle unverändert', (tester) async {
    usePhoneSize(tester);
    final harness = await tester.runAsync(CatalogHarness.create);
    if (harness == null) throw StateError('Harness nicht erstellt.');
    addTearDown(() => tester.runAsync(harness.dispose));
    await tester.runAsync(() => _seedSource(harness));

    String? merged;
    await tester.pumpWidget(
      catalogHost(
        buildRoute: (_) => Builder(
          builder: (context) => CupertinoPageScaffold(
            child: Center(
              child: CupertinoButton(
                key: const ValueKey('merge-under-test'),
                onPressed: () async {
                  merged = await mergeExerciseInto(
                    context,
                    repository: harness.repository,
                    source: _source,
                    target: baseBench,
                  );
                },
                child: const Text('Zusammenführen'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('open-under-test')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('merge-under-test')));
    await settle(tester);
    await tester.tap(find.text('Abbrechen').last);
    await settle(tester);

    expect(merged, isNull);
    final source = await tester.runAsync(
      () => harness.repository
          .readExercises(includeArchived: true)
          .then((all) => all.singleWhere((item) => item.id == _source.id)),
    );
    expect(source!.isArchived, isFalse);
  });
}
