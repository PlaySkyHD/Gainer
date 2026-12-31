import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/workout_screen.dart';

import '../core/real_fonts.dart';
import 'set_outlier_hint_test_support.dart';
import 'training_test_support.dart';
import 'workout_flow_test_support.dart';

const _usual = 'Üblich sind hier 8 Wdh.';

/// Zahlenfeld [field] (0 = Kg, 1 = Wdh.) im Satz [set].
Finder _field(String set, int field) => find
    .descendant(
      of: find.byKey(ValueKey(set)),
      matching: find.byType(CupertinoTextField),
    )
    .at(field);

EditableText _editable(WidgetTester tester, Finder field) => tester.widget(
  find.descendant(of: field, matching: find.byType(EditableText)),
);

void main() {
  setUpAll(loadGainerFonts);

  late TrainingHarness harness;
  late ActiveWorkoutController active;
  late FailingConfirmations source;

  setUp(() async {
    harness = await TrainingHarness.create();
    source = FailingConfirmations(harness);
    active = ActiveWorkoutController(harness.repository)
      ..setConfirmations = source;
    await seedUsualBench(harness);
  });

  tearDown(() async {
    active.dispose();
    await harness.dispose();
  });

  Future<String> open(
    WidgetTester tester, {
    LoggedSet first = const LoggedSet(setId: 'set-0', weightKg: 80),
    double? width,
    double textScale = 1,
  }) async {
    final id = await startActiveWorkout(
      tester,
      harness,
      active,
      blocks: [
        benchWith([first]),
        WorkoutBlock(
          workoutExerciseId: 'row',
          sourceExerciseId: 'row-source',
          exerciseNameSnapshot: 'Rudern',
          exerciseTypeSnapshot: ExerciseKind.strength,
          sets: const [LoggedSet(setId: 'row-0')],
        ),
      ],
    );
    if (width == null) {
      await pumpWorkoutFromHost(tester, harness, active, id);
      return id;
    }
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      trainingTestApp(
        textScale: textScale,
        home: WorkoutScreen(
          repository: harness.repository,
          activeWorkout: active,
          workoutId: id,
        ),
      ),
    );
    await settle(tester);
    return id;
  }

  Future<void> type(WidgetTester tester, Finder field, String text) async {
    await tester.ensureVisible(field);
    await tester.tap(field);
    await settle(tester);
    await tester.enterText(field, text);
    await settle(tester);
  }

  testWidgets('„Korrigieren“ markiert den Wert, der neue lässt den Hinweis '
      'verschwinden', (tester) async {
    await open(tester);
    await type(tester, _field('set-0', 1), '88');
    expect(find.text(_usual), findsNothing);
    await leaveSetField(tester);
    expect(find.text(_usual), findsOneWidget);
    expect(
      [for (final entry in tester.takeAnnouncements()) entry.message],
      contains(
        allOf(
          contains('Satz 1 erfasst'),
          contains('Üblich sind hier 8 Wiederholungen'),
        ),
      ),
    );

    await tester.tap(find.text('Korrigieren'));
    await settle(tester);
    final field = _editable(tester, _field('set-0', 1));
    expect(field.focusNode.hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);
    expect(
      field.controller.selection,
      const TextSelection(baseOffset: 0, extentOffset: 2),
    );

    await tester.enterText(_field('set-0', 1), '8');
    await leaveSetField(tester);
    expect(find.text(_usual), findsNothing);
    await finishConfirmation(tester);
  });

  testWidgets('Tippt der Nutzer schon im auffälligen Feld, markiert '
      '„Korrigieren“ den neuen Wert', (tester) async {
    await open(
      tester,
      first: const LoggedSet(setId: 'set-0', weightKg: 800, repetitions: 88),
    );
    expect(find.text('Üblich sind hier 80 kg und 8 Wdh.'), findsOneWidget);
    await type(tester, _field('set-0', 0), '900');
    await tester.tap(find.text('Korrigieren'));
    await settle(tester);
    final field = _editable(tester, _field('set-0', 0));
    expect(field.focusNode.hasFocus, isTrue);
    expect(
      field.controller.selection,
      const TextSelection(baseOffset: 0, extentOffset: 3),
    );
    await leaveSetField(tester);
    await finishConfirmation(tester);
  });

  testWidgets('Wird das Gewicht erst beim Tippen auffällig, markiert '
      '„Korrigieren“ das Gewicht statt der Wdh.', (tester) async {
    await open(
      tester,
      first: const LoggedSet(setId: 'set-0', weightKg: 80, repetitions: 88),
    );
    await type(tester, _field('set-0', 0), '800');
    await tester.tap(find.text('Korrigieren'));
    await settle(tester);
    final field = _editable(tester, _field('set-0', 0));
    expect(field.focusNode.hasFocus, isTrue);
    expect(
      field.controller.selection,
      const TextSelection(baseOffset: 0, extentOffset: 3),
    );
    await leaveSetField(tester);
    await finishConfirmation(tester);
  });

  testWidgets('Fehler beim Speichern steht am Hinweis, danach geht '
      '„Stimmt so“', (tester) async {
    await open(
      tester,
      first: const LoggedSet(setId: 'set-0', weightKg: 80, repetitions: 88),
    );
    source.fails = true;
    await tester.tap(find.text('Stimmt so'));
    await settle(tester);
    expect(find.textContaining('ließ sich nicht speichern'), findsOneWidget);
    expect(find.text(_usual), findsOneWidget);

    source.fails = false;
    await tester.tap(find.text('Stimmt so'));
    await settle(tester);
    expect(find.text(_usual), findsNothing);
  });

  testWidgets('offener Hinweis hält die Übung offen, nach der Antwort klappt '
      'sie erst bei der nächsten Änderung zu', (tester) async {
    final collapsed = find.byKey(
      const ValueKey('workout-block-collapsed-bench'),
    );
    await open(
      tester,
      first: const LoggedSet(setId: 'set-0', weightKg: 80, repetitions: 88),
    );
    await type(tester, _field('row-0', 0), '60');
    expect(collapsed, findsNothing);

    await tester.ensureVisible(find.text('Stimmt so'));
    await tester.tap(find.text('Stimmt so'));
    await settle(tester);
    expect(find.text(_usual), findsNothing);
    expect(collapsed, findsNothing);
    // Das andere Feld behält Fokus und Tastatur.
    expect(tester.testTextInput.isVisible, isTrue);

    await type(tester, _field('row-0', 0), '65');
    expect(collapsed, findsOneWidget);
    await finishConfirmation(tester);
  });

  testWidgets('Beenden fragt nicht nach dem Hinweis', (tester) async {
    final id = await open(tester);
    await type(tester, _field('set-0', 1), '88');
    await type(tester, _field('row-0', 0), '60');
    await type(tester, _field('row-0', 1), '8');
    await leaveSetField(tester);
    await finishConfirmation(tester);
    expect(find.text(_usual), findsOneWidget);

    await tester.tap(find.text('Beenden'));
    await settle(tester);
    final stored = await storedWorkout(tester, harness, id);
    expect(stored!.isActive, isFalse);
    expect(stored.exercises.first.sets.single.repetitions, 88);
    await finishConfirmation(tester);
  });

  for (final (scale, stacked) in [(1.0, false), (1.25, false), (2.0, true)]) {
    testWidgets('320 pt bei Textgröße $scale ohne Überlauf', (tester) async {
      await open(
        tester,
        first: const LoggedSet(setId: 'set-0', weightKg: 800, repetitions: 88),
        width: 320,
        textScale: scale,
      );
      final correct = find.text('Korrigieren');
      await tester.scrollUntilVisible(
        find.text('Stimmt so'),
        120,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(correct, findsOneWidget);
      final below =
          tester.getTopLeft(find.text('Stimmt so')).dy >
          tester.getBottomLeft(correct).dy;
      expect(below, stacked);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('VoiceOver: Text und Tasten sind eigene Elemente', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await open(
      tester,
      first: const LoggedSet(setId: 'set-0', weightKg: 80, repetitions: 88),
    );
    expect(
      find.bySemanticsLabel('Üblich sind hier 8 Wiederholungen'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Satz 1 korrigieren'), findsOneWidget);
    expect(find.bySemanticsLabel('Satz 1 stimmt so'), findsOneWidget);
    handle.dispose();
  });
}
