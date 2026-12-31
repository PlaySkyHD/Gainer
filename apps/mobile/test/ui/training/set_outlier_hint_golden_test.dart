import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/workout_block_card.dart';

import 'set_outlier_hint_test_support.dart';
import 'training_test_support.dart';
import 'workout_flow_test_support.dart';

void main() {
  testWidgets('Übungskarte mit Hinweis unter Satz 2', (tester) async {
    final harness = (await tester.runAsync(TrainingHarness.create))!;
    addTearDown(() => tester.runAsync(harness.dispose));
    final active = ActiveWorkoutController(harness.repository)
      ..setConfirmations = FailingConfirmations(harness);
    addTearDown(active.dispose);
    await tester.runAsync(() => seedUsualBench(harness));
    final id = await startActiveWorkout(
      tester,
      harness,
      active,
      blocks: [
        benchWith(const [
          LoggedSet(setId: 'set-0', weightKg: 80, repetitions: 8, rir: 2),
          LoggedSet(setId: 'set-1', weightKg: 80, repetitions: 88, rir: 2),
          LoggedSet(setId: 'set-2'),
        ]),
      ],
    );
    await pumpWorkoutFromHost(tester, harness, active, id);
    expect(find.text('Üblich sind hier 8 Wdh.'), findsOneWidget);

    await expectLater(
      find.byType(WorkoutBlockCard),
      matchesGoldenFile('goldens/workout_set_outlier_hint_light.png'),
    );
  }, tags: ['golden']);
}
