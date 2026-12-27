import 'dart:convert';

import 'package:drift/drift.dart';

import '../../models/local/local_aggregate.dart';
import '../../models/local/local_mutation.dart';
import '../../services/local/local_database.dart';
import 'day_adoption.dart' show WaterOwnShare;
import 'local_conflict_recovery.dart'
    show
        fixedDayAggregateTypes,
        replacementMutations,
        trainingRestSettingsAggregateType,
        userProfileAggregateType,
        waterIntakeAggregateType;
import 'local_sync_store.dart' show newUuidV4;
import 'three_way_merge.dart';
import 'training_rest_settings_sync.dart';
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
/// neuen Serverstand. Ein archiviertes gespeichertes Lebensmittel mit
/// wartenden Änderungen bekommt zwei Einträge ([replacementMutations]). Entspricht der zusammengeführte Stand schon dem fremden
/// (beide Seiten haben dasselbe geändert), entfallen die wartenden Einträge
/// und die Ressource ist synchron. Läuft in der Transaktion des Pulls. Das
/// Profil und die Pausenvorgaben haben eigene Regeln
/// ([_mergeForeignProfileChange], [_mergeForeignRestSettingsChange]), ein hier
/// neu angelegter Wassertag die der Tagesübernahme ([WaterOwnShare]). Sein
/// Eintrag wartet auch bei gleichem Stand weiter: Im selben Pull kann ein
/// weiterer fremder Stand folgen, gegen den die eigene Menge noch gilt.
///
/// Gibt `null` zurück, wenn kein sicherer Merge möglich ist; dann bleibt das
/// bisherige Verhalten (sichtbarer Konflikt). Kein Merge, wenn:
/// - die Basis fehlt (außer bei neuen Tagen aus [fixedDayAggregateTypes],
///   [_isNewFixedDay]) oder nicht die Basis des ersten wartenden Eintrags ist,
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
  if (aggregateType == userProfileAggregateType) {
    return _mergeForeignProfileChange(
      database: database,
      accountId: accountId,
      aggregateId: aggregateId,
      local: local,
      snapshot: snapshot,
      version: version,
    );
  }
  if (aggregateType == trainingRestSettingsAggregateType) {
    return _mergeForeignRestSettingsChange(
      database: database,
      accountId: accountId,
      aggregateId: aggregateId,
      local: local,
      snapshot: snapshot,
      version: version,
    );
  }
  if (!supportsThreeWayMerge(aggregateType)) return null;
  final working = local.workingCopy;
  final newFixedDay = _isNewFixedDay(aggregateType, local);
  final base = newFixedDay
      ? {'localDate': (working! as Map)['localDate']}
      : local.serverSnapshot;
  final baseVersion = newFixedDay ? 0 : local.serverVersion;
  if (base == null ||
      baseVersion == null ||
      version <= baseVersion ||
      working is! Map ||
      working['deletedAtUtc'] != null) {
    return null;
  }
  final rows = await _resourceRows(
    database,
    accountId,
    aggregateType,
    aggregateId,
  );
  if (rows.isEmpty ||
      (rows.first.baseVersion ?? 0) != baseVersion ||
      !rows.every(newFixedDay ? _mergeableSingletonEdit : _mergeableRow) ||
      await _hasOtherConflicts(database, aggregateType, aggregateId)) {
    return null;
  }
  final waterShare = _newWaterShare(aggregateType, local);
  final merged = _mergedState(
    waterShare,
    base: base,
    ours: working,
    theirs: snapshot,
    aggregateType: aggregateType,
  );
  if (merged == null) return null;

  if (waterShare == null &&
      matchesForeignState(
        merged: merged,
        theirs: snapshot,
        aggregateType: aggregateType,
      )) {
    // Beide Seiten haben dasselbe geändert (z. B. beide archiviert): Der
    // Serverstand enthält schon alles, es bleibt nichts zu senden.
    await _dropWaiting(database, accountId, aggregateType, aggregateId, rows);
    return serverEnvelope(
      aggregateId: local.aggregateId,
      snapshot: snapshot,
      version: version,
    );
  }

  await _replaceWaiting(
    database,
    accountId: accountId,
    aggregateType: aggregateType,
    aggregateId: aggregateId,
    rows: rows,
    version: version,
    body: merged,
  );
  return LocalAggregateEnvelope(
    aggregateId: local.aggregateId,
    serverSnapshot: snapshot,
    workingCopy: {...merged, ...?waterShare?.entryFor(version)},
    serverVersion: version,
    optimisticVersion: local.optimisticVersion + 1,
    syncState: LocalSyncState.pending,
  );
}

/// Merge für das Profil. Nur die normalen Änderungen werden zusammengeführt
/// und durch einen Eintrag auf der gezogenen [version] ersetzt; Übernahmen
/// (`fillMissingOnly`) warten unverändert weiter, weil der Server sie
/// unabhängig von der Basis auf seinem aktuellen Stand füllt, und zählen
/// nicht als eigene Änderung. Hat das Gerät das Profil nie gezogen, ist die
/// Basis das leere Profil in Version 0, auch für die Anlage: Der Server legt
/// das Profil unter der festen ID an und setzt nur die genannten Felder. Ein
/// Konflikt bleibt nur, wenn beide Seiten dasselbe Feld verschieden ändern.
Future<LocalAggregateEnvelope<Object?>?> _mergeForeignProfileChange({
  required LocalDatabase database,
  required String accountId,
  required String aggregateId,
  required LocalAggregateEnvelope<Object?> local,
  required Object? snapshot,
  required int version,
}) async {
  const type = userProfileAggregateType;
  final base = _baseOrEmpty(local, emptyUserProfileSnapshot);
  final baseVersion = local.serverVersion ?? 0;
  final working = local.workingCopy;
  if (base == null ||
      working is! Map<String, dynamic> ||
      snapshot is! Map<String, dynamic> ||
      version <= baseVersion) {
    return null;
  }
  final rows = await _resourceRows(database, accountId, type, aggregateId);
  final fills = rows.where(isUserProfileFillRow).toList();
  final edits = rows.where((row) => !isUserProfileFillRow(row)).toList();
  if (!_profileRowsMergeable(edits, fills, baseVersion) ||
      await _hasOtherConflicts(database, type, aggregateId)) {
    return null;
  }
  final merged = threeWayMerge(
    base: base,
    ours: userProfileOwnEdits(base: base, working: working, edits: edits),
    theirs: snapshot,
    aggregateType: type,
  );
  if (merged == null) return null;

  final foreignHasAll =
      matchesForeignState(
        merged: merged,
        theirs: snapshot,
        aggregateType: type,
      ) &&
      !userProfileNeedsMarkers(edits, snapshot);
  if (foreignHasAll) {
    await _dropWaiting(database, accountId, type, aggregateId, edits);
    if (fills.isEmpty) {
      return serverEnvelope(
        aggregateId: local.aggregateId,
        snapshot: snapshot,
        version: version,
      );
    }
  } else {
    await _replaceWaiting(
      database,
      accountId: accountId,
      aggregateType: type,
      aggregateId: aggregateId,
      rows: edits,
      version: version,
      body: userProfileMergedBody(merged, edits),
    );
  }
  return rebaseUserProfileFills(
    local: local,
    snapshot: snapshot,
    version: version,
    pending: fills,
    state: foreignHasAll ? null : merged,
  );
}

/// Merge für die Pausenvorgaben. Die eigene Seite sind nur die Felder, die
/// wartende Änderungen nennen; der Ersatz-Eintrag nennt genau diese Felder mit
/// ihren zusammengeführten Werten. Hat das Gerät die Ressource nie gezogen,
/// ist die Basis der Standardstand in Version 0, auch für die Anlage. Ein
/// Konflikt bleibt nur, wenn beide Seiten dasselbe Feld verschieden ändern.
Future<LocalAggregateEnvelope<Object?>?> _mergeForeignRestSettingsChange({
  required LocalDatabase database,
  required String accountId,
  required String aggregateId,
  required LocalAggregateEnvelope<Object?> local,
  required Object? snapshot,
  required int version,
}) async {
  const type = trainingRestSettingsAggregateType;
  final base = _baseOrEmpty(local, emptyTrainingRestSettingsSnapshot);
  final baseVersion = local.serverVersion ?? 0;
  final working = local.workingCopy;
  if (base == null ||
      working is! Map<String, dynamic> ||
      snapshot is! Map<String, dynamic> ||
      version <= baseVersion) {
    return null;
  }
  final rows = await _resourceRows(database, accountId, type, aggregateId);
  if (rows.isEmpty ||
      (rows.first.baseVersion ?? 0) != baseVersion ||
      !rows.every(_mergeableSingletonEdit) ||
      await _hasOtherConflicts(database, type, aggregateId)) {
    return null;
  }
  final merged = threeWayMerge(
    base: base,
    ours: trainingRestSettingsOwnEdits(
      base: base,
      working: working,
      edits: rows,
    ),
    theirs: snapshot,
    aggregateType: type,
  );
  if (merged == null) return null;
  if (matchesForeignState(
    merged: merged,
    theirs: snapshot,
    aggregateType: type,
  )) {
    // Der fremde Stand enthält schon alle eigenen Werte: nichts zu senden.
    await _dropWaiting(database, accountId, type, aggregateId, rows);
    return serverEnvelope(
      aggregateId: local.aggregateId,
      snapshot: snapshot,
      version: version,
    );
  }
  await _replaceWaiting(
    database,
    accountId: accountId,
    aggregateType: type,
    aggregateId: aggregateId,
    rows: rows,
    version: version,
    body: trainingRestSettingsMergedBody(merged, rows),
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

/// Eigener Anteil an einem hier neu angelegten Wassertag; er entscheidet, ob
/// addiert wird. `null` bei anderen Ressourcen und Tagen mit bestätigter
/// Basis, dann gilt [threeWayMerge].
WaterOwnShare? _newWaterShare(
  String aggregateType,
  LocalAggregateEnvelope<Object?> local,
) => aggregateType == waterIntakeAggregateType ? WaterOwnShare.of(local) : null;

/// Zusammengeführter Stand: mit [share] eigener Anteil am Wassertag über dem
/// fremden Stand, sonst [threeWayMerge].
Map<String, Object?>? _mergedState(
  WaterOwnShare? share, {
  required Object? base,
  required Object? ours,
  required Object? theirs,
  required String aggregateType,
}) {
  if (share == null) {
    return threeWayMerge(
      base: base,
      ours: ours,
      theirs: theirs,
      aggregateType: aggregateType,
    );
  }
  return theirs is Map<String, dynamic> && ours is Map<String, dynamic>
      ? share.mergedInto(theirs, ours)
      : null;
}

/// Hier angelegter, nie gezogener Tag mit fester ID. Jedes Gerät bildet
/// dieselbe ID je Tag; legt ein anderes den Tag zuerst an, ist die Basis der
/// leere Tag in Version 0, und die Werte beider Geräte ergänzen sich.
bool _isNewFixedDay(
  String aggregateType,
  LocalAggregateEnvelope<Object?> local,
) =>
    fixedDayAggregateTypes.contains(aggregateType) &&
    local.serverSnapshot == null &&
    local.serverVersion == null &&
    local.workingCopy is Map;

/// Gezogener Stand einer Ressource mit fester ID; ohne gezogenen Stand
/// [empty], der Stand in Version 0.
Map<String, dynamic>? _baseOrEmpty(
  LocalAggregateEnvelope<Object?> local,
  Map<String, dynamic> empty,
) {
  final base = local.serverSnapshot;
  if (base is Map<String, dynamic>) return base;
  return base == null && local.serverVersion == null ? empty : null;
}

/// Mindestens eine normale Änderung, die erste auf der gezogenen Basis, alle
/// unversendet oder wegen veralteter Basis abgelehnt; keine Übernahme im
/// Konflikt. Gesendete oder bestätigte Übernahmen dürfen warten, ihr Batch
/// kommt im selben Pull nach.
bool _profileRowsMergeable(
  List<LocalOutboxData> edits,
  List<LocalOutboxData> fills,
  int baseVersion,
) =>
    edits.isNotEmpty &&
    (edits.first.baseVersion ?? 0) == baseVersion &&
    edits.every(_mergeableSingletonEdit) &&
    fills.every((row) => row.status != LocalMutationStatus.conflict.name);

/// Alle Outbox-Zeilen der Ressource, auch bestätigte: Deren Batch steht noch
/// aus.
Future<List<LocalOutboxData>> _resourceRows(
  LocalDatabase database,
  String accountId,
  String aggregateType,
  String aggregateId,
) =>
    (database.select(database.localOutbox)
          ..where(
            (t) =>
                t.accountId.equals(accountId) &
                t.aggregateType.equals(aggregateType) &
                t.aggregateId.equals(aggregateId),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.sequence)]))
        .get();

/// True, wenn ein Konflikt der Ressource einen anderen Grund als eine
/// veraltete Basis hat.
Future<bool> _hasOtherConflicts(
  LocalDatabase database,
  String aggregateType,
  String aggregateId,
) async {
  final conflicts =
      await (database.select(database.localConflicts)..where(
            (t) =>
                t.aggregateType.equals(aggregateType) &
                t.aggregateId.equals(aggregateId),
          ))
          .get();
  return conflicts.any((conflict) => conflict.code != _staleBaseVersion);
}

/// Ersetzt die wartenden Einträge [rows] durch einen Eintrag mit [body] auf
/// der Basis [version] (zwei nach [replacementMutations]) und räumt die
/// Konflikte der Ressource ab.
Future<void> _replaceWaiting(
  LocalDatabase database, {
  required String accountId,
  required String aggregateType,
  required String aggregateId,
  required List<LocalOutboxData> rows,
  required int version,
  required Object? body,
}) async {
  final replaced = [for (final row in rows) row.mutationId];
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
  final mutations = replacementMutations(
    aggregateType,
    LocalMutationOperation.update,
    body,
    rows,
  );
  for (final (index, (operation, payload)) in mutations.indexed) {
    await database
        .into(database.localOutbox)
        .insert(
          LocalOutboxCompanion.insert(
            // Neue ID: Eine schon gesendete Mutation-ID behält ihren Body.
            mutationId: index == 0 ? replacementId : newUuidV4(),
            accountId: accountId,
            aggregateType: aggregateType,
            aggregateId: aggregateId,
            // Sequenz und Zeit der ältesten ersetzten Zeile halten die
            // Sendereihenfolge zwischen Ressourcen.
            sequence: rows.first.sequence + index,
            status: LocalMutationStatus.pending.name,
            createdAtUtc: rows.first.createdAtUtc,
            payloadJson: jsonEncode({
              'operation': operation.name,
              'baseVersion': version,
              'body': payload,
            }),
            baseVersion: Value(version),
          ),
        );
  }
}

/// Verwirft die wartenden Einträge [rows] und die Konflikte einer Ressource,
/// deren Stand der Server schon hat; spätere Einträge warten nicht mehr auf
/// sie.
Future<void> _dropWaiting(
  LocalDatabase database,
  String accountId,
  String aggregateType,
  String aggregateId,
  List<LocalOutboxData> rows,
) async {
  final replaced = [for (final row in rows) row.mutationId];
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
/// abgelehnte Änderung.
bool _mergeableRow(LocalOutboxData row) =>
    _operationOf(row) == LocalMutationOperation.update.name &&
    _waitsUnsent(row);

/// Wie [_mergeableRow], bei Ressourcen mit fester ID (Profil,
/// Pausenvorgaben, [fixedDayAggregateTypes]) zählt auch die Anlage: Sie gilt als
/// Änderung auf Version 0.
bool _mergeableSingletonEdit(LocalOutboxData row) {
  final operation = _operationOf(row);
  return (operation == LocalMutationOperation.create.name ||
          operation == LocalMutationOperation.update.name) &&
      _waitsUnsent(row);
}

/// Unversendet oder vom Server wegen veralteter Basis abgelehnt.
bool _waitsUnsent(LocalOutboxData row) {
  if (row.status == LocalMutationStatus.pending.name) return true;
  return row.status == LocalMutationStatus.conflict.name &&
      row.lastErrorCode == _staleBaseVersion;
}

String? _operationOf(LocalOutboxData row) {
  final payload = jsonDecode(row.payloadJson);
  final operation = payload is Map ? payload['operation'] : null;
  return operation is String ? operation : null;
}
