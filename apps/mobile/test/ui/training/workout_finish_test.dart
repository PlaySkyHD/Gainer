import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/workout_screen.dart';
import 'package:gainer_mobile/ui/features/training/workout_summary_screen.dart';

import 'training_plans_test_support.dart';
import 'training_test_support.dart';
import 'workout_flow_test_support.dart';

WorkoutBlock _squat(List<LoggedSet> sets) => WorkoutBlock(
  workoutExerciseId: 'squat',
  sourceExerciseId: 'squat-source',
  exerciseNameSnapshot: 'Kniebeuge',
  exerciseTypeSnapshot: ExerciseKind.strength,
  sets: sets,
);

/// Block mit [sets] leeren normalen Sätzen.
WorkoutBlock _untouched(String name, int sets) => WorkoutBlock(
  workoutExerciseId: 'block-$name',
  sourceExerciseId: 'source-$name',
  exerciseNameSnapshot: name,
  exerciseTypeSnapshot: ExerciseKind.strength,
  sets: [for (var i = 0; i < sets; i++) LoggedSet(setId: '$name-$i')],
);

/// Der Fehlwerte-Dialog.
GainerStackedDialog<dynamic> _dialog(WidgetTester tester) =>
    tester.widget(find.byWidgetPredicate((w) => w is GainerStackedDialog))
        as GainerStackedDialog<dynamic>;

/// Nachricht des Fehlwerte-Dialogs: ein kurzer Satz mit der Zahl der
/// offenen Sätze.
String _dialogMessage(WidgetTester tester) => _dialog(tester).message;

/// Vorjahr-Training mit Kniebeuge 100 × 8 und 100 × 7 als Vorwerte.
Future<void> _seedPrevious(WidgetTester tester, TrainingHarness harness) {
  return tester.runAsync(
    () => harness.seedWorkout(
      title: 'Beine A',
      start: DateTime.utc(2026, 10, 10, 8),
      end: DateTime.utc(2026, 10, 10, 9),
      blocks: [
        WorkoutBlock(
          workoutExerciseId: 'old-squat',
          sourceExerciseId: 'squat-source',
          exerciseNameSnapshot: 'Kniebeuge',
          exerciseTypeSnapshot: ExerciseKind.strength,
          sets: const [
            LoggedSet(setId: 'o1', weightKg: 100, repetitions: 8),
            LoggedSet(setId: 'o2', weightKg: 100, repetitions: 7),
          ],
        ),
      ],
    ),
  );
}

void main() {
  late TrainingHarness harness;
  late ActiveWorkoutController active;

  setUp(() async {
    harness = await TrainingHarness.create();
    active = ActiveWorkoutController(harness.repository);
  });

  tearDown(() async {
    active.dispose();
    await harness.dispose();
  });

  Future<void> tapFinish(WidgetTester tester) async {
    await tester.tap(find.text('Beenden'));
    await settle(tester);
  }

  testWidgets('Weitertrainieren lässt das Training aktiv und unverändert, '
      'Ohne Werte beenden lässt die fehlenden Werte leer', (tester) async {
    await _seedPrevious(tester, harness);
    final id = await startActiveWorkout(
      tester,
      harness,
      active,
      blocks: [
        _squat(const [LoggedSet(setId: 's1')]),
      ],
    );
    await pumpWorkoutFromHost(tester, harness, active, id);

    await tapFinish(tester);
    // Die blassen Vorwerte zählen nicht als Werte.
    expect(_dialogMessage(tester), '1 Satz ist noch offen.');
    await tester.tap(find.text('Weitertrainieren'));
    await settle(tester);

    var stored = (await storedWorkout(tester, harness, id))!;
    expect(stored.endedAtUtc, isNull);
    expect(stored.exercises.single.sets.single.weightKg, isNull);
    expect(find.text('Beenden'), findsOneWidget);
    expect(find.byType(WorkoutSummaryScreen), findsNothing);

    await tapFinish(tester);
    await tester.tap(find.text('Ohne Werte beenden'));
    await settle(tester);

    stored = (await storedWorkout(tester, harness, id))!;
    expect(stored.exercises.single.sets.single.weightKg, isNull);
    expect(stored.exercises.single.sets.single.repetitions, isNull);
    expect(stored.endedAtUtc, isNotNull);
    expect(find.byType(WorkoutSummaryScreen), findsOneWidget);
  });

  testWidgets('ohne fehlende Werte gibt es keinen Dialog', (tester) async {
    final id = await startActiveWorkout(
      tester,
      harness,
      active,
      blocks: [
        _squat(const [LoggedSet(setId: 's1', weightKg: 100, repetitions: 5)]),
      ],
    );
    await pumpWorkoutFromHost(tester, harness, active, id);

    await tapFinish(tester);

    expect(
      find.byWidgetPredicate((w) => w is GainerStackedDialog),
      findsNothing,
    );
    expect((await storedWorkout(tester, harness, id))!.endedAtUtc, isNotNull);
    expect(find.byType(WorkoutSummaryScreen), findsOneWidget);
  });

  testWidgets('Dialog mit langen Namen läuft bei Textgröße 2 nicht über', (
    tester,
  ) async {
    final id = await startActiveWorkout(
      tester,
      harness,
      active,
      blocks: [
        for (final name in [
          'Bankdrücken neutraler Griff (Kurzhantel)',
          'Rudern sitzend eng (Kabelzug)',
          'Bulgarische Split-Kniebeuge (Kurzhantel)',
          'Seitheben einarmig am Kabelzug',
          'Wadenheben stehend',
        ])
          _untouched(name, 3),
      ],
    );
    usePhoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        textScale: 2,
        home: WorkoutScreen(
          repository: harness.repository,
          activeWorkout: active,
          workoutId: id,
        ),
      ),
    );
    await settle(tester);

    await tapFinish(tester);

    expect(tester.takeException(), isNull);
    expect(_dialogMessage(tester), '15 Sätze sind noch offen.');
    // Kurz genug, dass alle drei Aktionen ohne Scrollen im Bild sind.
    for (final label in [
      'Mit Vorwerten beenden',
      'Ohne Werte beenden',
      'Weitertrainieren',
    ]) {
      expect(find.text(label).hitTestable(), findsOneWidget, reason: label);
    }
    expect(tester.takeException(), isNull);
  });
}
