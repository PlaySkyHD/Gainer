import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/training/training_preferences.dart';
import 'package:gainer_mobile/domain/models/training/exercise_catalog_model.dart';
import 'package:gainer_mobile/domain/models/training/warmup.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/exercise_editor_screen.dart';
import 'package:gainer_mobile/ui/features/training/workout_screen.dart';

import 'exercise_catalog_test_support.dart';
import 'training_plans_test_support.dart';
import 'training_test_support.dart';
import 'workout_flow_test_support.dart';

Future<TrainingPreferenceValues> _stored(
  WidgetTester tester,
  TrainingPreferences preferences,
) async => (await tester.runAsync(preferences.read))!;

Future<void> _show(WidgetTester tester, Finder finder) =>
    scrollIntoView(tester, finder);

Future<TrainingPreferences> _openSheet(WidgetTester tester) async {
  usePhoneSize(tester);
  final harness = await tester.runAsync(TrainingHarness.create);
  if (harness == null) throw StateError('Harness nicht erstellt.');
  addTearDown(() => tester.runAsync(harness.dispose));
  final active = ActiveWorkoutController(harness.repository);
  addTearDown(active.dispose);
  final workout = await tester.runAsync(
    () => harness.seedWorkout(
      title: 'Push',
      start: DateTime.utc(2026, 10, 17, 8),
      blocks: const [],
    ),
  );
  await tester.runAsync(active.load);
  await tester.pumpWidget(
    trainingTestApp(
      home: WorkoutScreen(
        repository: harness.repository,
        activeWorkout: active,
        workoutId: workout!.workoutId,
      ),
    ),
  );
  await settle(tester);
  await tester.tap(labelled('Weitere Aktionen'));
  await settle(tester);
  await tester.tap(find.text('Aufwärmhinweis'));
  await settle(tester);
  return harness.repository.preferences;
}

void main() {
  testWidgets('Einstellungs-Sheet im Trainingsmenü: Schalter, Stufen ändern, '
      'ungültige Eingaben verwerfen, bis fünf hinzufügen, alle löschen und '
      'ausschalten', (tester) async {
    final preferences = await _openSheet(tester);
    final percent0 = find.byKey(const ValueKey('warmup-percent-0'));
    final reps0 = find.byKey(const ValueKey('warmup-reps-0'));
    final addStep = find.byKey(const ValueKey('warmup-add-step'));
    final delete0 = find.byKey(const ValueKey('warmup-delete-0'));

    await tester.tap(find.byKey(const ValueKey('warmup-show-repetitions')));
    await settle(tester);
    expect((await _stored(tester, preferences)).warmup.showRepetitions, isTrue);

    // Ungültige Eingaben behalten den letzten gültigen Wert.
    await tester.enterText(percent0, '0');
    await tester.enterText(reps0, '99');
    await settle(tester);
    expect(
      (await _stored(tester, preferences)).warmup.steps.first,
      const WarmupStep(percent: 50),
    );

    await tester.enterText(percent0, '40');
    await tester.enterText(reps0, '10');
    await settle(tester);
    expect((await _stored(tester, preferences)).warmup.steps, const [
      WarmupStep(percent: 40, repetitions: 10),
      WarmupStep(percent: 80),
    ]);

    for (var i = 0; i < 3; i++) {
      await tester.tap(addStep);
      await settle(tester);
    }
    var steps = (await _stored(tester, preferences)).warmup.steps;
    expect([for (final s in steps) s.percent], [40, 80, 90, 100, 100]);
    expect(addStep, findsNothing);

    await tester.tap(delete0);
    await settle(tester);
    steps = (await _stored(tester, preferences)).warmup.steps;
    expect([for (final s in steps) s.percent], [80, 90, 100, 100]);
    expect(addStep, findsOneWidget);

    for (var i = 0; i < 4; i++) {
      await tester.tap(delete0);
      await settle(tester);
    }
    expect((await _stored(tester, preferences)).warmup.steps, isEmpty);

    // Ausschalten blendet Stufen und Schalter aus und speichert.
    await tester.tap(addStep);
    await settle(tester);
    expect(percent0, findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('warmup-enabled')));
    await settle(tester);
    expect((await _stored(tester, preferences)).warmup.enabled, isFalse);
    expect(percent0, findsNothing);
    expect(find.text('Wiederholungen anzeigen'), findsNothing);
  });

  group('Abschnitt „Aufwärmen“ im Übungseditor', () {
    Future<(CatalogHarness, CatalogExercise)> openEditor(
      WidgetTester tester, {
      CatalogExercise? exercise,
      bool own = true,
    }) async {
      final harness = await tester.runAsync(CatalogHarness.create);
      if (harness == null) throw StateError('Harness nicht erstellt.');
      addTearDown(() => tester.runAsync(harness.dispose));
      final target = own
          ? (await tester.runAsync(
              () => seedOwnExercise(harness, name: 'Curl'),
            ))!
          : exercise!;
      usePhoneSize(tester);
      await tester.pumpWidget(
        catalogHost(
          buildRoute: (_) => ExerciseEditorScreen(
            repository: harness.repository,
            exercise: target,
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('open-under-test')));
      await settle(tester);
      return (harness, target);
    }

    Future<ExerciseWarmupOverride?> storedOverride(
      WidgetTester tester,
      CatalogHarness harness,
      String id,
    ) async =>
        (await tester.runAsync(harness.repository.preferences.read))!
            .warmupOverrides[id];

    testWidgets('neue Übung hat noch keinen Abschnitt', (tester) async {
      final harness = await tester.runAsync(CatalogHarness.create);
      addTearDown(() => tester.runAsync(harness!.dispose));
      usePhoneSize(tester);
      await tester.pumpWidget(
        catalogHost(
          buildRoute: (_) =>
              ExerciseEditorScreen(repository: harness!.repository),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('open-under-test')));
      await settle(tester);

      expect(find.text('Aufwärmen'), findsNothing);
    });

    testWidgets('Standard ist vorgewählt und speichert nichts; Rundung und '
        'Aus speichern eine Abweichung, Standard entfernt sie; Eigene Stufen '
        'starten mit den globalen und speichern Änderungen', (tester) async {
      final (harness, exercise) = await openEditor(tester);
      await _show(tester, find.byKey(const ValueKey('warmup-rounding')));

      expect(find.text('Standard'), findsOneWidget);
      expect(find.byKey(const ValueKey('warmup-percent-0')), findsNothing);
      expect(await storedOverride(tester, harness, exercise.id), isNull);

      await tester.tap(find.byKey(const ValueKey('warmup-rounding')));
      await settle(tester);
      await tester.tap(find.text('1,25 kg'));
      await settle(tester);
      expect(
        (await storedOverride(tester, harness, exercise.id))!.rounding,
        1.25,
      );

      await tester.tap(find.byKey(const ValueKey('warmup-rounding')));
      await settle(tester);
      await tester.tap(find.text('2,5 kg (Standard)'));
      await settle(tester);
      expect(await storedOverride(tester, harness, exercise.id), isNull);

      await _show(tester, find.text('Aus'));
      await tester.tap(find.text('Aus'));
      await settle(tester);
      expect(
        (await storedOverride(tester, harness, exercise.id))!.enabled,
        isFalse,
      );
      expect(find.byKey(const ValueKey('warmup-rounding')), findsNothing);

      await tester.tap(find.text('Standard'));
      await settle(tester);
      expect(await storedOverride(tester, harness, exercise.id), isNull);

      await tester.tap(find.text('Eigene Stufen'));
      await settle(tester);
      expect(
        (await storedOverride(tester, harness, exercise.id))!.steps,
        defaultWarmupSteps,
      );
      await _show(tester, find.byKey(const ValueKey('warmup-percent-0')));
      await tester.enterText(
        find.byKey(const ValueKey('warmup-percent-0')),
        '60',
      );
      await settle(tester);
      expect(
        (await storedOverride(tester, harness, exercise.id))!.steps,
        const [WarmupStep(percent: 60), WarmupStep(percent: 80)],
      );
    });

    testWidgets('eine Basisübung zeigt den Abschnitt trotz Schreibschutz', (
      tester,
    ) async {
      final (harness, _) = await openEditor(
        tester,
        exercise: baseBench,
        own: false,
      );
      await _show(tester, find.text('Eigene Stufen'));

      await tester.tap(find.text('Aus'));
      await settle(tester);

      expect(find.byKey(const ValueKey('exercise-save')), findsNothing);
      expect(
        (await storedOverride(tester, harness, baseBench.id))!.enabled,
        isFalse,
      );
    });
  });
}
