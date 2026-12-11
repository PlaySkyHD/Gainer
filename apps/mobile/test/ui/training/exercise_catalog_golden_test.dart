import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/exercise_catalog_model.dart';
import 'package:gainer_mobile/domain/models/training/muscles.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/features/training/exercise_editor_screen.dart';
import 'package:gainer_mobile/ui/features/training/exercise_library_screen.dart';

import 'exercise_catalog_test_support.dart';
import 'training_plans_test_support.dart';
import 'training_test_support.dart';

void main() {
  testWidgets('Übungsliste', (tester) async {
    usePhoneSize(tester);
    final harness = await tester.runAsync(CatalogHarness.create);
    if (harness == null) throw StateError('Harness nicht erstellt.');
    addTearDown(() => tester.runAsync(harness.dispose));
    await tester.runAsync(() async {
      await seedOwnExercise(
        harness,
        name: 'Landmine Press',
        primaryMuscles: const [Muscle.chest, Muscle.frontDelts],
        bodyweightFactor: 0.5,
      );
      await seedOwnExercise(
        harness,
        name: 'Ausfallschritt',
        kind: ExerciseKind.bodyweightOnly,
        primaryMuscles: const [Muscle.quads],
      );
    });
    await tester.pumpWidget(
      trainingTestApp(
        home: ExerciseLibraryScreen(repository: harness.repository),
      ),
    );
    await settle(tester);

    await expectLater(
      find.byType(CupertinoPageScaffold),
      matchesGoldenFile('goldens/exercise_library_light.png'),
    );
  }, tags: ['golden']);

  testWidgets('Übungseditor', (tester) async {
    usePhoneSize(tester);
    final harness = await tester.runAsync(CatalogHarness.create);
    if (harness == null) throw StateError('Harness nicht erstellt.');
    addTearDown(() => tester.runAsync(harness.dispose));
    final exercise = await tester.runAsync(
      () => seedOwnExercise(
        harness,
        name: 'Landmine Press',
        primaryMuscles: const [Muscle.chest],
        notes: 'Einarmig, neutraler Griff',
        bodyweightFactor: 0.5,
        weightFactor: 1.5,
      ),
    );
    await tester.pumpWidget(
      trainingTestApp(
        home: ExerciseEditorScreen(
          repository: harness.repository,
          exercise: exercise,
        ),
      ),
    );
    await settle(tester);

    await expectLater(
      find.byType(CupertinoPageScaffold),
      matchesGoldenFile('goldens/exercise_editor_light.png'),
    );
  }, tags: ['golden']);

  testWidgets('Muskeln im Übungseditor', (tester) async {
    usePhoneSize(tester);
    final harness = await tester.runAsync(CatalogHarness.create);
    if (harness == null) throw StateError('Harness nicht erstellt.');
    addTearDown(() => tester.runAsync(harness.dispose));
    final exercise = await tester.runAsync(
      () => harness.repository.createCustomExercise(
        CatalogExercise(
          id: harness.repository.newId(),
          name: 'Landmine Press',
          exerciseType: ExerciseKind.strength,
          primaryMuscles: const [
            Muscle.chest,
            Muscle.frontDelts,
            Muscle.triceps,
          ],
          secondaryMuscles: const [Muscle.sideDelts],
          isBase: false,
        ),
      ),
    );
    await tester.pumpWidget(
      trainingTestApp(
        home: ExerciseEditorScreen(
          repository: harness.repository,
          exercise: exercise,
        ),
      ),
    );
    await settle(tester);
    // Primär ist voll: Bizeps wird sekundär und der Hinweis erscheint.
    final biceps = find.byKey(const ValueKey('muscle-option-biceps'));
    await scrollIntoView(tester, biceps);
    await tester.tap(biceps);
    await tester.pump();
    // Oberkante der Chips mit den Gruppen „Oberkörper“ und „Rücken“.
    await tester.ensureVisible(
      find.byKey(const ValueKey('exercise-muscle-roles')),
    );
    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, 480),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(CupertinoPageScaffold),
      matchesGoldenFile('goldens/exercise_editor_muscles_light.png'),
    );
  }, tags: ['golden']);
}
