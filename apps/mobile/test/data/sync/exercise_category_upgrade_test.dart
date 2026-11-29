import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/local/local_aggregate.dart';
import 'package:gainer_mobile/data/models/local/local_mutation.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_payload_codec.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

const _account = '00000000-0000-4000-8000-0000000000aa';
const _categoryId = '00000000-0000-4000-8000-000000000101';
const _exerciseId = '00000000-0000-4000-8000-000000000102';
const _otherExerciseId = '00000000-0000-4000-8000-000000000103';
const _categoryMutation = '00000000-0000-4000-8000-000000000201';
const _exerciseMutation = '00000000-0000-4000-8000-000000000202';
const _dependentMutation = '00000000-0000-4000-8000-000000000203';

void main() {
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('gainer-categories-');
  });

  tearDown(() async {
    if (await directory.exists()) await directory.delete(recursive: true);
  });

  Map<String, Object?> exercise(String id, String name) => {
    'id': id,
    'name': name,
    'exerciseType': 'strength',
    'categoryIds': [_categoryId],
    'primaryMuscles': ['lats'],
    'secondaryMuscles': <Object?>[],
    'isBase': false,
    'isArchived': false,
  };

  test('upgrade to version 5 drops categories and keeps the exercise change '
      'without categoryIds (Update mit wartender Kategorie)', () async {
    final file = File('${directory.path}/account.sqlite');
    final before = LocalDatabase(NativeDatabase(file));
    final store = LocalSyncStore(database: before, accountId: _account);
    // Protokoll 4: offline eine eigene Kategorie angelegt …
    final category = {'id': _categoryId, 'name': 'Reha', 'isBase': false};
    await store.commitMutation(
      MutationDraft(
        mutationId: _categoryMutation,
        aggregateType: 'exercise-category',
        aggregateId: _categoryId,
        operation: LocalMutationOperation.create,
        baseVersion: 0,
        body: category,
        envelope: localEnvelope(
          aggregateId: _categoryId,
          workingCopy: category,
        ),
        createdAtUtc: DateTime.utc(2026, 11, 20, 8),
      ),
    );
    // … und eine synchronisierte eigene Übung geändert.
    final serverCopy = exercise(_exerciseId, 'Latzug');
    final changed = exercise(_exerciseId, 'Latzug eng');
    await store.commitMutation(
      MutationDraft(
        mutationId: _exerciseMutation,
        aggregateType: 'custom-exercise',
        aggregateId: _exerciseId,
        operation: LocalMutationOperation.update,
        baseVersion: 1,
        body: changed,
        envelope: LocalAggregateEnvelope<Object?>(
          aggregateId: _exerciseId,
          serverSnapshot: serverCopy,
          workingCopy: changed,
          serverVersion: 1,
          optimisticVersion: 2,
          syncState: LocalSyncState.pending,
        ),
        createdAtUtc: DateTime.utc(2026, 11, 20, 9),
      ),
    );
    // Eine neue Übung, die auf die Kategorie-Mutation wartet.
    final dependent = exercise(_otherExerciseId, 'Face Pull');
    await store.commitMutation(
      MutationDraft(
        mutationId: _dependentMutation,
        aggregateType: 'custom-exercise',
        aggregateId: _otherExerciseId,
        operation: LocalMutationOperation.create,
        baseVersion: 0,
        body: dependent,
        envelope: localEnvelope(
          aggregateId: _otherExerciseId,
          workingCopy: dependent,
        ),
        dependsOnMutationId: _categoryMutation,
        createdAtUtc: DateTime.utc(2026, 11, 20, 10),
      ),
    );
    await store.upsertConflict(
      LocalConflictRecord(
        conflictId: 'category-conflict',
        aggregateType: 'exercise-category',
        aggregateId: _categoryId,
        createdAtUtc: DateTime.utc(2026, 11, 20),
        code: 'stale_base_version',
        detail: const {},
      ),
    );
    await store.upsertTombstone(
      const LocalTombstoneRecord(
        resourceType: 'ExerciseCategory',
        resourceId: _categoryId,
        revision: 3,
      ),
    );
    await before
        .into(before.localSyncMetadata)
        .insertOnConflictUpdate(
          LocalSyncMetadataCompanion.insert(
            key: 'auto-heal:exercise-category:$_categoryId',
            valueJson: 'true',
          ),
        );
    await before
        .update(before.localOutbox)
        .write(const LocalOutboxCompanion(sentAtUtc: Value(null)));
    await before.close();

    // Stand vor dem Upgrade: Schema-Version 4.
    final legacy = sqlite.sqlite3.open(file.path);
    legacy.execute('PRAGMA user_version = 4');
    legacy.close();

    final database = LocalDatabase(NativeDatabase(file));
    final upgraded = LocalSyncStore(database: database, accountId: _account);

    final outbox = await upgraded.readOutbox();
    expect(
      outbox.map((m) => m.mutationId),
      unorderedEquals([_exerciseMutation, _dependentMutation]),
    );
    expect(outbox.every((m) => m.status == LocalMutationStatus.pending), true);
    final update = outbox.firstWhere((m) => m.mutationId == _exerciseMutation);
    expect(update.operation, LocalMutationOperation.update);
    expect(update.baseVersion, 1);
    final body = update.body! as Map<String, dynamic>;
    expect(body.containsKey('categoryIds'), isFalse);
    expect(body['name'], 'Latzug eng');
    expect(body['primaryMuscles'], ['lats']);
    expect(SyncPayloadCodec.serverPayload(update, body, 1), {
      'exerciseId': _exerciseId,
      'baseVersion': 1,
      'values': {
        'name': 'Latzug eng',
        'exerciseType': 'strength',
        'primaryMuscles': ['lats'],
      },
    });
    final waiting = outbox.firstWhere(
      (m) => m.mutationId == _dependentMutation,
    );
    expect(waiting.dependsOnMutationId, isNull);
    expect(
      (waiting.body! as Map<String, dynamic>).containsKey('categoryIds'),
      isFalse,
    );

    final envelope = (await upgraded.readAggregate(
      'custom-exercise',
      _exerciseId,
    ))!;
    expect(envelope.serverVersion, 1);
    expect(envelope.syncState, LocalSyncState.pending);
    expect((envelope.workingCopy! as Map).containsKey('categoryIds'), isFalse);
    expect((envelope.workingCopy! as Map)['name'], 'Latzug eng');
    expect(
      (envelope.serverSnapshot! as Map).containsKey('categoryIds'),
      isFalse,
    );
    expect(await upgraded.readAggregates('exercise-category'), isEmpty);
    expect(await database.select(database.localConflicts).get(), isEmpty);
    expect(
      await upgraded.hasTombstone('ExerciseCategory', _categoryId),
      isFalse,
    );
    expect(
      await upgraded.readSyncMetadata(
        'auto-heal:exercise-category:$_categoryId',
      ),
      isNull,
    );

    // Ein zweites Öffnen ändert nichts mehr.
    await database.close();
    final reopened = LocalDatabase(NativeDatabase(file));
    addTearDown(reopened.close);
    final again = LocalSyncStore(database: reopened, accountId: _account);
    expect(await again.readOutbox(), hasLength(2));
  });

  test('upgrade to version 5 marks only entries already sent under '
      'protocol 4', () async {
    final file = File('${directory.path}/account.sqlite');
    final before = LocalDatabase(NativeDatabase(file));
    final store = LocalSyncStore(database: before, accountId: _account);
    for (final (mutation, id, name) in [
      (_exerciseMutation, _exerciseId, 'Latzug'),
      (_dependentMutation, _otherExerciseId, 'Face Pull'),
    ]) {
      final body = exercise(id, name);
      await store.commitMutation(
        MutationDraft(
          mutationId: mutation,
          aggregateType: 'custom-exercise',
          aggregateId: id,
          operation: LocalMutationOperation.create,
          baseVersion: 0,
          body: body,
          envelope: localEnvelope(aggregateId: id, workingCopy: body),
        ),
      );
    }
    // Nur die erste Übung hat Protokoll 4 schon gesendet.
    await (before.update(before.localOutbox)
          ..where((t) => t.mutationId.equals(_dependentMutation)))
        .write(const LocalOutboxCompanion(sentAtUtc: Value(null)));
    await (before.update(
      before.localOutbox,
    )..where((t) => t.mutationId.equals(_exerciseMutation))).write(
      const LocalOutboxCompanion(sentAtUtc: Value('2026-11-20T08:00Z')),
    );
    await before.close();

    final legacy = sqlite.sqlite3.open(file.path);
    legacy.execute('PRAGMA user_version = 4');
    legacy.close();

    final database = LocalDatabase(NativeDatabase(file));
    addTearDown(database.close);
    final upgraded = LocalSyncStore(database: database, accountId: _account);
    expect(
      await upgraded.readSyncMetadata(
        sentBeforeProtocol5Key(_exerciseMutation),
      ),
      true,
    );
    expect(
      await upgraded.readSyncMetadata(
        sentBeforeProtocol5Key(_dependentMutation),
      ),
      isNull,
    );
  });
}
