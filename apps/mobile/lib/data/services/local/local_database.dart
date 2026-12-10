import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'local_database.g.dart';

class LocalResources extends Table {
  TextColumn get aggregateType => text()();
  TextColumn get aggregateId => text()();
  TextColumn get envelopeJson => text()();
  IntColumn get updatedAtEpochMs => integer()();

  @override
  Set<Column<Object>> get primaryKey => {aggregateType, aggregateId};
}

class LocalOutbox extends Table {
  TextColumn get mutationId => text()();
  TextColumn get accountId => text()();
  TextColumn get aggregateType => text()();
  TextColumn get aggregateId => text()();
  IntColumn get sequence => integer()();
  TextColumn get status => text()();
  TextColumn get createdAtUtc => text()();
  TextColumn get payloadJson => text()();
  IntColumn get baseVersion => integer().nullable()();
  IntColumn get clientSequence => integer().nullable()();
  TextColumn get dependsOnMutationId => text().nullable()();
  IntColumn get attemptCount => integer().withDefault(const Constant(0))();
  TextColumn get nextAttemptAtUtc => text().nullable()();
  TextColumn get lastErrorCode => text().nullable()();
  // Set once when the entry is claimed for sending and never cleared. Only
  // entries without it may be coalesced: a sent mutation id must keep its body.
  TextColumn get sentAtUtc => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {mutationId};

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {accountId, aggregateType, aggregateId, sequence},
  ];
}

class LocalSyncMetadata extends Table {
  TextColumn get key => text()();
  TextColumn get valueJson => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

class LocalConflicts extends Table {
  TextColumn get conflictId => text()();
  TextColumn get aggregateType => text()();
  TextColumn get aggregateId => text()();
  TextColumn get createdAtUtc => text()();
  TextColumn get code => text()();
  TextColumn get detailJson => text()();

  @override
  Set<Column<Object>> get primaryKey => {conflictId};
}

class LocalTombstones extends Table {
  TextColumn get resourceType => text()();
  TextColumn get resourceId => text()();
  IntColumn get revision => integer()();

  @override
  Set<Column<Object>> get primaryKey => {resourceType, resourceId};
}

/// Strecke einer Cardio-Einheit (#823), außerhalb des Sync-Payloads. Die
/// Zeile entsteht in derselben Transaktion wie die Einheit und verschwindet
/// mit ihr. [uploadState] `pending` wartet auf den Upload nach der
/// Serverbestätigung der Einheit, `uploaded` liegt auf dem Server (auch nach
/// einem Abruf), `rejected` hat der Server dauerhaft abgelehnt (400).
class LocalCardioTracks extends Table {
  @override
  String get tableName => 'cardio_tracks';

  TextColumn get sessionId => text()();

  /// Spaltenform wie `GpsTrack.toJson()` (Body von `PUT …/track`).
  TextColumn get trackJson => text()();
  TextColumn get uploadState => text()();
  IntColumn get uploadAttempts => integer().withDefault(const Constant(0))();

  /// Frühester nächster Upload-Versuch; null sofort.
  IntColumn get nextUploadAtEpochMs => integer().nullable()();
  IntColumn get createdAtEpochMs => integer()();

  @override
  Set<Column<Object>> get primaryKey => {sessionId};
}

class InstallationMetadata extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

/// Sync metadata key holding the training schema version of an account
/// database. Databases without it predate the training rebuild (D11).
const trainingSchemaVersionKey = 'training-schema-version';
const currentTrainingSchemaVersion = 2;

/// Sync metadata key holding the nutrition schema version of an account
/// database. Databases without it hold nutrition days from before entries
/// had a local time and reload them once.
const nutritionSchemaVersionKey = 'nutrition-schema-version';
const currentNutritionSchemaVersion = 1;

/// Prefix of the sync metadata key that marks an outbox entry as sent under
/// protocol 4, before the schema 5 upgrade. See
/// [LocalDatabase.markSentBeforeProtocol5].
const sentBeforeProtocol5KeyPrefix = 'sent-before-protocol-5:';

String sentBeforeProtocol5Key(String mutationId) =>
    '$sentBeforeProtocol5KeyPrefix$mutationId';

@DriftDatabase(
  tables: [
    LocalResources,
    LocalOutbox,
    LocalSyncMetadata,
    LocalConflicts,
    LocalTombstones,
    InstallationMetadata,
    LocalCardioTracks,
  ],
)
class LocalDatabase extends _$LocalDatabase {
  LocalDatabase(super.executor);

  static const accountIdPattern =
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$';

  static Future<LocalDatabase> openForAccount(String accountId) async {
    final file = File(await _accountDatabasePath(accountId));
    await file.parent.create(recursive: true);
    return LocalDatabase(NativeDatabase.createInBackground(file));
  }

  /// Ein Pfad für Öffnen und Löschen, damit eine Löschung nie eine andere
  /// Datei trifft als die, die das Konto benutzt.
  static Future<String> _accountDatabasePath(String accountId) async {
    _validateAccountId(accountId);
    final root = await getApplicationSupportDirectory();
    return accountDatabasePathIn(root.path, accountId);
  }

  /// Pfad der Kontodatenbank unter [rootPath]; sichtbar für Tests.
  @visibleForTesting
  static String accountDatabasePathIn(String rootPath, String accountId) =>
      p.join(rootPath, 'accounts', 'account-${accountId.toLowerCase()}.sqlite');

  /// Löscht die lokale Datenbank genau dieses Kontos samt Journal-Dateien.
  /// Die Datenbank muss geschlossen sein; Datenbanken anderer Konten bleiben.
  static Future<void> deleteForAccount(String accountId) async {
    final base = await _accountDatabasePath(accountId);
    for (final suffix in const ['', '-wal', '-shm', '-journal']) {
      final file = File('$base$suffix');
      if (await file.exists()) await file.delete();
    }
  }

  /// Stable installation identity is stored in a separate global database,
  /// never in a user account database and never derived from personal data.
  static Future<LocalDatabase> openInstallationStore() async {
    final root = await getApplicationSupportDirectory();
    final file = File(p.join(root.path, 'installation.sqlite'));
    return LocalDatabase(NativeDatabase.createInBackground(file));
  }

  static void _validateAccountId(String accountId) {
    if (!RegExp(accountIdPattern).hasMatch(accountId)) {
      throw ArgumentError.value(accountId, 'accountId', 'Expected a UUID.');
    }
  }

  @override
  int get schemaVersion => 6;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      // A new database has no training data from before the rebuild.
      await into(localSyncMetadata).insert(
        LocalSyncMetadataCompanion.insert(
          key: trainingSchemaVersionKey,
          valueJson: '$currentTrainingSchemaVersion',
        ),
      );
      // Nor nutrition days from before the entry time.
      await into(localSyncMetadata).insert(
        LocalSyncMetadataCompanion.insert(
          key: nutritionSchemaVersionKey,
          valueJson: '$currentNutritionSchemaVersion',
        ),
      );
    },
    onUpgrade: (m, from, to) async {
      // Version 1 already had a durable outbox. Version 2 adds retry state;
      // these additive columns preserve all queued rows during upgrade.
      if (from < 2) {
        await m.addColumn(localOutbox, localOutbox.attemptCount);
        await m.addColumn(localOutbox, localOutbox.nextAttemptAtUtc);
        await m.addColumn(localOutbox, localOutbox.lastErrorCode);
      }
      // Entries queued before this version may already have been sent, so
      // they are marked as sent and never coalesced.
      if (from < 3) {
        await m.addColumn(localOutbox, localOutbox.sentAtUtc);
        await customStatement(
          'UPDATE local_outbox SET sent_at_utc = created_at_utc',
        );
      }
      // Version 4 replaces the plan rotation with the training schedule
      // (add-training-calendar D4). Rotation data is discarded without
      // migration; every other row stays untouched.
      if (from < 4) await discardWorkoutRotation();
      // Version 5 removes exercise categories (sync protocol 5). Category
      // rows and their pending changes are dropped; pending exercise
      // changes stay, without `categoryIds`. Entries already sent under
      // protocol 4 are marked, see [markSentBeforeProtocol5].
      if (from < 5) {
        await discardExerciseCategories();
        await markSentBeforeProtocol5();
      }
      // Version 6 adds the local GPS tracks of cardio sessions (#823); no
      // existing row changes.
      if (from < 6) await m.createTable(localCardioTracks);
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      await customStatement('PRAGMA journal_mode = WAL');
    },
  );

  /// Removes local rotation resources and their outbox, conflict, tombstone
  /// and auto-heal entries. Entries that waited for a removed mutation are
  /// released so they are sent normally.
  Future<void> discardWorkoutRotation() =>
      _discardAggregateType('workout-rotation', 'WorkoutRotation');

  /// Removes local exercise categories with their outbox, conflict,
  /// tombstone and auto-heal entries, releases entries that waited for a
  /// removed category mutation, and strips `categoryIds` from custom
  /// exercises in the outbox and in local resources. Every other row stays.
  Future<void> discardExerciseCategories() async {
    await _discardAggregateType('exercise-category', 'ExerciseCategory');

    const exerciseType = 'custom-exercise';
    final outbox = await (select(
      localOutbox,
    )..where((t) => t.aggregateType.equals(exerciseType))).get();
    for (final row in outbox) {
      final payload = jsonDecode(row.payloadJson);
      if (payload is! Map<String, dynamic>) continue;
      if (!_removeCategoryIds(payload['body'])) continue;
      await (update(localOutbox)
            ..where((t) => t.mutationId.equals(row.mutationId)))
          .write(LocalOutboxCompanion(payloadJson: Value(jsonEncode(payload))));
    }
    final resources = await (select(
      localResources,
    )..where((t) => t.aggregateType.equals(exerciseType))).get();
    for (final row in resources) {
      final envelope = jsonDecode(row.envelopeJson);
      if (envelope is! Map<String, dynamic>) continue;
      final changedWorking = _removeCategoryIds(envelope['workingCopy']);
      final changedServer = _removeCategoryIds(envelope['serverSnapshot']);
      if (!changedWorking && !changedServer) continue;
      await (update(localResources)..where(
            (t) =>
                t.aggregateType.equals(exerciseType) &
                t.aggregateId.equals(row.aggregateId),
          ))
          .write(
            LocalResourcesCompanion(envelopeJson: Value(jsonEncode(envelope))),
          );
    }
  }

  /// Removes all local rows of one aggregate type: outbox entries (releasing
  /// entries that waited for them), resources, conflicts, tombstones of the
  /// server [resourceType] and auto-heal guards.
  Future<void> _discardAggregateType(
    String aggregateType,
    String resourceType,
  ) async {
    final type = [aggregateType];
    await customStatement(
      'UPDATE local_outbox SET depends_on_mutation_id = NULL '
      'WHERE depends_on_mutation_id IN '
      '(SELECT mutation_id FROM local_outbox WHERE aggregate_type = ?)',
      type,
    );
    await customStatement(
      'DELETE FROM local_outbox WHERE aggregate_type = ?',
      type,
    );
    await customStatement(
      'DELETE FROM local_resources WHERE aggregate_type = ?',
      type,
    );
    await customStatement(
      'DELETE FROM local_conflicts WHERE aggregate_type = ?',
      type,
    );
    await customStatement(
      'DELETE FROM local_tombstones WHERE resource_type = ?',
      [resourceType],
    );
    await customStatement('DELETE FROM local_sync_metadata WHERE key LIKE ?', [
      'auto-heal:$aggregateType:%',
    ]);
  }

  /// Records [sentBeforeProtocol5Key] for every outbox entry that was
  /// already sent under protocol 4. Only these may count a 409
  /// `mutation_id_reused` as applied: the server hashes the protocol
  /// version, so their resend under protocol 5 differs although the server
  /// already applied them.
  Future<void> markSentBeforeProtocol5() => customStatement(
    'INSERT OR IGNORE INTO local_sync_metadata (key, value_json) '
    "SELECT ? || mutation_id, 'true' FROM local_outbox "
    'WHERE sent_at_utc IS NOT NULL',
    [sentBeforeProtocol5KeyPrefix],
  );

  /// Removes `categoryIds` from a decoded exercise; true if it was present.
  static bool _removeCategoryIds(Object? value) {
    if (value is! Map<String, dynamic>) return false;
    if (!value.containsKey('categoryIds')) return false;
    value.remove('categoryIds');
    return true;
  }
}
