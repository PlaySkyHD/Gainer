import 'dart:async';
import 'dart:convert';

import '../../../domain/models/nutrition/nutrition.dart';
import '../../../domain/models/nutrition/saved_food.dart';
import '../../models/local/local_aggregate.dart';
import '../../models/local/local_mutation.dart';
import '../sync/local_conflict_recovery.dart' show savedFoodAggregateType;
import '../sync/local_sync_store.dart';

export '../sync/local_conflict_recovery.dart' show savedFoodAggregateType;

/// Ein gespeichertes Lebensmittel mit seiner ID.
typedef StoredSavedFood = ({String id, SavedFood value});

/// Ausgangspunkt eines Eintrags aus einem gespeicherten Lebensmittel:
/// Snapshot und Standardmenge.
typedef SavedFoodEntryDraft = ({
  SavedFoodEntryFood food,
  SavedFoodAmount amount,
});

/// Lokal abgelehnte Speicherung mit demselben Code wie der Server.
class SavedFoodRejectedException implements Exception {
  const SavedFoodRejectedException.barcodeTaken({
    required String this.otherSavedFoodId,
    required String this.otherName,
  }) : code = barcodeTakenCode,
       message =
           'Ein anderes gespeichertes Lebensmittel hat diesen Barcode schon.';

  const SavedFoodRejectedException.limitReached()
    : code = limitReachedCode,
      otherSavedFoodId = null,
      otherName = null,
      message =
          'Es können höchstens 1.000 Lebensmittel gespeichert sein. '
          'Archiviere zuerst eines.';

  static const barcodeTakenCode = 'saved_food_barcode_taken';
  static const limitReachedCode = 'saved_food_limit_reached';

  final String code;

  /// Für den Nutzer.
  final String message;

  /// Bei [barcodeTakenCode]: das andere aktive Lebensmittel.
  final String? otherSavedFoodId;
  final String? otherName;

  @override
  String toString() => message;
}

/// Gespeicherte Lebensmittel über die kontogebundene Outbox. Prüft lokal
/// dieselben Grenzen wie der Server (Felder, Barcode unter aktiven, höchstens
/// 1.000 aktive); Änderungen laufen nacheinander, damit ein Doppeltipp nicht
/// zweimal anlegt.
class SavedFoodRepository {
  SavedFoodRepository({
    required this.store,
    required this.ids,
    required this.clock,
    required this.days,
  });

  final LocalSyncStore store;
  final String Function() ids;
  final DateTime Function() clock;

  /// Alle lokalen Ernährungstage, für die Standardmenge.
  final Future<List<NutritionDay>> Function() days;

  Future<void> _queue = Future.value();

  /// Beobachtet die Liste in Anzeige-Reihenfolge; archivierte nur mit
  /// [includeArchived].
  Stream<List<StoredSavedFood>> watch({bool includeArchived = false}) async* {
    await store.ensureAccountBound();
    final database = store.database;
    yield* (database.select(database.localResources)
          ..where((t) => t.aggregateType.equals(savedFoodAggregateType)))
        .watch()
        .map(
          (rows) => _ordered([
            for (final row in rows)
              _stored(
                LocalAggregateEnvelope<Object?>.fromJson(
                  jsonDecode(row.envelopeJson) as Map<String, dynamic>,
                ),
              ),
          ], includeArchived: includeArchived),
        );
  }

  /// Lebensmittel in Anzeige-Reihenfolge, gefiltert nach [query] (Teil von
  /// Name oder Marke) und [category]; archivierte nur mit [includeArchived].
  Future<List<StoredSavedFood>> list({
    bool includeArchived = false,
    String? query,
    SavedFoodCategory? category,
  }) async => [
    for (final food in _ordered(await _all(), includeArchived: includeArchived))
      if (food.value.matchesQuery(query) &&
          (category == null || food.value.category == category))
        food,
  ];

  Future<StoredSavedFood?> read(String id) async {
    final envelope = await store.readAggregate(savedFoodAggregateType, id);
    return envelope == null ? null : _stored(envelope);
  }

  /// Das aktive Lebensmittel mit [barcode], nur aus dem lokalen Stand.
  Future<StoredSavedFood?> findByBarcode(String barcode) async {
    final code = barcode.trim();
    if (code.isEmpty) return null;
    return (await _all())
        .where(
          (food) =>
              !food.value.isArchived && food.value.barcodes.contains(code),
        )
        .firstOrNull;
  }

  /// Legt [input] an oder ersetzt das Lebensmittel [id]. Herkunft und Quelle
  /// eines bestehenden bleiben; `valuesEditedByUser` folgt der Regel des
  /// Servers. Speichern stellt ein archiviertes wieder her. Wirft
  /// [SavedFoodRejectedException] bei vergebenem Barcode oder erreichter
  /// Grenze. Liefert die ID.
  Future<String> save(SavedFood input, {String? id}) => _serialized(() async {
    final existing = id == null
        ? null
        : await store.readAggregate(savedFoodAggregateType, id);
    final previous = existing == null ? null : _food(existing);
    final foodId = id ?? ids();
    final value = input.savedOver(previous, updatedAtUtc: _now());
    await _requireAllowed(
      foodId,
      value,
      wasActive: previous?.isArchived == false,
    );
    await _commit(foodId, value, existing);
    return foodId;
  });

  /// Archiviert [id]; ein archiviertes bleibt unverändert.
  Future<void> archive(String id) => _serialized(() async {
    final existing = await _required(id);
    final food = _food(existing);
    if (food.isArchived) return;
    await _commit(
      id,
      food.withStatus(SavedFoodStatus.archived, updatedAtUtc: _now()),
      existing,
    );
  });

  /// Stellt [id] wieder her; ein aktives bleibt unverändert. Prüft Barcode
  /// und Grenze wie beim Speichern.
  Future<void> restore(String id) => _serialized(() async {
    final existing = await _required(id);
    final food = _food(existing);
    if (!food.isArchived) return;
    final value = food.withStatus(SavedFoodStatus.active, updatedAtUtc: _now());
    await _requireAllowed(id, value, wasActive: false);
    await _commit(id, value, existing);
  });

  /// Standardmenge von [id] aus den eigenen Einträgen (siehe
  /// [savedFoodDefaultAmounts]).
  Future<SavedFoodAmount> defaultAmountFor(String id) async {
    final food = _food(await _required(id));
    return savedFoodDefaultAmounts([(id: id, value: food)], await days())[id]!;
  }

  /// Snapshot und Standardmenge für einen Eintrag aus [id]; [scannedBarcode]
  /// wird zum Barcode der Quelle.
  Future<SavedFoodEntryDraft> entryDraftFor(
    String id, {
    String? scannedBarcode,
  }) async {
    final food = _food(await _required(id));
    return (
      food: food.entryFood(scannedBarcode: scannedBarcode),
      amount: savedFoodDefaultAmounts([
        (id: id, value: food),
      ], await days())[id]!,
    );
  }

  /// Barcode unter den anderen aktiven frei, und ein neu aktives
  /// Lebensmittel überschreitet die Grenze nicht.
  Future<void> _requireAllowed(
    String id,
    SavedFood value, {
    required bool wasActive,
  }) async {
    final others = [
      for (final food in await _all())
        if (food.id != id && !food.value.isArchived) food,
    ];
    for (final barcode in value.barcodes) {
      final other = others
          .where((food) => food.value.barcodes.contains(barcode))
          .firstOrNull;
      if (other != null) {
        throw SavedFoodRejectedException.barcodeTaken(
          otherSavedFoodId: other.id,
          otherName: other.value.name,
        );
      }
    }
    if (!wasActive && others.length >= SavedFoodLimits.maxActiveFoods) {
      throw const SavedFoodRejectedException.limitReached();
    }
  }

  Future<void> _commit(
    String id,
    SavedFood value,
    LocalAggregateEnvelope<Object?>? existing,
  ) {
    final body = value.toJson();
    return store.commitMutation(
      MutationDraft(
        mutationId: ids(),
        aggregateType: savedFoodAggregateType,
        aggregateId: id,
        operation: existing == null
            ? LocalMutationOperation.create
            : LocalMutationOperation.update,
        baseVersion: existing?.serverVersion,
        body: body,
        envelope: existing == null
            ? localEnvelope(aggregateId: id, workingCopy: body)
            : LocalAggregateEnvelope(
                aggregateId: existing.aggregateId,
                serverSnapshot: existing.serverSnapshot,
                workingCopy: body,
                serverVersion: existing.serverVersion,
                optimisticVersion: existing.optimisticVersion + 1,
                syncState: LocalSyncState.pending,
              ),
        createdAtUtc: clock().toUtc(),
      ),
    );
  }

  Future<List<StoredSavedFood>> _all() async => [
    for (final envelope in await store.readAggregates(savedFoodAggregateType))
      _stored(envelope),
  ];

  Future<LocalAggregateEnvelope<Object?>> _required(String id) async =>
      await store.readAggregate(savedFoodAggregateType, id) ??
      (throw StateError('Das gespeicherte Lebensmittel ist nicht verfügbar.'));

  String _now() => clock().toUtc().toIso8601String();

  Future<T> _serialized<T>(Future<T> Function() action) {
    final result = _queue.then((_) => action());
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  static List<StoredSavedFood> _ordered(
    List<StoredSavedFood> foods, {
    required bool includeArchived,
  }) => [
    for (final food in foods)
      if (includeArchived || !food.value.isArchived) food,
  ]..sort(compareSavedFoods);

  static StoredSavedFood _stored(LocalAggregateEnvelope<Object?> envelope) =>
      (id: envelope.aggregateId, value: _food(envelope));

  static SavedFood _food(LocalAggregateEnvelope<Object?> envelope) =>
      switch (envelope.workingCopy) {
        final Map<String, dynamic> json => SavedFood.fromJson(json),
        _ => throw const FormatException('Expected a saved food object.'),
      };
}
