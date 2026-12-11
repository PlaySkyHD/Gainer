import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_draft.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/training/watch_metrics.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_live_screen.dart';

import '../training/training_test_support.dart';
import 'cardio_test_support.dart';

/// Energie und Distanz der Apple Watch in der Live-Ansicht (#831).
void main() {
  late CardioHarness harness;
  final t0 = DateTime.utc(2026, 10, 18, 10);
  final section = find.byKey(const ValueKey('cardio-live-watch'));
  const footnote =
      'Energie und Distanz misst die Apple Watch; Pausen zählen nicht mit.';

  setUp(() async {
    harness = await CardioHarness.create(
      now: t0,
      energyPeople: FixedEnergyPeople.man(),
    );
  });

  tearDown(() async => harness.dispose());

  /// Stand der Uhr nach [seconds] ab Start; die Zeit des iPhones folgt ihm.
  Future<void> watchReports(
    WidgetTester tester,
    int seconds, {
    required double kcal,
    double? meters,
  }) => tester.runAsync(() async {
    final at = t0.add(Duration(seconds: seconds));
    harness.now = at;
    harness.platform.watchMetrics = WatchMetricsReading(
      sessionId: harness.controller.active!.sessionId,
      atUtc: at,
      activeEnergyKcal: kcal,
      distanceMeters: meters,
    );
    await harness.controller.poll();
  });

  /// Startet [type] mit Puls 140 alle 5 s über 12 Minuten, sodass auch eine
  /// Pulsschätzung möglich wäre.
  Future<void> start(WidgetTester tester, CardioActivityType type) =>
      tester.runAsync(() async {
        await harness.controller.start(activityType: type);
        final platform = harness.platform;
        for (var second = 0; second < 720; second += 5) {
          platform.samples.add(
            CardioSample(
              sequence: platform.samples.length + 1,
              atUtc: t0.add(Duration(seconds: second + 1)),
              bpm: 140,
            ),
          );
        }
        platform
          ..latestBpm = 140
          ..latestAt = t0.add(const Duration(minutes: 12));
      });

  Future<void> openLive(WidgetTester tester, {double textScale = 1}) async {
    phoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        textScale: textScale,
        home: CardioLiveScreen(feature: harness.feature),
      ),
    );
    await pumpUi(tester);
  }

  testWidgets('Laufen mit Uhr zeigt Energie und Distanz ohne Schätzung', (
    tester,
  ) async {
    await start(tester, CardioActivityType.running);
    await watchReports(tester, 720, kcal: 212.3, meters: 3420);

    await openLive(tester);
    await scrollIntoView(tester, section);

    expect(find.text('212 kcal'), findsOneWidget);
    expect(find.text('3,42 km'), findsOneWidget);
    expect(find.text(footnote), findsOneWidget);
    expect(find.bySemanticsLabel('Energie 212 Kilokalorien'), findsOneWidget);
    expect(find.bySemanticsLabel('Distanz 3,42 Kilometer'), findsOneWidget);
    expect(find.byKey(const ValueKey('cardio-live-energy')), findsNothing);
    expect(find.text('Energie aus Puls geschätzt.'), findsNothing);
    expect(find.textContaining('≈'), findsNothing);
  });

  testWidgets('ohne Distanz der Uhr fehlt nur deren Zeile', (tester) async {
    await start(tester, CardioActivityType.rowing);
    await watchReports(tester, 720, kcal: 150);

    await openLive(tester);
    await scrollIntoView(tester, section);

    expect(find.text('150 kcal'), findsOneWidget);
    expect(find.text('Distanz'), findsNothing);
    expect(find.text(footnote), findsOneWidget);
  });

  testWidgets('in der Pause bleibt der Wert stehen', (tester) async {
    await start(tester, CardioActivityType.running);
    await watchReports(tester, 720, kcal: 212, meters: 3420);
    await tester.runAsync(harness.controller.pause);
    // Die Uhr misst in der Pause weiter; das zählt nicht.
    await watchReports(tester, 900, kcal: 240, meters: 3900);

    await openLive(tester);
    await scrollIntoView(tester, section);

    expect(find.text('212 kcal'), findsOneWidget);
    expect(find.text('3,42 km'), findsOneWidget);
  });

  testWidgets('ohne Uhrwerte bleibt die Pulsschätzung', (tester) async {
    await start(tester, CardioActivityType.indoorCycling);
    await tester.runAsync(() async {
      harness.now = t0.add(const Duration(minutes: 12));
      await harness.controller.poll();
    });

    await openLive(tester);
    final estimate = find.byKey(const ValueKey('cardio-live-energy'));
    await scrollIntoView(tester, estimate);

    expect(estimate, findsOneWidget);
    expect(section, findsNothing);
  });

  // Die Zeilen stapeln ab 1,5; 1,3 liegt knapp darunter.
  for (final scale in [1.3, 2.0]) {
    testWidgets('Uhrwerte bei Textgröße $scale ohne Überlauf', (tester) async {
      await start(tester, CardioActivityType.running);
      await watchReports(tester, 720, kcal: 1234, meters: 42195);

      await openLive(tester, textScale: scale);
      await scrollIntoView(tester, section);

      expect(find.text('1.234 kcal'), findsOneWidget);
      expect(find.text('42,2 km'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
