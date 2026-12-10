import 'dart:math' as math;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_preferences.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/cardio/gps_track.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_detail_screen.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_live_screen.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_session_controller.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_start_sheet.dart';

import '../training/training_test_support.dart';
import 'cardio_test_support.dart';

/// Goldens der Einheiten mit Strecke (#823): Start-Sheet, Live-Seiten und
/// Detail. Feste Uhr mittags; Strecken synthetisch (am Nullpunkt, eine
/// Schleife nach Norden und zurück).
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  final noon = DateTime(2026, 10, 18, 12).toUtc();
  final morning = DateTime(2026, 10, 18, 8, 30).toUtc();

  /// Punkt [meters] auf einer fast geschlossenen, leicht gewellten Runde
  /// von [total] m um den Nullpunkt; Höhe wellig.
  GpsTrackPoint loopPoint(Duration offset, double meters, double total) {
    final angle = meters / total * 2 * math.pi * 0.9;
    final radius = total / 5.6;
    return GpsTrackPoint(
      offsetMs: offset.inMilliseconds,
      latitudeE6: (math.sin(angle) * radius * 1.2 / 111195 * 1e6).round(),
      longitudeE6:
          ((1 - math.cos(angle) + 0.08 * math.sin(angle * 5)) *
                  radius *
                  0.7 /
                  111195 *
                  1e6)
              .round(),
      altitudeDm: (1000 + 120 * math.sin(meters / total * 9)).round(),
    );
  }

  /// Runde mit wechselndem Tempo: [count] Punkte im Abstand von [step] m,
  /// [seconds] s je Punkt (±15 % im Wechsel je Achtel der Strecke).
  List<GpsTrackPoint> loop({
    required int count,
    required double step,
    required double seconds,
  }) {
    final total = (count - 1) * step;
    var elapsed = 0.0;
    return [
      for (var i = 0; i < count; i++)
        () {
          final point = loopPoint(
            Duration(milliseconds: (elapsed * 1000).round()),
            i * step,
            total,
          );
          final faster = (i * step * 8 / total).floor() % 2 == 0;
          elapsed += seconds * (faster ? 0.85 : 1.15);
          return point;
        }(),
    ];
  }

  Future<CardioHarness> harnessAt(WidgetTester tester, DateTime now) async {
    final harness = await tester.runAsync(() => CardioHarness.create(now: now));
    addTearDown(() => tester.runAsync(harness!.dispose));
    return harness!;
  }

  Widget sheetOpener(CardioHarness harness) => Builder(
    builder: (context) => CupertinoPageScaffold(
      child: Center(
        child: CupertinoButton(
          onPressed: () => showCardioStartSheet(context, harness.feature),
          child: const Text('open'),
        ),
      ),
    ),
  );

  for (final (label, authorization) in [
    ('', LocationAuthorization.whenInUse),
    ('_denied', LocationAuthorization.denied),
  ]) {
    testWidgets('Start-Sheet mit Strecke$label', (tester) async {
      phoneSize(tester, height: 1100);
      final harness = await harnessAt(tester, noon);
      harness.controller
        ..gpsPlatform = (FakeGps()..authorization = authorization)
        ..openSettings = () async {};
      await tester.runAsync(
        () => harness.repository.preferences.write(
          const CardioPreferenceValues(
            lastActivityType: CardioActivityType.running,
          ),
        ),
      );
      await tester.pumpWidget(trainingTestApp(home: sheetOpener(harness)));
      await tester.tap(find.text('open'));
      await pumpUi(tester);

      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(CupertinoApp),
        matchesGoldenFile('goldens/cardio_start_track${label}_light.png'),
      );
    }, tags: ['golden']);
  }

  /// Lauf über 3,4 km seit 8:30 mit Puls 151 im Band 140–160.
  Future<CardioHarness> runningLive(
    WidgetTester tester, {
    CardioActivityType type = CardioActivityType.running,
    bool autoPaused = false,
  }) async {
    final harness = await harnessAt(tester, morning);
    final gps = FakeGps();
    harness.controller.gpsPlatform = gps;
    final cycling = type.isCycling;
    final points = loop(
      count: cycling ? 90 : 170,
      step: cycling ? 50 : 20,
      seconds: cycling ? 6.4 : 6.2,
    );
    gps.points.addAll(points);
    final last = morning.add(Duration(milliseconds: points.last.offsetMs));
    await tester.runAsync(() async {
      if (autoPaused) {
        await harness.repository.preferences.updateOutdoor(
          (current) => current.copyWith(autoPauseEnabled: true),
        );
      }
      await harness.controller.start(
        activityType: type,
        zone: const CardioTargetZone(lowBpm: 140, highBpm: 160),
        recordTrack: true,
      );
      harness
        ..now = last.add(const Duration(seconds: 1))
        ..platform.latestBpm = 151
        ..platform.latestAt = last;
      gps.location = GpsLocationFix(
        atUtc: harness.now,
        horizontalAccuracyMeters: 5,
        speedMetersPerSecond: 3,
      );
      await harness.controller.poll();
      if (!autoPaused) return;
      for (var second = 2; second <= 10; second++) {
        harness.now = last.add(Duration(seconds: second));
        gps.location = GpsLocationFix(
          atUtc: harness.now,
          horizontalAccuracyMeters: 5,
          speedMetersPerSecond: 0.1,
        );
        await harness.controller.poll();
      }
      harness.now = last.add(const Duration(seconds: 34));
    });
    return harness;
  }

  Future<void> openLive(
    WidgetTester tester,
    CardioHarness harness, {
    Brightness brightness = Brightness.light,
    double textScale = 1,
    double height = 1100,
  }) async {
    phoneSize(tester, height: height);
    await tester.pumpWidget(
      trainingTestApp(
        brightness: brightness,
        textScale: textScale,
        home: CardioLiveScreen(feature: harness.feature),
      ),
    );
    await pumpUi(tester);
  }

  for (final brightness in Brightness.values) {
    testWidgets('Live „Werte“ mit Strecke ${brightness.name}', (tester) async {
      final harness = await runningLive(tester);
      await openLive(tester, harness, brightness: brightness);
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(CardioLiveScreen),
        matchesGoldenFile('goldens/cardio_live_track_${brightness.name}.png'),
      );
    }, tags: ['golden']);
  }

  testWidgets('Live „Werte“ auf dem Rad', (tester) async {
    final harness = await runningLive(
      tester,
      type: CardioActivityType.outdoorCycling,
    );
    await openLive(tester, harness);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(CardioLiveScreen),
      matchesGoldenFile('goldens/cardio_live_track_bike_light.png'),
    );
  }, tags: ['golden']);

  testWidgets('Live „Karte“ ohne Verbindung', (tester) async {
    final harness = await runningLive(tester);
    await openLive(tester, harness);
    await tester.tap(find.byKey(const ValueKey('cardio-live-page-Karte')));
    await pumpUi(tester);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(CardioLiveScreen),
      matchesGoldenFile('goldens/cardio_live_track_map_light.png'),
    );
  }, tags: ['golden']);

  testWidgets('Live automatisch pausiert', (tester) async {
    final harness = await runningLive(tester, autoPaused: true);
    await openLive(tester, harness);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(CardioLiveScreen),
      matchesGoldenFile('goldens/cardio_live_track_autopause_light.png'),
    );
  }, tags: ['golden']);

  testWidgets('Live mit Strecke bei Textgröße 2', (tester) async {
    final harness = await runningLive(tester);
    await openLive(tester, harness, textScale: 2, height: 1600);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(CardioLiveScreen),
      matchesGoldenFile('goldens/cardio_live_track_scale2_light.png'),
    );
  }, tags: ['golden']);

  /// Gespeicherte Einheit mit Strecke vom Vormittag; ein früherer Lauf
  /// liefert die Bestzeiten zum Vergleich.
  Future<(CardioHarness, String)> savedTrack(
    WidgetTester tester, {
    CardioActivityType type = CardioActivityType.running,
    bool withTrack = true,
  }) async {
    final harness = await harnessAt(tester, noon);
    final cycling = type.isCycling;
    final points = loop(
      count: cycling ? 220 : 266,
      step: cycling ? 100 : 20,
      seconds: cycling ? 12.7 : 6,
    );
    final track = GpsTrack(points);
    final analysis = GpsTrackAnalysis.of(
      track: track,
      pauses: const [],
      activityType: type,
      heartRateBpm: [for (var i = 0; i < 700; i++) 138 + (i % 23)],
    );
    final seconds = (points.last.offsetMs / 1000).ceil();
    final id = await tester.runAsync(() async {
      await harness.repository.saveFinished(
        CardioSession(
          sessionId: harness.repository.newSessionId(),
          activityType: type,
          startedAtUtc: morning.subtract(const Duration(days: 7)),
          endedAtUtc: morning
              .subtract(const Duration(days: 7))
              .add(Duration(seconds: seconds + 60)),
          heartRateBpm: const [],
          rrIntervalsMs: const [],
          distanceKm: analysis.distanceKm,
          trackStats: CardioTrackStats(
            bestEfforts: [
              for (final effort in analysis.bestEfforts)
                CardioBestEffort(
                  distanceM: effort.distanceM,
                  seconds: effort.seconds + (effort.distanceM > 1000 ? 30 : -5),
                  startOffsetSeconds: 0,
                ),
            ],
          ),
          createdAtUtc: morning.subtract(const Duration(days: 7)),
          updatedAtUtc: morning.subtract(const Duration(days: 7)),
        ),
      );
      final end = morning.add(Duration(seconds: seconds));
      final saved = await harness.repository.saveFinished(
        CardioSession(
          sessionId: harness.repository.newSessionId(),
          activityType: type,
          startedAtUtc: morning,
          endedAtUtc: end,
          targetZone: const CardioTargetZone(lowBpm: 140, highBpm: 160),
          heartRateBpm: [
            for (var i = 0; i <= seconds ~/ 5; i++)
              (i < 24 ? 110 + i * 1.3 : 142 + (i % 17)).round(),
          ],
          rrIntervalsMs: const [],
          sensorName: 'Brustgurt',
          distanceKm: analysis.distanceKm,
          energyKcal: cycling ? 655 : 382,
          energyMethod: UnitEnergyMethod.watch,
          trackStats: CardioTrackStats(
            elevationGainM: analysis.elevationGainM,
            elevationLossM: analysis.elevationLossM,
            splits: analysis.splits,
            bestEfforts: analysis.bestEfforts,
          ),
          createdAtUtc: end,
          updatedAtUtc: end,
        ),
        track: withTrack ? track : null,
      );
      harness.now = noon;
      return saved.sessionId;
    });
    return (harness, id!);
  }

  Future<void> openDetail(
    WidgetTester tester,
    CardioHarness harness,
    String sessionId, {
    Brightness brightness = Brightness.light,
    double textScale = 1,
    double height = 2300,
  }) async {
    phoneSize(tester, height: height);
    await tester.pumpWidget(
      trainingTestApp(
        brightness: brightness,
        textScale: textScale,
        home: CardioDetailScreen(
          feature: harness.feature,
          sessionId: sessionId,
        ),
      ),
    );
    await settle(tester);
  }

  for (final brightness in Brightness.values) {
    testWidgets('Detail Lauf mit Strecke ${brightness.name}', (tester) async {
      final (harness, id) = await savedTrack(tester);
      await openDetail(tester, harness, id, brightness: brightness);
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(CardioDetailScreen),
        matchesGoldenFile('goldens/cardio_detail_track_${brightness.name}.png'),
      );
    }, tags: ['golden']);
  }

  testWidgets('Detail Rad draußen', (tester) async {
    final (harness, id) = await savedTrack(
      tester,
      type: CardioActivityType.outdoorCycling,
    );
    await openDetail(tester, harness, id, height: 2900);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(CardioDetailScreen),
      matchesGoldenFile('goldens/cardio_detail_track_bike_light.png'),
    );
  }, tags: ['golden']);

  testWidgets('Detail ohne abrufbare Strecke', (tester) async {
    final (harness, id) = await savedTrack(tester, withTrack: false);
    await openDetail(tester, harness, id, height: 2200);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(CardioDetailScreen),
      matchesGoldenFile('goldens/cardio_detail_track_unavailable_light.png'),
    );
  }, tags: ['golden']);

  testWidgets('Detail mit Strecke bei Textgröße 2', (tester) async {
    final (harness, id) = await savedTrack(tester);
    await openDetail(tester, harness, id, textScale: 2, height: 3900);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(CardioDetailScreen),
      matchesGoldenFile('goldens/cardio_detail_track_scale2_light.png'),
    );
  }, tags: ['golden']);
}
