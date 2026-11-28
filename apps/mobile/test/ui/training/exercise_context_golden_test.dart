import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/features/training/exercise_statistics_screen.dart';

import 'exercise_context_test_support.dart';
import 'training_plans_test_support.dart' show usePhoneSize;
import 'training_test_support.dart';

void main() {
  for (final brightness in [Brightness.light, Brightness.dark]) {
    final name = brightness.name;

    testWidgets('Übungskontext $name', (tester) async {
      usePhoneSize(tester);
      final harness = await tester.runAsync(
        () => TrainingHarness.create(now: contextNow),
      );
      if (harness == null) throw StateError('Harness nicht erstellt.');
      addTearDown(() => tester.runAsync(harness.dispose));
      final scenario = await tester.runAsync(
        () => seedContextScenario(harness),
      );

      await tester.pumpWidget(
        trainingTestApp(
          brightness: brightness,
          home: ExerciseStatisticsScreen(
            repository: harness.repository,
            exerciseId: scenario!.pulldown.id,
            initialTab: ExerciseStatisticsTab.context,
          ),
        ),
      );
      await settle(tester);

      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(ExerciseStatisticsScreen),
        matchesGoldenFile('goldens/exercise_context_$name.png'),
      );
    }, tags: ['golden']);
  }
}
