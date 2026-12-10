import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../../domain/models/cardio/cardio_session.dart';
import '../../models/local/local_aggregate.dart';
import '../../services/local/local_database.dart';
import '../../services/platform/platform_ports.dart';
import '../cardio/cardio_repository.dart';
import '../sync/local_sync_store.dart';
import 'cardio_health_exporter.dart';
import 'health_export_ledger.dart';
import 'health_review_coordinator.dart';

/// Schalter „Trainings automatisch sichern“ (Mehr → Apple Health).
abstract interface class HealthWorkoutAutoExportSetting {
  Future<bool> isEnabled();
  Future<void> setEnabled(bool enabled);
}

/// Schalter in den Installations-Metadaten: je Installation, nicht je Konto,
/// weil HealthKit-Rechte zur App gehören. Ohne Eintrag ist er an.
class InstallationHealthWorkoutAutoExportSetting
    implements HealthWorkoutAutoExportSetting {
  InstallationHealthWorkoutAutoExportSetting(this.database);

  static const key = 'health-workout-auto-export';

  final LocalDatabase database;

  @override
  Future<bool> isEnabled() async {
    final row = await (database.select(
      database.installationMetadata,
    )..where((table) => table.key.equals(key))).getSingleOrNull();
    return row?.value != 'false';
  }

  @override
  Future<void> setEnabled(bool enabled) => database
      .into(database.installationMetadata)
      .insertOnConflictUpdate(
        InstallationMetadataCompanion.insert(
          key: key,
          value: enabled ? 'true' : 'false',
        ),
      );
}

/// Sichert eigene abgeschlossene Krafttrainings und Cardio-Einheiten
/// automatisch in Apple Health und zieht Änderungen und Löschungen nach.
///
/// Ein Abgleichslauf vergleicht Aggregate und Export-Ledger: Krafttraining
/// geht nach Serverbestätigung und mit jeder höheren Server-Version hinaus,
/// Cardio nach dem Speichern und bei geänderten Inhalten. Beides nur, wenn die
/// Einheit in den letzten [lookbackDays] Tagen endete. Eine gelöschte, früher
/// exportierte Einheit wird in Apple Health gelöscht: als gelöschtes Aggregat,
/// mit Sync-Tombstone oder als nie serverbestätigter Export, der lokal ganz
/// verschwand. Ein sonst fehlendes Aggregat löscht nichts. Aus Apple Health
/// importierte Cardio-Einheiten gehen nie hinaus.
///
/// Automatische Läufe fragen nie nach Berechtigungen und tun ohne
/// Schreibrecht oder mit ausgeschaltetem Schalter nichts. Nur
/// [afterUserFinished] stellt die gemeinsame Health-Anfrage, solange sie noch
/// etwas fragen würde.
class HealthWorkoutAutoExporter {
  HealthWorkoutAutoExporter({
    required this.platform,
    required this.store,
    required this.workouts,
    required this.cardio,
    required this.setting,
    this.cardioChanges,
    DateTime Function()? clock,
    bool Function()? isActive,
  }) : _clock = clock ?? DateTime.now,
       _isActive = isActive ?? _always;

  /// Wie der Aktivitätsimport: ältere Einheiten zieht der Abgleich nicht nach.
  static const lookbackDays = 35;

  static const _workoutAggregateType = 'workout';

  /// Ressourcentypen im Sync (Tombstones), passend zu den Aggregattypen.
  static const _workoutResourceType = 'Workout';
  static const _cardioResourceType = 'CardioSession';

  final HealthWorkoutSyncPlatform platform;
  final LocalSyncStore store;
  final HealthReviewCoordinator workouts;
  final CardioHealthExporter cardio;
  final HealthWorkoutAutoExportSetting setting;

  /// Lokale Cardio-Änderungen (Speichern, Bearbeiten, Löschen); jede startet
  /// nach [activate] einen Abgleich.
  final Listenable? cardioChanges;
  final DateTime Function() _clock;
  final bool Function() _isActive;

  Future<void>? _running;
  bool _again = false;
  AppLifecycleListener? _lifecycle;
  bool _activated = false;
  bool _disposed = false;

  static bool _always() => true;

  bool get _canRun => !_disposed && _isActive();

  /// Startet den ersten Abgleich und danach einen bei jeder Rückkehr in die
  /// App und jeder lokalen Cardio-Änderung.
  void activate() {
    if (_disposed || _activated) return;
    _activated = true;
    _lifecycle = AppLifecycleListener(onResume: _runUnawaited);
    cardioChanges?.addListener(_runUnawaited);
    unawaited(run());
  }

  void _runUnawaited() => unawaited(run());

  /// Ein Abgleichslauf; wirft nie. Läuft schon einer, folgt ihm genau ein
  /// weiterer, damit eine währenddessen eingetroffene Serverbestätigung oder
  /// Änderung nicht liegen bleibt.
  Future<void> run() {
    final running = _running;
    if (running != null) {
      _again = true;
      return running;
    }
    final next = _loop();
    _running = next;
    return next.whenComplete(() {
      if (identical(_running, next)) _running = null;
    });
  }

  /// Nach dem Beenden eines Trainings oder einer Cardio-Einheit (Nutzeraktion):
  /// Würde die gemeinsame Health-Anfrage noch etwas fragen, etwa das
  /// Workout-Schreibrecht oder Puls, Distanz und Energie, stellt Gainer sie
  /// einmal, danach gleicht es ab. Ein schon erlaubtes Workout reicht nicht,
  /// sonst landete Cardio dauerhaft ohne Puls in Apple Health. Wirft nie.
  Future<void> afterUserFinished() async {
    if (!_canRun) return;
    try {
      if (!await setting.isEnabled()) return;
      await _requestIfUndetermined();
    } on Object {
      // Ohne beantworteten Dialog bleibt es beim Abgleich mit dem alten Stand.
    }
    await run();
  }

  Future<void> dispose() async {
    _disposed = true;
    _lifecycle?.dispose();
    _lifecycle = null;
    if (_activated) cardioChanges?.removeListener(_runUnawaited);
    try {
      await _running;
    } on Object {
      // Ein Lauf wirft nicht; abgesichert, damit das Schließen nie scheitert.
    }
  }

  /// Die gemeinsame Health-Anfrage des Kontos, über den Krafttraining-Export.
  /// Zwei schnell beendete Einheiten teilen sich eine Anfrage; das laufende
  /// Future hält sie. Ein verweigertes Workout fragt nicht.
  Future<void> _requestIfUndetermined() async {
    final access = await platform.workoutWriteAccess();
    if (access == HealthWorkoutWriteAccess.denied || !_canRun) return;
    await workouts.authorization.request();
  }

  Future<void> _loop() async {
    do {
      _again = false;
      await _runOnce();
    } while (_again && _canRun);
  }

  Future<void> _runOnce() async {
    if (!_canRun) return;
    try {
      if (!await setting.isEnabled()) return;
      final access = await platform.workoutWriteAccess();
      if (access != HealthWorkoutWriteAccess.authorized) return;
    } on Object {
      return;
    }
    // Krafttraining und Cardio sind unabhängig; ein Fehler stoppt nur die Art.
    final settled = await _sampleRightsSettled();
    try {
      await _syncWorkouts(heartRateRightsSettled: settled);
    } on Object {
      // Der nächste Lauf versucht es erneut.
    }
    try {
      if (settled) await _syncCardio();
    } on Object {
      // Der nächste Lauf versucht es erneut.
    }
  }

  /// Cardio und Krafttrainings mit Pulsreihe (#804) warten, solange Puls,
  /// Distanz oder Energie unbestimmt sind: ein Export davor ließe den Puls
  /// fehlen, gälte aber als gesichert. Der Lauf nach der Anfrage in
  /// [afterUserFinished] holt sie nach. Ein Fehler gilt als unbestimmt.
  Future<bool> _sampleRightsSettled() async {
    try {
      return !await platform.workoutSyncAuthorizationPending();
    } on Object {
      return false;
    }
  }

  DateTime get _since =>
      _clock().toUtc().subtract(const Duration(days: lookbackDays));

  Future<void> _syncWorkouts({required bool heartRateRightsSettled}) async {
    final rows = await store.readAggregates(_workoutAggregateType);
    final ledger = await store.readSyncMetadataByPrefix(
      HealthReviewCoordinator.ledgerPrefix,
    );
    final since = _since;
    for (final row in rows) {
      if (!_canRun) return;
      final key = HealthReviewCoordinator.ledgerKey(row.aggregateId);
      if (_isDeleted(row.workingCopy) || _isDeleted(row.serverSnapshot)) {
        await _deleteFromHealth(key, ledger[key]);
      } else if (_workoutNeedsExport(row, ledger[key], since) &&
          (heartRateRightsSettled || !_hasHeartRate(row.serverSnapshot))) {
        await _attempt(
          () => workouts.exportWorkoutAutomatically(row.aggregateId),
        );
      }
    }
    await _deleteVanished(
      ledger,
      prefix: HealthReviewCoordinator.ledgerPrefix,
      present: {for (final row in rows) row.aggregateId},
      resourceType: _workoutResourceType,
    );
  }

  Future<void> _syncCardio() async {
    final rows = await store.readAggregates(cardioSessionAggregateType);
    final ledger = await store.readSyncMetadataByPrefix(
      CardioHealthExporter.ledgerPrefix,
    );
    final since = _since;
    for (final row in rows) {
      if (!_canRun) return;
      final key = CardioHealthExporter.ledgerKey(row.aggregateId);
      final value = row.workingCopy;
      if (value is! Map) continue;
      if (_isDeleted(value)) {
        await _deleteFromHealth(key, ledger[key]);
        continue;
      }
      await _markServerConfirmed(key, ledger[key], row);
      // Ältere Einheiten erst gar nicht vollständig lesen (Pulsreihen).
      if (!_endedSince(value, since)) continue;
      final session = _cardioSession(row);
      // Importierte Einheiten liegen schon in Apple Health; nachgetragene
      // sichert der Nutzer nur auf Wunsch einzeln.
      if (session != null &&
          !session.isImportedFromHealth &&
          !session.isLoggedByAssistant &&
          CardioHealthExporter.needsExport(row, ledger[key])) {
        await _attempt(
          () => cardio.export(row.aggregateId, requestAuthorization: false),
        );
      }
    }
    await _deleteVanished(
      ledger,
      prefix: CardioHealthExporter.ledgerPrefix,
      present: {for (final row in rows) row.aggregateId},
      resourceType: _cardioResourceType,
    );
  }

  /// Ledger-Einträge ohne Aggregat. Der Sync entfernt vom Server gelöschte
  /// Einheiten ganz und hinterlässt einen Tombstone; eine vor dem Senden
  /// angelegte und wieder gelöschte Einheit verschwindet ohne Spur, ihr Export
  /// war dann nie serverbestätigt. Ohne einen dieser Belege bleibt Apple Health
  /// unverändert, etwa bis ein Pull die Einheit zurückbringt.
  Future<void> _deleteVanished(
    Map<String, Object?> ledger, {
    required String prefix,
    required Set<String> present,
    required String resourceType,
  }) async {
    for (final MapEntry(:key, :value) in ledger.entries) {
      if (!_canRun) return;
      final id = key.substring(prefix.length);
      if (present.contains(id) || value is! Map || !mayBeInHealth(value)) {
        continue;
      }
      if (value['serverConfirmed'] == false ||
          await store.hasTombstone(resourceType, id)) {
        await _deleteFromHealth(key, value);
      }
    }
  }

  /// Ein vor der Serverbestätigung exportierter Eintrag gilt ab jetzt als
  /// bestätigt: Fehlt das Aggregat später, kann ein Pull es zurückbringen.
  Future<void> _markServerConfirmed(
    String key,
    Object? entry,
    LocalAggregateEnvelope<Object?> row,
  ) async {
    final version = row.serverVersion;
    if (entry is! Map<String, dynamic> ||
        entry['serverConfirmed'] != false ||
        version == null ||
        version <= 0) {
      return;
    }
    await store.writeSyncMetadata(key, {...entry, 'serverConfirmed': true});
  }

  /// Nur serverbestätigt und noch nicht in dieser Version exportiert.
  static bool _workoutNeedsExport(
    LocalAggregateEnvelope<Object?> row,
    Object? entry,
    DateTime since,
  ) {
    final version = row.serverVersion;
    final snapshot = row.serverSnapshot;
    if (version == null || version <= 0 || snapshot is! Map) return false;
    if (!_endedSince(snapshot, since)) return false;
    if (entry is! Map || !isInHealthLedgerStatus(entry['status'])) return true;
    final exported = entry['serverVersion'];
    return exported is! int || exported < version;
  }

  /// Abgeschlossen und frühestens [since] beendet.
  static bool _endedSince(Map<dynamic, dynamic> value, DateTime since) {
    final raw = value['endedAtUtc'];
    final endedAt = raw is String ? DateTime.tryParse(raw) : null;
    return endedAt != null && !endedAt.toUtc().isBefore(since);
  }

  /// Der Serverstand trägt eine Pulsreihe (#804).
  static bool _hasHeartRate(Object? snapshot) =>
      snapshot is Map && snapshot['heartRate'] is Map;

  static bool _isDeleted(Object? value) =>
      value is Map && value['deletedAtUtc'] != null;

  static CardioSession? _cardioSession(LocalAggregateEnvelope<Object?> row) {
    final value = row.workingCopy;
    if (value is! Map) return null;
    try {
      return CardioSession.fromJson(value.cast<String, dynamic>());
    } on Object {
      return null;
    }
  }

  /// Fehler landen im Ledger des Exporters und werden im nächsten Lauf
  /// wiederholt; sie brechen den Lauf nicht ab.
  Future<void> _attempt(Future<Object?> Function() export) async {
    try {
      await export();
    } on Object {
      // Siehe oben.
    }
  }

  /// Löscht nur, was Gainer exportiert hat oder exportiert haben kann (siehe
  /// [mayBeInHealth]). Ohne Ledger-Eintrag oder Sync-Identifier passiert
  /// nichts.
  Future<void> _deleteFromHealth(String key, Object? entry) async {
    if (entry is! Map<String, dynamic> || !mayBeInHealth(entry)) return;
    final syncIdentifier = entry['syncIdentifier'];
    if (syncIdentifier is! String) return;
    final next = Map<String, Object?>.of(entry)
      ..['recordedAtUtc'] = _clock().toUtc().toIso8601String();
    try {
      // `false`: schon in Apple Health gelöscht; das Ziel ist erreicht.
      await platform.deleteExportedWorkout(syncIdentifier);
      next
        ..['status'] = 'deleted'
        ..remove('retryable');
    } on Object {
      next
        ..['status'] = 'deleteFailed'
        ..['retryable'] = true;
    }
    if (!_canRun) return;
    await store.writeSyncMetadata(key, next);
  }
}
