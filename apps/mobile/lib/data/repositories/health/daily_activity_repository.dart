import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../../../domain/models/health/daily_activity.dart';
import '../../models/local/local_aggregate.dart';
import '../../models/local/local_mutation.dart';
import '../nutrition/day_row_selection.dart';
import '../sync/local_conflict_recovery.dart' show dailyActivityAggregateType;
import '../sync/local_sync_store.dart';

export '../sync/local_conflict_recovery.dart' show dailyActivityAggregateType;

/// Namensraum der Tages-IDs (UUID v8, SHA-256). Eigener Wert, damit eine
/// Aktivitäts-ID nie einer Wasser-ID desselben Tages gleicht; fest, damit
/// jedes Gerät dieselbe ID für denselben Nutzer und Tag bildet.
const _dailyActivityNamespace = '20274ab2-554b-42b1-ac0e-afc2d51f7481';

/// Wie oft ein Speichern neu liest, wenn ein Pull oder eine Bestätigung den
/// Tag zwischen Lesen und Schreiben ändert.
const _maxCommitAttempts = 3;

/// Schritte und aktive Energie je lokalem Tag aus Apple Health über die
/// kontogebundene Outbox (Sync-Ressource `DailyActivityDay`).
///
/// Jede Änderung sendet die Werte des ganzen Tages. Die ID ist je Nutzer und
/// Tag fest (wie beim Wasser), Änderungen laufen nacheinander, und der Commit
/// prüft, dass der gelesene Stand noch gilt.
class DailyActivityRepository {
  DailyActivityRepository({
    required this.store,
    required this.ids,
    required this.clock,
  });

  final LocalSyncStore store;
  final String Function() ids;
  final DateTime Function() clock;

  Future<void> _queue = Future.value();

  /// Feste ID der Tagesaktivität von [localDate] für dieses Konto.
  String dayIdFor(String localDate) =>
      dailyActivityDayId(store.accountId, localDate);

  /// Gespeicherter Tag; null ohne Zeile oder bei unlesbarem Stand.
  Future<DailyActivityDay?> read(String localDate) async =>
      _parse((await _readRow(localDate))?.workingCopy);

  /// Alle lesbaren Tage, je Datum einer (bestätigte Zeilen zuerst).
  Future<List<DailyActivityDay>> readAll() async => [
    for (final row in onePerLocalDate(
      await store.readAggregates(dailyActivityAggregateType),
    ))
      ?_parse(row.workingCopy),
  ];

  /// Speichert [incoming], wenn er vom gespeicherten Tag abweicht, und gibt
  /// zurück, ob gespeichert wurde.
  ///
  /// Ein null-Wert heißt „Apple Health hat nichts geliefert“ und überschreibt
  /// keinen gespeicherten Wert: Ein entzogenes Leserecht liefert leere Tage
  /// und darf synchronisierte Werte nicht löschen. Ein Tag ohne Werte wird nie
  /// neu angelegt.
  Future<bool> save(DailyActivityDay incoming) =>
      _serialized(() => _save(incoming));

  Future<bool> _save(DailyActivityDay incoming) async {
    for (var attempt = 1; ; attempt++) {
      final existing = await _readRow(incoming.localDate);
      final stored = _parse(existing?.workingCopy);
      final merged = DailyActivityDay(
        localDate: incoming.localDate,
        steps: incoming.steps ?? stored?.steps,
        activeEnergyKcal: incoming.activeEnergyKcal ?? stored?.activeEnergyKcal,
      );
      if (existing == null && merged.isEmpty) return false;
      if (existing != null && merged == stored) return false;
      try {
        await _commit(
          existing?.aggregateId ?? dayIdFor(incoming.localDate),
          merged,
          existing,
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
        await store.readAggregates(dailyActivityAggregateType),
        localDate,
        preferred: (row) => row.aggregateId == dayIdFor(localDate),
      );

  Future<void> _commit(
    String id,
    DailyActivityDay day,
    LocalAggregateEnvelope<Object?>? existing,
  ) {
    final now = clock().toUtc();
    final previous = existing?.workingCopy;
    final working = <String, Object?>{
      ...day.toJson(),
      'createdAtUtc':
          (previous is Map ? previous['createdAtUtc'] : null) ??
          now.toIso8601String(),
      'updatedAtUtc': now.toIso8601String(),
    };
    return store.commitMutation(
      MutationDraft(
        mutationId: ids(),
        aggregateType: dailyActivityAggregateType,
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
            aggregateType: dailyActivityAggregateType,
            aggregateId: id,
            optimisticVersion: existing?.optimisticVersion,
            serverVersion: existing?.serverVersion,
          ),
          if (existing == null)
            LocalUniqueFieldExpectation(
              aggregateType: dailyActivityAggregateType,
              aggregateId: id,
              field: 'localDate',
              value: day.localDate,
            ),
        ],
        createdAtUtc: now,
      ),
    );
  }

  Future<T> _serialized<T>(Future<T> Function() action) {
    final result = _queue.then((_) => action());
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  static DailyActivityDay? _parse(Object? workingCopy) {
    if (workingCopy is! Map) return null;
    try {
      return DailyActivityDay.fromJson(workingCopy.cast<String, dynamic>());
    } on Object {
      return null;
    }
  }
}

/// Namensbasierte UUID v8 (RFC 9562) aus Konto und Tag mit eigenem
/// Namensraum, gebildet wie `waterIntakeDayId`.
String dailyActivityDayId(String accountId, String localDate) {
  final namespace = _uuidBytes(_dailyActivityNamespace);
  final name = utf8.encode('${accountId.toLowerCase()}:$localDate');
  final hash = sha256.convert([...namespace, ...name]).bytes.sublist(0, 16);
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
