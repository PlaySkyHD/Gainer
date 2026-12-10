import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/training/watch_metrics.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_format.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_live_screen.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_live_track.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_session_controller.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_zone_bar.dart';

import '../core/signal_budget.dart';
import '../training/training_test_support.dart';
import 'cardio_test_support.dart';

/// Live-Seiten „Werte“ und „Karte“ einer Einheit mit Strecke (#823). Alle
/// Punkte sind synthetisch (am Nullpunkt nach Norden).
void main() {
  late CardioHarness harness;
  late FakeGps gps;
  final t0 = DateTime.utc(2026, 10, 18, 10);

  setUp(() async {
    harness = await CardioHarness.create(now: t0);
    gps = FakeGps();
    harness.controller.gpsPlatform = gps;
  });

  tearDown(() async => harness.dispose());

  void at(Duration offset) => harness.now = t0.add(offset);

  /// Ort jetzt mit [speed] m/s und [accuracy] m Genauigkeit.
  void located({double speed = 3, double accuracy = 5}) =>
      gps.location = GpsLocationFix(
        atUtc: harness.now,
        horizontalAccuracyMeters: accuracy,
        speedMetersPerSecond: speed,
      );

  /// Punkte alle [every] mit [step] m bis [until] m; danach steht die Uhr
  /// eine Sekunde nach dem letzten Punkt.
  void route({
    required Duration every,
    required double step,
    required double until,
  }) {
    var i = 0;
    for (; i * step <= until; i++) {
      gps.addPoint(every * i, i * step);
    }
    at(every * (i - 1) + const Duration(seconds: 1));
  }

  /// Lauf über 4,215 km mit 5:12 pro km (15 m alle 4,68 s), Puls 132.
  Future<void> startRun(
    WidgetTester tester, {
    CardioTargetZone? zone = const CardioTargetZone(lowBpm: 125, highBpm: 140),
  }) => tester.runAsync(() async {
    await harness.controller.start(
      activityType: CardioActivityType.running,
      zone: zone,
      recordTrack: true,
    );
    route(every: const Duration(milliseconds: 4680), step: 15, until: 4215);
    located();
    harness.platform
      ..latestBpm = 132
      ..latestAt = harness.now;
    await harness.controller.poll();
  });

  /// Radtour über 2,1 km mit 28,4 km/h (100 m alle 12,676 s).
  Future<void> startRide(WidgetTester tester) => tester.runAsync(() async {
    await harness.controller.start(
      activityType: CardioActivityType.outdoorCycling,
      zone: const CardioTargetZone(lowBpm: 125, highBpm: 140),
      recordTrack: true,
    );
    route(every: const Duration(milliseconds: 12676), step: 100, until: 2100);
    located(speed: 7.9);
    harness.platform
      ..latestBpm = 128
      ..latestAt = harness.now;
    await harness.controller.poll();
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

  Finder inTile(String key, String text) => find.descendant(
    of: find.byKey(ValueKey(key)),
    matching: find.text(text, findRichText: true),
  );

  String readout(WidgetTester tester, String key) => tester
      .widget<GainerReadout>(
        find.descendant(
          of: find.byKey(ValueKey(key)),
          matching: find.byType(GainerReadout),
        ),
      )
      .value;

  final vertical = find.byWidgetPredicate(
    (widget) =>
        widget is Scrollable && widget.axisDirection == AxisDirection.down,
  );

  Future<void> reveal(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(finder, 200, scrollable: vertical.first);
    await tester.pump();
  }

  Future<void> showMap(WidgetTester tester) async {
    final dot = find.byKey(const ValueKey('cardio-live-page-Karte'));
    await reveal(tester, dot);
    await tester.tap(dot);
    await pumpUi(tester);
  }

  testWidgets('Werte beim Laufen: Distanz, Tempo, Ø, letzter Kilometer', (
    tester,
  ) async {
    await startRun(tester);
    await openLive(tester);

    expect(find.byKey(const ValueKey('cardio-live-track')), findsOneWidget);
    expect(find.text('GPS gut'), findsOneWidget);
    expect(readout(tester, 'cardio-track-distance'), '4,21');
    expect(readout(tester, 'cardio-track-tempo'), '5:12');
    expect(readout(tester, 'cardio-track-average'), '5:12');
    expect(readout(tester, 'cardio-track-pulse'), '132');
    expect(inTile('cardio-track-tempo', 'Tempo'), findsNothing);
    expect(find.text('Letzter Kilometer · km 4 · 5:12'), findsOneWidget);
    // Zonenband und Zonenstatus wie ohne Strecke.
    expect(find.byType(CardioZoneBar), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('cardio-track-pulse')),
        matching: find.byType(CardioZoneStatus),
      ),
      findsOneWidget,
    );
    // Der Puls-Hero ohne Strecke fehlt.
    expect(find.byKey(const ValueKey('cardio-live-bpm')), findsNothing);
    expect(find.byKey(const ValueKey('cardio-pause')), findsOneWidget);
    expect(find.byKey(const ValueKey('cardio-finish')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('höchstens vier Signalgruppen, Werte und Karte', (tester) async {
    await startRun(tester);
    await openLive(tester);
    expectSignalBudget(tester);
    await showMap(tester);
    expectSignalBudget(tester);
  });

  testWidgets('VoiceOver liest Tempo und GPS-Zustand', (tester) async {
    final semantics = tester.ensureSemantics();
    await startRun(tester);
    await openLive(tester);

    expect(
      tester.getSemantics(find.byKey(const ValueKey('cardio-track-tempo'))),
      matchesSemantics(label: 'Tempo 5 Minuten 12 pro Kilometer'),
    );
    expect(
      tester.getSemantics(find.byKey(const ValueKey('cardio-gps-status'))),
      matchesSemantics(label: 'GPS gut'),
    );
    expect(
      tester.getSemantics(find.byKey(const ValueKey('cardio-track-distance'))),
      matchesSemantics(label: 'Distanz 4,21 Kilometer'),
    );
    semantics.dispose();
  });

  testWidgets('GPS-Zustand folgt der Genauigkeit', (tester) async {
    await startRun(tester);
    await tester.runAsync(() async {
      located(accuracy: 18);
      await harness.controller.poll();
    });
    await openLive(tester);
    expect(find.text('GPS schwach'), findsOneWidget);

    await tester.runAsync(() async {
      located(accuracy: 40);
      await harness.controller.poll();
    });
    await pumpUi(tester);
    expect(find.text('GPS sucht …'), findsOneWidget);
  });

  testWidgets('Rad zeigt km/h statt Tempo pro Kilometer', (tester) async {
    await startRide(tester);
    await openLive(tester);

    expect(readout(tester, 'cardio-track-tempo'), '28,4');
    expect(inTile('cardio-track-tempo', 'KM/H'), findsOneWidget);
    expect(inTile('cardio-track-average', 'Ø KM/H'), findsOneWidget);
    expect(find.text('Letzter Kilometer · km 2 · 28 km/h'), findsOneWidget);
    expect(find.textContaining('/km'), findsNothing);
  });

  testWidgets('Karte ohne Verbindung: Linie und Hinweis', (tester) async {
    await startRun(tester);
    await openLive(tester);
    await showMap(tester);

    expect(
      find.byKey(const ValueKey('gainer-track-map-drawing')),
      findsOneWidget,
    );
    expect(find.text(cardioLiveMapOffline), findsOneWidget);
    expect(find.byKey(const ValueKey('cardio-track-map-page')), findsOneWidget);
    // Die Aufzeichnung läuft weiter: neue Punkte kommen auf die Karte.
    final before = harness.controller.liveTrack!.pointCount;
    await tester.runAsync(() async {
      gps.addPoint(
        harness.now.difference(t0) + const Duration(seconds: 3),
        4230,
      );
      at(harness.now.difference(t0) + const Duration(seconds: 4));
      located();
      await harness.controller.poll();
    });
    await pumpUi(tester);
    expect(harness.controller.liveTrack!.pointCount, before + 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Auto-Pause: Hinweis, Dauer grau, Tempo „–“', (tester) async {
    await tester.runAsync(
      () => harness.repository.preferences.updateOutdoor(
        (current) => current.copyWith(autoPauseEnabled: true),
      ),
    );
    await startRun(tester);
    final stopped = harness.now.difference(t0);
    await tester.runAsync(() async {
      for (var second = 1; second <= 9; second++) {
        at(stopped + Duration(seconds: second));
        located(speed: 0.2);
        await harness.controller.poll();
      }
    });
    expect(harness.controller.isAutoPaused, isTrue);
    at(stopped + const Duration(seconds: 33));
    await openLive(tester);

    expect(find.text('Automatisch pausiert · seit 0:24'), findsOneWidget);
    expect(readout(tester, 'cardio-track-tempo'), '–');
    final duration = tester.widget<GainerReadout>(
      find.descendant(
        of: find.byKey(const ValueKey('cardio-track-duration')),
        matching: find.byType(GainerReadout),
      ),
    );
    final colors = GainerDesign.colorsOf(
      tester.element(find.byKey(const ValueKey('cardio-track-duration'))),
    );
    expect(duration.color, colors.secondaryText);
    final finish = find.byKey(const ValueKey('cardio-finish'));
    await reveal(tester, finish);
    expect(find.text('Fortsetzen'), findsOneWidget);
    expect(find.text('Beenden'), findsOneWidget);
  });

  testWidgets('Uhr bei Strecke: Energie ohne Distanz der Uhr', (tester) async {
    await startRun(tester);
    await tester.runAsync(() async {
      harness.platform.watchMetrics = WatchMetricsReading(
        sessionId: harness.controller.active!.sessionId,
        atUtc: harness.now,
        activeEnergyKcal: 212,
        distanceMeters: 3420,
      );
      await harness.controller.poll();
    });
    await openLive(tester);
    final watch = find.byKey(const ValueKey('cardio-live-watch'));
    await tester.ensureVisible(watch);
    await tester.pump();

    expect(
      find.descendant(of: watch, matching: find.text('212 kcal')),
      findsOneWidget,
    );
    expect(find.text('3,42 km'), findsNothing);
    expect(
      find.text('Energie misst die Apple Watch; Pausen zählen nicht mit.'),
      findsOneWidget,
    );
    expect(readout(tester, 'cardio-track-distance'), '4,21');
  });

  testWidgets('ohne Strecke bleibt die Live-Ansicht wie bisher', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await harness.controller.start(
        activityType: CardioActivityType.running,
        zone: const CardioTargetZone(lowBpm: 125, highBpm: 140),
      );
      at(const Duration(seconds: 90));
      await harness.controller.poll();
    });
    await openLive(tester);

    expect(find.byKey(const ValueKey('cardio-live-track')), findsNothing);
    expect(find.byType(CardioGpsStatus), findsNothing);
    expect(find.byKey(const ValueKey('cardio-live-bpm')), findsOneWidget);
    expect(find.byKey(const ValueKey('cardio-live-stats')), findsOneWidget);
  });

  testWidgets('Seitenpunkte wechseln die Seite und lesen ihren Namen', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await startRun(tester);
    await openLive(tester);
    final values = find.byKey(const ValueKey('cardio-live-page-Werte'));
    expect(
      tester.getSemantics(values),
      matchesSemantics(
        label: 'Seite Werte, 1 von 2',
        isButton: true,
        hasSelectedState: true,
        isSelected: true,
        hasTapAction: true,
      ),
    );
    await showMap(tester);
    expect(
      tester.getSemantics(find.byKey(const ValueKey('cardio-live-page-Karte'))),
      matchesSemantics(
        label: 'Seite Karte, 2 von 2',
        isButton: true,
        hasSelectedState: true,
        isSelected: true,
        hasTapAction: true,
      ),
    );

    await reveal(tester, values);
    await tester.tap(values);
    await pumpUi(tester);
    expect(find.text('Letzter Kilometer · km 4 · 5:12'), findsOneWidget);
    semantics.dispose();
  });

  for (final scale in [1.0, 1.29, 1.3, 2.0]) {
    testWidgets('Kacheln bei Textgröße $scale ohne Überlauf', (tester) async {
      await startRun(tester);
      await openLive(tester, textScale: scale);
      expect(tester.takeException(), isNull);

      final distance = tester.getTopLeft(
        find.byKey(const ValueKey('cardio-track-distance')),
      );
      final tempo = tester.getTopLeft(
        find.byKey(const ValueKey('cardio-track-tempo')),
      );
      if (scale >= 1.3) {
        // Untereinander: Kennung links, Wert rechts.
        expect(tempo.dy, greaterThan(distance.dy));
        expect(tempo.dx, distance.dx);
      } else {
        expect(tempo.dy, distance.dy);
        expect(tempo.dx, greaterThan(distance.dx));
      }

      await showMap(tester);
      expect(tester.takeException(), isNull);
    });
  }
}
