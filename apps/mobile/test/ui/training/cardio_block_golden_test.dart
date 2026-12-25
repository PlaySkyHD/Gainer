import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_draft.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_template.dart';
import 'package:gainer_mobile/domain/models/training/cardio_block.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/cardio_block_sheet.dart';
import 'package:gainer_mobile/ui/features/training/workout_screen.dart';

import '../cardio/cardio_test_support.dart' hide testId;
import 'cardio_block_test_support.dart';
import 'training_plans_test_support.dart';
import 'training_test_support.dart';
import 'workout_flow_test_support.dart';

void main() {
  testWidgets('Block-Sheet mit Ziel „Zone 2“', (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        home: Builder(
          builder: (context) => CupertinoPageScaffold(
            child: Center(
              child: CupertinoButton(
                onPressed: () => showCardioBlockEditor(
                  context,
                  block: newPlanCardioBlock('cb-1').copyWith(
                    target: () => const CardioBlockRange(CardioZoneTarget(2)),
                  ),
                  isNew: false,
                  templates: CardioTemplate.builtIns,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(CupertinoApp),
      matchesGoldenFile('goldens/cardio_block_sheet_light.png'),
    );
  }, tags: ['golden']);

  testWidgets('Trainingskarte: erledigt, läuft und offen', (tester) async {
    usePhoneSize(tester);
    final harness = (await tester.runAsync(
      () => TrainingHarness.create(cardio: true),
    ))!;
    addTearDown(() => tester.runAsync(harness.dispose));
    final cardio = BlockCardio(harness);
    addTearDown(cardio.dispose);
    final active = ActiveWorkoutController(harness.repository)
      ..cardio = cardio.feature;
    addTearDown(active.dispose);
    WorkoutCardioBlock block(String id, CardioActivityType type) =>
        WorkoutCardioBlock(
          content: PlanCardioBlock(
            cardioBlockId: id,
            placement: CardioBlockPlacement.before,
            kind: CardioBlockKind.warmup,
            activityType: type,
            targetMinutes: 5,
            target: const CardioBlockRange(CardioZoneTarget(2)),
          ),
        );
    final id = await startActiveWorkout(
      tester,
      harness,
      active,
      blocks: [strengthBlock('Bankdrücken', 1)],
    );
    await tester.runAsync(() async {
      final workout = await harness.repository.readWorkout(id);
      await harness.repository.saveWorkout(
        workout!.copyWith(
          cardioBlocks: [
            block('done', CardioActivityType.rowing),
            block('running', CardioActivityType.elliptical),
            block('open', CardioActivityType.stairStepper),
          ],
        ),
      );
      await harness.repository.cardio!.saveFinished(
        CardioSession(
          sessionId: '11111111-0000-4000-8000-000000000001',
          activityType: CardioActivityType.rowing,
          startedAtUtc: harness.now,
          endedAtUtc: harness.now.add(const Duration(seconds: 312)),
          heartRateBpm: List.filled(62, 121),
          rrIntervalsMs: const [],
          origin: const CardioSessionOrigin(cardioBlockId: 'done'),
          createdAtUtc: harness.now,
          updatedAtUtc: harness.now,
        ),
      );
      await active.load();
      await cardio.session.start(
        activityType: CardioActivityType.elliptical,
        block: const CardioBlockLink(cardioBlockId: 'running', minutes: 5),
      );
      harness.now = harness.now.add(const Duration(seconds: 134));
    });
    await tester.pumpWidget(
      trainingTestApp(
        home: WorkoutScreen(
          repository: harness.repository,
          activeWorkout: active,
          workoutId: id,
        ),
      ),
    );
    await pumpUi(tester);

    await expectLater(
      find.byKey(const ValueKey('cardio-blocks-before')),
      matchesGoldenFile('goldens/cardio_block_card_light.png'),
    );
  }, tags: ['golden']);
}
