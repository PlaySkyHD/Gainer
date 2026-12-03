import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/workout_block_card.dart';
import 'package:gainer_mobile/ui/features/training/workout_screen.dart';

import 'training_test_support.dart';
import 'workout_flow_test_support.dart';

/// Übung mit [sets] Sätzen; die ersten [done] sind mit 95 kg × 8 erfasst.
WorkoutBlock _block(
  String name, {
  required int sets,
  int done = 0,
  String? supersetId,
}) => WorkoutBlock(
  workoutExerciseId: 'block-$name',
  sourceExerciseId: 'source-$name',
  exerciseNameSnapshot: name,
  exerciseTypeSnapshot: ExerciseKind.strength,
  supersetId: supersetId,
  sets: [
    for (var i = 0; i < sets; i++)
      i < done
          ? LoggedSet(setId: '$name-$i', weightKg: 95, repetitions: 8)
          : LoggedSet(setId: '$name-$i'),
  ],
);

Finder _collapsed(String name) =>
    find.byKey(ValueKey('workout-block-collapsed-block-$name'));

/// Zahlenfeld [field] (0 = Kg, 1 = Wdh.) im Satz [set] der Übung [name].
Finder _fieldOf(String name, int set, int field) => find
    .descendant(
      of: find.byKey(ValueKey('$name-$set')),
      matching: find.byType(CupertinoTextField),
    )
    .at(field);

bool _focused(WidgetTester tester, Finder field) => tester
    .state<EditableTextState>(
      find.descendant(of: field, matching: find.byType(EditableText)),
    )
    .widget
    .focusNode
    .hasFocus;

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

  Future<String> open(WidgetTester tester, List<WorkoutBlock> blocks) async {
    final id = await startActiveWorkout(
      tester,
      harness,
      active,
      blocks: blocks,
    );
    await pumpWorkoutFromHost(tester, harness, active, id);
    return id;
  }

  Future<void> type(WidgetTester tester, Finder field, String text) async {
    await tester.ensureVisible(field);
    await tester.tap(field);
    await settle(tester);
    await tester.enterText(field, text);
    await settle(tester);
  }

  double listOffset(WidgetTester tester) => tester
      .state<ScrollableState>(
        find
            .descendant(
              of: find.byType(WorkoutScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      )
      .position
      .pixels;

  Future<void> scrollToTop(WidgetTester tester) async {
    await tester.drag(
      find.byType(ListView),
      const Offset(0, 3000),
      warnIfMissed: false,
    );
    await settle(tester);
  }

  testWidgets(
    'erledigte Übung bleibt beim letzten Satz offen und klappt erst zu, '
    'wenn in einer anderen gearbeitet wird',
    (tester) async {
      await open(tester, [
        _block('Kniebeuge', sets: 2, done: 1),
        _block('Rudern', sets: 2),
      ]);

      // Letzter Satz der Kniebeuge: Wdh. fehlt noch.
      await type(tester, _fieldOf('Kniebeuge', 1, 0), '95');
      await type(tester, _fieldOf('Kniebeuge', 1, 1), '8');
      expect(_collapsed('Kniebeuge'), findsNothing);
      expect(find.byKey(const ValueKey('Kniebeuge-1')), findsOneWidget);

      await type(tester, _fieldOf('Rudern', 0, 0), '60');

      expect(_collapsed('Kniebeuge'), findsOneWidget);
      expect(find.byKey(const ValueKey('Kniebeuge-0')), findsNothing);
      expect(_collapsed('Rudern'), findsNothing);
      await finishConfirmation(tester);
    },
  );

  testWidgets(
    'zugeklappte Zeile zeigt Haken, Name, Satzzahl und Werte und sagt sie an',
    (tester) async {
      await open(tester, [
        _block('Kniebeuge', sets: 3, done: 3),
        _block('Rudern', sets: 2),
      ]);

      expect(_collapsed('Kniebeuge'), findsOneWidget);
      expect(
        find.descendant(
          of: _collapsed('Kniebeuge'),
          matching: find.text('95 kg × 8, 8, 8 · 3/3 Sätze'),
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          'Kniebeuge, erledigt, 3 von 3 Sätzen, 95 kg × 8, 8, 8',
        ),
        findsOneWidget,
      );

      await tester.tap(_collapsed('Kniebeuge'));
      await settle(tester);
      expect(_collapsed('Kniebeuge'), findsNothing);
      expect(find.byKey(const ValueKey('Kniebeuge-2')), findsOneWidget);
    },
  );

  testWidgets('zugeklappte Zeile bricht bei Textgröße 2 nicht im Wort um', (
    tester,
  ) async {
    final id = await startActiveWorkout(
      tester,
      harness,
      active,
      blocks: [_block('Dips', sets: 3, done: 3), _block('Rudern', sets: 2)],
    );
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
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

    expect(tester.takeException(), isNull);
    final name = find.descendant(
      of: _collapsed('Dips'),
      matching: find.text('Dips'),
    );
    // Eine Zeile: Werte und Satzzahl stehen unter dem Namen.
    final style = tester.widget<Text>(name).style!;
    expect(tester.getSize(name).height, lessThan(style.fontSize! * 2 * 1.5));
    expect(
      find.descendant(
        of: _collapsed('Dips'),
        matching: find.text('95 kg × 8, 8, 8 · 3/3 Sätze'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('bei 1,25 stehen Werte und Satzzahl unter dem Namen', (
    tester,
  ) async {
    final id = await startActiveWorkout(
      tester,
      harness,
      active,
      blocks: [
        _block('Kurzhantel-Bankdrücken', sets: 3, done: 3),
        _block('Rudern', sets: 2),
      ],
    );
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      trainingTestApp(
        textScale: 1.25,
        home: WorkoutScreen(
          repository: harness.repository,
          activeWorkout: active,
          workoutId: id,
        ),
      ),
    );
    await settle(tester);

    expect(tester.takeException(), isNull);
    expect(
      find.descendant(
        of: _collapsed('Kurzhantel-Bankdrücken'),
        matching: find.text('95 kg × 8, 8, 8 · 3/3 Sätze'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('beendetes Training klappt nichts zu', (tester) async {
    final workout = await tester.runAsync(
      () => harness.seedWorkout(
        title: 'Push',
        start: DateTime.utc(2026, 10, 10, 8),
        end: DateTime.utc(2026, 10, 10, 9),
        blocks: [_block('Kniebeuge', sets: 2, done: 2)],
      ),
    );
    await tester.runAsync(active.load);
    await pumpWorkoutFromHost(tester, harness, active, workout!.workoutId);

    expect(_collapsed('Kniebeuge'), findsNothing);
    expect(find.byKey(const ValueKey('Kniebeuge-1')), findsOneWidget);
  });

  testWidgets('Haken öffnet den letzten Satz wieder, mit 500-ms-Schutz', (
    tester,
  ) async {
    await tester.runAsync(
      () => harness.seedWorkout(
        title: 'Beine',
        start: DateTime.utc(2026, 10, 10, 8),
        end: DateTime.utc(2026, 10, 10, 9),
        blocks: [
          WorkoutBlock(
            workoutExerciseId: 'old-squat',
            sourceExerciseId: 'source-Kniebeuge',
            exerciseNameSnapshot: 'Kniebeuge',
            exerciseTypeSnapshot: ExerciseKind.strength,
            sets: const [
              LoggedSet(setId: 'old-0', weightKg: 100, repetitions: 8),
            ],
          ),
        ],
      ),
    );
    await open(tester, [
      _block('Kniebeuge', sets: 1),
      _block('Rudern', sets: 1),
    ]);

    await tester.tap(labelled('Satz 1, Vorwert übernehmen').first);
    await settle(tester);
    // Der letzte Haken klappt die Übung nicht unter dem Finger zu.
    expect(_collapsed('Kniebeuge'), findsNothing);
    harness.now = harness.now.add(const Duration(milliseconds: 300));
    await tester.tap(labelled('Satz 1, erfasst, wieder öffnen'));
    await settle(tester);
    expect(labelled('Satz 1, erfasst, wieder öffnen'), findsOneWidget);

    harness.now = harness.now.add(const Duration(milliseconds: 400));
    await tester.tap(labelled('Satz 1, erfasst, wieder öffnen'));
    await settle(tester);
    expect(labelled('Satz 1, Vorwert übernehmen'), findsOneWidget);
    expect(_collapsed('Kniebeuge'), findsNothing);
    await finishConfirmation(tester);
  });

  testWidgets('„Weiter“ und „Zurück“ springen über eine zugeklappte Übung', (
    tester,
  ) async {
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await open(tester, [
      _block('Kniebeuge', sets: 1),
      _block('Bankdrücken', sets: 2, done: 2),
      _block('Rudern', sets: 1),
    ]);
    expect(_collapsed('Bankdrücken'), findsOneWidget);

    await tester.tap(_fieldOf('Kniebeuge', 0, 1));
    await settle(tester);
    await tester.tap(labelled('Weiter'));
    await settle(tester);
    expect(_focused(tester, _fieldOf('Rudern', 0, 0)), isTrue);

    await tester.tap(labelled('Zurück'));
    await settle(tester);
    expect(_focused(tester, _fieldOf('Kniebeuge', 0, 1)), isTrue);
  });

  testWidgets('Satz hinzufügen in einer zugeklappten Übung hält sie offen', (
    tester,
  ) async {
    await open(tester, [
      _block('Bankdrücken', sets: 2, done: 2),
      _block('Rudern', sets: 2),
    ]);

    await tester.tap(_collapsed('Bankdrücken'));
    await settle(tester);
    await tester.tap(find.text('Satz hinzufügen').first);
    await settle(tester);
    expect(find.byKey(const ValueKey('Bankdrücken-1')), findsOneWidget);
    expect(_collapsed('Bankdrücken'), findsNothing);

    // Die neue Zeile ist offen; Arbeit in einer anderen Übung klappt
    // die unvollständige Übung nicht zu.
    await type(tester, _fieldOf('Rudern', 0, 0), '60');
    expect(_collapsed('Bankdrücken'), findsNothing);
    expect(find.byKey(const ValueKey('Bankdrücken-1')), findsOneWidget);
    await finishConfirmation(tester);
  });

  testWidgets('Zuklappen darüber hält die bearbeitete Übung an ihrer Stelle', (
    tester,
  ) async {
    await open(tester, [
      _block('Kniebeuge', sets: 4, done: 3),
      _block('Rudern', sets: 4),
      _block('Dips', sets: 4),
    ]);
    await type(tester, _fieldOf('Kniebeuge', 3, 0), '95');
    await type(tester, _fieldOf('Kniebeuge', 3, 1), '8');
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(tester);
    expect(_collapsed('Kniebeuge'), findsNothing);

    // Rudern nach oben holen, dann in Dips darunter einen Satz hinzufügen.
    // Ohne Ausgleich rutschte Dips unter dem Finger um die Höhe der
    // zugeklappten Kniebeuge nach oben.
    await tester.drag(
      find.byType(ListView),
      const Offset(0, -420),
      warnIfMissed: false,
    );
    await settle(tester);
    expect(listOffset(tester), greaterThan(300));
    final dips = find.text('Dips');
    final before = tester.getTopLeft(dips).dy;

    await tester.tap(
      find.descendant(
        of: find.ancestor(of: dips, matching: find.byType(WorkoutBlockCard)),
        matching: find.text('Satz hinzufügen'),
      ),
    );
    await settle(tester);

    expect(find.byKey(const ValueKey('Dips-0')), findsOneWidget);
    expect(tester.getTopLeft(dips).dy, moreOrLessEquals(before, epsilon: 1));
    await scrollToTop(tester);
    expect(_collapsed('Kniebeuge'), findsOneWidget);
  });

  testWidgets(
    'klappt eine Übung mit Fokus im Feld zu, gibt sie den Fokus ab und '
    'speichert den getippten Wert',
    (tester) async {
      final id = await open(tester, [
        _block('Kniebeuge', sets: 2, done: 1),
        _block('Rudern', sets: 2),
      ]);
      await type(tester, _fieldOf('Kniebeuge', 1, 0), '95');
      await type(tester, _fieldOf('Kniebeuge', 1, 1), '8');
      // Halb getippt: „97,“ ist noch kein Wert und wird erst beim Verlassen
      // des Feldes übernommen. Der Fokus bleibt im Feld, denn ein Tipp
      // daneben nimmt ihn unter iOS nicht weg.
      await type(tester, _fieldOf('Kniebeuge', 1, 0), '97,');
      expect(find.byType(GainerNumericAccessoryBar), findsOneWidget);

      final rudern = find.ancestor(
        of: find.text('Rudern'),
        matching: find.byType(WorkoutBlockCard),
      );
      await tester.ensureVisible(rudern);
      await tester.tap(
        find.descendant(of: rudern, matching: find.text('Satz hinzufügen')),
      );
      await settle(tester);

      expect(_collapsed('Kniebeuge'), findsOneWidget);
      expect(find.byType(GainerNumericAccessoryBar), findsNothing);
      final stored = (await storedWorkout(tester, harness, id))!;
      expect(stored.exercises.first.sets[1].weightKg, 97);
      expect(stored.exercises.last.sets, hasLength(3));
      await finishConfirmation(tester);
    },
  );

  group('Wiederöffnen', () {
    Future<void> minimizeAndReopen(WidgetTester tester) async {
      await tester.tap(labelled('Minimieren'));
      await settle(tester);
      expect(find.byType(WorkoutScreen), findsNothing);
      await tester.tap(find.text('Öffnen'));
      await settle(tester);
    }

    testWidgets(
      'klappt die zuletzt bearbeitete erledigte Übung zu und zeigt die '
      'erste offene',
      (tester) async {
        await open(tester, [
          _block('Kniebeuge', sets: 5, done: 4),
          _block('Rudern', sets: 5),
          _block('Dips', sets: 5),
          _block('Curls', sets: 5),
        ]);
        await type(tester, _fieldOf('Kniebeuge', 4, 0), '95');
        await type(tester, _fieldOf('Kniebeuge', 4, 1), '8');
        FocusManager.instance.primaryFocus?.unfocus();
        await settle(tester);
        expect(_collapsed('Kniebeuge'), findsNothing);

        await minimizeAndReopen(tester);

        expect(_collapsed('Kniebeuge'), findsOneWidget);
        expect(find.text('Rudern').hitTestable(), findsOneWidget);
        expect(tester.getTopLeft(find.text('Rudern')).dy, lessThan(300));
        await finishConfirmation(tester);
      },
    );

    testWidgets('ohne neues Zuklappen steht die Liste an derselben Stelle', (
      tester,
    ) async {
      await open(tester, [
        _block('Kniebeuge', sets: 3, done: 3),
        _block('Rudern', sets: 5),
        _block('Dips', sets: 5),
        _block('Curls', sets: 5),
      ]);
      expect(_collapsed('Kniebeuge'), findsOneWidget);
      await tester.drag(
        find.byType(ListView),
        const Offset(0, -700),
        warnIfMissed: false,
      );
      await settle(tester);
      final before = listOffset(tester);
      expect(before, greaterThan(300));

      await minimizeAndReopen(tester);

      expect(listOffset(tester), moreOrLessEquals(before, epsilon: 1));
      await scrollToTop(tester);
      expect(_collapsed('Kniebeuge'), findsOneWidget);
    });
  });
}
