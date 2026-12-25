import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_preferences.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_repository.dart';
import 'package:gainer_mobile/data/repositories/training/training_preferences.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_draft.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/training/watch_metrics.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_session_controller.dart';

import 'cardio_test_support.dart';

/// Einheiten mit Strecke im Controller (#823). Alle Punkte sind synthetisch
/// (am Nullpunkt nach Norden).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final t0 = DateTime.utc(2026, 10, 18, 10);
  late CardioHarness harness;
  late FakeGps gps;
  late CardioSessionController controller;

  void at(int seconds) => harness.now = t0.add(Duration(seconds: seconds));

  setUp(() async {
    harness = await CardioHarness.create(now: t0);
    gps = FakeGps();
    controller = harness.controller..gpsPlatform = gps;
  });

  tearDown(() async => harness.dispose());

  /// Neuer Controller auf derselben Datenbank, wie nach einem Neustart der
  /// App.
  CardioSessionController restartedController({bool autoPoll = false}) {
    final restarted = CardioSessionController(
      repository: harness.repository,
      platform: harness.platform,
      notifications: FakeNotifications(),
      trainingPreferences: TrainingPreferences(store: harness.store),
      autoPoll: autoPoll,
      clock: () => harness.now,
    )..gpsPlatform = gps;
    addTearDown(restarted.dispose);
    return restarted;
  }

  Future<void> startTrack({
    CardioActivityType type = CardioActivityType.running,
  }) => controller.start(activityType: type, recordTrack: true);

  /// Ort jetzt mit [speed] m/s und 5 m Genauigkeit.
  void moving(double speed) => gps.location = GpsLocationFix(
    atUtc: harness.now,
    horizontalAccuracyMeters: 5,
    speedMetersPerSecond: speed,
  );

  Future<void> enableAutoPause() => harness.repository.preferences
      .updateOutdoor((current) => current.copyWith(autoPauseEnabled: true));

  Future<void> enableVoice() => harness.repository.preferences.update(
    (current) => current.copyWith(voiceEnabled: true),
  );

  /// Punkte alle [everySeconds] s mit [stepMeters] m bis [untilMeters].
  void route({
    required int everySeconds,
    required double stepMeters,
    required double untilMeters,
    int fromStep = 0,
  }) {
    for (var i = fromStep; i * stepMeters <= untilMeters; i++) {
      gps.addPoint(Duration(seconds: i * everySeconds), i * stepMeters);
    }
  }

  group('Start', () {
    test('fragt die Freigabe nur, solange sie offen ist', () async {
      gps.authorization = LocationAuthorization.notDetermined;
      await startTrack();
      expect(gps.permissionRequests, 1);
      expect(controller.recordsTrack, isTrue);
      expect(controller.active!.trackRecording, isTrue);
      expect(gps.calls, ['start(paused: false)']);
      expect(gps.recordingSessionId, controller.active!.sessionId);
      expect(controller.gpsSignal, GpsSignal.searching);
      expect((await harness.repository.readDraft())!.trackRecording, isTrue);
    });

    test('aus einem Cardio-Block merkt er die Wahl nicht (#1186)', () async {
      Future<bool> remembered() async =>
          (await harness.repository.preferences.readOutdoor()).recordsTrack(
            CardioActivityType.running,
          );
      expect(await remembered(), isTrue);

      await controller.start(
        activityType: CardioActivityType.running,
        block: const CardioBlockLink(cardioBlockId: 'block-1', minutes: 5),
      );
      await pumpEventQueue();

      expect(await remembered(), isTrue);
    });

    test('mit Freigabe kein Dialog', () async {
      await startTrack();
      expect(gps.permissionRequests, 0);
      expect(controller.recordsTrack, isTrue);
    });

    for (final denied in [
      LocationAuthorization.denied,
      LocationAuthorization.reducedAccuracy,
    ]) {
      test('ohne passende Freigabe ($denied) startet nichts', () async {
        gps.authorization = denied;
        await expectLater(
          startTrack(),
          throwsA(
            isA<CardioLocationPermissionException>()
                .having((e) => e.authorization, 'authorization', denied)
                .having(
                  (e) => e.reducedAccuracy,
                  'reducedAccuracy',
                  denied == LocationAuthorization.reducedAccuracy,
                ),
          ),
        );
        expect(controller.isRunning, isFalse);
        expect(await harness.repository.readDraft(), isNull);
        expect(harness.platform.started, isEmpty);
        expect(gps.calls, isEmpty);
      });
    }

    test('abgelehnter Dialog startet nichts', () async {
      gps
        ..authorization = LocationAuthorization.notDetermined
        ..requestResult = LocationAuthorization.denied;
      await expectLater(
        startTrack(),
        throwsA(isA<CardioLocationPermissionException>()),
      );
      expect(controller.isRunning, isFalse);
    });

    test('Sportart ohne GPS und Schalter aus laufen ohne Strecke', () async {
      await controller.start(
        activityType: CardioActivityType.rowing,
        recordTrack: true,
      );
      expect(controller.recordsTrack, isFalse);
      expect(controller.canRecordTrack(CardioActivityType.rowing), isFalse);
      expect(gps.calls, isEmpty);
      expect(gps.permissionRequests, 0);
      await controller.discard();

      await controller.start(activityType: CardioActivityType.running);
      expect(controller.recordsTrack, isFalse);
      expect(controller.gpsSignal, isNull);
      expect(controller.liveTrack, isNull);
      expect(gps.calls, isEmpty);
    });

    test('ohne GPS bietet keine Sportart eine Strecke an', () async {
      controller.gpsPlatform = null;
      expect(controller.canRecordTrack(CardioActivityType.running), isFalse);
      await startTrack();
      expect(controller.recordsTrack, isFalse);
    });

    test('merkt den Schalter je Sportart', () async {
      await controller.start(activityType: CardioActivityType.hiking);
      await pumpEventQueue();
      final outdoor = await harness.repository.preferences.readOutdoor();
      expect(outdoor.recordsTrack(CardioActivityType.hiking), isFalse);
      expect(outdoor.recordsTrack(CardioActivityType.running), isTrue);
    });

    test('Start mit letzten Werten nimmt den gemerkten Schalter', () async {
      final preferences = harness.repository.preferences;
      await preferences.update(
        (current) =>
            current.copyWith(lastActivityType: CardioActivityType.hiking),
      );
      await controller.startWithLastValues();
      expect(controller.recordsTrack, isTrue);
      await controller.discard();

      await preferences.writeTrackRecording(CardioActivityType.hiking, false);
      await controller.startWithLastValues();
      expect(controller.recordsTrack, isFalse);
    });
  });

  group('Aufzeichnung', () {
    test(
      'liest neue Punkte, Pause und Fortsetzen gehen an den Recorder',
      () async {
        await startTrack();
        route(everySeconds: 5, stepMeters: 20, untilMeters: 100);
        at(26);
        await controller.poll();
        expect(controller.liveTrackPoints(), hasLength(6));
        expect(controller.liveTrackPoints(4), hasLength(2));
        expect(controller.liveMeasuredDistanceMeters, closeTo(100, 0.5));
        expect(controller.liveTrack!.pointCount, 6);

        at(30);
        await controller.pause();
        expect(gps.calls.last, 'pause');
        // In der Pause nimmt der Recorder keine Punkte an.
        at(60);
        await controller.poll();
        expect(controller.liveTrackPoints(), hasLength(6));
        expect(controller.liveTrack!.current, isNull);

        await controller.resume();
        expect(gps.calls.last, 'resume');
        gps
          ..addPoint(const Duration(seconds: 62), 140)
          ..addPoint(const Duration(seconds: 67), 160);
        at(68);
        await controller.poll();
        expect(controller.liveTrackPoints(), hasLength(8));
        expect(controller.liveTrackSegmentStarts, [0, 6]);
        // Keine Linie über die Pause: 100 m + 20 m.
        expect(controller.liveMeasuredDistanceMeters, closeTo(120, 0.5));
      },
    );

    test('ein Lesefehler hält die Einheit nicht an', () async {
      await startTrack();
      gps
        ..addPoint(Duration.zero, 0)
        ..readFailure = StateError('GPS weg');
      at(5);
      await controller.poll();
      expect(controller.isRunning, isTrue);
      await controller.poll();
      expect(controller.liveTrackPoints(), hasLength(1));
    });

    test('GPS-Zustand folgt Genauigkeit und Alter des Orts', () async {
      await startTrack();
      at(10);
      gps.location = GpsLocationFix(
        atUtc: harness.now,
        horizontalAccuracyMeters: 8,
      );
      await controller.poll();
      expect(controller.gpsSignal, GpsSignal.good);
      gps.location = GpsLocationFix(
        atUtc: harness.now,
        horizontalAccuracyMeters: 18,
      );
      await controller.poll();
      expect(controller.gpsSignal, GpsSignal.weak);
      at(21);
      expect(controller.gpsSignal, GpsSignal.searching);
    });

    test('Uhr zeigt die GPS-Distanz vor der Uhrdistanz', () async {
      await startTrack();
      final id = controller.active!.sessionId;
      at(60);
      harness.platform.watchMetrics = WatchMetricsReading(
        sessionId: id,
        atUtc: harness.now,
        activeEnergyKcal: 10,
        distanceMeters: 0,
      );
      await controller.poll();
      at(120);
      harness.platform.watchMetrics = WatchMetricsReading(
        sessionId: id,
        atUtc: harness.now,
        activeEnergyKcal: 20,
        distanceMeters: 300,
      );
      await controller.poll();
      final watchOnly = controller.liveMeasuredDistanceMeters;
      expect(watchOnly, greaterThan(0));

      route(everySeconds: 10, stepMeters: 40, untilMeters: 200);
      await controller.poll();
      expect(controller.liveMeasuredDistanceMeters, closeTo(200, 0.5));
    });
  });

  group('Auto-Pause', () {
    test('pausiert nach 8 s im Stand und setzt nach 3 s fort', () async {
      await enableAutoPause();
      await startTrack();
      for (var second = 1; second <= 8; second++) {
        at(second);
        moving(0.2);
        await controller.poll();
      }
      expect(controller.isPaused, isFalse);
      at(9);
      moving(0.2);
      await controller.poll();
      expect(controller.isPaused, isTrue);
      expect(controller.isAutoPaused, isTrue);
      // Die Pause beginnt jetzt, nicht rückwirkend.
      expect(controller.active!.pausedAtUtc, harness.now);
      expect(gps.calls.last, 'pause');
      at(15);
      expect(controller.autoPausedFor, const Duration(seconds: 6));

      for (final second in [16, 17, 18]) {
        at(second);
        moving(3);
        await controller.poll();
      }
      expect(controller.isPaused, isTrue, reason: 'erst nach 3 s darüber');
      at(19);
      moving(3);
      await controller.poll();
      expect(controller.isPaused, isFalse);
      expect(controller.isAutoPaused, isFalse);
      expect(controller.active!.pauses.single.startOffsetSeconds, 9);
      expect(controller.active!.pauses.single.endOffsetSeconds, 19);
      expect(gps.calls.last, 'resume');
    });

    test('ein veralteter Ort zählt als Stand', () async {
      await enableAutoPause();
      await startTrack();
      gps.location = GpsLocationFix(
        atUtc: t0,
        horizontalAccuracyMeters: 5,
        speedMetersPerSecond: 4,
      );
      for (var second = 4; second <= 12; second++) {
        at(second);
        await controller.poll();
      }
      expect(controller.isAutoPaused, isTrue);
    });

    test('eine Pause von Hand setzt sie nie fort', () async {
      await enableAutoPause();
      await startTrack();
      at(5);
      await controller.pause();
      for (var second = 6; second <= 20; second++) {
        at(second);
        moving(3);
        await controller.poll();
      }
      expect(controller.isPaused, isTrue);
      expect(controller.isAutoPaused, isFalse);
    });

    test('ohne Einstellung pausiert nichts', () async {
      await startTrack();
      for (var second = 1; second <= 20; second++) {
        at(second);
        moving(0);
        await controller.poll();
      }
      expect(controller.isPaused, isFalse);
    });

    test('Beenden wartet nicht auf eine fällige Auto-Pause', () async {
      await enableAutoPause();
      await startTrack();
      for (var second = 1; second <= 8; second++) {
        at(second);
        moving(0);
        await controller.poll();
      }
      at(70);
      moving(0);
      final saved = await controller.finish().timeout(
        const Duration(seconds: 5),
      );
      expect(saved.pauses, isEmpty);
      expect(controller.isRunning, isFalse);
    });
  });

  group('Kilometeransage', () {
    test('sagt jeden vollen Kilometer einmal an, auch nach Neustart', () async {
      await enableVoice();
      await startTrack();
      // 100 m alle 20 s: 3:20 pro Kilometer. Ein Punkt über den Kilometer
      // hinaus, weil die Punkte auf 10⁻⁶ Grad gerundet sind.
      route(everySeconds: 20, stepMeters: 100, untilMeters: 1100);
      at(221);
      await controller.poll();
      expect(gps.announcements, ['Kilometer 1, 3:20 pro Kilometer.']);
      await controller.poll();
      expect(gps.announcements, hasLength(1));
      expect(controller.active!.announcedKilometers, 1);
      expect(controller.liveTrack!.lastKilometer?.kilometer, 1);
      expect(controller.liveTrack!.lastKilometer?.seconds, 200);

      // Neustart der App: Der Entwurf kennt die Ansage schon.
      final restarted = restartedController();
      await restarted.load();
      expect(gps.announcements, hasLength(1));

      route(everySeconds: 20, stepMeters: 100, untilMeters: 2100, fromStep: 12);
      harness.platform
        ..latestBpm = 152
        ..latestAt = t0.add(const Duration(seconds: 420));
      at(421);
      await restarted.poll();
      expect(
        gps.announcements.last,
        'Kilometer 2, 3:20 pro Kilometer, Puls 152.',
      );
    });

    test('Rad draußen sagt km/h an', () async {
      await enableVoice();
      await startTrack(type: CardioActivityType.outdoorCycling);
      // 100 m alle 10 s: 36 km/h.
      route(everySeconds: 10, stepMeters: 100, untilMeters: 1100);
      at(111);
      await controller.poll();
      expect(gps.announcements, ['Kilometer 1, 36 km/h.']);
      expect(controller.liveTrack!.isCycling, isTrue);
      expect(controller.liveTrack!.lastKilometer?.speedKmh, closeTo(36, 0.01));
    });

    test('ohne Sprachansagen still, der Kilometer zählt trotzdem', () async {
      await startTrack();
      route(everySeconds: 20, stepMeters: 100, untilMeters: 1100);
      at(221);
      await controller.poll();
      expect(gps.announcements, isEmpty);
      expect(controller.active!.announcedKilometers, 1);
    });
  });

  group('Neustart', () {
    test('startet den Recorder mit derselben Einheit und liest ab 0', () async {
      await startTrack();
      final id = controller.active!.sessionId;
      route(everySeconds: 5, stepMeters: 20, untilMeters: 100);
      at(30);
      await controller.pause();
      await controller.poll();

      // App beendet: Der Recorder zeichnet nicht mehr auf, der Puffer bleibt.
      gps
        ..recordingSessionId = null
        ..calls.clear();
      final restarted = restartedController();
      await restarted.load();

      expect(restarted.recordsTrack, isTrue);
      expect(gps.calls, ['start(paused: true)']);
      expect(gps.recordingSessionId, id);
      expect(restarted.liveTrackPoints(), hasLength(6));
      expect(restarted.liveMeasuredDistanceMeters, closeTo(100, 0.5));
    });

    test('liest die Auto-Pause-Einstellung beim Wiederherstellen', () async {
      await startTrack();
      // Gespeichert, aber noch nicht in `preferences.outdoor` geladen.
      await harness.store.writeSyncMetadata(cardioOutdoorKey, {
        'autoPauseEnabled': true,
      });
      final restarted = restartedController();
      await restarted.load();
      await pumpEventQueue();
      for (var second = 1; second <= 9; second++) {
        at(second);
        moving(0);
        await restarted.poll();
      }
      expect(restarted.isAutoPaused, isTrue);
    });

    test('eine schon gespeicherte Einheit verwirft den Puffer', () async {
      await startTrack();
      route(everySeconds: 5, stepMeters: 20, untilMeters: 100);
      at(90);
      final draft = (await harness.repository.readDraft())!;
      await controller.finish();
      // Abbruch zwischen Speichern und Aufräumen simulieren.
      await harness.repository.writeDraft(draft);
      gps.calls.clear();

      final restarted = restartedController();
      await restarted.load();
      expect(restarted.isRunning, isFalse);
      expect(gps.calls, ['stop', 'discard']);
    });
  });

  group('Beenden', () {
    test('speichert GPS-Distanz, Werte und Strecke zusammen', () async {
      await startTrack();
      final id = controller.active!.sessionId;
      // 100 m alle 30 s bis 1,2 km, mit Höhe.
      for (var i = 0; i <= 12; i++) {
        gps.addPoint(
          Duration(seconds: i * 30),
          i * 100,
          altitudeDm: 1000 + i * 20,
        );
      }
      at(361);
      await controller.poll();
      // Ein Punkt nach dem Ende wird verworfen.
      gps.addPoint(const Duration(seconds: 400), 1300);

      final saved = await controller.finish();
      expect(saved.trackRecorded, isTrue);
      expect(saved.distanceKm, closeTo(1.2, 0.001));
      expect(saved.splits, hasLength(2));
      expect(saved.splits.first.activeSeconds, 300);
      expect(saved.bestEfforts.map((e) => e.distanceM), [1000]);
      expect(saved.elevationGainM, greaterThan(0));

      final track = await harness.repository.tracks.readLocal(id);
      expect(track, hasLength(13));
      expect(
        await harness.repository.tracks.uploadStateOf(id),
        CardioTrackUploadState.pending,
      );
      expect(gps.calls.sublist(gps.calls.length - 2), ['stop', 'discard']);
      expect(controller.liveTrack, isNull);
    });

    test('ohne Punkte ohne Strecke mit der Uhrdistanz', () async {
      await startTrack();
      final id = controller.active!.sessionId;
      at(60);
      harness.platform.watchMetrics = WatchMetricsReading(
        sessionId: id,
        atUtc: harness.now,
        activeEnergyKcal: 10,
        distanceMeters: 0,
      );
      await controller.poll();
      at(120);
      harness.platform.watchMetrics = WatchMetricsReading(
        sessionId: id,
        atUtc: harness.now,
        activeEnergyKcal: 20,
        distanceMeters: 400,
      );
      await controller.poll();

      final saved = await controller.finish();
      expect(saved.trackRecorded, isFalse);
      expect(saved.distanceKm, greaterThan(0));
      expect(await harness.repository.tracks.readLocal(id), isNull);
      expect(gps.calls.sublist(gps.calls.length - 2), ['stop', 'discard']);
    });

    test('Abmelden hält an, Verwerfen löscht den Puffer', () async {
      await startTrack();
      await controller.close();
      expect(gps.calls.last, 'stop');
      expect((await harness.repository.readDraft())!.trackRecording, isTrue);

      final restarted = restartedController();
      await restarted.load();
      await restarted.discard();
      expect(gps.calls.sublist(gps.calls.length - 2), ['stop', 'discard']);
    });
  });

  group('Hintergrund', () {
    test('mit Strecke fragt die Abfrage weiter ab, ohne nicht', () async {
      final binding = TestWidgetsFlutterBinding.instance;
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      addTearDown(
        () => binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed),
      );
      final withTrack = restartedController(autoPoll: true);
      await withTrack.start(
        activityType: CardioActivityType.running,
        recordTrack: true,
      );
      binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      expect(withTrack.hasPollTimer, isTrue);
      await withTrack.discard();

      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      final withoutTrack = restartedController(autoPoll: true);
      await withoutTrack.start(activityType: CardioActivityType.running);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      expect(withoutTrack.hasPollTimer, isFalse);
      await withoutTrack.discard();
    });
  });
}
