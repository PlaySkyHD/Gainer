import 'package:clock/clock.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/training_plans_section.dart';
import 'package:gainer_mobile/ui/features/training/training_schedule_sheet.dart';

import 'training_plans_test_support.dart';
import 'training_test_support.dart';

// Fester Zeitpunkt der Goldens, mittags am Erzeugungstag der Referenz-PNGs:
// Datumshelfer ohne `today` lesen `clock.now()` (#883).
final _goldenNow = DateTime(2026, 12, 3, 12);

void main() {
  Future<TrainingHarness> createHarness(WidgetTester tester) async {
    usePhoneSize(tester);
    final harness = await tester.runAsync(TrainingHarness.create);
    if (harness == null) throw StateError('Harness nicht erstellt.');
    addTearDown(() => tester.runAsync(harness.dispose));
    return harness;
  }

  Future<List<String>> seedPlans(
    WidgetTester tester,
    TrainingHarness harness,
    List<String> names,
  ) async {
    final ids = await tester.runAsync(() async {
      return [
        for (final name in names) (await seedPlan(harness, name: name)).planId,
      ];
    });
    return ids!;
  }

  Future<void> openEditor(WidgetTester tester, TrainingHarness harness) async {
    await tester.pumpWidget(
      trainingTestApp(
        home: Builder(
          builder: (context) => Center(
            child: CupertinoButton(
              onPressed: () => showTrainingScheduleSheet(
                context,
                repository: harness.repository,
              ),
              child: const Text('Öffnen'),
            ),
          ),
        ),
      ),
    );
    await settle(tester);
    await tester.tap(find.text('Öffnen'));
    await settle(tester);
  }

  testWidgets(
    'Rhythmus-Editor Zyklus',
    (tester) => withClock(Clock.fixed(_goldenNow), () async {
      final harness = await createHarness(tester);
      final ids = await seedPlans(tester, harness, ['Push', 'Pull', 'Beine']);
      await tester.runAsync(() async {
        await harness.repository.schedule.saveRhythm(
          mode: TrainingScheduleMode.cycle,
          slots: [
            TrainingScheduleSlot(planId: ids[0]),
            TrainingScheduleSlot(planId: ids[1]),
            TrainingScheduleSlot(planId: ids[2]),
            const TrainingScheduleSlot.rest(),
          ],
          todaySlotIndex: 1,
        );
        await harness.repository.archivePlan(ids[2]);
      });
      await openEditor(tester, harness);

      await expectLater(
        find.byType(CupertinoApp),
        matchesGoldenFile('goldens/schedule_editor_cycle_light.png'),
      );
    }),
    tags: ['golden'],
  );

  testWidgets(
    'Rhythmus-Editor feste Tage',
    (tester) => withClock(Clock.fixed(_goldenNow), () async {
      final harness = await createHarness(tester);
      final ids = await seedPlans(tester, harness, [
        'Push',
        'Pull',
        'Beine',
        'Oberkörper',
      ]);
      await tester.runAsync(
        () => harness.repository.schedule.saveRhythm(
          mode: TrainingScheduleMode.weekly,
          slots: [
            TrainingScheduleSlot(planId: ids[0]),
            TrainingScheduleSlot(planId: ids[1]),
            TrainingScheduleSlot(planId: ids[2]),
            const TrainingScheduleSlot.rest(),
            TrainingScheduleSlot(planId: ids[3]),
            const TrainingScheduleSlot.rest(),
            const TrainingScheduleSlot.rest(),
          ],
        ),
      );
      await openEditor(tester, harness);

      await expectLater(
        find.byType(CupertinoApp),
        matchesGoldenFile('goldens/schedule_editor_weekly_light.png'),
      );
    }),
    tags: ['golden'],
  );

  testWidgets(
    'Tagesaktionen für heute',
    (tester) => withClock(Clock.fixed(_goldenNow), () async {
      final harness = await createHarness(tester);
      final ids = await seedPlans(tester, harness, ['Push', 'Pull']);
      await tester.runAsync(
        () => harness.repository.schedule.saveRhythm(
          mode: TrainingScheduleMode.cycle,
          slots: [
            TrainingScheduleSlot(planId: ids[0]),
            TrainingScheduleSlot(planId: ids[1]),
            const TrainingScheduleSlot.rest(),
          ],
        ),
      );
      final active = ActiveWorkoutController(harness.repository);
      addTearDown(active.dispose);
      await tester.pumpWidget(
        trainingTestApp(
          home: GainerScaffold(
            title: 'Training',
            children: [
              TrainingPlansSection(
                repository: harness.repository,
                activeWorkout: active,
              ),
            ],
          ),
        ),
      );
      await settle(tester);
      await tester.longPress(find.byKey(const ValueKey('training-today-card')));
      await settle(tester);

      await expectLater(
        find.byType(CupertinoApp),
        matchesGoldenFile('goldens/schedule_day_actions_light.png'),
      );

      await tester.tap(find.text('Verschieben…'));
      await settle(tester);
      await expectLater(
        find.byType(CupertinoApp),
        matchesGoldenFile('goldens/schedule_day_actions_move_light.png'),
      );
    }),
    tags: ['golden'],
  );

  // Überlauf ohne Bild; der Editor bei 2,0 steht in training_schedule_test.
  testWidgets('Heute-Karte Ruhetag Textgröße 2', (tester) async {
    final harness = await createHarness(tester);
    final ids = await seedPlans(tester, harness, ['Oberkörper']);
    await tester.runAsync(
      () => harness.repository.schedule.saveRhythm(
        mode: TrainingScheduleMode.weekly,
        slots: [
          for (var i = 0; i < 7; i++)
            TrainingScheduleSlot(planId: i == 3 ? ids[0] : null),
        ],
      ),
    );
    final active = ActiveWorkoutController(harness.repository);
    addTearDown(active.dispose);
    await tester.pumpWidget(
      trainingTestApp(
        textScale: 2,
        home: GainerScaffold(
          title: 'Training',
          children: [
            TrainingPlansSection(
              repository: harness.repository,
              activeWorkout: active,
            ),
          ],
        ),
      ),
    );
    await settle(tester);

    expect(find.byKey(const ValueKey('training-today-card')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
