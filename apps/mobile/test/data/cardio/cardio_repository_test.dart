import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/local/local_aggregate.dart';
import 'package:gainer_mobile/data/models/local/local_mutation.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_preferences.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_repository.dart';
import 'package:gainer_mobile/data/repositories/health/cardio_health_exporter.dart';
import 'package:gainer_mobile/data/repositories/health/health_authorization.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_payload_codec.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_draft.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/cardio/gps_track.dart';
import 'package:gainer_mobile/domain/models/training/unit_energy.dart';

import '../../support/fake_health_platform.dart';
import '../../support/legacy_preferences.dart';

const accountId = '00000000-0000-4000-8000-000000000001';
String testId(int value) =>
    '00000000-0000-4000-8000-${value.toString().padLeft(12, '0')}';

class _FakeHealth implements CardioHealthPlatform {
  final exports = <CardioHealthExport>[];
  final routes = <GpsTrack?>[];
  Object? failWith;

  /// Antwort von Apple Health für eine Route (false: ohne Route-Freigabe).
  bool routeSaved = true;

  @override
  Future<WorkoutExportReceipt> exportCardioSession(
    CardioHealthExport export, {
    GpsTrack? route,
  }) async {
    if (failWith != null) throw failWith!;
    exports.add(export);
    routes.add(route);
    return WorkoutExportReceipt(
      status: HealthExportStatus.saved,
      syncIdentifier: 'gainer.cardio.${export.accountId}.${export.sessionId}',
      syncVersion: export.syncVersion,
      routeSaved: route == null ? null : routeSaved,
    );
  }
}

CardioSession finished(String id, {List<int>? bpm}) => CardioSession(
  sessionId: id,
  startedAtUtc: DateTime.utc(2026, 10, 18, 10),
  endedAtUtc: DateTime.utc(2026, 10, 18, 10, 1),
  targetZone: const CardioTargetZone(lowBpm: 120, highBpm: 140),
  heartRateBpm: bpm ?? List.filled(12, 130),
  rrIntervalsMs: const [800, 810],
  sensorName: 'Polar H10',
  createdAtUtc: DateTime.utc(2026),
  updatedAtUtc: DateTime.utc(2026),
);

void main() {
  late LocalDatabase database;
  late LocalSyncStore store;
  late CardioRepository repository;
  var nextId = 100;
  var now = DateTime.utc(2026, 10, 18, 10, 2);

  setUp(() {
    database = LocalDatabase(NativeDatabase.memory());
    store = LocalSyncStore(database: database, accountId: accountId);
    nextId = 100;
    now = DateTime.utc(2026, 10, 18, 10, 2);
    repository = CardioRepository(
      store: store,
      ids: () => testId(nextId++),
      clock: () => now,
    );
  });

  tearDown(() => database.close());

  test('saveFinished creates a pending envelope and create mutation', () async {
    final id = repository.newSessionId();
    final saved = await repository.saveFinished(finished(id));
    expect(saved.createdAtUtc, now);
    final outbox = await store.readOutbox(
      aggregateType: cardioSessionAggregateType,
    );
    expect(outbox, hasLength(1));
    expect(outbox.single.operation, LocalMutationOperation.create);
    final payload = SyncPayloadCodec.serverPayload(
      outbox.single,
      outbox.single.body as Map<String, dynamic>,
      0,
    ) as Map<String, Object?>;
    expect(
      SyncPayloadCodec.serverOperation(
        outbox.single,
        outbox.single.body as Map<String, dynamic>,
      ),
      'saveCardioSession',
    );
    expect(payload['baseVersion'], 0);
    final session = payload['session'] as Map<String, Object?>;
    expect(session['sessionId'], id);
    expect(session['targetZone'], {'lowBpm': 120, 'highBpm': 140});
    expect(session.containsKey('createdAtUtc'), isFalse);
    expect(session.containsKey('notes'), isFalse);
    expect((await repository.readSessions()).single.sessionId, id);
  });

  test('lists newest first and hides deleted sessions', () async {
    final a = repository.newSessionId();
    final b = repository.newSessionId();
    await repository.saveFinished(finished(a));
    await repository.saveFinished(
      finished(b).copyWith(
        startedAtUtc: DateTime.utc(2026, 10, 19, 10),
        endedAtUtc: DateTime.utc(2026, 10, 19, 10, 1),
      ),
    );
    expect((await repository.readSessions()).map((s) => s.sessionId), [b, a]);
    await repository.deleteSession(b);
    expect((await repository.readSessions()).map((s) => s.sessionId), [a]);
    expect(await repository.readSession(b), isNull);
  });

  test('saveRecovery writes both values as an update payload', () async {
    final id = repository.newSessionId();
    await repository.saveFinished(finished(id));
    final updated = await repository.saveRecovery(
      id,
      startBpm: 152,
      endBpm: 124,
    );
    expect(updated.recoveryDropBpm, -28);
    final read = (await repository.readSession(id))!;
    expect((read.recoveryStartBpm, read.recoveryEndBpm), (152, 124));
    final outbox = await store.readOutbox(
      aggregateType: cardioSessionAggregateType,
    );
    final last = outbox.last;
    final payload = SyncPayloadCodec.serverPayload(
      last,
      last.body as Map<String, dynamic>,
      1,
    ) as Map<String, Object?>;
    final session = payload['session'] as Map<String, Object?>;
    expect(session['recoveryStartBpm'], 152);
    expect(session['recoveryEndBpm'], 124);
    // Erholungswerte bleiben bei späteren Änderungen erhalten.
    await repository.updateDetails(id, distanceKm: 10);
    expect((await repository.readSession(id))!.recoveryEndBpm, 124);
    expect(
      () => repository.saveRecovery(id, startBpm: 24, endBpm: 100),
      throwsArgumentError,
    );
    expect(
      () => repository.saveRecovery(id, startBpm: 100, endBpm: 251),
      throwsArgumentError,
    );
  });

  test('editing a logged session keeps its source and average', () async {
    final id = repository.newSessionId();
    await repository.saveFinished(
      CardioSession(
        sessionId: id,
        activityType: CardioActivityType.running,
        startedAtUtc: DateTime.utc(2026, 10, 18, 10),
        endedAtUtc: DateTime.utc(2026, 10, 18, 10, 30),
        heartRateBpm: const [],
        rrIntervalsMs: const [],
        averageHeartRateBpm: 140,
        origin: const CardioSessionOrigin(
          source: CardioSessionSource.manual,
          sourceName: 'Claude',
        ),
        createdAtUtc: DateTime.utc(2026),
        updatedAtUtc: DateTime.utc(2026),
      ),
    );

    await repository.updateDetails(id, notes: 'locker');

    final read = (await repository.readSession(id))!;
    expect(read.notes, 'locker');
    expect(read.isLoggedByAssistant, isTrue);
    expect(read.sourceName, 'Claude');
    expect(read.averageHeartRateBpm, 140);
    final outbox = await store.readOutbox(
      aggregateType: cardioSessionAggregateType,
    );
    final last = outbox.last;
    final payload = SyncPayloadCodec.serverPayload(
      last,
      last.body as Map<String, dynamic>,
      1,
    ) as Map<String, Object?>;
    final session = payload['session'] as Map<String, Object?>;
    expect(session['averageHeartRateBpm'], 140);
    expect(session['source'], CardioSessionSource.manual);
  });

  test('sessions without recovery send no recovery keys', () async {
    final id = repository.newSessionId();
    await repository.saveFinished(finished(id));
    final outbox = await store.readOutbox(
      aggregateType: cardioSessionAggregateType,
    );
    final payload = SyncPayloadCodec.serverPayload(
      outbox.single,
      outbox.single.body as Map<String, dynamic>,
      0,
    ) as Map<String, Object?>;
    final session = payload['session'] as Map<String, Object?>;
    expect(session.containsKey('recoveryStartBpm'), isFalse);
    expect(session.containsKey('recoveryEndBpm'), isFalse);
  });

  test(
    'weekly target and HRV duration are stored and clamped on read',
    () async {
      final prefs = repository.preferences;
      expect((await prefs.read()).weeklyTargetMinutes, 150);
      expect((await prefs.read()).hrvMinutes, 2);
      await prefs.update(
        (current) => current.copyWith(weeklyTargetMinutes: 240, hrvMinutes: 5),
      );
      final again = await prefs.read();
      expect((again.weeklyTargetMinutes, again.hrvMinutes), (240, 5));
      await store.writeSyncMetadata('cardioPreferences', {
        'weeklyTargetMinutes': 10,
        'hrvMinutes': 9,
      });
      final invalid = await prefs.read();
      expect((invalid.weeklyTargetMinutes, invalid.hrvMinutes), (150, 2));
    },
  );

  test('updateDetails writes an update and validates ranges', () async {
    final id = repository.newSessionId();
    await repository.saveFinished(finished(id));
    final updated = await repository.updateDetails(
      id,
      distanceKm: 14.2,
      averagePowerWatts: 165,
      notes: '  gut  ',
    );
    expect(updated.notes, 'gut');
    final outbox = await store.readOutbox(
      aggregateType: cardioSessionAggregateType,
    );
    // Der noch nicht gesendete Eintrag wird zusammengefasst.
    expect(outbox, isNotEmpty);
    expect((await repository.readSession(id))!.distanceKm, 14.2);
    expect(
      () => repository.updateDetails(id, distanceKm: 1001),
      throwsArgumentError,
    );
    expect(
      () => repository.updateDetails(id, averagePowerWatts: 3001),
      throwsArgumentError,
    );
    expect(
      () => repository.updateDetails(id, energyKcal: 20001),
      throwsArgumentError,
    );
    expect(
      () => repository.updateDetails(id, notes: 'x' * 2001),
      throwsArgumentError,
    );

    final runningId = repository.newSessionId();
    await repository.saveFinished(
      finished(runningId).copyWith(activityType: CardioActivityType.running),
    );
    expect(
      () => repository.updateDetails(runningId, averagePowerWatts: 150),
      throwsArgumentError,
    );
    final running = await repository.updateDetails(runningId, distanceKm: 5);
    expect(running.distanceKm, 5);
  });

  test('updateDetails keeps the treadmill incline and rejects it elsewhere '
      'or outside 0 to 30 % with one decimal', () async {
    final id = repository.newSessionId();
    await repository.saveFinished(
      finished(id).copyWith(activityType: CardioActivityType.treadmill),
    );
    final updated = await repository.updateDetails(
      id,
      distanceKm: 5,
      inclinePercent: 2,
    );
    expect(updated.inclinePercent, 2);
    expect((await repository.readSession(id))!.inclinePercent, 2);
    final waiting = await store.readOutbox(
      aggregateType: cardioSessionAggregateType,
    );
    expect((waiting.last.body! as Map)['inclinePercent'], 2);

    for (final invalid in [-0.1, 30.1, 2.25]) {
      expect(
        () => repository.updateDetails(id, inclinePercent: invalid),
        throwsArgumentError,
        reason: '$invalid',
      );
    }
    expect(
      (await repository.updateDetails(id, inclinePercent: 30)).inclinePercent,
      30,
    );
    expect(
      (await repository.updateDetails(id, inclinePercent: 0)).inclinePercent,
      0,
    );
    // Within the local tolerance but not exactly one decimal: the server
    // would refuse it, so the repository stores whole tenths.
    expect(
      (await repository.updateDetails(
        id,
        inclinePercent: 2.00000000001,
      )).inclinePercent,
      2.0,
    );

    final runningId = repository.newSessionId();
    await repository.saveFinished(
      finished(runningId).copyWith(activityType: CardioActivityType.running),
    );
    expect(
      () => repository.updateDetails(runningId, inclinePercent: 2),
      throwsArgumentError,
    );
  });

  test('deleting a not yet synced session drops the queued create', () async {
    final id = repository.newSessionId();
    await repository.saveFinished(finished(id));
    await repository.deleteSession(id);
    expect(await repository.readSession(id), isNull);
    expect(
      await store.readOutbox(aggregateType: cardioSessionAggregateType),
      isEmpty,
    );
  });

  test('draft is stored in sync metadata and can be cleared', () async {
    expect(await repository.readDraft(), isNull);
    final draft = CardioDraft(
      sessionId: 'abc',
      startedAtUtc: DateTime.utc(2026, 10, 18, 10),
      warmupSeconds: 180,
      buckets: const [100, 0],
    );
    await repository.writeDraft(draft);
    expect((await repository.readDraft())!.buckets, [100, 0]);
    expect(await store.readSyncMetadata('cardio-active-session'), isNotNull);
    await repository.clearDraft();
    expect(await repository.readDraft(), isNull);
  });

  test('preferences default, persist and compute zones', () async {
    final prefs = await repository.preferences.read();
    expect(prefs.lastZoneLow, 120);
    expect(prefs.warmupSeconds, 180);
    expect(prefs.alertsEnabled, isTrue);
    expect(prefs.zones, isEmpty);
    await seedCardioPreferences(
      repository.preferences,
      const CardioPreferenceValues(age: 30, restingHeartRate: null),
    );
    final back = await repository.preferences.read();
    expect(back.effectiveMaxHeartRate, 187);
    expect(back.zones[1].lowBpm, 112);
  });

  group('sanitize', () {
    test('clamps values the server would reject', () {
      final start = DateTime.utc(2026, 10, 18, 10);
      final dirty = CardioSession(
        sessionId: testId(1),
        startedAtUtc: start,
        endedAtUtc: start.add(const Duration(seconds: 12)),
        targetZone: const CardioTargetZone(lowBpm: 150, highBpm: 100),
        heartRateBpm: [10, 25, 250, 251, 130, 130, 130, 130, 130],
        rrIntervalsMs: [100, 200, 3000, 3001, 800],
        sensorName: 'x' * 150,
        distanceKm: 1500,
        averagePowerWatts: 200,
        energyKcal: -1,
        notes: 'n' * 3000,
        createdAtUtc: start,
        updatedAtUtc: start,
      );
      final clean = CardioRepository.sanitize(dirty);
      // ceil(12 / 5) + 1 = 4 Werte.
      expect(clean.heartRateBpm, [0, 25, 250, 0]);
      expect(clean.rrIntervalsMs, [200, 3000, 800]);
      expect(clean.targetZone, isNull);
      expect(clean.sensorName, hasLength(100));
      expect(clean.distanceKm, isNull);
      expect(clean.averagePowerWatts, 200);
      expect(clean.energyKcal, isNull);
      expect(clean.notes, hasLength(2000));
      // Ohne Leistung (Laufen) entfällt die Ø-Leistung, Distanz bleibt.
      final running = CardioRepository.sanitize(
        dirty.copyWith(
          activityType: CardioActivityType.running,
          distanceKm: () => 5.2,
        ),
      );
      expect(running.averagePowerWatts, isNull);
      expect(running.distanceKm, 5.2);
    });

    test('keeps a valid treadmill incline and drops it elsewhere', () {
      final start = DateTime.utc(2026, 10, 18, 10);
      CardioSession incline(CardioActivityType type, double value) =>
          CardioSession(
            sessionId: testId(1),
            activityType: type,
            startedAtUtc: start,
            endedAtUtc: start.add(const Duration(minutes: 30)),
            heartRateBpm: const [],
            rrIntervalsMs: const [],
            inclinePercent: value,
            createdAtUtc: start,
            updatedAtUtc: start,
          );
      expect(
        CardioRepository.sanitize(incline(CardioActivityType.treadmill, 2.5))
            .inclinePercent,
        2.5,
      );
      expect(
        CardioRepository.sanitize(
          incline(CardioActivityType.treadmill, 2.00000000001),
        ).inclinePercent,
        2.0,
      );
      expect(
        CardioRepository.sanitize(incline(CardioActivityType.treadmill, 31))
            .inclinePercent,
        isNull,
      );
      expect(
        CardioRepository.sanitize(incline(CardioActivityType.running, 2.5))
            .inclinePercent,
        isNull,
      );
    });

    test(
      'keeps a logged source and an average heart rate within 25 to 250',
      () {
        final start = DateTime.utc(2026, 10, 18, 10);
        CardioSession logged(int? average) => CardioSession(
          sessionId: testId(2),
          activityType: CardioActivityType.running,
          startedAtUtc: start,
          endedAtUtc: start.add(const Duration(minutes: 30)),
          heartRateBpm: const [],
          rrIntervalsMs: const [],
          averageHeartRateBpm: average,
          origin: const CardioSessionOrigin(
            source: CardioSessionSource.manual,
            sourceName: 'Claude',
          ),
          createdAtUtc: start,
          updatedAtUtc: start,
        );
        final clean = CardioRepository.sanitize(logged(140));
        expect(clean.averageHeartRateBpm, 140);
        expect(clean.source, CardioSessionSource.manual);
        expect(clean.sourceName, 'Claude');
        expect(CardioRepository.sanitize(logged(25)).averageHeartRateBpm, 25);
        expect(CardioRepository.sanitize(logged(250)).averageHeartRateBpm, 250);
        expect(
          CardioRepository.sanitize(logged(24)).averageHeartRateBpm,
          isNull,
        );
        expect(
          CardioRepository.sanitize(logged(251)).averageHeartRateBpm,
          isNull,
        );
      },
    );

    test('limits RR count, duration and end after start', () {
      final start = DateTime.utc(2026, 10, 18, 10);
      final dirty = CardioSession(
        sessionId: testId(1),
        startedAtUtc: start,
        endedAtUtc: start.add(const Duration(hours: 30)),
        heartRateBpm: List.filled(10000, 120),
        rrIntervalsMs: List.filled(45000, 800),
        createdAtUtc: start,
        updatedAtUtc: start,
      );
      final clean = CardioRepository.sanitize(dirty);
      expect(clean.endedAtUtc.difference(start), const Duration(hours: 24));
      expect(clean.rrIntervalsMs, hasLength(40000));
      expect(clean.heartRateBpm.length, lessThanOrEqualTo(24 * 720 + 1));
      final inverted = CardioRepository.sanitize(
        finished(testId(2)).copyWith(endedAtUtc: start),
      );
      expect(inverted.endedAtUtc.isAfter(start), isTrue);
    });

    test('saveFinished stores the sanitized series', () async {
      final id = repository.newSessionId();
      final saved = await repository.saveFinished(
        finished(id, bpm: [300, 130, 130]),
      );
      expect(saved.heartRateBpm, [0, 130, 130]);
      final body =
          (await store.readOutbox(aggregateType: cardioSessionAggregateType))
                  .single
                  .body
              as Map<String, dynamic>;
      expect(body['heartRateBpm'], [0, 130, 130]);
    });
  });

  group('CardioHealthExporter', () {
    late _FakeHealth health;
    late FakeHealthPlatform access;
    late CardioHealthExporter exporter;

    setUp(() {
      health = _FakeHealth();
      access = FakeHealthPlatform();
      exporter = CardioHealthExporter(
        store: store,
        repository: repository,
        platform: health,
        authorization: HealthAuthorization(platform: access),
        clock: () => now,
      );
    });

    test('exports with optimistic version and records the ledger', () async {
      final id = repository.newSessionId();
      await repository.saveFinished(finished(id));
      expect((await exporter.exportState(id)).exported, isFalse);
      final receipt = await exporter.export(id);
      expect(receipt.status, HealthExportStatus.saved);
      expect(access.healthAuthorizationRequests, 1);
      expect(health.exports.single.syncVersion, 1);
      expect(health.exports.single.accountId, accountId);
      expect(health.exports.single.heartRateBpm, hasLength(12));
      final state = await exporter.exportState(id);
      expect(state.exported, isTrue);
      expect(state.syncVersion, 1);
      expect(
        await store.readSyncMetadata('health-ledger:cardio-export:$id'),
        isNotNull,
      );
    });

    test(
      'failure is recorded as retryable and keeps earlier success',
      () async {
        final id = repository.newSessionId();
        await repository.saveFinished(finished(id));
        health.failWith = StateError('boom');
        await expectLater(exporter.export(id), throwsStateError);
        var state = await exporter.exportState(id);
        expect(state.exported, isFalse);
        expect(state.failed, isTrue);
        health.failWith = null;
        await exporter.export(id);
        health.failWith = StateError('boom');
        await expectLater(exporter.export(id), throwsStateError);
        // Der frühere Eintrag bleibt für Ersetzen und Löschen stehen; als
        // vollständig gesichert gilt die Einheit erst nach einem neuen
        // Erfolg, weil Apple Health ersetzte Proben noch halten kann.
        expect(
          await store.readSyncMetadata(CardioHealthExporter.ledgerKey(id)),
          allOf(
            containsPair('status', 'saved'),
            containsPair('lastAttemptFailed', true),
          ),
        );
        state = await exporter.exportState(id);
        expect(state.exported, isFalse);
        expect(state.failed, isTrue);
      },
    );

    test(
      'a changed session is not saved until its new export succeeds; a '
      'failure keeps the earlier Health entry for replace and delete',
      () async {
        final id = repository.newSessionId();
        await repository.saveFinished(finished(id));
        await exporter.export(id);
        final first = Map<String, Object?>.from(
          await store.readSyncMetadata(CardioHealthExporter.ledgerKey(id))
              as Map,
        );

        await repository.updateDetails(id, energyKcal: 80);
        var state = await exporter.exportState(id);
        expect(state.exported, isFalse);
        expect(state.failed, isFalse);

        health.failWith = StateError('boom');
        await expectLater(exporter.export(id), throwsStateError);
        state = await exporter.exportState(id);
        expect(state.exported, isFalse);
        expect(state.failed, isTrue);
        expect(
          await store.readSyncMetadata(CardioHealthExporter.ledgerKey(id)),
          allOf(
            containsPair('status', 'saved'),
            containsPair('syncIdentifier', first['syncIdentifier']),
            containsPair('contentHash', first['contentHash']),
            containsPair('lastAttemptFailed', true),
          ),
        );

        health.failWith = null;
        await exporter.export(id);
        state = await exporter.exportState(id);
        expect(state.exported, isTrue);
        expect(state.failed, isFalse);
        expect(health.exports.last.syncVersion, greaterThan(1));
        expect(health.exports.last.energyKcal, 80);
      },
    );

    test('the content hash keeps its value without pauses and changes with '
        'them', () {
      final plain = finished(testId(1));
      // Formel vor den Pausen: Einheiten ohne Pause gelten weiter als
      // gesichert und werden nicht erneut exportiert.
      final legacy = sha256
          .convert(
            utf8.encode(
              jsonEncode([
                plain.activityType.wireName,
                plain.startedAtUtc.toIso8601String(),
                plain.endedAtUtc.toIso8601String(),
                plain.sampleIntervalSeconds,
                plain.heartRateBpm,
                plain.distanceKm,
                plain.energyKcal,
              ]),
            ),
          )
          .toString();
      expect(CardioHealthExporter.contentHash(plain), legacy);

      final paused = plain.copyWith(
        pauses: const [
          CardioPause(startOffsetSeconds: 20, endOffsetSeconds: 30),
        ],
      );
      final longer = plain.copyWith(
        pauses: const [
          CardioPause(startOffsetSeconds: 20, endOffsetSeconds: 35),
        ],
      );
      expect(CardioHealthExporter.contentHash(paused), isNot(legacy));
      expect(
        CardioHealthExporter.contentHash(paused),
        isNot(CardioHealthExporter.contentHash(longer)),
      );
    });

    test('the content hash keeps manual energy and changes with its origin '
        '(#820)', () {
      final manual = finished(testId(1)).copyWith(
        energy: const UnitEnergyValue(
          energyKcal: 300,
          method: UnitEnergyMethod.manual,
        ),
      );
      final legacy = finished(testId(1))
          .copyWith(energy: const UnitEnergyValue(energyKcal: 300));
      final estimated = manual.copyWith(
        energy: const UnitEnergyValue(
          energyKcal: 300,
          method: UnitEnergyMethod.met,
          algorithm: UnitEnergy.algorithmVersion,
        ),
      );
      // Energie von vor #820 gilt als von Hand und bleibt gesichert.
      expect(
        CardioHealthExporter.contentHash(manual),
        CardioHealthExporter.contentHash(legacy),
      );
      expect(
        CardioHealthExporter.contentHash(estimated),
        isNot(CardioHealthExporter.contentHash(manual)),
      );
      expect(
        CardioHealthExporter.contentHash(
          estimated.copyWith(
            energy: const UnitEnergyValue(
              energyKcal: 300,
              method: UnitEnergyMethod.heartRate,
              algorithm: UnitEnergy.algorithmVersion,
            ),
          ),
        ),
        isNot(CardioHealthExporter.contentHash(estimated)),
      );
    });

    test('a session with pauses exports them', () async {
      final id = repository.newSessionId();
      await repository.saveFinished(
        finished(id).copyWith(
          pauses: const [
            CardioPause(startOffsetSeconds: 20, endOffsetSeconds: 30),
          ],
        ),
      );

      await exporter.export(id);

      expect(health.exports.single.pauses, const [
        CardioPause(startOffsetSeconds: 20, endOffsetSeconds: 30),
      ]);
    });

    test('parallel exports of one session share a single run', () async {
      final id = repository.newSessionId();
      await repository.saveFinished(finished(id));
      var signals = 0;
      void count() => signals++;
      exporter.changes.addListener(count);
      addTearDown(() => exporter.changes.removeListener(count));

      final automatic = exporter.export(id, requestAuthorization: false);
      expect(exporter.isExporting(id), isTrue);
      final manual = exporter.export(id);
      await Future.wait([automatic, manual]);

      expect(health.exports, hasLength(1));
      expect(access.healthAuthorizationRequests, 0);
      expect(exporter.isExporting(id), isFalse);
      expect(signals, 2);
    });

    test('automatic export asks for nothing', () async {
      final id = repository.newSessionId();
      await repository.saveFinished(finished(id));
      await exporter.export(id, requestAuthorization: false);
      expect(access.healthAuthorizationRequests, 0);
      expect(health.exports, hasLength(1));
      expect(
        await store.readSyncMetadata(CardioHealthExporter.ledgerKey(id)),
        allOf(
          containsPair('contentHash', isA<String>()),
          containsPair('serverConfirmed', false),
        ),
      );
    });

    test(
      'changed contents need a new export with a higher version than in Health',
      () async {
        final id = repository.newSessionId();
        await repository.saveFinished(finished(id));
        await exporter.export(id);
        Future<bool> needsExport() async => CardioHealthExporter.needsExport(
          (await store.readAggregate(cardioSessionAggregateType, id))!,
          await store.readSyncMetadata(CardioHealthExporter.ledgerKey(id)),
        );
        expect(await needsExport(), isFalse);

        await repository.updateDetails(id, notes: 'Locker');
        expect(await needsExport(), isFalse);

        await repository.updateDetails(id, energyKcal: 80, notes: 'Locker');
        expect(await needsExport(), isTrue);
        // Health hält schon eine höhere Version (anderes Gerät, optimistische
        // Version vor der Server-Version): Der Export liegt darüber.
        final entry = Map<String, Object?>.from(
          await store.readSyncMetadata(CardioHealthExporter.ledgerKey(id))
              as Map,
        )..['syncVersion'] = 7;
        await store.writeSyncMetadata(
          CardioHealthExporter.ledgerKey(id),
          entry,
        );

        await exporter.export(id);

        expect(health.exports.last.syncVersion, 8);
        expect(health.exports.last.energyKcal, 80);
        expect(await needsExport(), isFalse);
      },
    );

    test('a failed attempt with unchanged contents is retried, so Health can '
        'finish removing replaced samples', () async {
      // Apple Health hält das Workout schon, das Aufräumen alter Proben
      // scheiterte aber: Der Aufruf wirft, das Ledger behält den Eintrag.
      final id = repository.newSessionId();
      await repository.saveFinished(finished(id));
      await exporter.export(id);
      Future<bool> needsExport() async => CardioHealthExporter.needsExport(
        (await store.readAggregate(cardioSessionAggregateType, id))!,
        await store.readSyncMetadata(CardioHealthExporter.ledgerKey(id)),
      );

      health.failWith = StateError('cleanup');
      await expectLater(exporter.export(id), throwsStateError);
      expect(await needsExport(), isTrue);

      health.failWith = null;
      await exporter.export(id, requestAuthorization: false);
      expect(await needsExport(), isFalse);
    });

    test('the derived sync identifier matches the native one', () {
      const native =
          'gainer.cardio.v1.'
          '6098a79ba0ef6bfc2bfbb31ecabfdeadf0e0bf06f8a5615ab7ed6bdf8d69c2ab';
      expect(
        CardioHealthExporter.stableSyncIdentifier(
          accountId: 'a1111111-1111-4111-8111-111111111111',
          sessionId: 'b2222222-2222-4222-8222-222222222222',
        ),
        native,
      );
      expect(
        CardioHealthExporter.stableSyncIdentifier(
          accountId: 'A1111111-1111-4111-8111-111111111111',
          sessionId: 'B2222222-2222-4222-8222-222222222222',
        ),
        native,
      );
      expect(
        CardioHealthExporter.stableSyncIdentifier(
          accountId: 'kein-uuid',
          sessionId: 'b2222222-2222-4222-8222-222222222222',
        ),
        isNull,
      );
    });

    test('a failed first export keeps the identifier and the attempt, because '
        'Apple Health may already hold the workout', () async {
      final id = repository.newSessionId();
      await repository.saveFinished(finished(id));
      health.failWith = StateError('cleanup');

      await expectLater(exporter.export(id), throwsStateError);

      expect(
        await store.readSyncMetadata(CardioHealthExporter.ledgerKey(id)),
        allOf(
          containsPair('status', 'failed'),
          containsPair(
            'syncIdentifier',
            CardioHealthExporter.stableSyncIdentifier(
              accountId: store.accountId,
              sessionId: id,
            ),
          ),
          containsPair('attemptedSyncVersion', 1),
          containsPair('attemptedContentHash', isA<String>()),
          containsPair('serverConfirmed', false),
        ),
      );
    });

    test('a change reverted after a failed attempt is exported above the '
        'attempted version', () async {
      final id = repository.newSessionId();
      await repository.saveFinished(finished(id));
      await repository.updateDetails(id, energyKcal: 50);
      // Synchronisiert: Die Version bleibt bei lokalen Änderungen stehen.
      final row = (await store.readAggregate(cardioSessionAggregateType, id))!;
      await database
          .into(database.localResources)
          .insertOnConflictUpdate(
            LocalResourcesCompanion.insert(
              aggregateType: cardioSessionAggregateType,
              aggregateId: id,
              envelopeJson: LocalAggregateEnvelope<Object?>(
                aggregateId: id,
                serverSnapshot: row.workingCopy,
                workingCopy: row.workingCopy,
                serverVersion: 1,
                optimisticVersion: 1,
                syncState: LocalSyncState.clean,
              ).encode(),
              updatedAtEpochMs: 0,
            ),
          );
      await exporter.export(id);
      expect(health.exports.last.syncVersion, 1);

      // Apple Health hält danach Version 2 mit 80 kcal, das Aufräumen
      // scheiterte aber.
      await repository.updateDetails(id, energyKcal: 80);
      health.failWith = StateError('cleanup');
      await expectLater(exporter.export(id), throwsStateError);
      final attempted = (await store.readSyncMetadata(
        CardioHealthExporter.ledgerKey(id),
      ) as Map)['attemptedSyncVersion'];
      expect(attempted, 2);

      health.failWith = null;
      await repository.updateDetails(id, energyKcal: 50);
      await exporter.export(id);

      expect(health.exports.last.syncVersion, greaterThan(2));
      expect(health.exports.last.energyKcal, 50);
    });

    test('a retry with unchanged contents never falls below an earlier '
        'attempted version', () async {
      final id = repository.newSessionId();
      await repository.saveFinished(finished(id));
      await repository.updateDetails(id, energyKcal: 50);
      // Synchronisiert: Die Version bleibt bei lokalen Änderungen stehen.
      final row = (await store.readAggregate(cardioSessionAggregateType, id))!;
      await database
          .into(database.localResources)
          .insertOnConflictUpdate(
            LocalResourcesCompanion.insert(
              aggregateType: cardioSessionAggregateType,
              aggregateId: id,
              envelopeJson: LocalAggregateEnvelope<Object?>(
                aggregateId: id,
                serverSnapshot: row.workingCopy,
                workingCopy: row.workingCopy,
                serverVersion: 1,
                optimisticVersion: 1,
                syncState: LocalSyncState.clean,
              ).encode(),
              updatedAtEpochMs: 0,
            ),
          );
      // Version 1 liegt in Apple Health, das Aufräumen danach scheiterte.
      health.failWith = StateError('cleanup');
      await expectLater(exporter.export(id), throwsStateError);
      // Die geänderte Einheit scheitert als Version 2 schon vor dem Schreiben.
      await repository.updateDetails(id, energyKcal: 80);
      await expectLater(exporter.export(id), throwsStateError);

      health.failWith = null;
      await exporter.export(id);

      expect(health.exports.last.syncVersion, greaterThanOrEqualTo(2));
      expect(health.exports.last.energyKcal, 80);
    });

    test('ledger entries without a content hash compare versions', () async {
      final id = repository.newSessionId();
      await repository.saveFinished(finished(id));
      final row = (await store.readAggregate(cardioSessionAggregateType, id))!;
      Map<String, Object?> legacy(int version) => {
        'status': 'saved',
        'syncIdentifier': 'gainer.cardio.v1.legacy',
        'syncVersion': version,
      };
      expect(CardioHealthExporter.needsExport(row, legacy(1)), isFalse);
      expect(CardioHealthExporter.needsExport(row, legacy(0)), isTrue);
      expect(CardioHealthExporter.needsExport(row, null), isTrue);
      expect(
        CardioHealthExporter.needsExport(row, {'status': 'failed'}),
        isTrue,
      );
    });

    test('rejects unknown and deleted sessions', () async {
      await expectLater(exporter.export(testId(9)), throwsStateError);
      final id = repository.newSessionId();
      await repository.saveFinished(finished(id));
      await repository.deleteSession(id);
      await expectLater(exporter.export(id), throwsStateError);
    });

    test('never exports sessions imported from Apple Health', () async {
      final id = repository.newSessionId();
      await repository.saveFinished(
        CardioSession(
          sessionId: id,
          activityType: CardioActivityType.running,
          startedAtUtc: DateTime.utc(2026, 10, 18, 9),
          endedAtUtc: DateTime.utc(2026, 10, 18, 9, 30),
          heartRateBpm: const [],
          rrIntervalsMs: const [],
          origin: const CardioSessionOrigin(
            source: CardioSessionSource.healthKit,
            sourceName: 'Apple Watch',
          ),
          createdAtUtc: now,
          updatedAtUtc: now,
        ),
      );
      await expectLater(exporter.export(id), throwsStateError);
      expect(access.healthAuthorizationRequests, 0);
      expect(health.exports, isEmpty);
      expect((await exporter.exportState(id)).exported, isFalse);
    });
  });

  group('source', () {
    test('imported sessions send source and source name', () async {
      final id = repository.newSessionId();
      await repository.saveFinished(
        CardioSession(
          sessionId: id,
          activityType: CardioActivityType.walking,
          startedAtUtc: DateTime.utc(2026, 10, 18, 9),
          endedAtUtc: DateTime.utc(2026, 10, 18, 9, 30),
          heartRateBpm: const [],
          rrIntervalsMs: const [],
          origin: CardioSessionOrigin(
            source: CardioSessionSource.healthKit,
            sourceName: '  ${'W' * 120}  ',
          ),
          createdAtUtc: now,
          updatedAtUtc: now,
        ),
      );
      final mutation = (await store.readOutbox(
        aggregateType: cardioSessionAggregateType,
      )).single;
      final payload = SyncPayloadCodec.serverPayload(
        mutation,
        mutation.body as Map<String, dynamic>,
        0,
      ) as Map<String, Object?>;
      final session = payload['session'] as Map<String, Object?>;
      expect(session['source'], 'healthKit');
      expect(session['sourceName'], 'W' * 100);
      final read = await repository.readSession(id);
      expect(read!.isImportedFromHealth, isTrue);
      expect(read.sourceName, 'W' * 100);
    });

    test('recorded sessions omit source fields', () async {
      final id = repository.newSessionId();
      await repository.saveFinished(finished(id));
      final mutation = (await store.readOutbox(
        aggregateType: cardioSessionAggregateType,
      )).single;
      final payload = SyncPayloadCodec.serverPayload(
        mutation,
        mutation.body as Map<String, dynamic>,
        0,
      ) as Map<String, Object?>;
      final session = payload['session'] as Map<String, Object?>;
      expect(session.containsKey('source'), isFalse);
      expect(session.containsKey('sourceName'), isFalse);
      expect((await repository.readSession(id))!.isImportedFromHealth, isFalse);
    });

    test('updates keep the source of an imported session', () async {
      final id = repository.newSessionId();
      await repository.saveFinished(
        CardioSession(
          sessionId: id,
          activityType: CardioActivityType.running,
          startedAtUtc: DateTime.utc(2026, 10, 18, 9),
          endedAtUtc: DateTime.utc(2026, 10, 18, 9, 30),
          heartRateBpm: const [],
          rrIntervalsMs: const [],
          origin: const CardioSessionOrigin(
            source: CardioSessionSource.healthKit,
            sourceName: 'Apple Watch',
          ),
          createdAtUtc: now,
          updatedAtUtc: now,
        ),
      );
      await repository.updateDetails(id, notes: 'Locker');
      final read = await repository.readSession(id);
      expect(read!.source, CardioSessionSource.healthKit);
      expect(read.sourceName, 'Apple Watch');
      expect(read.notes, 'Locker');
    });
  });
}
