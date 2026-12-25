import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_preferences.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_template.dart';
import 'package:gainer_mobile/domain/models/training/cardio_block.dart';
import 'package:gainer_mobile/domain/models/training/training_plan_model.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_detail_screen.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_live_screen.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/plan_editor_screen.dart';
import 'package:gainer_mobile/ui/features/training/workout_screen.dart';
import 'package:gainer_mobile/ui/features/training/workout_summary_screen.dart';

import '../../support/legacy_preferences.dart';
import '../cardio/cardio_test_support.dart' hide testId;
import 'cardio_block_test_support.dart';
import 'training_plans_test_support.dart';
import 'training_test_support.dart';
import 'workout_flow_test_support.dart';

// Cardio-Blöcke als Cardio-Einheit starten (#1186): aus dem laufenden
// Training, aus dem gesicherten Plan und aus der Zusammenfassung.

const _warmup = WorkoutCardioBlock(
  content: PlanCardioBlock(
    cardioBlockId: 'cb-warmup',
    placement: CardioBlockPlacement.before,
    kind: CardioBlockKind.warmup,
    activityType: CardioActivityType.elliptical,
    targetMinutes: 5,
    target: CardioBlockRange(CardioBpmTarget(110, 130)),
  ),
);

const _cooldown = WorkoutCardioBlock(
  content: PlanCardioBlock(
    cardioBlockId: 'cb-cooldown',
    placement: CardioBlockPlacement.after,
    kind: CardioBlockKind.cooldown,
    activityType: CardioActivityType.elliptical,
    targetMinutes: 10,
    target: CardioBlockRange(CardioZoneTarget(2)),
  ),
);

const _startKey = ValueKey('cardio-start');

void main() {
  late TrainingHarness harness;
  late ActiveWorkoutController active;
  late BlockCardio cardio;

  setUp(() async {
    harness = await TrainingHarness.create(cardio: true);
    cardio = BlockCardio(harness);
    active = ActiveWorkoutController(harness.repository)
      ..cardio = cardio.feature;
  });

  tearDown(() async {
    active.dispose();
    cardio.dispose();
    await harness.dispose();
  });

  Future<String> seedWorkout(
    WidgetTester tester, {
    List<WorkoutCardioBlock> blocks = const [_warmup, _cooldown],
  }) async {
    final id = await startActiveWorkout(
      tester,
      harness,
      active,
      blocks: [strengthBlock('Bankdrücken', 1)],
    );
    await tester.runAsync(() async {
      final workout = await harness.repository.readWorkout(id);
      await harness.repository.saveWorkout(
        workout!.copyWith(cardioBlocks: blocks),
      );
      await active.load();
    });
    return id;
  }

  Future<void> pumpHome(
    WidgetTester tester,
    Widget home, {
    double textScale = 1,
  }) async {
    usePhoneSize(tester);
    await tester.pumpWidget(trainingTestApp(textScale: textScale, home: home));
    await pumpUi(tester);
  }

  Widget workoutScreen(String id) => WorkoutScreen(
    repository: harness.repository,
    activeWorkout: active,
    workoutId: id,
  );

  Finder startOf(String row) => find.descendant(
    of: find.byKey(ValueKey(row)),
    matching: find.text('Starten'),
  );

  Future<void> finishLive(WidgetTester tester, Duration elapsed) async {
    harness.now = harness.now.add(elapsed);
    final finish = find.descendant(
      of: find.byType(CardioLiveScreen),
      matching: find.text('Beenden'),
    );
    await tester.scrollUntilVisible(
      finish,
      100,
      scrollable: find
          .descendant(
            of: find.byType(CardioLiveScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(finish);
    await pumpUi(tester);
    await tester.tap(inDialog('Beenden'));
    await pumpUi(tester);
    await pumpUi(tester);
  }

  testWidgets('aus dem Training: vorbelegt, Zieldauer, zurück, erledigt', (
    tester,
  ) async {
    final id = await seedWorkout(tester);
    await pumpHome(tester, workoutScreen(id));

    await tester.tap(startOf('cardio-block-cb-warmup'));
    await pumpUi(tester);
    expect(find.byKey(const ValueKey('cardio-start-origin')), findsOneWidget);
    expect(find.text('Crosstrainer'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('cardio-target-more')));
    await tester.pump();
    await tester.tap(find.byKey(_startKey));
    await pumpUi(tester);

    final draft = cardio.session.active!;
    expect(draft.activityType, CardioActivityType.elliptical);
    expect(draft.targetZone, const CardioTargetZone(lowBpm: 110, highBpm: 130));
    expect(cardio.platform.started.single.targetDurationSeconds, 360);
    expect(find.byType(CardioLiveScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('cardio-live-target')), findsOneWidget);
    expect(find.text('6 min · noch 6:00'), findsOneWidget);

    await finishLive(tester, const Duration(minutes: 6, seconds: 12));

    // Zurück im Training statt in der Einheit; nur dieser Block ist erledigt.
    expect(find.byType(CardioLiveScreen), findsNothing);
    expect(find.byType(CardioDetailScreen), findsNothing);
    expect(find.text('Cardio-Einheit erfasst · 6:12'), findsOneWidget);
    expect(startOf('cardio-block-cb-warmup'), findsNothing);
    final stored = await storedWorkout(tester, harness, id);
    expect(stored!.cardioBlocks.first.completed, isFalse);

    await tester.tap(find.text('Crosstrainer · 5 min'));
    await pumpUi(tester);
    expect(find.byType(CardioDetailScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('die laufende Einheit steht am Block und lässt sich öffnen', (
    tester,
  ) async {
    final id = await seedWorkout(tester);
    await pumpHome(tester, workoutScreen(id));
    await tester.tap(startOf('cardio-block-cb-warmup'));
    await pumpUi(tester);
    await tester.tap(find.byKey(_startKey));
    await pumpUi(tester);
    harness.now = harness.now.add(const Duration(minutes: 2, seconds: 14));
    await tester.tap(find.bySemanticsLabel('Minimieren').last);
    await pumpUi(tester);
    // Die App fragt jede Sekunde ab; hier von Hand.
    await tester.runAsync(cardio.session.poll);
    await tester.pump();

    expect(find.text('Läuft · 2:14 von 5:00'), findsOneWidget);
    await tester.tap(find.text('Öffnen'));
    await pumpUi(tester);
    expect(find.byType(CardioLiveScreen), findsOneWidget);
  });

  testWidgets('von Hand erledigt oder Training beendet: kein „Starten“', (
    tester,
  ) async {
    final id = await seedWorkout(
      tester,
      blocks: [_warmup.copyWith(completed: true)],
    );
    await pumpHome(tester, workoutScreen(id));
    expect(find.text('Crosstrainer · 5 min'), findsOneWidget);
    expect(startOf('cardio-block-cb-warmup'), findsNothing);

    await tester.tap(find.text('Crosstrainer · 5 min'));
    await pumpUi(tester);
    expect(startOf('cardio-block-cb-warmup'), findsOneWidget);
    await tester.runAsync(() => harness.repository.finishWorkout(id));
    await pumpHome(tester, const SizedBox());
    await pumpHome(tester, workoutScreen(id));
    expect(find.text('Crosstrainer · 5 min'), findsOneWidget);
    expect(startOf('cardio-block-cb-warmup'), findsNothing);
  });

  // An der Stapel-Schwelle 1,5, darunter und bei der größten Stufe.
  for (final scale in const [1.3, 1.5, 2.0]) {
    testWidgets('Textgröße $scale läuft nicht über', (tester) async {
      final id = await seedWorkout(tester);
      await pumpHome(tester, workoutScreen(id), textScale: scale);

      await tester.scrollUntilVisible(
        startOf('cardio-block-cb-warmup'),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      final text = tester.getBottomLeft(find.text('Crosstrainer · 5 min'));
      final button = tester.getTopLeft(startOf('cardio-block-cb-warmup'));
      expect(button.dy > text.dy, scale >= 1.5);
      expect(tester.takeException(), isNull);

      await tester.tap(startOf('cardio-block-cb-warmup'));
      await pumpUi(tester);
      expect(find.byKey(_startKey), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('VoiceOver: Haken und „Starten“ sind getrennte Elemente', (
    tester,
  ) async {
    final id = await seedWorkout(tester, blocks: const [_warmup]);
    await pumpHome(tester, workoutScreen(id));

    expect(
      find.bySemanticsLabel('Crosstrainer, 5 Minuten starten'),
      findsOneWidget,
    );
    final row = tester.getSemantics(find.text('Crosstrainer · 5 min'));
    expect(row.label, isNot(contains('starten')));
  });

  group('Planeditor', () {
    Future<TrainingPlanModel> seedCardioPlan(
      WidgetTester tester,
      List<PlanCardioBlock> blocks,
    ) async => (await tester.runAsync(() async {
      final plan = await seedPlan(harness, name: 'Ausdauer', entries: const []);
      return harness.repository.updatePlan(plan.copyWith(cardioBlocks: blocks));
    }))!;

    PlanCardioBlock block(CardioBlockTarget? target) => PlanCardioBlock(
      cardioBlockId: 'plan-block',
      placement: CardioBlockPlacement.before,
      kind: CardioBlockKind.standalone,
      activityType: CardioActivityType.rowing,
      targetMinutes: 20,
      target: target,
    );

    Widget editor(TrainingPlanModel plan) => PlanEditorScreen(
      repository: harness.repository,
      activeWorkout: active,
      planId: plan.planId,
    );

    testWidgets('startet ohne Krafttraining und erledigt den Cardio-Plan', (
      tester,
    ) async {
      final plan = await seedCardioPlan(tester, [block(null)]);
      await pumpHome(tester, editor(plan));

      await tester.tap(startOf('plan-cardio-plan-block'));
      await pumpUi(tester);
      expect(find.text('Aus „Ausdauer“ · Eigenständig'), findsOneWidget);
      await tester.tap(find.byKey(_startKey));
      await pumpUi(tester);
      await finishLive(tester, const Duration(minutes: 20));

      expect(find.byType(PlanEditorScreen), findsOneWidget);
      expect(find.byType(CardioDetailScreen), findsNothing);
      final (workouts, sessions) = (await tester.runAsync(
        () async => (
          await harness.repository.readDiary(),
          await harness.repository.cardio!.readSessions(),
        ),
      ))!;
      expect(workouts, isEmpty);
      expect(sessions.single.cardioBlockId, 'plan-block');
      expect(sessions.single.completedPlanId, plan.planId);
    });

    testWidgets('mit ungesicherten Änderungen ist „Starten“ gesperrt', (
      tester,
    ) async {
      final plan = await seedCardioPlan(tester, [block(null)]);
      await pumpHome(tester, editor(plan));
      const hint = 'Speichere den Plan, um Cardio zu starten.';
      GainerPillButton start() => tester.widget<GainerPillButton>(
        find.ancestor(
          of: startOf('plan-cardio-plan-block'),
          matching: find.byType(GainerPillButton),
        ),
      );
      expect(start().onPressed, isNotNull);
      expect(find.text(hint), findsNothing);

      await tester.enterText(
        find.byType(CupertinoTextField).first,
        'Ausdauer 2',
      );
      await pumpUi(tester);

      expect(start().onPressed, isNull);
      expect(find.text(hint), findsOneWidget);
    });

    Future<void> openWithTemplate(WidgetTester tester, String id) async {
      await tester.runAsync(
        () => seedCardioPreferences(
          harness.repository.cardio!.preferences,
          const CardioPreferenceValues(maxHeartRate: 190),
        ),
      );
      final plan = await seedCardioPlan(tester, [
        block(CardioBlockTemplate(id)),
      ]);
      await pumpHome(tester, editor(plan));
      await tester.tap(startOf('plan-cardio-plan-block'));
      await pumpUi(tester);
    }

    testWidgets('mit Vorlage entfällt die Zieldauer', (tester) async {
      await openWithTemplate(tester, CardioTemplate.zone2Id);

      expect(find.text('Zone 2 – 30 min'), findsOneWidget);
      expect(find.byKey(const ValueKey('cardio-start-target')), findsNothing);
      await tester.tap(find.byKey(_startKey));
      await pumpUi(tester);
      expect(cardio.platform.started.single.targetDurationSeconds, isNull);
      expect(cardio.platform.started.single.phases, hasLength(1));
    });

    testWidgets('eine gelöschte Vorlage ergibt eine freie Einheit', (
      tester,
    ) async {
      await openWithTemplate(tester, '99999999-9999-4999-8999-999999999999');

      expect(find.text('Freie Einheit'), findsOneWidget);
      expect(
        find.text('Die Vorlage aus dem Plan gibt es nicht mehr.'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('cardio-start-target')), findsOneWidget);
    });
  });

  testWidgets('Zusammenfassung: offener Block „danach“ öffnet sein Sheet', (
    tester,
  ) async {
    final id = await seedWorkout(tester);
    await tester.runAsync(() async {
      await seedCardioPreferences(
        harness.repository.cardio!.preferences,
        const CardioPreferenceValues(maxHeartRate: 190),
      );
      harness.now = harness.now.add(const Duration(hours: 1));
      await harness.repository.finishWorkout(id);
    });
    await pumpHome(
      tester,
      WorkoutSummaryScreen(
        repository: harness.repository,
        workoutId: id,
        cardio: cardio.feature,
      ),
    );

    expect(find.text('Crosstrainer · 10 min · Zone 2'), findsOneWidget);
    expect(find.text('Aus deinem Plan · Cool-down'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('cardio-offer-start')));
    await pumpUi(tester);
    await tester.tap(find.byKey(_startKey));
    await pumpUi(tester);

    final draft = cardio.session.active!;
    expect(draft.block!.cardioBlockId, 'cb-cooldown');
    // Zone 2 mit den bpm von heute.
    expect(draft.targetZone, const CardioTargetZone(lowBpm: 114, highBpm: 133));
  });
}
