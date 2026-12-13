import 'package:clock/clock.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/features/training/training_analysis_screen.dart';

import 'training_analysis_test_support.dart';
import 'training_plans_test_support.dart' show usePhoneSize;
import 'training_test_support.dart';

// Fester Zeitpunkt der Goldens, mittags am Erzeugungstag der Referenz-PNGs:
// Datumshelfer ohne `today` lesen `clock.now()` (#883).
final _goldenNow = DateTime(2026, 12, 10, 12);

void main() {
  testWidgets(
    'Trainingsanalyse',
    (tester) => withClock(Clock.fixed(_goldenNow), () async {
      usePhoneSize(tester);
      final harness = await tester.runAsync(
        () => TrainingHarness.create(now: analysisNow),
      );
      if (harness == null) throw StateError('Harness nicht erstellt.');
      addTearDown(() => tester.runAsync(harness.dispose));
      await tester.runAsync(() => seedAnalysisScenario(harness));

      await tester.pumpWidget(
        trainingTestApp(
          home: TrainingAnalysisScreen(repository: harness.repository),
        ),
      );
      await settle(tester);

      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(TrainingAnalysisScreen),
        matchesGoldenFile('goldens/training_analysis_light.png'),
      );

      await tester.tap(
        find.byKey(const ValueKey('analysis-exercise-$analysisDeadliftId')),
      );
      await settle(tester);

      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(TrainingAnalysisExerciseScreen),
        matchesGoldenFile('goldens/training_analysis_exercise_light.png'),
      );
    }),
    tags: ['golden'],
  );
}
