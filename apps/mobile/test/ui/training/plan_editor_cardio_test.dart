import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/training/cardio_block.dart';
import 'package:gainer_mobile/domain/models/training/training_plan_model.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/plan_editor_screen.dart';

import 'training_plans_test_support.dart';
import 'training_test_support.dart';

// Abschnitt „Cardio“ im Planeditor: Blöcke anlegen, bearbeiten, entfernen und
// große Schrift im Block-Sheet.

void main() {
  late TrainingHarness harness;
  late ActiveWorkoutController activeWorkout;

  setUp(() async {
    harness = await TrainingHarness.create();
    activeWorkout = ActiveWorkoutController(harness.repository);
  });

  tearDown(() async {
    activeWorkout.dispose();
    await harness.dispose();
  });

  Future<TrainingPlanModel> seedPlanWith(
    WidgetTester tester, {
    List<PlanCardioBlock> cardio = const [],
  }) async {
    final plan = await tester.runAsync(() async {
      final bench = await seedExercise(harness, name: 'Bankdrücken');
      final plan = await seedPlan(
        harness,
        name: 'Push',
        entries: [planEntry(harness, exerciseId: bench.id)],
      );
      if (cardio.isEmpty) return plan;
      return harness.repository.updatePlan(plan.copyWith(cardioBlocks: cardio));
    });
    return plan!;
  }

  Future<void> pumpEditor(
    WidgetTester tester,
    String planId, {
    double textScale = 1,
  }) async {
    usePhoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        textScale: textScale,
        home: PlanEditorScreen(
          repository: harness.repository,
          activeWorkout: activeWorkout,
          planId: planId,
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> reveal(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.text('Sichern'));
    await settle(tester);
    await finishConfirmation(tester);
  }

  Future<TrainingPlanModel> stored(WidgetTester tester, String id) async =>
      (await tester.runAsync(() => harness.repository.readPlan(id)))!;

  Future<void> tapInSheet(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await settle(tester);
  }

  testWidgets('Block anlegen: Rad-Ergometer 7 min danach zum Cool-down', (
    tester,
  ) async {
    final plan = await seedPlanWith(tester);
    await pumpEditor(tester, plan.planId);

    await reveal(tester, find.byKey(const ValueKey('plan-add-cardio')));
    expect(find.text('Cardio'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('plan-add-cardio')));
    await settle(tester);

    // Vorgabe: Crosstrainer, 5 min, Aufwärmen vorher.
    expect(find.text('5 min'), findsOneWidget);
    await tester.tap(find.text('Cool-down'));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('cardio-block-minutes-plus')));
    await tester.tap(find.byKey(const ValueKey('cardio-block-minutes-plus')));
    await settle(tester);
    expect(find.text('7 min'), findsOneWidget);
    await tapInSheet(
      tester,
      find.byKey(const ValueKey('cardio-block-activity-IndoorCycling')),
    );
    await tester.enterText(
      find.byKey(const ValueKey('cardio-block-intensity')),
      '  locker ausfahren  ',
    );
    await tapInSheet(tester, find.byKey(const ValueKey('cardio-block-done')));

    expect(find.text('Rad-Ergometer · 7 min'), findsOneWidget);
    expect(find.text('Danach · Cool-down · locker ausfahren'), findsOneWidget);
    // Zweiter Block mit den Vorgaben: 5 min Crosstrainer vorher.
    await reveal(tester, find.byKey(const ValueKey('plan-add-cardio')));
    await tester.tap(find.byKey(const ValueKey('plan-add-cardio')));
    await settle(tester);
    await tapInSheet(tester, find.byKey(const ValueKey('cardio-block-done')));
    expect(find.text('Crosstrainer · 5 min'), findsOneWidget);
    await save(tester);

    final blocks = (await stored(tester, plan.planId)).cardioBlocks;
    expect(blocks.map((block) => block.activityType), [
      CardioActivityType.indoorCycling,
      CardioActivityType.elliptical,
    ]);
    final block = blocks.first;
    expect(block.placement, CardioBlockPlacement.after);
    expect(block.kind, CardioBlockKind.cooldown);
    expect(block.activityType, CardioActivityType.indoorCycling);
    expect(block.targetMinutes, 7);
    expect(block.intensity, 'locker ausfahren');
    // Der Kraftteil bleibt unverändert.
    expect((await stored(tester, plan.planId)).entries, plan.entries);
  });

  testWidgets('Block bearbeiten ab 1 min Untergrenze und über das Sheet '
      'entfernen', (tester) async {
    const block = PlanCardioBlock(
      cardioBlockId: 'cb-1',
      placement: CardioBlockPlacement.before,
      kind: CardioBlockKind.warmup,
      activityType: CardioActivityType.elliptical,
      targetMinutes: 1,
    );
    final plan = await seedPlanWith(tester, cardio: const [block]);
    await pumpEditor(tester, plan.planId);

    await reveal(tester, find.text('Crosstrainer · 1 min'));
    await tester.tap(find.text('Crosstrainer · 1 min'));
    await settle(tester);
    // Unter 1 Minute geht es nicht.
    await tester.tap(
      find.byKey(const ValueKey('cardio-block-minutes-minus')),
      warnIfMissed: false,
    );
    await settle(tester);
    expect(find.text('1 min'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('cardio-block-minutes-plus')));
    await settle(tester);
    await tapInSheet(tester, find.byKey(const ValueKey('cardio-block-done')));
    await save(tester);
    expect(
      (await stored(tester, plan.planId)).cardioBlocks.single,
      block.copyWith(targetMinutes: 2),
    );

    await tester.tap(find.text('Crosstrainer · 2 min'));
    await settle(tester);
    await tapInSheet(tester, find.byKey(const ValueKey('cardio-block-remove')));
    expect(find.text('Crosstrainer · 2 min'), findsNothing);
    await save(tester);
    expect((await stored(tester, plan.planId)).cardioBlocks, isEmpty);
  });

  testWidgets('Ziel: Zone, ungültiger Bereich und Vorlage mit ihrer Dauer', (
    tester,
  ) async {
    const block = PlanCardioBlock(
      cardioBlockId: 'cb-1',
      placement: CardioBlockPlacement.before,
      kind: CardioBlockKind.warmup,
      activityType: CardioActivityType.elliptical,
      targetMinutes: 5,
    );
    final plan = await seedPlanWith(tester, cardio: const [block]);
    await pumpEditor(tester, plan.planId);
    const doneKey = ValueKey('cardio-block-done');
    Future<void> open(String title) async {
      await reveal(tester, find.text(title));
      await tester.tap(find.text(title));
      await settle(tester);
    }

    await open('Crosstrainer · 5 min');
    await tapInSheet(tester, find.text('Zone'));
    await tapInSheet(tester, find.text('Zone 3'));
    await tapInSheet(tester, find.byKey(doneKey));
    expect(find.text('Vorher · Aufwärmen · Zone 3'), findsOneWidget);

    await open('Crosstrainer · 5 min');
    await tapInSheet(tester, find.text('Bereich'));
    // Auch ein leeres Feld sperrt „Fertig“ und nennt den Grund.
    await tester.enterText(find.byKey(const ValueKey('cardio-zone-low')), '');
    await settle(tester);
    expect(find.byKey(const ValueKey('cardio-zone-error')), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('cardio-zone-low')),
      '150',
    );
    await settle(tester);
    expect(find.byKey(const ValueKey('cardio-zone-error')), findsOneWidget);
    expect(
      tester.widget<GainerPillButton>(find.byKey(doneKey)).onPressed,
      isNull,
    );

    await tapInSheet(tester, find.text('Vorlage'));
    await tapInSheet(
      tester,
      find.byKey(const ValueKey('cardio-block-template-builtin-4x4')),
    );
    // Die Dauer kommt aus der Vorlage und ist nicht einstellbar.
    expect(find.text('40 min'), findsWidgets);
    await tester.ensureVisible(
      find.byKey(const ValueKey('cardio-block-minutes-plus')),
    );
    await tester.tap(
      find.byKey(const ValueKey('cardio-block-minutes-plus')),
      warnIfMissed: false,
    );
    await tapInSheet(tester, find.byKey(doneKey));
    expect(find.text('Crosstrainer · 40 min'), findsOneWidget);
    await save(tester);

    expect(
      (await stored(tester, plan.planId)).cardioBlocks.single,
      block.copyWith(
        targetMinutes: 40,
        target: () => const CardioBlockTemplate('builtin-4x4'),
      ),
    );
  });

  testWidgets('ein gestarteter Plan bringt seine Blöcke ins Training', (
    tester,
  ) async {
    const block = PlanCardioBlock(
      cardioBlockId: 'cb-1',
      placement: CardioBlockPlacement.before,
      kind: CardioBlockKind.warmup,
      activityType: CardioActivityType.elliptical,
      targetMinutes: 5,
      intensity: 'locker',
    );
    final plan = await seedPlanWith(tester, cardio: const [block]);

    final workout = await tester.runAsync<Workout>(
      () => harness.repository.startFromPlan(plan.planId),
    );

    final copied = workout!.cardioBlocks.single;
    expect(copied.cardioBlockId, isNot('cb-1'));
    expect(copied.activityType, CardioActivityType.elliptical);
    expect(copied.intensity, 'locker');
    expect(copied.completed, isFalse);
  });

  testWidgets('Duplizieren kopiert die Blöcke mit neuen IDs', (tester) async {
    const block = PlanCardioBlock(
      cardioBlockId: 'cb-1',
      placement: CardioBlockPlacement.after,
      kind: CardioBlockKind.standalone,
      activityType: CardioActivityType.rowing,
      targetMinutes: 20,
    );
    final plan = await seedPlanWith(tester, cardio: const [block]);

    final copy = await tester.runAsync(
      () => harness.repository.duplicatePlan(plan.planId),
    );

    final copied = copy!.cardioBlocks.single;
    expect(copied.cardioBlockId, isNot('cb-1'));
    expect(copied, block.copyWith(cardioBlockId: copied.cardioBlockId));
    expect((await stored(tester, plan.planId)).cardioBlocks, [block]);
  });

  for (final scale in const [1.3, 2.0]) {
    testWidgets('Textgröße $scale: Abschnitt und Sheet laufen nicht über', (
      tester,
    ) async {
      const block = PlanCardioBlock(
        cardioBlockId: 'cb-1',
        placement: CardioBlockPlacement.before,
        kind: CardioBlockKind.standalone,
        activityType: CardioActivityType.skiErgometer,
        targetMinutes: 120,
        intensity: 'locker, leichtes Anschwitzen',
      );
      final plan = await seedPlanWith(tester, cardio: const [block]);
      await pumpEditor(tester, plan.planId, textScale: scale);

      await reveal(tester, find.text('Ski-Ergometer · 120 min'));
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Ski-Ergometer · 120 min'));
      await settle(tester);
      expect(find.text('120 min'), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const ValueKey('cardio-block-remove')),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  group('Intensitätshinweis an der Grenze (UTF-16 nach Trim)', () {
    // 💪 zählt in Flutter als ein Graphem, auf dem Server als zwei Einheiten.
    const emoji = '💪';
    const intensityKey = ValueKey('cardio-block-intensity');
    const hintKey = ValueKey('cardio-block-intensity-length');
    const doneKey = ValueKey('cardio-block-done');

    Future<TrainingPlanModel> openNewBlock(
      WidgetTester tester, {
      double textScale = 1,
    }) async {
      final plan = await seedPlanWith(tester);
      await pumpEditor(tester, plan.planId, textScale: textScale);
      await reveal(tester, find.byKey(const ValueKey('plan-add-cardio')));
      await tester.tap(find.byKey(const ValueKey('plan-add-cardio')));
      await settle(tester);
      return plan;
    }

    GainerPillButton done(WidgetTester tester) =>
        tester.widget<GainerPillButton>(find.byKey(doneKey));

    testWidgets('201 Einheiten bleiben stehen, Fertig ist gesperrt', (
      tester,
    ) async {
      await openNewBlock(tester);
      final over = '${'a' * 199}$emoji';

      await tester.enterText(find.byKey(intensityKey), ' $over ');
      await tester.pump();

      expect(
        tester
            .widget<CupertinoTextField>(find.byKey(intensityKey))
            .controller!
            .text,
        ' $over ',
      );
      expect(find.text('201 / 200, bitte kürzen'), findsOneWidget);
      expect(
        find.bySemanticsLabel('201 von 200 Zeichen, bitte kürzen'),
        findsOneWidget,
      );
      final colors = GainerDesign.colorsOf(tester.element(find.byKey(hintKey)));
      expect(
        tester.widget<Text>(find.text('201 / 200, bitte kürzen')).style!.color,
        colors.destructive,
      );
      expect(done(tester).onPressed, isNull);

      await tester.ensureVisible(find.byKey(doneKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(doneKey), warnIfMissed: false);
      await settle(tester);
      expect(find.byKey(doneKey), findsOneWidget);
    });

    testWidgets('200 Einheiten lassen Fertig zu', (tester) async {
      final plan = await openNewBlock(tester);
      final atLimit = '${'a' * 198}$emoji';

      await tester.enterText(find.byKey(intensityKey), atLimit);
      await tester.pump();
      expect(find.text('200 / 200'), findsOneWidget);
      expect(done(tester).onPressed, isNotNull);

      await tapInSheet(tester, find.byKey(doneKey));
      expect(find.byKey(doneKey), findsNothing);
      await save(tester);
      final block = (await stored(tester, plan.planId)).cardioBlocks.single;
      expect(block.intensity, atLimit);
    });

    testWidgets('Zähler erst ab 80 % in Sekundärfarbe', (tester) async {
      await openNewBlock(tester);

      await tester.enterText(find.byKey(intensityKey), 'a' * 159);
      await tester.pump();
      expect(find.textContaining('/ 200'), findsNothing);

      await tester.enterText(find.byKey(intensityKey), 'a' * 160);
      await tester.pump();
      expect(find.text('160 / 200'), findsOneWidget);
      expect(find.bySemanticsLabel('160 von 200 Zeichen'), findsOneWidget);
      final colors = GainerDesign.colorsOf(tester.element(find.byKey(hintKey)));
      expect(
        tester.widget<Text>(find.text('160 / 200')).style!.color,
        colors.secondaryText,
      );
      expect(
        tester.widget<CupertinoTextField>(find.byKey(intensityKey)).maxLength,
        isNull,
      );
    });

    testWidgets('Textgröße 2: Hinweis über der Grenze läuft nicht über', (
      tester,
    ) async {
      await openNewBlock(tester, textScale: 2);
      await tester.enterText(find.byKey(intensityKey), '${'a' * 199}$emoji');
      await tester.pump();
      await tester.ensureVisible(find.byKey(doneKey));
      await tester.pumpAndSettle();
      expect(find.text('201 / 200, bitte kürzen'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
