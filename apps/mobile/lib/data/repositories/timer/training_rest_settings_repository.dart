import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';

import '../../../domain/models/timer/training_rest_settings.dart';
import '../../models/local/local_aggregate.dart';
import '../../models/local/local_mutation.dart';
import '../sync/local_conflict_recovery.dart'
    show trainingRestSettingsAggregateType;
import '../sync/local_sync_store.dart';
import '../sync/name_based_uuid.dart';

export '../sync/local_conflict_recovery.dart'
    show trainingRestSettingsAggregateType;

/// Namensraum der ID der Pausenvorgaben (UUID v8, SHA-256); gleich auf dem
/// Server, Fixture `contracts/fixtures/training-rest-settings-id.json`.
const _settingsNamespace = '6f2c9a41-3d7e-4b85-a1c6-0e94d2b7f358';

/// Wie oft eine Änderung neu gelesen und erneut versucht wird, wenn ein Pull
/// oder eine Bestätigung die Vorgaben zwischen Lesen und Schreiben ändert.
const _maxCommitAttempts = 3;

/// Feste ID der Pausenvorgaben des Kontos [accountId]: namensbasierte UUID v8
/// aus der klein geschriebenen Konto-ID. Der Server bildet dieselbe ID.
String trainingRestSettingsId(String accountId) =>
    nameBasedUuidV8(_settingsNamespace, accountId.toLowerCase());

/// Die synchronisierten Pausenvorgaben über die kontogebundene Outbox.
///
/// Es gibt genau eine Ressource je Konto unter fester ID ([settingsId]). Der
/// Store gehört zu genau einem Konto; nach einem Kontowechsel entsteht ein
/// neues Repository auf dem Store des neuen Kontos. Lesen speichert nie etwas:
/// Ohne Stand gelten die Standardwerte, und erst eine echte Änderung legt die
/// Ressource an. Jede Änderung nennt nur ihre geänderten Felder; Änderungen
/// laufen nacheinander, und der Commit prüft, dass der gelesene Stand noch
/// gilt, sonst wird neu gelesen.
class TrainingRestSettingsRepository implements TrainingRestSettingsSource {
  TrainingRestSettingsRepository({
    required this.store,
    required this.ids,
    required this.clock,
  });

  final LocalSyncStore store;
  final String Function() ids;
  final DateTime Function() clock;

  /// Läuft nach dem Lesen und vor dem Commit; nur für Tests, die ein
  /// Wettrennen mit dem Sync nachstellen.
  @visibleForTesting
  Future<void> Function()? beforeCommitForTesting;

  Future<void> _queue = Future.value();

  /// Feste ID der Pausenvorgaben dieses Kontos.
  String get settingsId => trainingRestSettingsId(store.accountId);

  @override
  Future<StoredTrainingRestSettings> read() async => _storedOf(
    await store.readAggregate(trainingRestSettingsAggregateType, settingsId),
  );

  @override
  Stream<StoredTrainingRestSettings> watch() async* {
    await store.ensureAccountBound();
    final database = store.database;
    yield* (database.select(database.localResources)..where(
          (t) =>
              t.aggregateType.equals(trainingRestSettingsAggregateType) &
              t.aggregateId.equals(settingsId),
        ))
        .watchSingleOrNull()
        .map(
          (row) => _storedOf(
            row == null
                ? null
                : LocalAggregateEnvelope<Object?>.fromJson(
                    jsonDecode(row.envelopeJson) as Map<String, dynamic>,
                  ),
          ),
        )
        .distinct();
  }

  /// Speichert [warmupRestSeconds], [normalRestSeconds] und die Schalter
  /// [suggestionsAsPreviousValues] und [showSuggestionHint]. Nur Werte,
  /// die sich vom aktuellen Stand (ohne Stand: von den Standardwerten)
  /// unterscheiden, gehen in den Body; ohne Unterschied entsteht keine
  /// Mutation und der aktuelle Stand kommt zurück. Werte außerhalb 5 s bis
  /// 30 min werfen [ArgumentError].
  @override
  Future<StoredTrainingRestSettings> save({
    int? warmupRestSeconds,
    int? normalRestSeconds,
    bool? suggestionsAsPreviousValues,
    bool? showSuggestionHint,
  }) {
    for (final (name, value) in [
      ('warmupRestSeconds', warmupRestSeconds),
      ('normalRestSeconds', normalRestSeconds),
    ]) {
      if (value != null && !TrainingRestSettings.isValidRestSeconds(value)) {
        throw ArgumentError.value(value, name, 'Expected 5 to 1800 seconds.');
      }
    }
    return _serialized(
      () => _change(
        (current) => current.copyWith(
          warmupRestSeconds: warmupRestSeconds,
          normalRestSeconds: normalRestSeconds,
          suggestionsAsPreviousValues: suggestionsAsPreviousValues,
          showSuggestionHint: showSuggestionHint,
        ),
      ),
    );
  }

  Future<StoredTrainingRestSettings> _change(
    TrainingRestSettings Function(TrainingRestSettings current) plan,
  ) async {
    for (var attempt = 1; ; attempt++) {
      final existing = await store.readAggregate(
        trainingRestSettingsAggregateType,
        settingsId,
      );
      final stored = _storedOf(existing);
      final next = plan(stored.settings);
      final changed = next.differingFrom(stored.settings);
      if (changed.isEmpty) return stored;
      await beforeCommitForTesting?.call();
      try {
        await _commit(existing, next, {
          for (final field in TrainingRestSettingsField.values)
            if (changed.contains(field)) field.name: next.valueOf(field),
        });
        return StoredTrainingRestSettings(
          settings: next,
          pending: true,
          saved: true,
        );
      } on LocalResourceChangedException {
        // Ein Pull oder eine Bestätigung kam dazwischen: neu lesen.
        if (attempt >= _maxCommitAttempts) {
          throw const TrainingRestSettingsSaveException(
            'Die Pausenzeiten haben sich gerade beim Synchronisieren '
            'geändert. Bitte versuche es noch einmal.',
          );
        }
      } on LocalWritesFrozenException {
        throw const TrainingRestSettingsSaveException(
          'Während der Geräteübergabe lässt sich nichts ändern. Schließe sie '
          'zuerst ab oder brich sie ab.',
        );
      }
    }
  }

  Future<void> _commit(
    LocalAggregateEnvelope<Object?>? existing,
    TrainingRestSettings settings,
    Map<String, Object?> body,
  ) {
    final id = settingsId;
    final now = clock().toUtc().toIso8601String();
    final previous = existing?.workingCopy;
    final working = <String, Object?>{
      ...settings.toJson(),
      'createdAtUtc':
          (previous is Map ? previous['createdAtUtc'] : null) ?? now,
      'updatedAtUtc': now,
    };
    return store.commitMutation(
      MutationDraft(
        mutationId: ids(),
        aggregateType: trainingRestSettingsAggregateType,
        aggregateId: id,
        operation: existing == null
            ? LocalMutationOperation.create
            : LocalMutationOperation.update,
        baseVersion: existing?.serverVersion,
        body: body,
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
        // Gilt der gelesene Stand beim Commit nicht mehr, schlägt er fehl.
        resourceExpectations: [
          LocalResourceExpectation(
            aggregateType: trainingRestSettingsAggregateType,
            aggregateId: id,
            optimisticVersion: existing?.optimisticVersion,
            serverVersion: existing?.serverVersion,
          ),
        ],
        createdAtUtc: clock().toUtc(),
      ),
    );
  }

  Future<T> _serialized<T>(Future<T> Function() action) {
    final result = _queue.then((_) => action());
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  /// Stand aus der Hülle: ohne Hülle die Standardwerte, nicht gespeichert.
  /// `pending`, solange die Ressource nicht mit dem Server übereinstimmt
  /// (wartende Änderung, Konflikt oder Fehler).
  static StoredTrainingRestSettings _storedOf(
    LocalAggregateEnvelope<Object?>? envelope,
  ) {
    final working = envelope?.workingCopy;
    if (envelope == null || working is! Map) {
      return StoredTrainingRestSettings.unsaved;
    }
    return StoredTrainingRestSettings(
      settings: TrainingRestSettings.fromJson(
        Map<String, dynamic>.from(working),
      ),
      pending: envelope.syncState != LocalSyncState.clean,
      saved: true,
    );
  }
}
