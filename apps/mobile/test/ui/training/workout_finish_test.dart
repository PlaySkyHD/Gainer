import 'package:flutter/cupertino.dart';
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

/// Variante des Dialogknopfs mit [label].
GainerPillVariant _variantOf(WidgetTester tester, String label) => tester
    .widget<GainerPillButton>(
      find.ancestor(
        of: find.text(label),
        matching: find.byType(GainerPillButton),
      ),
    )
    .variant;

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

  testWidgets('Beenden mit fehlenden Werten fragt mit drei Aktionen nach', (
    tester,
  ) async {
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

    // Kurze Frage, darunter ein Satz mit der Zahl der offenen Sätze.
    expect(find.text('Training beenden?'), findsOneWidget);
    expect(_dialogMessage(tester), '1 Satz ist noch offen.');
    // Die Aktionen nennen ihre Folge. Keine ist Signal: „Mit Vorwerten
    // beenden“ ist tonal, „Ohne Werte beenden“ destruktiv,
    // „Weitertrainieren“ bricht ab.
    expect(
      _variantOf(tester, 'Mit Vorwerten beenden'),
      GainerPillVariant.tonal,
    );
    expect(
      _variantOf(tester, 'Ohne Werte beenden'),
      GainerPillVariant.destructive,
    );
    expect(_variantOf(tester, 'Weitertrainieren'), GainerPillVariant.plain);
    expect(
      find.descendant(
        of: find.byWidgetPredicate((w) => w is GainerStackedDialog),
        matching: find.byType(GainerSignalSurface),
      ),
      findsNothing,
    );
  });

  testWidgets('„Beenden“ im Kopf ist eine ruhige Kapsel', (tester) async {
    final id = await startActiveWorkout(
      tester,
      harness,
      active,
      blocks: [
        _squat(const [LoggedSet(setId: 's1')]),
      ],
    );
    await pumpWorkoutFromHost(tester, harness, active, id);

    final finish = tester.widget<GainerPillButton>(
      find.widgetWithText(GainerPillButton, 'Beenden'),
    );
    expect(finish.variant, GainerPillVariant.tonal);
    expect(tester.getSize(find.text('Beenden')).height, greaterThan(0));
    final hit = tester.getSize(
      find.ancestor(
        of: find.text('Beenden'),
        matching: find.byType(CupertinoButton),
      ),
    );
    expect(hit.height, greaterThanOrEqualTo(44));
  });

  testWidgets('Mit Vorwerten beenden füllt nur leere Felder und beendet', (
    tester,
  ) async {
    await _seedPrevious(tester, harness);
    final id = await startActiveWorkout(
      tester,
      harness,
      active,
      blocks: [
        _squat(const [
          LoggedSet(setId: 's1', weightKg: 90),
          LoggedSet(setId: 's2'),
        ]),
      ],
    );
    await pumpWorkoutFromHost(tester, harness, active, id);

    await tapFinish(tester);
    await tester.tap(find.text('Mit Vorwerten beenden'));
    await settle(tester);

    final stored = (await storedWorkout(tester, harness, id))!;
    final sets = stored.exercises.single.sets;
    expect(sets[0].weightKg, 90);
    expect(sets[0].repetitions, 8);
    expect(sets[1].weightKg, 100);
    expect(sets[1].repetitions, 7);
    expect(stored.endedAtUtc, isNotNull);
    expect(find.byType(WorkoutSummaryScreen), findsOneWidget);
  });

  testWidgets('Ohne Werte beenden lässt die fehlenden Werte leer', (
    tester,
  ) async {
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
    await tester.tap(find.text('Ohne Werte beenden'));
    await settle(tester);

    final stored = (await storedWorkout(tester, harness, id))!;
    expect(stored.exercises.single.sets.single.weightKg, isNull);
    expect(stored.exercises.single.sets.single.repetitions, isNull);
    expect(stored.endedAtUtc, isNotNull);
    expect(find.byType(WorkoutSummaryScreen), findsOneWidget);
  });

  testWidgets('Weitertrainieren lässt das Training aktiv und unverändert', (
    tester,
  ) async {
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
    await tester.tap(find.text('Weitertrainieren'));
    await settle(tester);

    final stored = (await storedWorkout(tester, harness, id))!;
    expect(stored.endedAtUtc, isNull);
    expect(stored.exercises.single.sets.single.weightKg, isNull);
    expect(find.text('Beenden'), findsOneWidget);
    expect(find.byType(WorkoutSummaryScreen), findsNothing);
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

  testWidgets('Dialog nennt nur die Zahl der offenen Sätze', (tester) async {
    final id = await startActiveWorkout(
      tester,
      harness,
      active,
      blocks: [
        _squat(const [
          LoggedSet(setId: 'w', setType: SetType.warmup),
          LoggedSet(setId: 's1', weightKg: 100, repetitions: 5),
          LoggedSet(setId: 's2', weightKg: 100),
        ]),
        _untouched('Rudern', 3),
      ],
    );
    await pumpWorkoutFromHost(tester, harness, active, id);

    await tapFinish(tester);

    // Aufwärmsatz, Satz 2 der Kniebeuge und die drei Rudersätze.
    expect(find.text('Training beenden?'), findsOneWidget);
    expect(_dialogMessage(tester), '5 Sätze sind noch offen.');
    // Keine Liste je Übung mehr: Der Dialog bleibt kurz.
    expect(find.textContaining('Rudern:'), findsNothing);
    expect(find.text('Mit Vorwerten beenden'), findsOneWidget);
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
