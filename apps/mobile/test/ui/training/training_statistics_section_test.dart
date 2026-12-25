import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/features/training/training_statistics_section.dart';
import 'package:gainer_mobile/ui/features/training/training_statistics_view_model.dart';
import 'package:gainer_mobile/ui/features/training/training_trend_tiles.dart';

import '../core/kennung_finder.dart';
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

  Future<void> pumpSection(WidgetTester tester) async {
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
  }

  testWidgets('Suche filtert die Übungsliste nach Namen', (tester) async {
    _phoneSize(tester);
    await tester.runAsync(() => seedSquatScenario(harness));

    await pumpSection(tester);
    await tester.enterText(find.byType(CupertinoSearchTextField), 'bank');
    await settle(tester);

    expect(find.text('Bankdrücken'), findsOneWidget);
    expect(find.text('Kniebeuge'), findsNothing);
  });

  testWidgets('Übungsliste nennt Zeit und Strecke statt leerem 1RM', (
    tester,
  ) async {
    _phoneSize(tester);
    LoggedSet timed(String id, {double? kg, int? seconds, int? meters}) =>
        LoggedSet.withValues(
          setId: id,
          values: (
            weightKg: kg,
            repetitions: null,
            durationSeconds: seconds,
            distanceMeters: meters,
          ),
        );
    await tester.runAsync(
      () => harness.seedWorkout(
        title: 'Rumpf',
        start: DateTime(2026, 10, 9, 18).toUtc(),
        end: DateTime(2026, 10, 9, 19).toUtc(),
        blocks: [
          statBlock(
            exerciseId: 'plank',
            name: 'Unterarmstütz',
            kind: ExerciseKind.duration,
            sets: [timed('p1', seconds: 90)],
          ),
          statBlock(
            exerciseId: 'walk',
            name: 'Farmer’s Walk',
            kind: ExerciseKind.carry,
            sets: [timed('c1', kg: 32, meters: 40, seconds: 35)],
          ),
        ],
      ),
    );

    await pumpSection(tester);

    expect(find.text('Max. 1:30 min'), findsOneWidget);
    expect(find.textContaining(RegExp('^Zuletzt ')), findsOneWidget);
    expect(find.text('Max. 40 m'), findsOneWidget);
    expect(find.textContaining('Max. 32 kg · zuletzt '), findsOneWidget);
    expect(find.textContaining('1RM'), findsNothing);
  });

  testWidgets('Leerer Zustand ohne Trainings und Check-in: keine Suche, kein '
      'Verlauf, keine Heatmap', (tester) async {
    _phoneSize(tester);
    await pumpSection(tester);

    expect(find.text('Noch keine Statistik'), findsOneWidget);
    expect(find.byType(CupertinoSearchTextField), findsNothing);
    expect(findKennung('Verlauf'), findsNothing);
    expect(find.byKey(const ValueKey('training-heatmap')), findsNothing);
  });

  testWidgets('Zeitraum ohne Daten zeigt einen Hinweis statt leerer Kacheln', (
    tester,
  ) async {
    _phoneSize(tester);
    await tester.runAsync(() => seedSingleSquatSet(harness));
    // Das Training liegt mehr als drei Monate zurück.
    harness.now = DateTime.utc(2027, 2, 1, 9);

    await pumpSection(tester);

    expect(find.byKey(const ValueKey('trend-empty')), findsOneWidget);
    expect(find.byKey(const ValueKey('trend-volume')), findsNothing);

    await tester.ensureVisible(find.text('Alle'));
    await tester.tap(find.text('Alle'));
    await settle(tester);

    expect(find.byKey(const ValueKey('trend-empty')), findsNothing);
    expect(find.text('800 kg'), findsOneWidget);
  });

  for (final scale in [1.4, 2.0]) {
    testWidgets('Verlauf läuft bei Textgröße $scale nicht über', (
      tester,
    ) async {
      _phoneSize(tester);
      await tester.runAsync(() => seedSquatScenario(harness));
      await tester.pumpWidget(
        trainingTestApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(390, 844),
              textScaler: TextScaler.linear(scale),
            ),
            child: CupertinoPageScaffold(
              child: SingleChildScrollView(
                child: TrainingStatisticsSection(
                  repository: harness.repository,
                ),
              ),
            ),
          ),
        ),
      );
      await settle(tester);

      final stacked = scale >= TrainingTrendTiles.stackScale;
      final trainings = tester.getRect(
        find.byKey(const ValueKey('trend-workoutsPerWeek')),
      );
      final duration = tester.getRect(
        find.byKey(const ValueKey('trend-averageDuration')),
      );
      expect(duration.top > trainings.top, stacked);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Aufwärmsätze-Schalter nimmt Übungen mit nur Aufwärmsätzen auf', (
    tester,
  ) async {
    _phoneSize(tester);
    await tester.runAsync(
      () => harness.seedWorkout(
        title: 'Schultern',
        start: DateTime(2026, 10, 2, 18).toUtc(),
        end: DateTime(2026, 10, 2, 19).toUtc(),
        blocks: [
          statBlock(
            exerciseId: 'stat-src-warm',
            name: 'Aufwärmübung',
            sets: [statSet('w', kg: 20, reps: 10, type: SetType.warmup)],
          ),
        ],
      ),
    );

    await pumpSection(tester);
    expect(find.text('Aufwärmübung'), findsNothing);
    expect(find.text('Noch keine Statistik'), findsOneWidget);

    await tester.ensureVisible(find.byType(CupertinoSwitch));
    await tester.tap(find.byType(CupertinoSwitch));
    await settle(tester);

    expect(find.text('Aufwärmübung'), findsOneWidget);
    expect(
      await tester.runAsync(() => readIncludeWarmupSets(harness.store)),
      isTrue,
    );
  });
}

void _phoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}
