import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/muscles.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/profile/personal_data_screen.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/exercise_editor_screen.dart';
import 'package:gainer_mobile/ui/features/training/exercise_statistics_screen.dart';
import 'package:gainer_mobile/ui/features/training/workout_block_card.dart';

import 'training_plans_test_support.dart';
import 'training_test_support.dart';
import 'workout_flow_test_support.dart';

WorkoutBlock _block(
  String id,
  String name, {
  List<LoggedSet> sets = const [LoggedSet(setId: 's')],
}) => WorkoutBlock(
  workoutExerciseId: id,
  sourceExerciseId: 'src-$id',
  exerciseNameSnapshot: name,
  exerciseTypeSnapshot: ExerciseKind.strength,
  sets: sets,
);

/// Aktion im geöffneten Bestätigungsdialog, nicht im darunter liegenden Sheet.
Finder _dialogAction(String label) => find.descendant(
  of: find.byType(GainerStackedDialog<bool>),
  matching: find.text(label),
);

void main() {
  late TrainingHarness harness;
  late ActiveWorkoutController active;

  setUp(() async {
    harness = await TrainingHarness.create(personalData: true);
    active = ActiveWorkoutController(harness.repository);
  });

  tearDown(() async {
    active.dispose();
    await harness.dispose();
  });

  Future<void> openBlockMenu(WidgetTester tester, String exerciseName) async {
    final card = find.ancestor(
      of: find.text(exerciseName),
      matching: find.byType(WorkoutBlockCard),
    );
    await tester.tap(
      find.descendant(of: card.first, matching: labelled('Übungsmenü')),
    );
    await settle(tester);
  }

  testWidgets('die Gewichtseinheit verweist auf „Persönliche Daten“', (
    tester,
  ) async {
    final id = await startActiveWorkout(
      tester,
      harness,
      active,
      blocks: [_block('bench', 'Bankdrücken')],
    );
    await pumpWorkoutFromHost(tester, harness, active, id);

    await openBlockMenu(tester, 'Bankdrücken');
    expect(find.text('Unter „Persönliche Daten“ ändern'), findsOneWidget);
    await tester.tap(find.text('Gewichtseinheit: kg'));
    await settle(tester);

    expect(find.byType(PersonalDataScreen), findsOneWidget);
  });

  testWidgets('ohne „Persönliche Daten“ fehlt die Gewichtseinheit, ohne '
      'bekannte Übung „Übung bearbeiten“', (tester) async {
    active.dispose();
    await tester.runAsync(harness.dispose);
    harness = (await tester.runAsync(TrainingHarness.create))!;
    active = ActiveWorkoutController(harness.repository);
    final id = await startActiveWorkout(
      tester,
      harness,
      active,
      blocks: [_block('bench', 'Bankdrücken')],
    );
    await pumpWorkoutFromHost(tester, harness, active, id);

    await openBlockMenu(tester, 'Bankdrücken');

    expect(find.textContaining('Gewichtseinheit'), findsNothing);
    expect(find.text('Übung bearbeiten'), findsNothing);
    expect(find.text('Übung anzeigen'), findsNothing);
  });

  testWidgets('Persönliche Rekorde im Übungsmenü öffnen die Rekorde', (
    tester,
  ) async {
    final id = await startActiveWorkout(
      tester,
      harness,
      active,
      blocks: [_block('bench', 'Bankdrücken')],
    );
    await pumpWorkoutFromHost(tester, harness, active, id);

    await openBlockMenu(tester, 'Bankdrücken');
    await tester.tap(find.text('Persönliche Rekorde'));
    await settle(tester);

    final screen = tester.widget<ExerciseStatisticsScreen>(
      find.byType(ExerciseStatisticsScreen),
    );
    expect(screen.initialTab, ExerciseStatisticsTab.records);
  });

  testWidgets('„+ Übung hinzufügen“ hängt eine Einzelübung an, ohne '
      'archivierte, und die Superset-Auswahl zwei benachbarte Blöcke mit A '
      'und B', (tester) async {
    await tester.runAsync(() async {
      await seedExercise(harness, name: 'Altübung', archived: true);
      await seedExercise(harness, name: 'Kniebeuge');
      await seedExercise(
        harness,
        name: 'Bizeps Curl',
        primaryMuscles: const [Muscle.biceps],
      );
      await seedExercise(
        harness,
        name: 'Trizeps Drücken',
        primaryMuscles: const [Muscle.biceps],
      );
    });
    final id = await startActiveWorkout(
      tester,
      harness,
      active,
      blocks: [_block('bench', 'Bankdrücken')],
    );
    await pumpWorkoutFromHost(tester, harness, active, id);

    await tester.tap(find.text('Übung hinzufügen'));
    await settle(tester);
    await searchPicker(tester, 'Alt');
    expect(pickerRow('Altübung'), findsNothing);
    await searchPicker(tester, 'Kniebeuge');
    await tester.tap(pickerRow('Kniebeuge'));
    await settle(tester);

    var blocks = (await storedWorkout(tester, harness, id))!.exercises;
    final added = blocks.last;
    expect(added.exerciseNameSnapshot, 'Kniebeuge');
    expect(added.supersetId, isNull);
    expect(added.sets, hasLength(1));
    expect(added.sets.single.setType, SetType.normal);
    expect(added.sets.single.weightKg, isNull);

    await tester.tap(find.text('Übung hinzufügen'));
    await settle(tester);
    await tester.tap(find.text('Superset'));
    await settle(tester);
    await searchPicker(tester, 'curl');
    await tester.tap(pickerRow('Bizeps Curl'));
    await settle(tester);
    await searchPicker(tester, 'trizeps');
    await tester.tap(pickerRow('Trizeps Drücken'));
    await settle(tester);
    await tester.tap(find.text('Als Superset hinzufügen'));
    await settle(tester);

    blocks = (await storedWorkout(tester, harness, id))!.exercises;
    expect(blocks, hasLength(4));
    expect(blocks[2].exerciseNameSnapshot, 'Bizeps Curl');
    expect(blocks[3].exerciseNameSnapshot, 'Trizeps Drücken');
    expect(blocks[2].supersetId, isNotNull);
    expect(blocks[3].supersetId, blocks[2].supersetId);
    expect(find.text('A'), findsOneWidget);
    expect(find.text('B'), findsOneWidget);
  });

  testWidgets('Neuordnen speichert erst mit „Fertig“; Entfernen im Sheet und '
      'Löschen im Blockmenü brauchen Bestätigung', (tester) async {
    final id = await startActiveWorkout(
      tester,
      harness,
      active,
      blocks: [
        _block('bench', 'Bankdrücken'),
        _block('row', 'Rudern'),
        _block('squat', 'Kniebeuge'),
      ],
    );
    await pumpWorkoutFromHost(tester, harness, active, id);

    await tester.tap(labelled('Weitere Aktionen'));
    await settle(tester);
    await tester.tap(find.text('Übungen neu anordnen'));
    await settle(tester);
    await tester.drag(
      labelled('Ziehen zum Umordnen').last,
      const Offset(0, -400),
    );
    await settle(tester);

    expect(
      (await storedWorkout(
        tester,
        harness,
        id,
      ))!.exercises.map((block) => block.exerciseNameSnapshot),
      ['Bankdrücken', 'Rudern', 'Kniebeuge'],
    );

    await tester.tap(labelled('Entfernen Rudern'));
    await settle(tester);
    await tester.tap(_dialogAction('Abbrechen'));
    await settle(tester);
    expect(find.text('Übung entfernen?'), findsNothing);
    expect(labelled('Entfernen Rudern'), findsOneWidget);

    await tester.tap(labelled('Entfernen Rudern'));
    await settle(tester);
    await tester.tap(_dialogAction('Entfernen'));
    await settle(tester);
    await tester.tap(find.text('Fertig'));
    await settle(tester);

    expect(
      (await storedWorkout(
        tester,
        harness,
        id,
      ))!.exercises.map((block) => block.exerciseNameSnapshot),
      ['Kniebeuge', 'Bankdrücken'],
    );

    await openBlockMenu(tester, 'Bankdrücken');
    await tester.tap(find.text('Löschen'));
    await settle(tester);
    await tester.tap(find.text('Abbrechen'));
    await settle(tester);
    expect((await storedWorkout(tester, harness, id))!.exercises, hasLength(2));

    await openBlockMenu(tester, 'Bankdrücken');
    await tester.tap(find.text('Löschen'));
    await settle(tester);
    await tester.tap(find.text('Löschen'));
    await settle(tester);
    expect(
      (await storedWorkout(
        tester,
        harness,
        id,
      ))!.exercises.map((block) => block.exerciseNameSnapshot),
      ['Kniebeuge'],
    );
  });

  testWidgets('Übung bearbeiten öffnet den Übungseditor', (tester) async {
    final exercise = await tester.runAsync(
      () => seedExercise(harness, name: 'Schrägbankdrücken'),
    );
    final id = await startActiveWorkout(
      tester,
      harness,
      active,
      blocks: [
        WorkoutBlock(
          workoutExerciseId: 'incline',
          sourceExerciseId: exercise!.id,
          exerciseNameSnapshot: 'Schrägbankdrücken',
          exerciseTypeSnapshot: ExerciseKind.strength,
          sets: const [LoggedSet(setId: 's')],
        ),
      ],
    );
    await pumpWorkoutFromHost(tester, harness, active, id);

    await openBlockMenu(tester, 'Schrägbankdrücken');
    await tester.tap(find.text('Übung bearbeiten'));
    await settle(tester);

    expect(find.byType(ExerciseEditorScreen), findsOneWidget);
    await scrollIntoView(
      tester,
      find.byKey(const ValueKey('exercise-primary-muscles')),
    );
    expect(
      find.byKey(const ValueKey('exercise-primary-muscles')),
      findsOneWidget,
    );
  });
}
