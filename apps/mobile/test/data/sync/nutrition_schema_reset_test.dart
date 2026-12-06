import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/local/local_aggregate.dart';
import 'package:gainer_mobile/data/models/local/local_mutation.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';

const _accountId = '00000000-0000-4000-8000-0000000000cc';
final _now = DateTime.utc(2026, 12, 6, 12);

String _uuid(int value) =>
    '00000000-0000-4000-8000-${value.toRadixString(16).padLeft(12, '0')}';

const _emptyDay = {'localDate': '2026-12-01', 'entries': <Object>[]};

/// Synced day from an earlier pull: a local resource without outbox entry.
Future<void> _insertSyncedDay(LocalDatabase db, String id) => db
    .into(db.localResources)
    .insert(
      LocalResourcesCompanion.insert(
        aggregateType: 'nutrition-day',
        aggregateId: id,
        envelopeJson: LocalAggregateEnvelope<Object?>(
          aggregateId: id,
          serverSnapshot: _emptyDay,
          workingCopy: _emptyDay,
          serverVersion: 3,
          optimisticVersion: 3,
          syncState: LocalSyncState.clean,
        ).encode(),
        updatedAtEpochMs: _now.millisecondsSinceEpoch,
      ),
    );

/// Day or other aggregate with a waiting change in the outbox.
Future<void> _commitPending(LocalSyncStore store, String type, int index) {
  final id = _uuid(0x200 + index);
  final value = {'type': type};
  return store
      .commitMutation(
        MutationDraft(
          mutationId: _uuid(0x400 + index),
          aggregateType: type,
          aggregateId: id,
          operation: LocalMutationOperation.update,
          baseVersion: 1,
          body: value,
          envelope: LocalAggregateEnvelope<Object?>(
            aggregateId: id,
            serverSnapshot: value,
            workingCopy: value,
            serverVersion: 1,
            optimisticVersion: 2,
            syncState: LocalSyncState.pending,
          ),
          createdAtUtc: _now,
        ),
      )
      .then((_) {});
}

Future<Set<String>> _resources(LocalDatabase db) async => {
  for (final row in await db.select(db.localResources).get())
    '${row.aggregateType}:${row.aggregateId}',
};

Future<Map<String, String>> _metadata(LocalDatabase db) async => {
  for (final row in await db.select(db.localSyncMetadata).get())
    row.key: row.valueJson,
};

void main() {
  late LocalDatabase database;
  late LocalSyncStore store;

  /// State of an app from before entry times: pending changes, synced days,
  /// a pull cursor and no nutrition schema version.
  Future<void> seedLegacyState() async {
    await _commitPending(store, 'nutrition-day', 1);
    await _commitPending(store, 'daily-check-in', 2);
    await _insertSyncedDay(database, _uuid(0x300));
    await _insertSyncedDay(database, _uuid(0x301));
    await _insertSyncedDay(database, _uuid(0x302));
    await database
        .into(database.localConflicts)
        .insert(
          LocalConflictsCompanion.insert(
            conflictId: _uuid(0x600),
            aggregateType: 'nutrition-day',
            aggregateId: _uuid(0x302),
            createdAtUtc: _now.toIso8601String(),
            code: 'version_conflict',
            detailJson: '{}',
          ),
        );
    await (database.delete(
      database.localSyncMetadata,
    )..where((t) => t.key.equals(nutritionSchemaVersionKey))).go();
    await database
        .into(database.localSyncMetadata)
        .insertOnConflictUpdate(
          LocalSyncMetadataCompanion.insert(
            key: 'pull-cursor',
            valueJson: '17',
          ),
        );
  }

  setUp(() {
    database = LocalDatabase(NativeDatabase.memory());
    store = LocalSyncStore(database: database, accountId: _accountId);
  });

  tearDown(() async {
    await store.close();
  });

  test('a new database already has the current nutrition schema', () async {
    await store.ensureAccountBound();
    expect(
      (await _metadata(database))[nutritionSchemaVersionKey],
      '$currentNutritionSchemaVersion',
    );
  });

  test('drops synced days, keeps waiting ones and resets the cursor', () async {
    await seedLegacyState();

    await store.migrateNutritionSchema();

    expect(await _resources(database), {
      'nutrition-day:${_uuid(0x201)}',
      'daily-check-in:${_uuid(0x202)}',
      // A day with an open conflict stays for the conflict view.
      'nutrition-day:${_uuid(0x302)}',
    });
    final outbox = await database.select(database.localOutbox).get();
    expect(outbox.map((row) => row.mutationId).toSet(), {
      _uuid(0x401),
      _uuid(0x402),
    });
    expect(await database.select(database.localConflicts).get(), hasLength(1));
    final metadata = await _metadata(database);
    expect(metadata.containsKey('pull-cursor'), isFalse);
    expect(metadata[nutritionSchemaVersionKey], '1');
    expect(metadata[trainingSchemaVersionKey], '2');
  });

  test('the first store access runs the reload exactly once', () async {
    await seedLegacyState();

    expect(await store.readAggregates('nutrition-day'), hasLength(2));
    expect(await store.readSyncMetadata('pull-cursor'), isNull);

    // A later pull stores days and a cursor again; nothing removes them.
    await _insertSyncedDay(database, _uuid(0x310));
    await store.writeSyncMetadata('pull-cursor', 30);
    await store.migrateNutritionSchema();
    await store.ensureAccountBound();

    expect(
      await _resources(database),
      contains('nutrition-day:${_uuid(0x310)}'),
    );
    expect(await store.readSyncMetadata('pull-cursor'), 30);
  });

  test('the version key cannot be written through the store', () async {
    await expectLater(
      store.writeSyncMetadata(nutritionSchemaVersionKey, 0),
      throwsArgumentError,
    );
  });
}
