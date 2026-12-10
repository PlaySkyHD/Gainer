import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/local/local_aggregate.dart';
import 'package:gainer_mobile/data/models/local/local_mutation.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/nutrition/saved_food_repository.dart'
    show savedFoodAggregateType;
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_payload_codec.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';

const _accountId = '00000000-0000-4000-8000-000000000081';
const _skyrBarcode = '4006040000001';

SavedFood _food(
  String name, {
  List<String> barcodes = const [],
  List<SavedFoodPortion> portions = const [],
  SavedFoodCategory category = SavedFoodCategory.other,
  double kcal = 63,
  SavedFoodSource source = SavedFoodSource.own,
}) => SavedFood(
  name: name,
  category: category,
  per100Grams: NutritionTotals(kilocalories: kcal, proteinGrams: 11),
  source: source,
  portions: portions,
  barcodes: barcodes,
);

const _offSource = SavedFoodSource(
  origin: SavedFoodOrigin.openFoodFacts,
  provider: 'Open Food Facts',
);

void main() {
  late LocalDatabase database;
  late LocalSyncStore store;
  late NutritionRepository nutrition;
  var next = 0;

  String id() =>
      '00000000-0000-4000-8000-${(++next).toString().padLeft(12, '0')}';

  setUp(() {
    next = 100;
    database = LocalDatabase(NativeDatabase.memory());
    store = LocalSyncStore(database: database, accountId: _accountId);
    nutrition = NutritionRepository(
      store: store,
      ids: id,
      clock: () => DateTime.utc(2026, 12, 10, 9),
    );
  });

  tearDown(() => database.close());

  Future<List<LocalMutation>> outbox() =>
      store.readOutbox(aggregateType: savedFoodAggregateType);

  Map<String, dynamic> payloadOf(LocalMutation mutation) =>
      SyncPayloadCodec.serverPayload(
            mutation,
            mutation.body! as Map<String, dynamic>,
            mutation.baseVersion ?? 0,
          )!
          as Map<String, dynamic>;

  /// Bestätigt den lokalen Stand wie ein Pull: Serverkopie, leere Outbox.
  Future<void> confirm(String foodId, int version) async {
    final row = await store.readAggregate(savedFoodAggregateType, foodId);
    await database
        .into(database.localResources)
        .insertOnConflictUpdate(
          LocalResourcesCompanion.insert(
            aggregateType: savedFoodAggregateType,
            aggregateId: foodId,
            envelopeJson: serverEnvelope(
              aggregateId: foodId,
              snapshot: row!.workingCopy,
              version: version,
            ).encode(),
            updatedAtEpochMs: 0,
          ),
        );
    await database.delete(database.localOutbox).go();
  }

  test('saving creates the food with one waiting save mutation', () async {
    final foodId = await nutrition.saveSavedFood(
      _food('Skyr', barcodes: [_skyrBarcode]),
    );

    final mutation = (await outbox()).single;
    expect(mutation.aggregateId, foodId);
    expect(mutation.operation, LocalMutationOperation.create);
    expect(
      SyncPayloadCodec.serverOperation(
        mutation,
        mutation.body! as Map<String, dynamic>,
      ),
      'saveSavedFood',
    );
    expect(payloadOf(mutation), containsPair('baseVersion', 0));
    expect(payloadOf(mutation), containsPair('barcodes', [_skyrBarcode]));
    final stored = (await nutrition.listSavedFoods()).single;
    expect(stored.id, foodId);
    expect(stored.value.name, 'Skyr');
    expect(stored.value.status, SavedFoodStatus.active);
    expect(stored.value.createdAtUtc, '2026-12-10T09:00:00.000Z');
  });

  test('a barcode of another active food is rejected locally', () async {
    final skyr = await nutrition.saveSavedFood(
      _food('Skyr', barcodes: [_skyrBarcode]),
    );

    await expectLater(
      nutrition.saveSavedFood(_food('Quark', barcodes: [_skyrBarcode])),
      throwsA(
        isA<SavedFoodRejectedException>()
            .having((e) => e.code, 'code', 'saved_food_barcode_taken')
            .having((e) => e.otherSavedFoodId, 'other id', skyr)
            .having((e) => e.otherName, 'other name', 'Skyr'),
      ),
    );
    expect(await outbox(), hasLength(1));

    // Der eigene Barcode bleibt beim Ändern erlaubt; ein archiviertes
    // Lebensmittel gibt seinen frei.
    await nutrition.saveSavedFood(
      _food('Skyr Natur', barcodes: [_skyrBarcode]),
      id: skyr,
    );
    await nutrition.archiveSavedFood(skyr);
    final quark = await nutrition.saveSavedFood(
      _food('Quark', barcodes: [_skyrBarcode]),
    );
    expect((await nutrition.findSavedFoodByBarcode(_skyrBarcode))?.id, quark);

    // Wiederherstellen prüft den Barcode erneut.
    await expectLater(
      nutrition.restoreSavedFood(skyr),
      throwsA(
        isA<SavedFoodRejectedException>().having(
          (e) => e.otherSavedFoodId,
          'other id',
          quark,
        ),
      ),
    );
  });

  test('the thousand-first active food is rejected; archived ones do not '
      'count', () async {
    for (var index = 0; index < SavedFoodLimits.maxActiveFoods; index++) {
      final foodId = id();
      await database
          .into(database.localResources)
          .insert(
            LocalResourcesCompanion.insert(
              aggregateType: savedFoodAggregateType,
              aggregateId: foodId,
              envelopeJson: serverEnvelope(
                aggregateId: foodId,
                snapshot: _food('Food $index').toJson(),
                version: 1,
              ).encode(),
              updatedAtEpochMs: 0,
            ),
          );
    }
    final first = (await nutrition.listSavedFoods()).first.id;

    await expectLater(
      nutrition.saveSavedFood(_food('Noch eins')),
      throwsA(
        isA<SavedFoodRejectedException>().having(
          (e) => e.code,
          'code',
          'saved_food_limit_reached',
        ),
      ),
    );
    // Ändern eines aktiven zählt nicht neu.
    await nutrition.saveSavedFood(_food('Geändert'), id: first);

    await nutrition.archiveSavedFood(first);
    final added = await nutrition.saveSavedFood(_food('Noch eins'));
    await expectLater(
      nutrition.restoreSavedFood(first),
      throwsA(isA<SavedFoodRejectedException>()),
    );
    expect(
      await nutrition.listSavedFoods(),
      hasLength(SavedFoodLimits.maxActiveFoods),
    );
    expect((await nutrition.listSavedFoods(query: 'noch')).single.id, added);
  });

  test('archive and restore keep the values; saving restores too', () async {
    final foodId = await nutrition.saveSavedFood(_food('Skyr'));
    await confirm(foodId, 1);

    await nutrition.archiveSavedFood(foodId);
    await nutrition.archiveSavedFood(foodId);

    final archive = (await outbox()).single;
    expect(
      SyncPayloadCodec.serverOperation(
        archive,
        archive.body! as Map<String, dynamic>,
      ),
      'archiveSavedFood',
    );
    expect(payloadOf(archive), {'savedFoodId': foodId, 'baseVersion': 1});
    expect(await nutrition.listSavedFoods(), isEmpty);
    expect(
      (await nutrition.listSavedFoods(includeArchived: true))
          .single
          .value
          .isArchived,
      isTrue,
    );
    expect(await nutrition.findSavedFoodByBarcode(_skyrBarcode), isNull);

    await confirm(foodId, 2);
    await nutrition.restoreSavedFood(foodId);
    final restored = (await outbox()).single;
    expect(payloadOf(restored), containsPair('name', 'Skyr'));
    expect(payloadOf(restored), containsPair('baseVersion', 2));
    expect((await nutrition.listSavedFoods()).single.value.isArchived, isFalse);

    await confirm(foodId, 3);
    await nutrition.archiveSavedFood(foodId);
    await confirm(foodId, 4);
    await nutrition.saveSavedFood(_food('Skyr Vanille'), id: foodId);
    expect(
      (await nutrition.listSavedFoods()).single.value.name,
      'Skyr Vanille',
    );
  });

  test('a catalog food keeps its source and marks changed values', () async {
    final foodId = await nutrition.saveSavedFood(
      _food('Skyr', source: _offSource),
    );
    await confirm(foodId, 1);

    // Kategorie und Portionen zählen nicht.
    await nutrition.saveSavedFood(
      _food(
        'Skyr',
        category: SavedFoodCategory.dairyEggs,
        portions: const [SavedFoodPortion(label: 'Becher', grams: 150)],
      ),
      id: foodId,
    );
    var stored = (await nutrition.listSavedFoods()).single.value;
    expect(stored.origin, SavedFoodOrigin.openFoodFacts);
    expect(stored.sourceProvider, 'Open Food Facts');
    expect(stored.valuesEditedByUser, isFalse);

    await nutrition.saveSavedFood(_food('Skyr', kcal: 70), id: foodId);
    stored = (await nutrition.listSavedFoods()).single.value;
    expect(stored.valuesEditedByUser, isTrue);
    expect(stored.createdAtUtc, '2026-12-10T09:00:00.000Z');
    final payload = payloadOf((await outbox()).single);
    expect(payload, containsPair('valuesEditedByUser', true));
    expect(payload, containsPair('origin', 'OpenFoodFacts'));

    // Danach bleibt es gesetzt, auch beim Zurückändern.
    await nutrition.saveSavedFood(_food('Skyr'), id: foodId);
    expect(
      (await nutrition.listSavedFoods()).single.value.valuesEditedByUser,
      isTrue,
    );
  });

  test('list filters by text and category in display order', () async {
    final apple = await nutrition.saveSavedFood(
      _food('Apfel', category: SavedFoodCategory.fruitVegetables),
    );
    final muesli = await nutrition.saveSavedFood(
      _food('Müsli', category: SavedFoodCategory.breadGrainsSides),
    );
    await nutrition.saveSavedFood(_food('Proteinpulver'));

    expect(
      [for (final f in await nutrition.listSavedFoods()) f.value.name],
      ['Apfel', 'Müsli', 'Proteinpulver'],
    );
    expect((await nutrition.listSavedFoods(query: 'muesli')).single.id, muesli);
    expect(
      (await nutrition.listSavedFoods(
        category: SavedFoodCategory.fruitVegetables,
      )).single.id,
      apple,
    );
    final watched = await nutrition.watchSavedFoods().first;
    expect(watched, hasLength(3));
  });

  test('default amount and entry draft follow the shared rule', () async {
    final skyr = await nutrition.saveSavedFood(
      _food(
        'Skyr',
        source: _offSource,
        barcodes: [_skyrBarcode, '4006040000002'],
        portions: const [SavedFoodPortion(label: 'Becher', grams: 150)],
      ),
    );
    // Ohne Eintrag: erste Portion mit einem Stück.
    var amount = await nutrition.defaultAmountFor(skyr);
    expect((amount.grams, amount.pieces, amount.pieceGrams), (150, 1, 150));

    await nutrition.saveEntry(
      '2026-12-09',
      NutritionEntry(
        entryId: id(),
        meal: NutritionMeal.breakfast,
        position: 0,
        productName: 'Skyr',
        brand: null,
        amountGrams: 250,
        per100Grams: const NutritionTotals(kilocalories: 63),
        source: const NutritionSource(
          provider: 'Open Food Facts',
          barcode: '4006040000002',
          basisGrams: 100,
        ),
      ),
    );
    amount = await nutrition.defaultAmountFor(skyr);
    expect((amount.grams, amount.pieces), (250, null));

    final draft = await nutrition.entryDraftFromSavedFood(
      skyr,
      scannedBarcode: '4006040000002',
    );
    expect(draft.food.name, 'Skyr');
    expect(draft.food.source.provider, 'Open Food Facts');
    expect(draft.food.source.barcode, '4006040000002');
    expect(draft.food.source.basisGrams, 100);
    expect(draft.amount.grams, 250);
  });

  test(
    'the day snapshot carries saved foods and their default amounts',
    () async {
      final skyr = await nutrition.saveSavedFood(
        _food(
          'Skyr',
          barcodes: [_skyrBarcode],
          portions: const [SavedFoodPortion(label: 'Becher', grams: 150)],
        ),
      );
      final oats = await nutrition.saveSavedFood(_food('Haferflocken'));
      await nutrition.archiveSavedFood(oats);

      final snapshot = await nutrition.read('2026-12-10');

      expect(
        snapshot.savedFoods.map((food) => food.id),
        unorderedEquals([skyr, oats]),
      );
      expect(snapshot.activeSavedFoods.map((food) => food.id), [skyr]);
      expect(snapshot.archivedSavedFoods.map((food) => food.id), [oats]);
      final amount = snapshot.savedFoodAmounts[skyr]!;
      expect((amount.grams, amount.pieces, amount.pieceGrams), (150, 1, 150));
      expect(snapshot.savedFoodAmounts.containsKey(oats), isFalse);
      expect(snapshot.withWater(0).savedFoods, snapshot.savedFoods);
    },
  );

  test('invalid values are rejected before anything is stored', () async {
    expect(
      () => _food('Skyr', barcodes: ['123']),
      throwsA(
        isA<NutritionValidationException>().having(
          (e) => e.fields.keys,
          'fields',
          ['barcodes'],
        ),
      ),
    );
    expect(await outbox(), isEmpty);
  });
}
