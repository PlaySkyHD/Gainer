import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/features/training/exercise_statistics_screen.dart';

import '../../support/legacy_preferences.dart';
import 'training_statistics_test_support.dart';
import 'training_test_support.dart';

void main() {
  late TrainingHarness harness;

  setUp(() async {
    harness = await TrainingHarness.create();
  });

  tearDown(() async {
    await harness.dispose();
  });

  Future<void> pumpScreen(
    WidgetTester tester, {
    required String exerciseId,
    ExerciseStatisticsTab initialTab = ExerciseStatisticsTab.chart,
  }) async {
    await tester.pumpWidget(
      trainingTestApp(
        home: ExerciseStatisticsScreen(
          repository: harness.repository,
          exerciseId: exerciseId,
          initialTab: initialTab,
        ),
      ),
    );
    await settle(tester);
  }

  testWidgets('Schalter für Aufwärmsätze ändert den Verlauf', (tester) async {
    _phoneSize(tester);
    await tester.runAsync(
      () => harness.seedWorkout(
        title: 'Schultern',
        start: DateTime(2026, 10, 2, 18).toUtc(),
        end: DateTime(2026, 10, 2, 19).toUtc(),
        blocks: [
          statBlock(
            exerciseId: pressExerciseId,
            name: 'Schulterdrücken',
            sets: [
              statSet('w', kg: 20, reps: 10, type: SetType.warmup),
              statSet('n', kg: 30, reps: 8),
            ],
          ),
        ],
      ),
    );

    await pumpScreen(
      tester,
      exerciseId: pressExerciseId,
      initialTab: ExerciseStatisticsTab.history,
    );
    expect(find.text('Satz 1'), findsOneWidget);
    expect(find.text('Satz 2'), findsNothing);

    await tester.tap(find.byType(CupertinoSwitch));
    await settle(tester);

    expect(find.text('Satz 2'), findsOneWidget);
    expect(find.text('Aufwärmen'), findsOneWidget);
  });

  for (final scale in [1.3, 2.0]) {
    testWidgets('Verlauf, Graph und Rekorde laufen bei Textgröße $scale nicht '
        'über', (tester) async {
      tester.view.physicalSize = const Size(320, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.runAsync(() => seedSquatScenario(harness));

      await tester.pumpWidget(
        trainingTestApp(
          textScale: scale,
          home: ExerciseStatisticsScreen(
            repository: harness.repository,
            exerciseId: kneeExerciseId,
            initialTab: ExerciseStatisticsTab.history,
          ),
        ),
      );
      await settle(tester);
      for (final text in ['Satz 1', 'Beine A']) {
        await scrollIntoView(tester, find.text(text).last);
        expect(find.text(text).last, findsOneWidget);
      }
      expect(tester.takeException(), isNull);

      await scrollIntoView(tester, find.text('Rekorde'));
      await tester.tap(find.text('Rekorde'));
      await settle(tester);
      await scrollIntoView(tester, find.text('Rekordverlauf'));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Satzzeile bleibt bei Textgröße 1,3 mit lbs einzeilig', (
    tester,
  ) async {
    _phoneSize(tester);
    await tester.runAsync(() async {
      await harness.seedWorkout(
        title: 'Beine',
        start: DateTime(2026, 10, 1, 18).toUtc(),
        end: DateTime(2026, 10, 1, 19).toUtc(),
        blocks: [
          statBlock(
            exerciseId: kneeExerciseId,
            name: 'Kniebeuge',
            sets: [statSet('a', kg: 46.5, reps: 12)],
          ),
        ],
      );
      await seedTrainingPreferences(
        harness.repository.preferences,
        (await harness.repository.preferences.read()).copyWith(
          weightUnit: WeightUnit.lbs,
        ),
      );
    });

    await tester.pumpWidget(
      trainingTestApp(
        textScale: 1.3,
        home: ExerciseStatisticsScreen(
          repository: harness.repository,
          exerciseId: kneeExerciseId,
          initialTab: ExerciseStatisticsTab.history,
        ),
      ),
    );
    await settle(tester);

    final value = find.text('102,5 lbs × 12');
    await scrollIntoView(tester, value);
    expect(value, findsOneWidget);
    // Einzeilig: so hoch wie die Zeile „Satz 1“ daneben.
    expect(
      tester.getSize(value).height,
      tester.getSize(find.text('Satz 1')).height,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('openExerciseStatistics öffnet den gewünschten Tab', (
    tester,
  ) async {
    _phoneSize(tester);
    await tester.runAsync(() => seedSingleSquatSet(harness));

    await tester.pumpWidget(
      trainingTestApp(
        home: Builder(
          builder: (context) => Center(
            child: CupertinoButton(
              onPressed: () => openExerciseStatistics(
                context,
                repository: harness.repository,
                exerciseId: kneeExerciseId,
                initialTab: ExerciseStatisticsTab.records,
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

    expect(find.text('Aktuelle Rekorde'), findsOneWidget);
    expect(find.text('Wiederholungsrekorde'), findsOneWidget);
  });
}

void _phoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}
