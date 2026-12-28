import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:meta/meta.dart';

import '../../models/local/local_aggregate.dart';
import '../../models/local/local_mutation.dart';
import 'day_row_selection.dart';
import 'local_sync_store.dart';

/// Wie oft ein Speichern neu liest, wenn ein Pull oder eine Bestätigung den
/// Tag zwischen Lesen und Schreiben ändert.
const _maxCommitAttempts = 3;

/// Werte je lokalem Tag über die kontogebundene Outbox.
///
/// Jede Änderung sendet die Werte des ganzen Tages. Die ID ist je Nutzer und
/// Tag fest (wie beim Wasser), Änderungen laufen nacheinander, und der Commit
/// prüft, dass der gelesene Stand noch gilt.
abstract class FixedDayRepository<T extends Object> {
  FixedDayRepository({
    required this.store,
    required this.ids,
    required this.clock,
  });

  final LocalSyncStore store;
  final String Function() ids;
  final DateTime Function() clock;

  /// Lokaler Typ der Sync-Ressource.
  String get aggregateType;

  /// Fester Namensraum der Tages-IDs (UUID), eigener Wert je Ressource.
  String get idNamespace;

  T fromJson(Map<String, dynamic> json);
  Map<String, Object?> toJson(T day);
  String localDateOf(T day);
  bool isEmpty(T day);

  Future<void> _queue = Future.value();

  /// Feste ID des Tages [localDate] für dieses Konto.
  String dayIdFor(String localDate) =>
      fixedDayId(idNamespace, store.accountId, localDate);

  /// Gespeicherter Tag; null ohne Zeile oder bei unlesbarem Stand.
  Future<T?> read(String localDate) async =>
      _parse((await _readRow(localDate))?.workingCopy);

  /// Alle lesbaren Tage, je Datum einer (bestätigte Zeilen zuerst).
  Future<List<T>> readAll() async => [
    for (final row in onePerLocalDate(
      await store.readAggregates(aggregateType),
    ))
      ?_parse(row.workingCopy),
  ];

  /// Speichert, was [change] aus dem gespeicherten Tag macht (null ohne Tag),
  /// und gibt zurück, ob sich etwas geändert hat. Ein Tag ohne Werte wird nie
  /// neu angelegt.
  ///
  /// [localMetadataWrites] stehen im selben Commit wie der Tag, also nur, wenn
  /// sich etwas geändert hat. [mutationGuard] bricht den Commit mit einem
  /// Fehler ab, wenn er nicht mehr gilt.
  Future<bool> update(
    String localDate,
    T Function(T? stored) change, {
    Map<String, Object?> localMetadataWrites = const {},
    bool Function()? mutationGuard,
  }) => serialized(
    () => updateInQueue(
      localDate,
      change,
      localMetadataWrites: localMetadataWrites,
      mutationGuard: mutationGuard,
    ),
  );

  /// Wie [update], für Unterklassen, die schon in [serialized] laufen.
  @protected
  Future<bool> updateInQueue(
    String localDate,
    T Function(T? stored) change, {
    Map<String, Object?> localMetadataWrites = const {},
    bool Function()? mutationGuard,
  }) async {
    for (var attempt = 1; ; attempt++) {
      final existing = await _readRow(localDate);
      final stored = _parse(existing?.workingCopy);
      final changed = change(stored);
      if (existing == null && isEmpty(changed)) return false;
      if (existing != null && changed == stored) return false;
      try {
        await _commit(
          existing?.aggregateId ?? dayIdFor(localDate),
          changed,
          existing,
          localMetadataWrites: localMetadataWrites,
          mutationGuard: mutationGuard,
        );
        return true;
      } on LocalResourceChangedException {
        // Ein Pull oder eine Bestätigung kam dazwischen: neu lesen.
        if (attempt >= _maxCommitAttempts) rethrow;
      }
    }
  }

  /// Zeile von [localDate]; eine vom Server bestätigte Zeile geht vor (siehe
  /// Wasser), sonst die Zeile mit fester ID.
  Future<LocalAggregateEnvelope<Object?>?> _readRow(String localDate) async =>
      pickDayRow(
        await store.readAggregates(aggregateType),
        localDate,
        preferred: (row) => row.aggregateId == dayIdFor(localDate),
      );

  Future<void> _commit(
    String id,
    T day,
    LocalAggregateEnvelope<Object?>? existing, {
    required Map<String, Object?> localMetadataWrites,
    required bool Function()? mutationGuard,
  }) {
    final now = clock().toUtc();
    final previous = existing?.workingCopy;
    final working = <String, Object?>{
      ...toJson(day),
      'createdAtUtc':
          (previous is Map ? previous['createdAtUtc'] : null) ??
          now.toIso8601String(),
      'updatedAtUtc': now.toIso8601String(),
    };
    return store.commitMutation(
      MutationDraft(
        mutationId: ids(),
        aggregateType: aggregateType,
        aggregateId: id,
        operation: existing == null
            ? LocalMutationOperation.create
            : LocalMutationOperation.update,
        baseVersion: existing?.serverVersion,
        body: working,
        envelope: existing == null
            ? localEnvelope(aggregateId: id, workingCopy: working)
            : LocalAggregateEnvelope(
                aggregateId: existing.aggregateId,
                serverSnapshot: existing.serverSnapshot,
                workingCopy: working,
                serverVersion: existing.serverVersion,
                optimisticVersion: existing.optimisticVersion + 1,
                syncState: LocalSyncState.pending,
              ),
        resourceExpectations: [
          LocalResourceExpectation(
            aggregateType: aggregateType,
            aggregateId: id,
            optimisticVersion: existing?.optimisticVersion,
            serverVersion: existing?.serverVersion,
          ),
          if (existing == null)
            LocalUniqueFieldExpectation(
              aggregateType: aggregateType,
              aggregateId: id,
              field: 'localDate',
              value: localDateOf(day),
            ),
        ],
        localMetadataWrites: localMetadataWrites,
        mutationGuard: mutationGuard,
        createdAtUtc: now,
      ),
    );
  }

  /// Führt [action] nach allen vorher eingereihten Änderungen aus.
  @protected
  Future<R> serialized<R>(Future<R> Function() action) {
    final result = _queue.then((_) => action());
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  T? _parse(Object? workingCopy) {
    if (workingCopy is! Map) return null;
    try {
      return fromJson(workingCopy.cast<String, dynamic>());
    } on Object {
      return null;
    }
  }
}

/// Namensbasierte UUID v8 (RFC 9562, SHA-256) aus Konto und Tag, gebildet wie
/// `waterIntakeDayId`. [namespace] ist je Ressource ein eigener fester Wert,
/// damit jedes Gerät dieselbe ID bildet und sich Ressourcen nie gleichen.
String fixedDayId(String namespace, String accountId, String localDate) {
  final prefix = _uuidBytes(namespace);
  final name = utf8.encode('${accountId.toLowerCase()}:$localDate');
  final hash = sha256.convert([...prefix, ...name]).bytes.sublist(0, 16);
  hash[6] = (hash[6] & 0x0f) | 0x80;
  hash[8] = (hash[8] & 0x3f) | 0x80;
  final hex = hash.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

List<int> _uuidBytes(String uuid) {
  final hex = uuid.replaceAll('-', '');
  return [
    for (var i = 0; i < hex.length; i += 2)
      int.parse(hex.substring(i, i + 2), radix: 16),
  ];
}
