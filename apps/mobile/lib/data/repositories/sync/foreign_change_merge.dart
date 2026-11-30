import 'dart:convert';

import 'package:drift/drift.dart';

import '../../models/local/local_aggregate.dart';
import '../../models/local/local_mutation.dart';
import '../../services/local/local_database.dart';
import 'local_conflict_recovery.dart' show userProfileAggregateType;
import 'local_sync_store.dart' show newUuidV4;
import 'three_way_merge.dart';
import 'user_profile_sync.dart';

/// Konfliktcode, unter dem eine vom Server abgelehnte Basis wartet; nur er
/// lässt sich durch einen Merge auflösen.
const _staleBaseVersion = 'stale_base_version';

/// Führt eine fremde Änderung (Assistent, Muskelkorrektur, anderes Gerät) mit
/// den wartenden Änderungen derselben Ressource zusammen ([threeWayMerge]).
///
/// Gelingt der Merge, ersetzt genau ein wartender Eintrag mit dem
/// zusammengeführten Stand und der gezogenen [version] als Basis alle
/// Outbox-Zeilen und `stale_base_version`-Konflikte der Ressource („ein
/// wartender Stand je Ressource“), und die zurückgegebene Hülle trägt den
/// neuen Serverstand. Entspricht der zusammengeführte Stand schon dem fremden
/// (beide Seiten haben dasselbe geändert), entfallen die wartenden Einträge
/// und die Ressource ist synchron. Läuft in der Transaktion des Pulls.
///
/// Gibt `null` zurück, wenn kein sicherer Merge möglich ist; dann bleibt das
/// bisherige Verhalten (sichtbarer Konflikt). Kein Merge, wenn:
/// - die Basis fehlt oder nicht die Basis des ersten wartenden Eintrags ist,
/// - ein Eintrag gesendet wird, schon bestätigt ist oder kein `update` ist
///   (Anlage, Löschung, Zusammenführen, Umsortieren),
/// - ein Eintrag oder Konflikt einen anderen Grund als `stale_base_version`
///   hat,
/// - der lokale Stand gelöscht ist oder beide Seiten sich widersprechen.
Future<LocalAggregateEnvelope<Object?>?> mergeForeignChange({
  required LocalDatabase database,
  required String accountId,
  required String aggregateType,
  required String aggregateId,
  required LocalAggregateEnvelope<Object?> local,
  required Object? snapshot,
  required int version,
}) async {
  if (!supportsThreeWayMerge(aggregateType)) return null;
  final base = local.serverSnapshot;
  final baseVersion = local.serverVersion;
  final working = local.workingCopy;
  if (base == null ||
      baseVersion == null ||
      version <= baseVersion ||
      working is! Map ||
      working['deletedAtUtc'] != null) {
    return null;
  }
  // Alle Zeilen, auch bestätigte: Deren Batch steht noch aus.
  final rows =
      await (database.select(database.localOutbox)
            ..where(
              (t) =>
                  t.accountId.equals(accountId) &
                  t.aggregateType.equals(aggregateType) &
                  t.aggregateId.equals(aggregateId),
            )
            ..orderBy([(t) => OrderingTerm.asc(t.sequence)]))
          .get();
  if (rows.isEmpty ||
      rows.first.baseVersion != baseVersion ||
      !rows.every(_mergeableRow)) {
    return null;
  }
  final conflicts =
      await (database.select(database.localConflicts)..where(
            (t) =>
                t.aggregateType.equals(aggregateType) &
                t.aggregateId.equals(aggregateId),
          ))
          .get();
  if (conflicts.any((conflict) => conflict.code != _staleBaseVersion)) {
    return null;
  }
  final merged = threeWayMerge(
    base: base,
    ours: working,
    theirs: snapshot,
    aggregateType: aggregateType,
  );
  if (merged == null) return null;

  final replaced = [for (final row in rows) row.mutationId];
  if (matchesForeignState(
        merged: merged,
        theirs: snapshot,
        aggregateType: aggregateType,
      ) &&
      !(aggregateType == userProfileAggregateType &&
          userProfileNeedsMarkers(rows, snapshot))) {
    // Beide Seiten haben dasselbe geändert (z. B. beide archiviert): Der
    // Serverstand enthält schon alles, es bleibt nichts zu senden.
    await _dropWaiting(
      database,
      accountId,
      aggregateType,
      aggregateId,
      replaced,
    );
    return serverEnvelope(
      aggregateId: local.aggregateId,
      snapshot: snapshot,
      version: version,
    );
  }

  final replacementId = newUuidV4();
  await (database.delete(database.localOutbox)..where(
        (t) => t.accountId.equals(accountId) & t.mutationId.isIn(replaced),
      ))
      .go();
  await (database.delete(database.localConflicts)..where(
        (t) =>
            t.aggregateType.equals(aggregateType) &
            t.aggregateId.equals(aggregateId),
      ))
      .go();
  // Spätere Einträge, die auf einen ersetzten warteten, warten auf den Ersatz.
  await (database.update(database.localOutbox)..where(
        (t) =>
            t.accountId.equals(accountId) &
            t.dependsOnMutationId.isIn(replaced),
      ))
      .write(LocalOutboxCompanion(dependsOnMutationId: Value(replacementId)));
  await database
      .into(database.localOutbox)
      .insert(
        LocalOutboxCompanion.insert(
          // Neue ID: Eine schon gesendete Mutation-ID behält ihren Body.
          mutationId: replacementId,
          accountId: accountId,
          aggregateType: aggregateType,
          aggregateId: aggregateId,
          // Sequenz und Zeit der ältesten Zeile halten die Sendereihenfolge
          // zwischen Ressourcen.
          sequence: rows.first.sequence,
          status: LocalMutationStatus.pending.name,
          createdAtUtc: rows.first.createdAtUtc,
          payloadJson: jsonEncode({
            'operation': LocalMutationOperation.update.name,
            'baseVersion': version,
            'body': aggregateType == userProfileAggregateType
                ? userProfileMergedBody(merged, rows)
                : merged,
          }),
          baseVersion: Value(version),
        ),
      );
  return LocalAggregateEnvelope(
    aggregateId: local.aggregateId,
    serverSnapshot: snapshot,
    workingCopy: merged,
    serverVersion: version,
    optimisticVersion: local.optimisticVersion + 1,
    syncState: LocalSyncState.pending,
  );
}

/// Verwirft die wartenden Einträge und Konflikte einer Ressource, deren Stand
/// der Server schon hat; spätere Einträge warten nicht mehr auf sie.
Future<void> _dropWaiting(
  LocalDatabase database,
  String accountId,
  String aggregateType,
  String aggregateId,
  List<String> replaced,
) async {
  await (database.delete(database.localOutbox)..where(
        (t) => t.accountId.equals(accountId) & t.mutationId.isIn(replaced),
      ))
      .go();
  await (database.delete(database.localConflicts)..where(
        (t) =>
            t.aggregateType.equals(aggregateType) &
            t.aggregateId.equals(aggregateId),
      ))
      .go();
  await (database.update(database.localOutbox)..where(
        (t) =>
            t.accountId.equals(accountId) &
            t.dependsOnMutationId.isIn(replaced),
      ))
      .write(const LocalOutboxCompanion(dependsOnMutationId: Value(null)));
}

/// Wartet als einfache Änderung oder als vom Server wegen veralteter Basis
/// abgelehnte Änderung. Übernahmen ins Profil (`fillMissingOnly`) zählen nie:
/// Der Merge machte aus ihnen eine überschreibende Speicherung.
bool _mergeableRow(LocalOutboxData row) {
  final payload = jsonDecode(row.payloadJson);
  if (payload is! Map ||
      payload['operation'] != LocalMutationOperation.update.name ||
      isUserProfileFillRow(row)) {
    return false;
  }
  if (row.status == LocalMutationStatus.pending.name) return true;
  return row.status == LocalMutationStatus.conflict.name &&
      row.lastErrorCode == _staleBaseVersion;
}
