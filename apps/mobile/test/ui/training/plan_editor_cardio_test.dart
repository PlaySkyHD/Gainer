import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/training/cardio_block.dart';
import 'package:gainer_mobile/domain/models/training/training_plan_model.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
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

  testWidgets('Block bearbeiten und über das Sheet entfernen', (tester) async {
    const block = PlanCardioBlock(
      cardioBlockId: 'cb-1',
      placement: CardioBlockPlacement.before,
      kind: CardioBlockKind.warmup,
      activityType: CardioActivityType.elliptical,
      targetMinutes: 5,
    );
    final plan = await seedPlanWith(tester, cardio: const [block]);
    await pumpEditor(tester, plan.planId);

    await reveal(tester, find.text('Crosstrainer · 5 min'));
    await tester.tap(find.text('Crosstrainer · 5 min'));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('cardio-block-minutes-minus')));
    await settle(tester);
    await tapInSheet(tester, find.byKey(const ValueKey('cardio-block-done')));
    await save(tester);
    expect(
      (await stored(tester, plan.planId)).cardioBlocks.single,
      block.copyWith(targetMinutes: 4),
    );

    await tester.tap(find.text('Crosstrainer · 4 min'));
    await settle(tester);
    await tapInSheet(tester, find.byKey(const ValueKey('cardio-block-remove')));
    expect(find.text('Crosstrainer · 4 min'), findsNothing);
    await save(tester);
    expect((await stored(tester, plan.planId)).cardioBlocks, isEmpty);
  });

  testWidgets('Zieldauer bleibt zwischen 1 und 180 Minuten', (tester) async {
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
    await tester.tap(
      find.byKey(const ValueKey('cardio-block-minutes-minus')),
      warnIfMissed: false,
    );
    await settle(tester);
    expect(find.text('1 min'), findsOneWidget);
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
}
