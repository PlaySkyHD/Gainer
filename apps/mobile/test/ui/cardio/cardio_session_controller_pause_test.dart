import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/repositories/training/training_preferences.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_draft.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_session_controller.dart';

import 'cardio_test_support.dart';

/// Pause und Fortsetzen einer laufenden Cardio-Einheit (#789).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late LocalDatabase database;
  late LocalSyncStore store;
  late FlakyCardioRepository repository;
  late FakeHeartRate platform;
  late TrainingPreferences trainingPreferences;
  final t0 = DateTime.utc(2026, 10, 18, 10);
  late DateTime now;
  var nextId = 100;
  final controllers = <CardioSessionController>[];

  CardioSessionController newController() {
    final controller = CardioSessionController(
      repository: repository,
      platform: platform,
      notifications: FakeNotifications(),
      trainingPreferences: trainingPreferences,
      autoPoll: false,
      clock: () => now,
    );
    controllers.add(controller);
    return controller;
  }

  CardioSample sample(int seq, int seconds, int bpm, [List<int>? rr]) =>
      CardioSample(
        sequence: seq,
        atUtc: t0.add(Duration(seconds: seconds)),
        bpm: bpm,
        rrIntervalsMs: rr ?? const [],
      );

  void at(int seconds) => now = t0.add(Duration(seconds: seconds));

  setUp(() {
    database = LocalDatabase(NativeDatabase.memory());
    store = LocalSyncStore(database: database, accountId: accountId);
    nextId = 100;
    now = t0;
    repository = FlakyCardioRepository(
      store: store,
      ids: () => testId(nextId++),
      clock: () => now,
    );
    platform = FakeHeartRate();
    trainingPreferences = TrainingPreferences(store: store);
  });

  tearDown(() async {
    for (final controller in controllers) {
      controller.dispose();
    }
    controllers.clear();
    await database.close();
  });

  test('Pause hält die Dauer an, Fortsetzen läuft ab demselben Wert', () async {
    final controller = newController();
    await controller.start();
    at(750);
    expect(await controller.pause(), isTrue);
    expect(controller.isPaused, isTrue);
    final paused = platform.updated.last;
    expect(paused.pausedAtUtc, t0.add(const Duration(seconds: 750)));
    expect(paused.pausedSeconds, 0);
    expect((await repository.readDraft())!.pausedAtUtc, isNotNull);

    at(810);
    expect(controller.elapsed, const Duration(seconds: 750));
    expect(controller.pausedFor, const Duration(seconds: 60));

    expect(await controller.resume(), isTrue);
    expect(controller.isPaused, isFalse);
    expect(controller.active!.pauses, const [
      CardioPause(startOffsetSeconds: 750, endOffsetSeconds: 810),
    ]);
    expect(platform.updated.last.pausedAtUtc, isNull);
    expect(platform.updated.last.pausedSeconds, 60);
    expect((await repository.readDraft())!.pauses, hasLength(1));

    at(820);
    expect(controller.elapsed, const Duration(seconds: 760));
  });

  test(
    'doppeltes Pausieren wirkt einmal; Fortsetzen ohne Pause nicht',
    () async {
      final controller = newController();
      await controller.start();
      at(30);
      final results = await Future.wait([
        controller.pause(),
        controller.pause(),
      ]);
      expect(results, [isTrue, isFalse]);
      expect(await controller.resume(), isTrue);
      expect(await controller.resume(), isFalse);
    },
  );

  test(
    'Puls läuft in der Pause weiter, RR-Werte und Kennzahlen nicht',
    () async {
      final controller = newController();
      await controller.start(
        zone: const CardioTargetZone(lowBpm: 120, highBpm: 140),
      );
      platform.samples.add(sample(1, 1, 130, [800]));
      at(5);
      await controller.poll();
      await controller.pause();
      platform.samples.add(sample(2, 6, 170, [900]));
      at(10);
      await controller.poll();
      await controller.resume();
      platform.samples.add(sample(3, 11, 125, [810]));
      at(15);
      await controller.poll();

      expect(controller.active!.buckets, [130, 170, 125]);
      expect(controller.active!.rrIntervalsMs, [800, 810]);
      final analysis = controller.currentAnalysis!;
      expect(analysis.maxBpm, 130);
      expect(analysis.averageBpm, 127.5);
      expect(analysis.timeInZone, const Duration(seconds: 10));
    },
  );

  group('Beenden in der Pause', () {
    /// Läuft 20 min mit Puls 150 und 152 am Ende, dann Pause.
    Future<CardioSessionController> pausedAfter20Minutes() async {
      final controller = newController();
      await controller.start();
      platform.samples.addAll([sample(1, 1190, 150), sample(2, 1195, 152)]);
      platform.latestBpm = 152;
      at(1200);
      await controller.poll();
      await controller.pause();
      return controller;
    }

    test('misst die Erholung ab Pausenbeginn zu Ende', () async {
      final controller = await pausedAfter20Minutes();
      platform.samples.add(sample(3, 1215, 140));
      at(1220);
      await controller.poll();

      final session = await controller.finish();

      expect(session.endedAtUtc, t0.add(const Duration(seconds: 1200)));
      expect(session.pauses, isEmpty);
      expect(session.duration, const Duration(minutes: 20));
      expect(controller.isRecovering, isTrue);
      expect(controller.recovery!.startBpm, 151);
      expect(controller.recoveryRemaining, const Duration(seconds: 40));
      expect(platform.stopped, isEmpty);

      platform.samples.add(sample(4, 1260, 120));
      at(1266);
      await controller.poll();
      expect(controller.isRecovering, isFalse);
      expect(platform.stopped, [session.sessionId]);
      final saved = (await repository.readSession(session.sessionId))!;
      expect((saved.recoveryStartBpm, saved.recoveryEndBpm), (151, 120));
    });

    test('zählt Werte aus der Pause schon zum Endfenster', () async {
      final controller = await pausedAfter20Minutes();
      platform.samples.add(sample(3, 1257, 124));
      at(1258);
      final session = await controller.finish();
      expect(controller.recoveryRemaining, const Duration(seconds: 2));
      at(1266);
      await controller.poll();
      final saved = (await repository.readSession(session.sessionId))!;
      expect(saved.recoveryEndBpm, 124);
    });

    test('wertet nach langer Pause sofort aus', () async {
      final controller = await pausedAfter20Minutes();
      platform.samples.add(sample(3, 1260, 120));
      at(1262);
      await controller.poll();
      // Spätere Werte verdrängen das Fenster um den Pausenbeginn nicht.
      platform.samples.add(sample(4, 1700, 90));
      at(1800);
      await controller.poll();

      final session = await controller.finish();

      expect(session.endedAtUtc, t0.add(const Duration(seconds: 1200)));
      expect(session.heartRateBpm, hasLength(240));
      expect(controller.isRecovering, isFalse);
      expect(platform.stopped, [session.sessionId]);
      final saved = (await repository.readSession(session.sessionId))!;
      expect((saved.recoveryStartBpm, saved.recoveryEndBpm), (151, 120));
    });

    test('bleibt ohne Puls im Endfenster ohne Erholung', () async {
      final controller = await pausedAfter20Minutes();
      platform.samples.add(sample(3, 1300, 110));
      at(1380);
      final session = await controller.finish();
      expect(controller.isRecovering, isFalse);
      expect(platform.stopped, [session.sessionId]);
      final saved = (await repository.readSession(session.sessionId))!;
      expect(saved.recoveryStartBpm, isNull);
    });
  });

  test('gespeicherte Einheit enthält die abgeschlossenen Pausen', () async {
    final controller = newController();
    await controller.start();
    at(600);
    await controller.pause();
    at(740);
    await controller.resume();
    at(1500);

    final session = await controller.finish();

    expect(session.pauses, const [
      CardioPause(startOffsetSeconds: 600, endOffsetSeconds: 740),
    ]);
    expect(session.duration, const Duration(minutes: 22, seconds: 40));
  });

  test('nach einem Neustart bleibt die Einheit pausiert', () async {
    final first = newController();
    final draft = await first.start();
    at(600);
    await first.pause();
    at(700);
    await first.resume();
    at(1200);
    await first.pause();
    await first.close();
    first.dispose();
    platform.monitoring = null;
    platform.started.clear();

    at(1500);
    final second = newController();
    await second.load();

    expect(second.active!.sessionId, draft.sessionId);
    expect(second.isPaused, isTrue);
    expect(second.elapsed, const Duration(seconds: 1100));
    final restarted = platform.started.single;
    expect(restarted.pausedSeconds, 100);
    expect(restarted.pausedAtUtc, t0.add(const Duration(seconds: 1200)));
  });

  test('Kurz-Check und Beenden von der Uhr rechnen mit aktiver Zeit', () async {
    final controller = newController();
    final draft = await controller.start();
    at(20);
    await controller.pause();
    at(200);
    await controller.resume();
    // 239 s Uhrzeit, aber nur 59 s aktiv: die App fragt nach.
    at(239);
    expect(controller.elapsed, const Duration(seconds: 59));
    expect(
      await controller.endFromWatch(draft.sessionId),
      CardioWatchEndResult.askOnPhone,
    );
  });

  test('Befehle der Uhr für eine andere Einheit ändern nichts', () async {
    final controller = newController();
    final draft = await controller.start();
    at(30);
    expect(await controller.pauseFromWatch('andere'), isFalse);
    expect(controller.isPaused, isFalse);
    expect(await controller.pauseFromWatch(draft.sessionId), isTrue);
    expect(await controller.resumeFromWatch('andere'), isFalse);
    expect(controller.isPaused, isTrue);
    expect(await controller.resumeFromWatch(draft.sessionId), isTrue);
  });

  test('während der Erholung gibt es keine Pause', () async {
    final controller = newController();
    await controller.start();
    platform.samples.add(sample(1, 115, 150));
    platform.latestBpm = 150;
    platform.latestAt = t0.add(const Duration(seconds: 115));
    at(120);
    await controller.finish();
    expect(controller.isRecovering, isTrue);
    expect(await controller.pause(), isFalse);
  });

  test('eine Pause beginnt frühestens eine Sekunde nach dem Start', () async {
    final controller = newController();
    await controller.start();
    await controller.pause();
    expect(controller.active!.pausedAtUtc, t0.add(const Duration(seconds: 1)));
  });

  test('scheitert das Sichern, bleibt die Einheit unverändert', () async {
    final controller = newController();
    await controller.start();
    at(30);
    final updates = platform.updated.length;
    repository.writeDraftFailures = 1;
    await expectLater(controller.pause(), throwsStateError);
    expect(controller.isPaused, isFalse);
    expect(platform.updated, hasLength(updates));
    // Der nächste Versuch gelingt.
    expect(await controller.pause(), isTrue);
    expect(controller.isPaused, isTrue);
  });
}
