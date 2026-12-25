import 'dart:async';

import 'package:drift/drift.dart' show BooleanExpressionOperators;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/local/local_aggregate.dart';
import 'package:gainer_mobile/data/models/local/local_mutation.dart';
import 'package:gainer_mobile/data/repositories/body/body_repository.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_repository.dart';
import 'package:gainer_mobile/data/repositories/health/cardio_health_exporter.dart';
import 'package:gainer_mobile/data/repositories/health/health_authorization.dart';
import 'package:gainer_mobile/data/repositories/health/health_review_coordinator.dart';
import 'package:gainer_mobile/data/repositories/health/health_workout_auto_exporter.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/cardio/gps_track.dart';

import '../../support/fake_health_platform.dart';

const _accountId = '00000000-0000-4000-8000-000000000001';
String _id(int value) =>
    '00000000-0000-4000-8000-${value.toString().padLeft(12, '0')}';

/// Krafttraining-Export: zählt Exporte, kann scheitern.
class _WorkoutHealth extends FakeHealthPlatform {
  final exports = <CompletedWorkoutHealthExport>[];
  Object? exportError;

  @override
  Future<WorkoutExportReceipt> exportCompletedWorkout(
    CompletedWorkoutHealthExport workout,
  ) async {
    if (exportError case final error?) throw error;
    exports.add(workout);
    return WorkoutExportReceipt(
      status: HealthExportStatus.saved,
      syncIdentifier: 'gainer.health.workout.v1.${workout.workoutId}',
      syncVersion: workout.serverVersion,
    );
  }
}

/// Cardio-Export: zählt Exporte, kann scheitern.
class _CardioHealth implements CardioHealthPlatform {
  final exports = <CardioHealthExport>[];
  Object? exportError;

  /// Läuft bei jedem Export, etwa um den Rechtestand festzuhalten.
  void Function()? onExport;

  @override
  Future<WorkoutExportReceipt> exportCardioSession(
    CardioHealthExport export, {
    GpsTrack? route,
  }) async {
    if (exportError case final error?) throw error;
    onExport?.call();
    exports.add(export);
    return WorkoutExportReceipt(
      status: HealthExportStatus.saved,
      syncIdentifier: 'gainer.cardio.v1.${export.sessionId}',
      syncVersion: export.syncVersion,
    );
  }
}

/// Schreibrecht, gemeinsame Health-Anfrage und Löschen. Eine Anfrage
/// entscheidet das Recht; offen ist sie hier genau dann, wenn ein
/// Cardio-Recht offen ist.
class _SyncPlatform
    implements HealthWorkoutSyncPlatform, HealthAuthorizationPlatform {
  var access = HealthWorkoutWriteAccess.authorized;

  /// Puls, Distanz oder Energie noch unbestimmt, obwohl das Workout schon
  /// entschieden ist.
  var samplesUndetermined = false;
  var accessReads = 0;
  var requests = 0;
  final deleted = <String>[];
  Object? deleteError;
  Completer<void>? requestGate;

  @override
  Future<HealthWorkoutWriteAccess> workoutWriteAccess() async {
    accessReads++;
    return access;
  }

  @override
  Future<bool> workoutSyncAuthorizationPending() async =>
      access == HealthWorkoutWriteAccess.notDetermined || samplesUndetermined;

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<bool> healthAuthorizationPending() =>
      workoutSyncAuthorizationPending();

  @override
  Future<void> requestHealthAuthorization() async {
    requests++;
    await requestGate?.future;
    if (access == HealthWorkoutWriteAccess.notDetermined) {
      access = HealthWorkoutWriteAccess.authorized;
    }
    samplesUndetermined = false;
  }

  @override
  Future<bool> deleteExportedWorkout(String syncIdentifier) async {
    if (deleteError case final error?) throw error;
    deleted.add(syncIdentifier);
    return true;
  }
}

class _Setting implements HealthWorkoutAutoExportSetting {
  var enabled = true;

  @override
  Future<bool> isEnabled() async => enabled;

  @override
  Future<void> setEnabled(bool value) async => enabled = value;
}

Map<String, Object?> _workout({
  required String endedAt,
  String? deletedAt,
  bool heartRate = false,
}) => {
  'workoutId': 'workout-fixture',
  'title': 'Krafttraining',
  'notes': null,
  'startedAtUtc': '2026-10-12T08:00:00Z',
  'endedAtUtc': endedAt,
  'previousValueSource': 'exercise',
  'sourcePlanId': null,
  'sourceWorkoutId': null,
  'exercises': <Object?>[],
  'deletedAtUtc': deletedAt,
  if (heartRate)
    'heartRate': {
      'sampleIntervalSeconds': 5,
      'heartRateBpm': [98, 120, 148],
      'sensorName': 'Polar H10',
    },
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late LocalDatabase database;
  late LocalSyncStore store;
  late CardioRepository cardio;
  late _WorkoutHealth workoutHealth;
  late _CardioHealth cardioHealth;
  late _SyncPlatform platform;
  late _Setting setting;
  late HealthReviewCoordinator coordinator;
  late HealthWorkoutAutoExporter exporter;
  late HealthAuthorization authorization;
  var nextId = 100;
  final now = DateTime.utc(2026, 10, 12, 10);

  setUp(() {
    database = LocalDatabase(NativeDatabase.memory());
    store = LocalSyncStore(database: database, accountId: _accountId);
    nextId = 100;
    cardio = CardioRepository(
      store: store,
      ids: () => _id(nextId++),
      clock: () => now,
    );
    workoutHealth = _WorkoutHealth();
    cardioHealth = _CardioHealth();
    platform = _SyncPlatform();
    authorization = HealthAuthorization(platform: platform);
    setting = _Setting();
    coordinator = HealthReviewCoordinator(
      store: store,
      bodyRepository: BodyRepository(
        store: store,
        ids: () => _id(nextId++),
        clock: () => now,
      ),
      platform: workoutHealth,
      authorization: authorization,
      accountId: _accountId,
      currentSessionIdentity: () =>
          const HealthSessionIdentity(accountId: _accountId, generation: 1),
    );
    exporter = HealthWorkoutAutoExporter(
      platform: platform,
      store: store,
      workouts: coordinator,
      cardio: CardioHealthExporter(
        store: store,
        repository: cardio,
        platform: cardioHealth,
        authorization: authorization,
        clock: () => now,
      ),
      setting: setting,
      clock: () => now,
    );
  });

  tearDown(() async {
    await exporter.dispose();
    await database.close();
  });

  /// Schreibt ein Krafttraining wie nach einem Sync; ohne [serverVersion]
  /// ist es noch nicht serverbestätigt.
  Future<void> seedWorkout(
    String id, {
    int? serverVersion = 2,
    String endedAt = '2026-10-12T09:00:00Z',
    bool deletedLocally = false,
    bool heartRate = false,
  }) async {
    final server = _workout(endedAt: endedAt, heartRate: heartRate);
    final working = deletedLocally
        ? _workout(endedAt: endedAt, deletedAt: '2026-10-12T09:30:00Z')
        : server;
    await database
        .into(database.localResources)
        .insertOnConflictUpdate(
          LocalResourcesCompanion.insert(
            aggregateType: 'workout',
            aggregateId: id,
            envelopeJson: LocalAggregateEnvelope<Object?>(
              aggregateId: id,
              serverSnapshot: serverVersion == null ? null : server,
              workingCopy: working,
              serverVersion: serverVersion,
              optimisticVersion: serverVersion ?? 1,
              syncState: serverVersion == null || deletedLocally
                  ? LocalSyncState.pending
                  : LocalSyncState.clean,
            ).encode(),
            updatedAtEpochMs: now.millisecondsSinceEpoch,
          ),
        );
  }

  CardioSession session(String id, {String? source}) => CardioSession(
    sessionId: id,
    activityType: CardioActivityType.running,
    startedAtUtc: DateTime.utc(2026, 10, 12, 7),
    endedAtUtc: DateTime.utc(2026, 10, 12, 7, 30),
    heartRateBpm: const [130, 132],
    rrIntervalsMs: const [],
    origin: CardioSessionOrigin(
      source: source,
      sourceName: source == null ? null : 'Apple Watch',
    ),
    createdAtUtc: now,
    updatedAtUtc: now,
  );

  Future<Object?> ledger(String key) => store.readSyncMetadata(key);

  Future<void> removeRow(String type, String id) =>
      (database.delete(database.localResources)..where(
            (t) => t.aggregateType.equals(type) & t.aggregateId.equals(id),
          ))
          .go();

  group('Kriterium 1: automatischer Export', () {
    test('exports a server-confirmed workout and a saved cardio session without user action', () async {
      final confirmed = _id(1);
      final unconfirmed = _id(2);
      await seedWorkout(confirmed);
      await seedWorkout(unconfirmed, serverVersion: null);
      final cardioId = cardio.newSessionId();
      await cardio.saveFinished(session(cardioId));

      await exporter.run();

      expect(workoutHealth.exports.single.workoutId, confirmed);
      expect(workoutHealth.exports.single.serverVersion, 2);
      expect(cardioHealth.exports.single.sessionId, cardioId);
      expect(platform.requests, 0);
      expect(
        await ledger(HealthReviewCoordinator.ledgerKey(confirmed)),
        containsPair('status', 'saved'),
      );
      expect(
        await ledger(HealthReviewCoordinator.ledgerKey(unconfirmed)),
        isNull,
      );
      expect(
        await ledger(CardioHealthExporter.ledgerKey(cardioId)),
        containsPair('status', 'saved'),
      );
    });

    test(
      'the server confirmation of a finished workout triggers its export',
      () async {
        final id = _id(3);
        await seedWorkout(id, serverVersion: null);
        await exporter.run();
        expect(workoutHealth.exports, isEmpty);

        await seedWorkout(id);
        await exporter.run();

        expect(workoutHealth.exports.single.workoutId, id);
      },
    );

    test(
      'a saved cardio session is exported through the change signal',
      () async {
        exporter = HealthWorkoutAutoExporter(
          platform: platform,
          store: store,
          workouts: coordinator,
          cardio: CardioHealthExporter(
            store: store,
            repository: cardio,
            platform: cardioHealth,
            authorization: authorization,
            clock: () => now,
          ),
          setting: setting,
          cardioChanges: cardio.changes,
          clock: () => now,
        )..activate();
        await exporter.run();
        final id = cardio.newSessionId();

        await cardio.saveFinished(session(id));
        await pumpEventQueue();
        await exporter.run();

        expect(cardioHealth.exports.single.sessionId, id);
      },
    );

    test('units that ended more than 35 days ago are not caught up', () async {
      await seedWorkout(_id(4), endedAt: '2026-09-01T09:00:00Z');
      await exporter.run();
      expect(workoutHealth.exports, isEmpty);
    });
  });

  group('Kriterium 2: Ändern', () {
    test(
      'a higher server version re-exports, an unchanged workout does not',
      () async {
        final id = _id(10);
        await seedWorkout(id);
        await exporter.run();
        await exporter.run();
        expect(workoutHealth.exports, hasLength(1));

        await seedWorkout(id, serverVersion: 3);
        await exporter.run();

        expect(workoutHealth.exports, hasLength(2));
        expect(workoutHealth.exports.last.serverVersion, 3);
        expect(
          await ledger(HealthReviewCoordinator.ledgerKey(id)),
          containsPair('serverVersion', 3),
        );
      },
    );

    test('changed cardio contents re-export with a higher version, notes alone do not', () async {
      final id = cardio.newSessionId();
      await cardio.saveFinished(session(id));
      await exporter.run();
      expect(cardioHealth.exports.single.syncVersion, 1);

      await cardio.updateDetails(id, distanceKm: 5.2);
      await exporter.run();
      expect(cardioHealth.exports, hasLength(2));
      expect(cardioHealth.exports.last.distanceKm, 5.2);
      expect(cardioHealth.exports.last.syncVersion, greaterThan(1));

      await cardio.updateDetails(id, distanceKm: 5.2, notes: 'Locker');
      await exporter.run();
      await exporter.run();
      expect(cardioHealth.exports, hasLength(2));
    });
  });

  group('Kriterium 3: Löschen', () {
    test(
      'a deleted exported workout is deleted in Apple Health once',
      () async {
        final id = _id(20);
        await seedWorkout(id);
        await exporter.run();

        await seedWorkout(id, deletedLocally: true);
        await exporter.run();
        await exporter.run();

        expect(platform.deleted, ['gainer.health.workout.v1.$id']);
        expect(
          await ledger(HealthReviewCoordinator.ledgerKey(id)),
          containsPair('status', 'deleted'),
        );
        expect(workoutHealth.exports, hasLength(1));
      },
    );

    test(
      'a deleted exported cardio session is deleted in Apple Health',
      () async {
        final id = cardio.newSessionId();
        await cardio.saveFinished(session(id));
        await exporter.run();

        await cardio.deleteSession(id);
        await exporter.run();

        expect(platform.deleted, ['gainer.cardio.v1.$id']);
        expect(
          await ledger(CardioHealthExporter.ledgerKey(id)),
          containsPair('status', 'deleted'),
        );
      },
    );

    test(
      'a cardio session whose export failed is still deleted in Apple '
      'Health, because the workout may have been saved before the failure',
      () async {
        final id = cardio.newSessionId();
        await cardio.saveFinished(session(id));
        cardioHealth.exportError = StateError('cleanup');
        await exporter.run();
        expect(
          await ledger(CardioHealthExporter.ledgerKey(id)),
          containsPair('status', 'failed'),
        );

        await cardio.deleteSession(id);
        await exporter.run();

        expect(platform.deleted, [
          CardioHealthExporter.stableSyncIdentifier(
            accountId: _accountId,
            sessionId: id,
          ),
        ]);
        expect(
          await ledger(CardioHealthExporter.ledgerKey(id)),
          containsPair('status', 'deleted'),
        );
      },
    );

    test(
      'a workout removed by a server tombstone is deleted in Apple Health',
      () async {
        final id = _id(23);
        await seedWorkout(id);
        await exporter.run();
        await removeRow('workout', id);
        await store.upsertTombstone(
          LocalTombstoneRecord(
            resourceType: 'Workout',
            resourceId: id,
            revision: 9,
          ),
        );

        await exporter.run();

        expect(platform.deleted, ['gainer.health.workout.v1.$id']);
      },
    );

    test(
      'a missing row without a deletion proof leaves Apple Health alone',
      () async {
        final workoutId = _id(24);
        await seedWorkout(workoutId);
        final cardioId = cardio.newSessionId();
        await cardio.saveFinished(session(cardioId));
        await exporter.run();
        // Bestätigt der Server die Einheit später, kann ein Pull sie nach
        // einem lokalen Zurücksetzen zurückbringen.
        final row = await store.readAggregate(
          cardioSessionAggregateType,
          cardioId,
        );
        await database
            .into(database.localResources)
            .insertOnConflictUpdate(
              LocalResourcesCompanion.insert(
                aggregateType: cardioSessionAggregateType,
                aggregateId: cardioId,
                envelopeJson: serverEnvelope(
                  aggregateId: cardioId,
                  snapshot: row!.workingCopy,
                  version: 1,
                ).encode(),
                updatedAtEpochMs: now.millisecondsSinceEpoch,
              ),
            );
        await exporter.run();
        expect(
          await ledger(CardioHealthExporter.ledgerKey(cardioId)),
          containsPair('serverConfirmed', true),
        );
        await removeRow('workout', workoutId);
        await removeRow(cardioSessionAggregateType, cardioId);

        await exporter.run();

        expect(platform.deleted, isEmpty);
      },
    );

    test('deleting a unit that was never exported does nothing', () async {
      await seedWorkout(_id(21), deletedLocally: true);
      final cardioId = cardio.newSessionId();
      await cardio.saveFinished(session(cardioId));
      await cardio.deleteSession(cardioId);
      // Ein gescheiterter Cardio-Export zählt nicht als „nie exportiert“:
      // siehe „a cardio session whose export failed is still deleted…“.

      await exporter.run();

      expect(platform.deleted, isEmpty);
      expect(workoutHealth.exports, isEmpty);
    });

    test(
      'a failed deletion stays retryable and the next run retries',
      () async {
        final id = _id(22);
        await seedWorkout(id);
        await exporter.run();
        await seedWorkout(id, deletedLocally: true);
        platform.deleteError = StateError('Apple Health antwortet nicht');

        await exporter.run();

        final failed = await ledger(HealthReviewCoordinator.ledgerKey(id));
        expect(failed, containsPair('status', 'deleteFailed'));
        expect(failed, containsPair('retryable', true));

        platform.deleteError = null;
        await exporter.run();

        expect(platform.deleted, ['gainer.health.workout.v1.$id']);
        final deleted = await ledger(HealthReviewCoordinator.ledgerKey(id));
        expect(deleted, containsPair('status', 'deleted'));
        expect((deleted! as Map).containsKey('retryable'), isFalse);
      },
    );
  });

  test('Kriterium 4: imported cardio sessions are never exported', () async {
    final id = cardio.newSessionId();
    await cardio.saveFinished(
      session(id, source: CardioSessionSource.healthKit),
    );

    await exporter.run();
    await exporter.afterUserFinished();

    expect(cardioHealth.exports, isEmpty);
    expect(await ledger(CardioHealthExporter.ledgerKey(id)), isNull);
  });

  test('logged cardio sessions are exported only on request', () async {
    final id = cardio.newSessionId();
    await cardio.saveFinished(session(id, source: CardioSessionSource.manual));

    await exporter.run();
    await exporter.afterUserFinished();

    expect(cardioHealth.exports, isEmpty);
    expect(await ledger(CardioHealthExporter.ledgerKey(id)), isNull);

    await CardioHealthExporter(
      store: store,
      repository: cardio,
      platform: cardioHealth,
      authorization: authorization,
      clock: () => now,
    ).export(id);

    expect(cardioHealth.exports.single.sessionId, id);
  });

  test('Kriterium 5: switched off nothing happens automatically, manual export still works', () async {
    setting.enabled = false;
    platform.access = HealthWorkoutWriteAccess.notDetermined;
    final exported = _id(30);
    await seedWorkout(exported);
    final cardioId = cardio.newSessionId();
    await cardio.saveFinished(session(cardioId));

    await exporter.afterUserFinished();
    await exporter.run();

    expect(platform.requests, 0);
    expect(workoutHealth.exports, isEmpty);
    expect(cardioHealth.exports, isEmpty);

    await coordinator.exportWorkout(workoutId: exported, userConfirmed: true);
    expect(workoutHealth.exports.single.workoutId, exported);
    expect(platform.requests, 1);

    await seedWorkout(exported, deletedLocally: true);
    await exporter.run();
    expect(platform.deleted, isEmpty);
  });

  group('Kriterium 6: Berechtigung', () {
    test('an undetermined permission is asked exactly once after finishing, never on start', () async {
      platform.access = HealthWorkoutWriteAccess.notDetermined;
      final id = _id(40);
      await seedWorkout(id);

      exporter.activate();
      await exporter.run();
      expect(platform.requests, 0);
      expect(workoutHealth.exports, isEmpty);

      await exporter.afterUserFinished();
      expect(platform.requests, 1);
      expect(workoutHealth.exports.single.workoutId, id);

      await exporter.afterUserFinished();
      expect(platform.requests, 1);
    });

    test('two quick finishes share one permission dialog', () async {
      platform
        ..access = HealthWorkoutWriteAccess.notDetermined
        ..requestGate = Completer<void>();
      final first = exporter.afterUserFinished();
      final second = exporter.afterUserFinished();
      await pumpEventQueue();
      platform.requestGate!.complete();
      await Future.wait([first, second]);
      expect(platform.requests, 1);
    });

    test('an allowed workout with undetermined heart rate asks once after '
        'finishing, so cardio keeps its pulse', () async {
      // Das Workout ist schon über den Krafttraining-Export erlaubt, Puls,
      // Distanz und Energie aber noch nie gefragt.
      platform.samplesUndetermined = true;

      exporter.activate();
      await exporter.run();
      expect(platform.requests, 0);

      await exporter.afterUserFinished();
      expect(platform.requests, 1);
      expect(platform.samplesUndetermined, isFalse);

      await exporter.afterUserFinished();
      expect(platform.requests, 1);
    });

    test('a session saved before the dialog waits for it and is exported '
        'with pulse rights afterwards', () async {
      // Wie im CardioSessionController: erst speichern (Änderungssignal),
      // dann afterUserFinished. Das Workout ist schon erlaubt, Puls noch
      // unbestimmt; der Dialog wartet auf den Nutzer.
      platform
        ..samplesUndetermined = true
        ..requestGate = Completer<void>();
      final undeterminedAtExport = <bool>[];
      cardioHealth.onExport = () =>
          undeterminedAtExport.add(platform.samplesUndetermined);
      exporter = HealthWorkoutAutoExporter(
        platform: platform,
        store: store,
        workouts: coordinator,
        cardio: CardioHealthExporter(
          store: store,
          repository: cardio,
          platform: cardioHealth,
          authorization: authorization,
          clock: () => now,
        ),
        setting: setting,
        cardioChanges: cardio.changes,
        clock: () => now,
      )..activate();
      await exporter.run();
      final id = cardio.newSessionId();

      await cardio.saveFinished(session(id));
      final finished = exporter.afterUserFinished();
      await pumpEventQueue();
      expect(platform.requests, 1);
      expect(cardioHealth.exports, isEmpty);

      platform.requestGate!.complete();
      await finished;
      await exporter.run();

      expect(cardioHealth.exports.single.sessionId, id);
      expect(undeterminedAtExport, [false]);
    });

    test('a workout with a heart-rate series waits for the sample rights, '
        'one without is exported right away (#804)', () async {
      platform.samplesUndetermined = true;
      final plain = _id(41);
      final withPulse = _id(42);
      await seedWorkout(plain);
      await seedWorkout(withPulse, heartRate: true);

      exporter.activate();
      await exporter.run();
      expect(workoutHealth.exports.map((e) => e.workoutId), [plain]);
      expect(
        await ledger(HealthReviewCoordinator.ledgerKey(withPulse)),
        isNull,
      );

      await exporter.afterUserFinished();
      await exporter.run();

      final exported = workoutHealth.exports.last;
      expect(exported.workoutId, withPulse);
      expect(exported.heartRate?.heartRateBpm, [98, 120, 148]);
      expect(workoutHealth.exports, hasLength(2));
    });

    test('a denied workout is not asked again for its samples', () async {
      platform
        ..access = HealthWorkoutWriteAccess.denied
        ..samplesUndetermined = true;

      await exporter.afterUserFinished();

      expect(platform.requests, 0);
    });

    test(
      'a denied permission is never asked again and exports nothing',
      () async {
        platform.access = HealthWorkoutWriteAccess.denied;
        await seedWorkout(_id(41));

        await exporter.afterUserFinished();

        expect(platform.requests, 0);
        expect(workoutHealth.exports, isEmpty);
      },
    );
  });

  group('Kriterium 7: Fehler', () {
    test('export errors never escape and stay retryable', () async {
      final id = _id(50);
      await seedWorkout(id);
      final cardioId = cardio.newSessionId();
      await cardio.saveFinished(session(cardioId));
      workoutHealth.exportError = StateError('Apple Health antwortet nicht');
      cardioHealth.exportError = StateError('Apple Health antwortet nicht');

      await expectLater(exporter.afterUserFinished(), completes);
      await expectLater(exporter.run(), completes);

      expect(
        await ledger(HealthReviewCoordinator.ledgerKey(id)),
        containsPair('retryable', true),
      );
      expect(
        await ledger(CardioHealthExporter.ledgerKey(cardioId)),
        containsPair('retryable', true),
      );

      workoutHealth.exportError = null;
      cardioHealth.exportError = null;
      await exporter.run();
      expect(workoutHealth.exports.single.workoutId, id);
      expect(cardioHealth.exports.single.sessionId, cardioId);
    });

    test('a failing permission read does not throw', () async {
      exporter = HealthWorkoutAutoExporter(
        platform: _ThrowingSyncPlatform(),
        store: store,
        workouts: coordinator,
        cardio: CardioHealthExporter(
          store: store,
          repository: cardio,
          platform: cardioHealth,
          authorization: authorization,
        ),
        setting: setting,
      );
      await expectLater(exporter.afterUserFinished(), completes);
      await expectLater(exporter.run(), completes);
    });
  });

  test('a trigger during a run is followed by exactly one more run', () async {
    platform.requestGate = null;
    final first = exporter.run();
    final second = exporter.run();
    final third = exporter.run();
    expect(identical(second, third), isTrue);
    await Future.wait([first, second, third]);
    // Ein Lauf liest das Recht einmal; der Folgelauf noch einmal.
    expect(platform.accessReads, 2);
  });

  test('an inactive session runs nothing', () async {
    exporter = HealthWorkoutAutoExporter(
      platform: platform,
      store: store,
      workouts: coordinator,
      cardio: CardioHealthExporter(
        store: store,
        repository: cardio,
        platform: cardioHealth,
        authorization: authorization,
      ),
      setting: setting,
      isActive: () => false,
    );
    await seedWorkout(_id(60));
    await exporter.run();
    expect(platform.accessReads, 0);
    expect(workoutHealth.exports, isEmpty);
  });

  group('InstallationHealthWorkoutAutoExportSetting', () {
    test('is on by default and remembers the choice', () async {
      final value = InstallationHealthWorkoutAutoExportSetting(database);
      expect(await value.isEnabled(), isTrue);
      await value.setEnabled(false);
      expect(await value.isEnabled(), isFalse);
      await value.setEnabled(true);
      expect(await value.isEnabled(), isTrue);
    });
  });
}

class _ThrowingSyncPlatform implements HealthWorkoutSyncPlatform {
  @override
  Future<HealthWorkoutWriteAccess> workoutWriteAccess() =>
      Future.error(StateError('kanal'));

  @override
  Future<bool> workoutSyncAuthorizationPending() =>
      Future.error(StateError('kanal'));

  @override
  Future<bool> deleteExportedWorkout(String syncIdentifier) =>
      Future.error(StateError('kanal'));
}
