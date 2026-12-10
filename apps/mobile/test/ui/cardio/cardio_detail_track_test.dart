import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/cardio/gps_track.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_detail_screen.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_detail_track.dart';

import '../training/training_test_support.dart';
import 'cardio_test_support.dart';

/// Die Linie des Höhenprofils; ohne Strecke stehen nur die Summen da.
final _elevationProfile = find.byWidgetPredicate(
  (widget) => widget is CustomPaint && widget.painter is CardioElevationPainter,
);

/// Detail einer Einheit mit Strecke (#823). Strecke und Werte sind
/// synthetisch (am Nullpunkt nach Norden).
void main() {
  late CardioHarness harness;
  final noon = DateTime.utc(2026, 10, 18, 12);
  final start = DateTime.utc(2026, 10, 18, 8);

  setUp(() async {
    harness = await CardioHarness.create(now: noon);
  });

  tearDown(() async => harness.dispose());

  /// Fünf volle Kilometer (km 3 am schnellsten mit 4:58) und 300 m Rest;
  /// 5 km in 24:58.
  final runSplits = [
    const CardioSplit(
      index: 1,
      distanceM: 1000,
      activeSeconds: 302,
      elevationGainM: 12,
      averageHeartRateBpm: 141,
    ),
    const CardioSplit(
      index: 2,
      distanceM: 1000,
      activeSeconds: 300,
      elevationGainM: 8,
      averageHeartRateBpm: 148,
    ),
    const CardioSplit(
      index: 3,
      distanceM: 1000,
      activeSeconds: 298,
      elevationGainM: 4,
      averageHeartRateBpm: 152,
    ),
    const CardioSplit(
      index: 4,
      distanceM: 1000,
      activeSeconds: 299,
      elevationGainM: 10,
      averageHeartRateBpm: 154,
    ),
    const CardioSplit(
      index: 5,
      distanceM: 1000,
      activeSeconds: 299,
      elevationGainM: 6,
      averageHeartRateBpm: 155,
    ),
    const CardioSplit(
      index: 6,
      distanceM: 300,
      activeSeconds: 90,
      elevationGainM: 2,
      averageHeartRateBpm: 158,
    ),
  ];

  /// Strecke mit [count] Punkten alle [every] s mit [step] m, Höhe wellig.
  GpsTrack trackOf({int count = 54, double every = 29.4, double step = 100}) =>
      GpsTrack([
        for (var i = 0; i < count; i++)
          GpsTrackPoint(
            offsetMs: (i * every * 1000).round(),
            latitudeE6: (i * step / 111195 * 1e6).round(),
            longitudeE6: 0,
            altitudeDm: (1000 + 150 * math.sin(i / 5)).round(),
          ),
      ]);

  Future<CardioSession> seed(
    WidgetTester tester, {
    CardioActivityType type = CardioActivityType.running,
    DateTime? startedAt,
    double distanceKm = 5.3,
    int seconds = 1588,
    List<CardioSplit>? splits,
    List<CardioBestEffort> bestEfforts = const [
      CardioBestEffort(distanceM: 1000, seconds: 292, startOffsetSeconds: 0),
      CardioBestEffort(distanceM: 5000, seconds: 1498, startOffsetSeconds: 0),
    ],
    GpsTrack? track,
    bool withTrack = true,
  }) async {
    final begin = startedAt ?? start;
    final end = begin.add(Duration(seconds: seconds));
    final session = await tester.runAsync(
      () => harness.repository.saveFinished(
        CardioSession(
          sessionId: harness.repository.newSessionId(),
          activityType: type,
          startedAtUtc: begin,
          endedAtUtc: end,
          heartRateBpm: [
            for (var i = 0; i <= seconds ~/ 5; i++) 140 + (i % 20),
          ],
          rrIntervalsMs: const [],
          sensorName: 'Brustgurt',
          distanceKm: distanceKm,
          energyKcal: 412,
          energyMethod: UnitEnergyMethod.watch,
          trackStats: CardioTrackStats(
            elevationGainM: 42,
            elevationLossM: 38,
            splits: splits ?? runSplits,
            bestEfforts: bestEfforts,
          ),
          createdAtUtc: end,
          updatedAtUtc: end,
        ),
        track: withTrack ? (track ?? trackOf()) : null,
      ),
    );
    harness.now = noon;
    return session!;
  }

  /// Ein früherer Lauf mit 5 km in 25:40 und 1 km in 4:40.
  Future<void> seedEarlierRun(WidgetTester tester) => seed(
    tester,
    startedAt: DateTime.utc(2026, 10, 11, 8),
    bestEfforts: const [
      CardioBestEffort(distanceM: 1000, seconds: 280, startOffsetSeconds: 0),
      CardioBestEffort(distanceM: 5000, seconds: 1540, startOffsetSeconds: 0),
    ],
    withTrack: false,
  );

  Future<void> openDetail(
    WidgetTester tester,
    String sessionId, {
    double textScale = 1,
    double height = 2600,
  }) async {
    phoneSize(tester, height: height);
    await tester.pumpWidget(
      trainingTestApp(
        textScale: textScale,
        home: CardioDetailScreen(
          key: ValueKey(sessionId),
          feature: harness.feature,
          sessionId: sessionId,
        ),
      ),
    );
    await settle(tester);
  }

  final vertical = find.byWidgetPredicate(
    (widget) =>
        widget is Scrollable && widget.axisDirection == AxisDirection.down,
  );

  Future<void> reveal(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(finder, 300, scrollable: vertical.first);
    await tester.pump();
  }

  String readout(WidgetTester tester, String key) => tester
      .widget<GainerReadout>(
        find.descendant(
          of: find.byKey(ValueKey(key)),
          matching: find.byType(GainerReadout),
        ),
      )
      .value;

  testWidgets('Lauf: Kopf, Karte, Splits, Höhe und Bestzeiten', (tester) async {
    final semantics = tester.ensureSemantics();
    await seedEarlierRun(tester);
    final session = await seed(tester);
    await openDetail(tester, session.sessionId);

    expect(readout(tester, 'cardio-detail-track-distance'), '5,3');
    expect(find.text('KM · GPS'), findsOneWidget);
    expect(find.text('AKTIVE ZEIT'), findsOneWidget);
    expect(readout(tester, 'cardio-detail-track-time'), '26:28');
    expect(find.text('Ø /KM'), findsOneWidget);
    expect(readout(tester, 'cardio-detail-track-tempo'), '5:00');
    expect(readout(tester, 'cardio-detail-track-ascent'), '42');
    expect(readout(tester, 'cardio-detail-track-energy'), '412');
    expect(find.text('Apple Watch'), findsWidgets);
    expect(
      tester.getSemantics(
        find.byKey(const ValueKey('cardio-detail-track-distance')),
      ),
      matchesSemantics(label: 'Distanz 5,3 Kilometer, gemessen per GPS'),
    );

    expect(find.byKey(const ValueKey('cardio-detail-map')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('gainer-track-map-drawing')),
      findsOneWidget,
    );
    expect(find.text('langsamer'), findsOneWidget);
    expect(find.text('schneller'), findsOneWidget);
    expect(find.text('Distanz gemessen per GPS'), findsOneWidget);

    // Fünf Kilometer und der Rest, Kilometer 3 hervorgehoben.
    for (var index = 1; index <= 6; index++) {
      expect(find.byKey(ValueKey('cardio-split-$index')), findsOneWidget);
    }
    expect(find.text('0,3'), findsOneWidget);
    expect(find.text('4:58'), findsOneWidget);
    expect(
      tester.getSemantics(find.byKey(const ValueKey('cardio-split-3'))),
      matchesSemantics(
        label:
            'Kilometer 3, 4 Minuten 58 pro Kilometer, Puls 152, Anstieg 4 '
            'Meter, schnellster Kilometer',
      ),
    );
    expect(
      tester.getSemantics(find.byKey(const ValueKey('cardio-split-2'))).label,
      isNot(contains('schnellster')),
    );
    expect(
      tester.getSemantics(find.byKey(const ValueKey('cardio-split-6'))).label,
      startsWith('Rest 0,3 Kilometer'),
    );

    await reveal(tester, find.byKey(const ValueKey('cardio-detail-elevation')));
    expect(find.text('Anstieg 42 m · Abstieg 38 m'), findsOneWidget);
    expect(find.byType(CardioElevationCard), findsOneWidget);
    expect(_elevationProfile, findsOneWidget);

    final fiveK = find.byKey(const ValueKey('cardio-best-effort-5000'));
    await reveal(tester, fiveK);
    expect(
      find.descendant(of: fiveK, matching: find.text('5 km · 24:58')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: fiveK, matching: find.text('Neue Bestzeit')),
      findsOneWidget,
    );
    final oneK = find.byKey(const ValueKey('cardio-best-effort-1000'));
    expect(
      find.descendant(of: oneK, matching: find.text('1 km · 4:52')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: oneK, matching: find.text('Neue Bestzeit')),
      findsNothing,
    );

    // Pulskurve und Kennzahlen wie ohne Strecke.
    await reveal(tester, find.byKey(const ValueKey('cardio-detail-pulse')));
    expect(find.text('Kennzahlen'), findsOneWidget);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('erste Einheit der Sportart: jede Bestzeit ist neu', (
    tester,
  ) async {
    final session = await seed(tester);
    await openDetail(tester, session.sessionId);
    await reveal(tester, find.byKey(const ValueKey('cardio-best-effort-1000')));
    expect(find.text('Neue Bestzeit'), findsNWidgets(2));
  });

  testWidgets('Rad zeigt Ø km/h und km/h in den Splits', (tester) async {
    final session = await seed(
      tester,
      type: CardioActivityType.outdoorCycling,
      distanceKm: 21.3,
      seconds: 2700,
      splits: [
        for (var i = 1; i <= 21; i++)
          CardioSplit(index: i, distanceM: 1000, activeSeconds: 120 + i % 5),
        const CardioSplit(index: 22, distanceM: 300, activeSeconds: 40),
      ],
      bestEfforts: const [
        CardioBestEffort(
          distanceM: 10000,
          seconds: 1230,
          startOffsetSeconds: 0,
        ),
        CardioBestEffort(
          distanceM: 20000,
          seconds: 2480,
          startOffsetSeconds: 0,
        ),
      ],
      track: trackOf(count: 214, every: 12.6),
    );
    await openDetail(tester, session.sessionId);

    expect(find.text('Ø KM/H'), findsOneWidget);
    expect(readout(tester, 'cardio-detail-track-tempo'), '28,4');
    expect(find.text('Ø /KM'), findsNothing);
    final splits = find.byKey(const ValueKey('cardio-detail-splits'));
    expect(
      find.descendant(of: splits, matching: find.text('KM/H')),
      findsOneWidget,
    );
    // 1.000 m in 121 s: 29,8 km/h.
    expect(
      find.descendant(of: splits, matching: find.text('29,8')),
      findsWidgets,
    );
    expect(find.textContaining('/km'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ohne Strecke: Hinweis statt Karte, Splits und Kennzahlen', (
    tester,
  ) async {
    final session = await seed(tester, withTrack: false);
    await openDetail(tester, session.sessionId);

    expect(
      find.text('Strecke ohne Verbindung nicht verfügbar'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('cardio-detail-map')), findsNothing);
    expect(find.text('Distanz gemessen per GPS'), findsNothing);
    expect(find.byKey(const ValueKey('cardio-detail-splits')), findsOneWidget);
    // Höhe ohne Profil, nur die Summen.
    await reveal(tester, find.byKey(const ValueKey('cardio-detail-elevation')));
    expect(find.text('Anstieg 42 m · Abstieg 38 m'), findsOneWidget);
    expect(_elevationProfile, findsNothing);
    await reveal(tester, find.text('Kennzahlen'));
    expect(find.text('Kennzahlen'), findsOneWidget);
  });

  testWidgets('Distanz mit Strecke ist gemessen und nicht änderbar', (
    tester,
  ) async {
    final session = await seed(tester, distanceKm: 5.032);
    await openDetail(tester, session.sessionId);

    final row = find.byKey(const ValueKey('cardio-detail-distance-gps'));
    await reveal(tester, row);
    expect(find.byKey(const ValueKey('cardio-edit-ergometer')), findsNothing);
    expect(
      find.descendant(of: row, matching: find.text('Gemessen per GPS')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: row, matching: find.text('5,03 km')),
      findsOneWidget,
    );
    expect(tester.widget<GainerListRow>(row).onTap, isNull);

    // Werte bearbeiten: kcal ja, Distanz ohne Feld.
    final energy = find.byKey(const ValueKey('cardio-detail-energy'));
    await reveal(tester, energy);
    await tester.tap(energy);
    await settle(tester);
    expect(find.byKey(const ValueKey('cardio-field-distance')), findsNothing);
    expect(
      find.byKey(const ValueKey('cardio-field-distance-gps')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('cardio-field-power')), findsNothing);
    await tester.enterText(
      find.byKey(const ValueKey('cardio-field-energy')),
      '430',
    );
    await tester.tap(find.byKey(const ValueKey('cardio-ergometer-save')));
    await settle(tester);

    final stored = await tester.runAsync(
      () => harness.repository.readSession(session.sessionId),
    );
    expect(stored!.energyKcal, 430);
    // Unverändert, nicht auf zwei Stellen gerundet.
    expect(stored.distanceKm, 5.032);
  });

  testWidgets('Apple Health: gesichert mit bzw. ohne Strecke', (tester) async {
    final session = await seed(tester);
    await openDetail(tester, session.sessionId);
    final export = find.byKey(const ValueKey('cardio-export'));
    await reveal(tester, export);
    await tester.tap(export);
    await settle(tester);
    expect(harness.health.lastRoute, isNotNull);
    expect(
      find.text('In Apple Health gesichert (mit Strecke)'),
      findsOneWidget,
    );

    harness.health.routeAuthorized = false;
    final other = await seed(tester, startedAt: DateTime.utc(2026, 10, 17, 8));
    await openDetail(tester, other.sessionId);
    await reveal(tester, export);
    await tester.tap(export);
    await settle(tester);
    expect(
      find.text('In Apple Health gesichert (ohne Strecke)'),
      findsOneWidget,
    );
  });

  testWidgets('Antippen der Karte öffnet das Vollbild', (tester) async {
    final session = await seed(tester);
    await openDetail(tester, session.sessionId);

    await tester.tap(find.byKey(const ValueKey('cardio-detail-map')));
    await settle(tester);
    expect(find.byType(CardioTrackFullscreen), findsOneWidget);
    expect(find.text('langsamer'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey('cardio-track-fullscreen-close')),
    );
    await settle(tester);
    expect(find.byType(CardioTrackFullscreen), findsNothing);
  });

  for (final scale in [1.29, 1.3, 2.0]) {
    testWidgets('Textgröße $scale läuft nicht über', (tester) async {
      await seedEarlierRun(tester);
      final session = await seed(tester);
      await openDetail(tester, session.sessionId, textScale: scale);
      expect(tester.takeException(), isNull);

      for (final key in [
        'cardio-detail-splits',
        'cardio-detail-elevation',
        'cardio-best-effort-5000',
        'cardio-detail-pulse',
      ]) {
        await reveal(tester, find.byKey(ValueKey(key)));
        expect(tester.takeException(), isNull, reason: key);
      }
    });
  }
}
