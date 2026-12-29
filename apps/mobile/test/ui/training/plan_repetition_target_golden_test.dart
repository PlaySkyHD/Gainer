import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/training_plan_model.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/plan_entry_editor_sheet.dart';
import 'package:gainer_mobile/ui/features/training/workout_screen.dart';

import 'rest_timer_test_support.dart';
import 'training_plans_test_support.dart';
import 'training_test_support.dart';
import 'workout_flow_test_support.dart';

/// Beendetes Training aus [plan], in jedem Satz 80 kg × 10.
Future<void> _finishPush(
  TrainingHarness harness,
  TrainingPlanModel plan,
  DateTime start,
) async {
  harness.now = start;
  final started = await harness.repository.startFromPlan(plan.planId);
  await harness.repository.saveWorkout(
    started.copyWith(
      exercises: [
        for (final block in started.exercises)
          block.copyWith(
            sets: [
              for (final set in block.sets)
                LoggedSet(setId: set.setId, weightKg: 80, repetitions: 10),
            ],
          ),
      ],
    ),
  );
  harness.now = start.add(const Duration(hours: 1));
  await harness.repository.finishWorkout(started.workoutId);
}

void main() {
  testWidgets('Satzvorgaben mit Wiederholungsziel', (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        home: Builder(
          builder: (context) => Center(
            child: CupertinoButton(
              onPressed: () => showPlanEntryEditor(
                context,
                entry: const PlanEntry(
                  entryId: 'e',
                  exerciseId: 'x',
                  repetitionTarget: (low: 8, high: 10),
                ),
                exerciseName: 'Bankdrücken',
                exerciseKind: ExerciseKind.strength,
              ),
              child: const Text('Öffnen'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Öffnen'));
    await tester.pumpAndSettle();
    expect(find.text('Wiederholungsziel'), findsOneWidget);

    await expectLater(
      find.byType(CupertinoApp),
      matchesGoldenFile('goldens/plan_entry_target_light.png'),
    );
  }, tags: ['golden']);

  testWidgets('Training mit Wiederholungsziel und Vorschlag', (tester) async {
    final harness = (await tester.runAsync(TrainingHarness.create))!;
    addTearDown(() => tester.runAsync(harness.dispose));
    final active = ActiveWorkoutController(
      harness.repository,
      restSettings: FakeTrainingRestSettings(),
    );
    addTearDown(active.dispose);
    final workoutId = await tester.runAsync(() async {
      final bench = await seedExercise(harness, name: 'Bankdrücken');
      final push = await seedPlan(
        harness,
        name: 'Push',
        entries: [
          planEntry(
            harness,
            exerciseId: bench.id,
          ).copyWith(repetitionTarget: () => (low: 8, high: 10)),
        ],
      );
      for (final day in [3, 8, 13]) {
        await _finishPush(harness, push, DateTime.utc(2026, 10, day, 8));
      }
      harness.now = DateTime.utc(2026, 10, 17, 8);
      final workout = await harness.repository.startFromPlan(push.planId);
      await active.load();
      harness.now = DateTime.utc(2026, 10, 17, 9);
      return workout.workoutId;
    });
    await pumpWorkoutFromHost(tester, harness, active, workoutId!);
    expect(find.byKey(const ValueKey('plan-target')), findsOneWidget);
    expect(find.byKey(const ValueKey('suggestion-hint')), findsOneWidget);

    await expectLater(
      find.byType(WorkoutScreen),
      matchesGoldenFile('goldens/workout_plan_target_light.png'),
    );
  }, tags: ['golden']);
}
