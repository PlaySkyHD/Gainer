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

/// Nachricht des Fehlwerte-Dialogs.
String _dialogMessage(WidgetTester tester) {
  final texts = tester
      .widgetList<Text>(find.textContaining('keine vollständigen Werte'))
      .toList();
  expect(texts, hasLength(1));
  return texts.single.data!;
}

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

    expect(find.text('Gewicht oder Wiederholungen fehlen'), findsOneWidget);
    expect(find.text('Ja, Vorwerte verwenden'), findsOneWidget);
    expect(find.text('Trotzdem beenden'), findsOneWidget);
    expect(find.text('Weitertrainieren'), findsOneWidget);
  });

  testWidgets('Vorwerte übernehmen füllt nur leere Felder und beendet', (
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
    await tester.tap(find.text('Ja, Vorwerte verwenden'));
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

  testWidgets('Trotzdem beenden lässt die fehlenden Werte leer', (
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
    await tester.tap(find.text('Trotzdem beenden'));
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

    expect(find.text('Gewicht oder Wiederholungen fehlen'), findsNothing);
    expect((await storedWorkout(tester, harness, id))!.endedAtUtc, isNotNull);
    expect(find.byType(WorkoutSummaryScreen), findsOneWidget);
  });

  testWidgets('Dialog nennt teils und ganz offene Übungen', (tester) async {
    final id = await startActiveWorkout(
      tester,
      harness,
      active,
      blocks: [
        _squat(const [
          LoggedSet(setId: 's1', weightKg: 100, repetitions: 5),
          LoggedSet(setId: 's2', weightKg: 100, repetitions: 5),
          LoggedSet(setId: 's3', weightKg: 100),
        ]),
        _untouched('Rudern', 3),
      ],
    );
    await pumpWorkoutFromHost(tester, harness, active, id);

    await tapFinish(tester);

    expect(
      _dialogMessage(tester),
      '4 Sätze haben noch keine vollständigen Werte:\n'
      'Kniebeuge: Satz 3\n'
      'Rudern: alle 3 Sätze\n'
      '\n'
      'Vorwerte füllen nur leere Felder, eigene Werte bleiben. '
      'Ohne Vorwert bleibt ein Feld leer.',
    );
    // Titel und Aktionen bleiben gleich.
    expect(find.text('Gewicht oder Wiederholungen fehlen'), findsOneWidget);
    expect(find.text('Ja, Vorwerte verwenden'), findsOneWidget);
  });

  testWidgets('Dialog nennt Aufwärmsätze mit W und einen Einzelsatz', (
    tester,
  ) async {
    final id = await startActiveWorkout(
      tester,
      harness,
      active,
      blocks: [
        _squat(const [
          LoggedSet(setId: 'w', setType: SetType.warmup),
          LoggedSet(setId: 's1', weightKg: 100, repetitions: 5),
          LoggedSet(setId: 's2', repetitions: 5),
        ]),
        _untouched('Dips', 1),
      ],
    );
    await pumpWorkoutFromHost(tester, harness, active, id);

    await tapFinish(tester);

    final message = _dialogMessage(tester);
    expect(message, startsWith('3 Sätze haben'));
    expect(message, contains('\nKniebeuge: Satz W, 2\n'));
    expect(message, contains('\nDips: Satz 1\n'));
  });

  testWidgets('Dialog kürzt nach vier Übungen mit „weitere“', (tester) async {
    final id = await startActiveWorkout(
      tester,
      harness,
      active,
      blocks: [
        for (final name in ['A', 'B', 'C', 'D', 'E', 'F']) _untouched(name, 2),
      ],
    );
    await pumpWorkoutFromHost(tester, harness, active, id);

    await tapFinish(tester);

    final message = _dialogMessage(tester);
    expect(message, contains('\nD: alle 2 Sätze\nund 2 weitere Übungen\n'));
    expect(message, isNot(contains('E: alle')));
  });

  testWidgets('Dialog nennt eine einzelne weitere Übung im Singular', (
    tester,
  ) async {
    final id = await startActiveWorkout(
      tester,
      harness,
      active,
      blocks: [
        for (final name in ['A', 'B', 'C', 'D', 'E']) _untouched(name, 1),
      ],
    );
    await pumpWorkoutFromHost(tester, harness, active, id);

    await tapFinish(tester);

    final message = _dialogMessage(tester);
    expect(message, startsWith('5 Sätze haben'));
    expect(message, contains('\nund 1 weitere Übung\n'));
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
    expect(find.text('Weitertrainieren'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Weitertrainieren'),
      120,
      scrollable: find
          .descendant(
            of: find.byWidgetPredicate((w) => w is GainerStackedDialog),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('Weitertrainieren').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
