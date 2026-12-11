import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_preferences.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_statistics_area.dart';

import '../../support/legacy_preferences.dart';
import '../training/training_test_support.dart';
import 'cardio_test_support.dart';

/// Mittwoch, 21.10.2026, lokal.
final _now = DateTime(2026, 10, 21, 12);

/// Pulsreihe: [inZoneMinutes] bei [bpm] (Zielbereich 120–140), Rest darunter.
List<int> _series(int lengthMinutes, int inZoneMinutes, {int bpm = 130}) => [
  for (var i = 0; i < lengthMinutes * 12 + 1; i++)
    i < inZoneMinutes * 12 ? bpm : 100,
];

void main() {
  late CardioHarness harness;

  setUp(() async {
    harness = await CardioHarness.create();
  });

  tearDown(() async => harness.dispose());

  Future<void> seed(
    WidgetTester tester, {
    required DateTime start,
    int length = 30,
    int? inZone,
    int bpm = 130,
    double? power,
    (int, int)? recovery,
    CardioActivityType activityType = CardioActivityType.indoorCycling,
  }) async {
    await tester.runAsync(() async {
      final session = await harness.seedSession(
        start: start.toUtc(),
        length: Duration(minutes: length),
        heartRate: _series(length, inZone ?? length, bpm: bpm),
        activityType: activityType,
      );
      if (power != null) {
        await harness.repository.updateDetails(
          session.sessionId,
          averagePowerWatts: power,
        );
      }
      if (recovery != null) {
        await harness.repository.saveRecovery(
          session.sessionId,
          startBpm: recovery.$1,
          endBpm: recovery.$2,
        );
      }
    });
  }

  Future<void> openArea(WidgetTester tester, {double textScale = 1}) async {
    phoneSize(tester, height: 1100);
    await tester.pumpWidget(
      trainingTestApp(
        textScale: textScale,
        home: CupertinoPageScaffold(
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: CardioStatisticsArea(
                repository: harness.repository,
                clock: () => _now,
              ),
            ),
          ),
        ),
      ),
    );
    await settle(tester);
  }

  testWidgets('ohne Cardio steht ein Hinweis zum Starten statt Balken', (
    tester,
  ) async {
    await openArea(tester);
    expect(find.byKey(const ValueKey('cardio-stats-empty')), findsOneWidget);
    expect(find.text('Noch kein Cardio'), findsOneWidget);
    expect(find.byKey(const ValueKey('cardio-stats-weeks')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Wochenziel aus den Einstellungen; ohne Zonen kein Umschalter, '
      'ohne Leistung ein Hinweis statt Form', (tester) async {
    await seed(tester, start: DateTime(2026, 10, 20, 8), length: 30);
    await tester.runAsync(
      () => harness.repository.preferences.update(
        (current) => current.copyWith(weeklyTargetMinutes: 200),
      ),
    );
    await openArea(tester);
    expect(find.text('Diese Woche 30 / 200 min'), findsOneWidget);
    expect(find.text('Zone 2'), findsNothing);
    expect(
      find.byKey(const ValueKey('cardio-stats-power-hint')),
      findsOneWidget,
    );
  });

  testWidgets('Umschalter Zielbereich / Zone 2 mit konfigurierten Zonen', (
    tester,
  ) async {
    await tester.runAsync(
      () => seedCardioPreferences(
        harness.repository.preferences,
        const CardioPreferenceValues(maxHeartRate: 180),
      ),
    );
    // Zone 2 bei HFmax 180: 108 bis 126.
    await seed(tester, start: DateTime(2026, 10, 20, 8), length: 40, bpm: 115);
    await seed(tester, start: DateTime(2026, 10, 21, 8), length: 30, bpm: 130);
    await openArea(tester);

    expect(find.text('Zielbereich'), findsOneWidget);
    expect(find.text('Zone 2'), findsOneWidget);
    expect(find.text('Diese Woche 30 / 150 min'), findsOneWidget);
    await tester.tap(find.text('Zone 2'));
    await settle(tester);
    expect(find.text('Diese Woche 40 / 150 min'), findsOneWidget);
    expect(find.textContaining('Minuten in Zone 2'), findsOneWidget);
  });

  testWidgets('ohne zweite Sportart gibt es keinen Filter', (tester) async {
    await seed(tester, start: DateTime(2026, 10, 20, 8));
    await openArea(tester);
    expect(find.byKey(const ValueKey('cardio-stats-activity')), findsNothing);
    expect(find.byKey(const ValueKey('cardio-stats-fitness')), findsOneWidget);
  });

  testWidgets('Spec: Filter auf Laufen zählt nur Laufen, ohne Aerobe Form', (
    tester,
  ) async {
    await seed(tester, start: DateTime(2026, 10, 19, 8), power: 150);
    await seed(tester, start: DateTime(2026, 10, 20, 8), power: 155);
    await seed(
      tester,
      start: DateTime(2026, 10, 21, 8),
      length: 40,
      activityType: CardioActivityType.running,
    );
    await tester.runAsync(
      () => harness.repository.preferences.update(
        (current) =>
            current.copyWith(lastActivityType: CardioActivityType.running),
      ),
    );
    await openArea(tester);

    final filter = find.byKey(const ValueKey('cardio-stats-activity'));
    expect(
      find.descendant(of: filter, matching: find.text('Laufen')),
      findsOneWidget,
    );
    expect(find.text('Diese Woche 40 / 150 min'), findsOneWidget);
    expect(find.byKey(const ValueKey('cardio-stats-fitness')), findsNothing);

    // Wechsel auf das Rad-Ergometer: nur diese Einheiten, mit Aerobe Form.
    await tester.tap(filter);
    await settle(tester);
    // Nur Sportarten mit Einheiten stehen zur Wahl.
    expect(find.text('Rudergerät'), findsNothing);
    await tester.tap(find.text('Rad-Ergometer').last);
    await settle(tester);
    expect(find.text('Diese Woche 60 / 150 min'), findsOneWidget);
    expect(find.byKey(const ValueKey('cardio-stats-fitness')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'ohne Einheiten der zuletzt genutzten Sportart gilt die neueste',
    (tester) async {
      await seed(tester, start: DateTime(2026, 10, 19, 8));
      await seed(
        tester,
        start: DateTime(2026, 10, 20, 8),
        activityType: CardioActivityType.elliptical,
      );
      await tester.runAsync(
        () => harness.repository.preferences.update(
          (current) =>
              current.copyWith(lastActivityType: CardioActivityType.rowing),
        ),
      );
      await openArea(tester);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('cardio-stats-activity')),
          matching: find.text('Crosstrainer'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('Textgröße 2 mit Filter, Zonen, Form und Erholung läuft nicht '
      'über', (tester) async {
    await tester.runAsync(
      () => seedCardioPreferences(
        harness.repository.preferences,
        const CardioPreferenceValues(maxHeartRate: 180),
      ),
    );
    for (final (day, power, bpm) in [
      (5, 148.0, 138),
      (9, 152.0, 136),
      (14, 150.0, 133),
      (20, 151.0, 131),
    ]) {
      await seed(
        tester,
        start: DateTime(2026, 10, day, 8),
        bpm: bpm,
        power: power,
        recovery: (150, 124),
      );
    }
    // Die längste Sportart im Filter.
    await seed(
      tester,
      start: DateTime(2026, 10, 21, 8),
      activityType: CardioActivityType.skiErgometer,
      power: 140,
    );
    await openArea(tester, textScale: 2);
    expect(find.byKey(const ValueKey('cardio-stats-activity')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
