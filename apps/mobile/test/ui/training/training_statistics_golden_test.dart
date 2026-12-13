import 'package:clock/clock.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/features/training/exercise_statistics_screen.dart';
import 'package:gainer_mobile/ui/features/training/training_statistics_section.dart';

import 'training_statistics_test_support.dart';
import 'training_test_support.dart';

// Fester Zeitpunkt der Goldens, mittags am Erzeugungstag der Referenz-PNGs:
// Datumshelfer ohne `today` lesen `clock.now()` (#883).
final _goldenNow = DateTime(2026, 12, 3, 12);

void main() {
  testWidgets(
    'Statistikliste',
    (tester) => withClock(Clock.fixed(_goldenNow), () async {
      _phoneSize(tester);
      final harness = await tester.runAsync(TrainingHarness.create);
      if (harness == null) throw StateError('Harness nicht erstellt.');
      addTearDown(() => tester.runAsync(harness.dispose));
      await tester.runAsync(() => seedSquatScenario(harness));

      await tester.pumpWidget(
        trainingTestApp(
          home: CupertinoPageScaffold(
            child: SingleChildScrollView(
              child: TrainingStatisticsSection(repository: harness.repository),
            ),
          ),
        ),
      );
      await settle(tester);

      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(TrainingStatisticsSection),
        matchesGoldenFile('goldens/statistics_list_light.png'),
      );
    }),
    tags: ['golden'],
  );

  testWidgets(
    'Übungsstatistik Graph',
    (tester) => withClock(Clock.fixed(_goldenNow), () async {
      _phoneSize(tester);
      final harness = await tester.runAsync(TrainingHarness.create);
      if (harness == null) throw StateError('Harness nicht erstellt.');
      addTearDown(() => tester.runAsync(harness.dispose));
      await tester.runAsync(() => seedSquatScenario(harness));

      await tester.pumpWidget(
        trainingTestApp(
          home: ExerciseStatisticsScreen(
            repository: harness.repository,
            exerciseId: kneeExerciseId,
          ),
        ),
      );
      await settle(tester);

      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(ExerciseStatisticsScreen),
        matchesGoldenFile('goldens/exercise_statistics_chart_light.png'),
      );
    }),
    tags: ['golden'],
  );

  testWidgets(
    'Übungsstatistik Rekorde',
    (tester) => withClock(Clock.fixed(_goldenNow), () async {
      _phoneSize(tester);
      final harness = await tester.runAsync(TrainingHarness.create);
      if (harness == null) throw StateError('Harness nicht erstellt.');
      addTearDown(() => tester.runAsync(harness.dispose));
      await tester.runAsync(() => seedSquatScenario(harness));

      await tester.pumpWidget(
        trainingTestApp(
          home: ExerciseStatisticsScreen(
            repository: harness.repository,
            exerciseId: kneeExerciseId,
            initialTab: ExerciseStatisticsTab.records,
          ),
        ),
      );
      await settle(tester);

      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(ExerciseStatisticsScreen),
        matchesGoldenFile('goldens/exercise_statistics_records_light.png'),
      );
    }),
    tags: ['golden'],
  );
}

void _phoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}
