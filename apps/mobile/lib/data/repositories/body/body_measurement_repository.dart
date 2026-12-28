import '../../../domain/models/body/body_measurement.dart';
import '../sync/fixed_day_repository.dart';
import '../sync/local_conflict_recovery.dart' show bodyMeasurementAggregateType;
import '../sync/local_sync_store.dart' show healthWaistImportLedgerKey;
import 'waist_import_ledger.dart';

const _bodyMeasurementNamespace = '4b0c7e1a-6d2f-4f0e-9a35-1c8e5d7b2f64';

/// Körpermaße je lokalem Tag (Sync-Ressource `BodyMeasurementDay`, #1191),
/// unabhängig vom Check-in.
class BodyMeasurementRepository extends FixedDayRepository<BodyMeasurementDay> {
  BodyMeasurementRepository({
    required super.store,
    required super.ids,
    required super.clock,
  });

  @override
  String get aggregateType => bodyMeasurementAggregateType;

  @override
  String get idNamespace => _bodyMeasurementNamespace;

  @override
  BodyMeasurementDay fromJson(Map<String, dynamic> json) =>
      BodyMeasurementDay.fromJson(json);

  @override
  Map<String, Object?> toJson(BodyMeasurementDay day) => day.toJson();

  @override
  String localDateOf(BodyMeasurementDay day) => day.localDate;

  @override
  bool isEmpty(BodyMeasurementDay day) => day.isEmpty;

  /// Setzt nur die genannten Maße auf den aktuellen Stand des Tages; null
  /// leert ein Maß. Alle geleert heißt: Messung gelöscht.
  Future<bool> change(String localDate, Map<BodyMeasure, double?> changes) =>
      update(
        localDate,
        (stored) => (stored ?? BodyMeasurementDay(localDate: localDate))
            .changed(changes),
      );

  /// Automatische Übernahme der Taille aus Apple Health (`HealthWaistSync`,
  /// #1217). Eine eingetragene Taille bleibt; ersetzt wird nur eine, die
  /// selbst aus Apple Health stammt, und nur durch eine neue Messung. Neu ist,
  /// was das Ledger des Kontos für den Tag noch nicht kennt: Eine geleerte
  /// Taille kommt deshalb nicht aus denselben Messungen zurück. Die übrigen
  /// Maße des Tages bleiben.
  ///
  /// Läuft als ein Durchgang der Warteschlange. [sessionGuard] beendet ihn vor
  /// jedem Tag und schützt jeden Commit; ein Fehler betrifft nur seinen Tag.
  /// Liefert die Zahl geänderter Tage.
  Future<int> autoImportWaist(
    List<HealthWaistCandidate> days, {
    required bool Function() sessionGuard,
  }) => serialized(() async {
    final stored = {for (final day in await readAll()) day.localDate: day};
    final saved = WaistImportLedger.parse(
      await store.readSyncMetadata(healthWaistImportLedgerKey),
    );
    var ledger = saved;
    // Stand des Ledgers in der Datenbank; jeder übernommene Tag schreibt es.
    var persisted = saved;
    var changed = 0;
    for (final day in days) {
      if (!sessionGuard()) return changed;
      final waistCm = stored[day.localDate]?[BodyMeasure.waist];
      final nextCm = ledger.replacementFor(day, waistCm);
      if (nextCm == null) {
        ledger = ledger.noted(day, waistCm);
      } else if (await _importWaist(day, nextCm, ledger, sessionGuard)) {
        persisted = ledger = ledger.noted(day, nextCm);
        changed++;
      }
    }
    if (!identical(ledger, persisted) && sessionGuard()) {
      await store.writeSyncMetadata(
        healthWaistImportLedgerKey,
        ledger.toJson(),
      );
    }
    return changed;
  });

  /// Schreibt die Taille [nextCm] von [day] samt Ledger in einem Commit. Die Regel gilt
  /// am dann gespeicherten Stand; ein Pull kann ihn seit dem Lesen geändert
  /// haben. Ein Fehler betrifft nur diesen Tag; der nächste Lauf versucht ihn
  /// erneut.
  Future<bool> _importWaist(
    HealthWaistCandidate day,
    double nextCm,
    WaistImportLedger ledger,
    bool Function() sessionGuard,
  ) async {
    try {
      return await updateInQueue(
        day.localDate,
        (stored) {
          final current =
              stored ?? BodyMeasurementDay(localDate: day.localDate);
          final waistCm = ledger.replacementFor(
            day,
            current[BodyMeasure.waist],
          );
          return waistCm == nextCm
              ? current.changed({BodyMeasure.waist: nextCm})
              : current;
        },
        localMetadataWrites: {
          healthWaistImportLedgerKey: ledger.noted(day, nextCm).toJson(),
        },
        mutationGuard: sessionGuard,
      );
    } on Object {
      return false;
    }
  }
}

/// Feste ID der Messung von [localDate] für [accountId].
String bodyMeasurementDayId(String accountId, String localDate) =>
    fixedDayId(_bodyMeasurementNamespace, accountId, localDate);
