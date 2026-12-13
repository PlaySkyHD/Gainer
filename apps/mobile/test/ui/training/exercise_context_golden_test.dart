import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/features/training/exercise_statistics_screen.dart';

import 'exercise_context_test_support.dart';
import 'training_plans_test_support.dart' show usePhoneSize;
import 'training_test_support.dart';

// Fester Zeitpunkt der Goldens, mittags am Erzeugungstag der Referenz-PNGs:
// Datumshelfer ohne `today` lesen `clock.now()` (#883).
final _goldenNow = DateTime(2026, 12, 3, 12);

void main() {
  testWidgets(
    'Übungskontext',
    (tester) => withClock(Clock.fixed(_goldenNow), () async {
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
        matchesGoldenFile('goldens/exercise_context_light.png'),
      );
    }),
    tags: ['golden'],
  );
}
