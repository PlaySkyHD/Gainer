import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/local/local_aggregate.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';

const accountId = '00000000-0000-4000-8000-000000000001';
String testId(int value) =>
    '00000000-0000-4000-8000-${value.toString().padLeft(12, '0')}';

void main() {
  late LocalDatabase database;
  late NutritionRepository repository;
  var nextId = 10;
  var closed = false;
  final now = DateTime.utc(2026, 10, 12, 9);

  setUp(() {
    database = LocalDatabase(NativeDatabase.memory());
    closed = false;
    repository = NutritionRepository(
      store: LocalSyncStore(database: database, accountId: accountId),
      ids: () => testId(nextId++),
      clock: () => now,
    );
  });

  tearDown(() async {
    if (!closed) await database.close();
  });

  test(
    'creates an empty four-meal day without persisting until a user edit',
    () async {
      final value = await repository.read('2026-10-12');
      expect(value.day.entries, isEmpty);
      expect((await repository.store.readAggregates('nutrition-day')), isEmpty);
      expect(NutritionMeal.values, hasLength(4));
    },
  );

  test('a diary edit atomically persists a local envelope and exact nutrition mutation', () async {
    await repository.saveEntry(
      '2026-10-12',
      NutritionEntry(
        entryId: testId(50),
        meal: NutritionMeal.breakfast,
        position: 0,
        productName: 'Hafer',
        brand: 'Mühle',
        amountGrams: 50,
        per100Grams: const NutritionTotals(kilocalories: 370, proteinGrams: 13),
        source: null,
      ),
    );
    final day = await repository.read('2026-10-12');
    expect(day.day.totals.kilocalories, 185);
    expect(day.day.totals.proteinGrams, 6.5);
    final outbox = await repository.store.readOutbox(
      aggregateType: 'nutrition-day',
    );
    expect(outbox, hasLength(1));
    expect(outbox.single.operation.name, 'create');
    expect(outbox.single.body, containsPair('localDate', '2026-10-12'));
    expect(outbox.single.body, containsPair('entries', isA<List<dynamic>>()));
  });

  test('move/delete maintain stable day identity and one waiting aggregate mutation', () async {
    final one = NutritionEntry(
      entryId: testId(50),
      meal: NutritionMeal.breakfast,
      position: 0,
      productName: 'Apfel',
      brand: null,
      amountGrams: 120,
      per100Grams: const NutritionTotals(kilocalories: 52),
      source: null,
    );
    final two = NutritionEntry(
      entryId: testId(51),
      meal: NutritionMeal.breakfast,
      position: 1,
      productName: 'Joghurt',
      brand: null,
      amountGrams: 100,
      per100Grams: const NutritionTotals(kilocalories: 65),
      source: null,
    );
    await repository.saveEntry('2026-10-12', one);
    await repository.saveEntry('2026-10-12', two);
    final id = (await repository.store.readAggregates('nutrition-day'))
        .single
        .aggregateId;
    await repository.moveEntry(
      '2026-10-12',
      two.entryId,
      NutritionMeal.snacks,
      0,
    );
    await repository.removeEntry('2026-10-12', one.entryId);
    final result = await repository.read('2026-10-12');
    expect(
      (await repository.store.readAggregates('nutrition-day'))
          .single
          .aggregateId,
      id,
    );
    expect(result.day.entries.single.entryId, two.entryId);
    expect(result.day.entries.single.meal, NutritionMeal.snacks);
    expect(
      (await repository.store.readOutbox(aggregateType: 'nutrition-day'))
          .map((m) => m.sequence),
      // Vier lokale Änderungen vor dem Senden bleiben ein wartender Eintrag.
      [1],
    );
  });

  test(
    'copying a reusable meal makes fresh diary IDs and scales snapshots',
    () async {
      final mealId = await repository.saveReusableMeal(
        ReusableMeal(
          name: 'Porridge',
          description: null,
          standardPortion: 1.5,
          components: [
            ReusableMealComponent(
              componentId: testId(60),
              position: 0,
              name: 'Hafer',
              brand: null,
              amountGrams: 40,
              per100Grams: const NutritionTotals(
                kilocalories: 370,
                proteinGrams: 13,
              ),
              source: NutritionSource(
                provider: 'OpenFoodFacts',
                barcode: '12345678',
                retrievedAtUtc: now,
                basisGrams: 100,
              ),
            ),
          ],
        ),
      );
      final created = await repository.copyReusableMealToDay(
        mealId: mealId,
        localDate: '2026-10-12',
        meal: NutritionMeal.lunch,
      );
      final copied = (await repository.read('2026-10-12')).day.entries.single;
      expect(created, [copied.entryId]);
      expect(copied.entryId, isNot(testId(60)));
      expect(copied.productName, 'Hafer');
      expect(copied.amountGrams, 60);
      expect(copied.totals.kilocalories, 222);
      expect(copied.source?.barcode, '12345678');
    },
  );

  group('reusable meal preparation notes', () {
    ReusableMealComponent component() => ReusableMealComponent(
      componentId: testId(60),
      position: 0,
      name: 'Hähnchen',
      brand: null,
      amountGrams: 200,
      per100Grams: const NutritionTotals(kilocalories: 165),
      source: null,
    );

    test('are saved with line breaks, duplicated, cleared and not copied '
        'to the diary', () async {
      final id = await repository.saveReusableMeal(
        ReusableMeal(
          name: 'Airfryer-Hähnchen',
          description: null,
          preparationNotes:
              '  190 °C Heißluft\n26 Min., nach der Hälfte wenden  ',
          standardPortion: 1,
          components: [component()],
        ),
      );
      var meal = (await repository.read('2026-10-12')).meals.single.value;
      expect(
        meal.preparationNotes,
        '190 °C Heißluft\n26 Min., nach der Hälfte wenden',
      );
      final outbox = await repository.store.readOutbox(
        aggregateType: 'reusable-meal',
      );
      expect(
        outbox.single.body,
        containsPair('preparationNotes', meal.preparationNotes),
      );

      final copyId = await repository.duplicateReusableMeal(id, name: 'Kopie');
      final copy = ReusableMeal.fromJson(
        (await repository.read('2026-10-12')).meals
            .firstWhere((entry) => entry.id == copyId)
            .value
            .toJson(),
      );
      expect(copy.preparationNotes, meal.preparationNotes);

      await repository.copyReusableMealToDay(
        mealId: id,
        localDate: '2026-10-12',
        meal: NutritionMeal.dinner,
      );
      final entry = (await repository.read('2026-10-12')).day.entries.single;
      expect(entry.toJson().toString(), isNot(contains('Heißluft')));

      await repository.saveReusableMeal(
        ReusableMeal(
          name: 'Airfryer-Hähnchen',
          description: null,
          preparationNotes: '   ',
          standardPortion: 1,
          components: [component()],
        ),
        id: id,
      );
      meal = (await repository.read('2026-10-12')).meals
          .firstWhere((entry) => entry.id == id)
          .value;
      expect(meal.preparationNotes, isNull);
    });

    test('are empty when a meal is created from a day', () async {
      await repository.saveEntry(
        '2026-10-12',
        NutritionEntry(
          entryId: testId(50),
          meal: NutritionMeal.lunch,
          position: 0,
          productName: 'Reis',
          brand: null,
          amountGrams: 100,
          per100Grams: const NutritionTotals(kilocalories: 130),
          source: null,
        ),
      );
      await repository.createReusableMealFromDay(
        localDate: '2026-10-12',
        meal: NutritionMeal.lunch,
        name: 'Reis',
      );
      expect(
        (await repository.read('2026-10-12'))
            .meals
            .single
            .value
            .preparationNotes,
        isNull,
      );
    });

    test('accept 4000 characters and reject 4001 with a field error', () {
      ReusableMeal withNotes(int length) => ReusableMeal(
        name: 'Gericht',
        description: null,
        preparationNotes: 'a' * length,
        standardPortion: 1,
        components: [component()],
      );
      expect(withNotes(4000).preparationNotes, hasLength(4000));
      expect(
        () => withNotes(4001),
        throwsA(
          isA<NutritionValidationException>().having(
            (error) => error.fields,
            'errors',
            containsPair(
              'preparationNotes',
              'Zubereitung: maximal 4.000 Zeichen.',
            ),
          ),
        ),
      );
    });
  });

  test('archived reusable meal is read-only and cannot be copied', () async {
    final id = await repository.saveReusableMeal(
      ReusableMeal(
        name: 'Shake',
        description: null,
        standardPortion: 1,
        components: [
          ReusableMealComponent(
            componentId: testId(60),
            position: 0,
            name: 'Milch',
            brand: null,
            amountGrams: 200,
            per100Grams: const NutritionTotals(kilocalories: 60),
            source: null,
          ),
        ],
      ),
    );
    await repository.archiveReusableMeal(id);
    expect(
      (await repository.read('2026-10-12')).meals.single.value.status,
      'Archived',
    );
    await expectLater(
      repository.copyReusableMealToDay(
        mealId: id,
        localDate: '2026-10-12',
        meal: NutritionMeal.breakfast,
      ),
      throwsStateError,
    );
  });

  test('file-backed diary survives close and reopen', () async {
    final directory = await Directory.systemTemp.createTemp(
      'gainer-nutrition-',
    );
    final file = File(
      '${directory.path}${Platform.pathSeparator}nutrition.sqlite',
    );
    try {
      final firstDatabase = LocalDatabase(NativeDatabase(file));
      final first = NutritionRepository(
        store: LocalSyncStore(database: firstDatabase, accountId: accountId),
        ids: () => testId(80),
        clock: () => now,
      );
      await first.saveEntry(
        '2026-10-12',
        NutritionEntry(
          entryId: testId(81),
          meal: NutritionMeal.dinner,
          position: 0,
          productName: 'Reis',
          brand: null,
          amountGrams: 150,
          per100Grams: const NutritionTotals(kilocalories: 130),
          source: null,
        ),
      );
      await first.store.close();
      final reopenedDatabase = LocalDatabase(NativeDatabase(file));
      final reopened = NutritionRepository(
        store: LocalSyncStore(database: reopenedDatabase, accountId: accountId),
        ids: () => testId(82),
        clock: () => now,
      );
      expect(
        (await reopened.read('2026-10-12')).day.entries.single.productName,
        'Reis',
      );
      expect(
        await reopened.store.readOutbox(aggregateType: 'nutrition-day'),
        hasLength(1),
      );
      await reopened.store.close();
    } finally {
      await directory.delete(recursive: true);
    }
  });

  for (final (order, serverId) in [
    ('before', testId(1)),
    ('after', testId(900)),
  ]) {
    test('a confirmed day of the same date wins over a not adopted local day '
        'inserted $order it (#316)', () async {
      NutritionEntry entry(int id, String name) => NutritionEntry(
        entryId: testId(id),
        meal: NutritionMeal.breakfast,
        position: 0,
        productName: name,
        brand: null,
        amountGrams: 100,
        per100Grams: const NutritionTotals(kilocalories: 100),
        source: null,
      );
      await repository.saveEntry('2026-10-12', entry(50, 'Lokal'));
      final localId = (await repository.store.readAggregates('nutrition-day'))
          .single
          .aggregateId;
      final server = NutritionDay(
        localDate: '2026-10-12',
        entries: [entry(60, 'Server')],
      ).toJson();
      await database
          .into(database.localResources)
          .insert(
            LocalResourcesCompanion.insert(
              aggregateType: 'nutrition-day',
              aggregateId: serverId,
              envelopeJson: serverEnvelope(
                aggregateId: serverId,
                snapshot: server,
                version: 3,
              ).encode(),
              updatedAtEpochMs: 0,
            ),
          );

      final read = await repository.read('2026-10-12');
      expect(read.day.entries.map((e) => e.productName), ['Server']);

      await repository.saveEntry('2026-10-12', entry(61, 'Neu'));
      final outbox = await repository.store.readOutbox(
        aggregateType: 'nutrition-day',
      );
      // Die Änderung geht an die Serverzeile; die Anlage der lokalen Zeile
      // bleibt unverändert in der Outbox und damit als Konflikt sichtbar.
      final sent = outbox.where((m) => m.aggregateId == serverId).single;
      expect(sent.operation.name, 'update');
      expect(sent.baseVersion, 3);
      final kept = outbox.where((m) => m.aggregateId == localId).single;
      expect(kept.operation.name, 'create');
    });
  }

  for (final (order, serverId) in [
    ('before', testId(1)),
    ('after', testId(900)),
  ]) {
    test('calendar, averages and recent foods use only the confirmed day of '
        'a duplicated date, server row $order the local one (#320)', () async {
      NutritionEntry entry(int id, String name, double kcal) => NutritionEntry(
        entryId: testId(id),
        meal: NutritionMeal.breakfast,
        position: 0,
        productName: name,
        brand: null,
        amountGrams: 100,
        per100Grams: NutritionTotals(kilocalories: kcal),
        source: const NutritionSource(basisGrams: 100),
      );
      await repository.saveEntry('2026-10-12', entry(50, 'Lokal', 100));
      await database
          .into(database.localResources)
          .insert(
            LocalResourcesCompanion.insert(
              aggregateType: 'nutrition-day',
              aggregateId: serverId,
              envelopeJson: serverEnvelope(
                aggregateId: serverId,
                snapshot: NutritionDay(
                  localDate: '2026-10-12',
                  entries: [entry(60, 'Server', 300)],
                ).toJson(),
                version: 3,
              ).encode(),
              updatedAtEpochMs: 0,
            ),
          );

      final calendar = await repository.readDays('2026-10-01', '2026-10-31');
      expect(calendar.days, hasLength(1));
      expect(calendar.days.single.entries.map((e) => e.productName), [
        'Server',
      ]);

      final averages = await repository.readAverages('2026-10-12');
      expect(averages.week.loggedDays, 1);
      expect(averages.week.averageKilocalories, 300);

      final foods = await repository.recentFoodUses();
      expect(foods.map((f) => f.name), ['Server']);
    });
  }

  group('recent foods with usual amount and previous meals', () {
    NutritionEntry food(
      String name, {
      required NutritionMeal meal,
      int position = 0,
      double grams = 100,
      double? pieces,
      double? pieceGrams,
      NutritionSource? source = const NutritionSource(basisGrams: 100),
    }) => NutritionEntry(
      entryId: testId(nextId++),
      meal: meal,
      position: position,
      productName: name,
      brand: null,
      amountGrams: grams,
      per100Grams: const NutritionTotals(kilocalories: 63, proteinGrams: 11),
      source: source,
      pieceGrams: pieceGrams,
      pieceCount: pieces,
    );

    test('include manual foods, keep the last amount per meal and order by '
        'the day of the entry', () async {
      await repository.saveEntry(
        '2026-10-11',
        food('Skyr natur', meal: NutritionMeal.snacks, grams: 250),
      );
      await repository.saveEntry(
        '2026-10-11',
        food(
          'Haferflocken mit Joghurt',
          meal: NutritionMeal.breakfast,
          source: null,
          grams: 300,
        ),
      );
      await repository.saveEntry(
        '2026-10-10',
        food('Skyr natur', meal: NutritionMeal.breakfast, grams: 150),
      );
      await repository.saveEntry(
        '2026-10-10',
        food(
          'Hühnerei',
          meal: NutritionMeal.breakfast,
          grams: 120,
          pieces: 2,
          pieceGrams: 60,
        ),
      );
      // Ein später bearbeiteter alter Tag rückt nicht nach vorn.
      await repository.saveEntry(
        '2026-08-01',
        food('Alter Apfel', meal: NutritionMeal.snacks, grams: 150),
      );

      final foods = await repository.recentFoodUses();
      expect(foods.map((f) => f.name), [
        'Skyr natur',
        'Haferflocken mit Joghurt',
        'Hühnerei',
        'Alter Apfel',
      ]);
      final skyr = foods.first;
      expect(skyr.portionFor(NutritionMeal.snacks).grams, 250);
      expect(skyr.portionFor(NutritionMeal.breakfast).grams, 150);
      // Ohne Eintrag in der Mahlzeit gilt die jüngste Menge.
      expect(skyr.portionFor(NutritionMeal.dinner).grams, 250);
      final oats = foods[1];
      expect(oats.source, isNull);
      expect(oats.last.grams, 300);
      final egg = foods[2];
      expect(egg.last.pieces, 2);
      expect(egg.pieceGrams, 60);
      // Älter als 30 Tage bleibt in der Liste.
      expect(foods.last.name, 'Alter Apfel');

      final snapshot = await repository.read('2026-10-12');
      expect(
        snapshot.recentFoods.map((f) => f.name),
        contains('Haferflocken mit Joghurt'),
      );
    });

    test('previous meals cover only today and the six days before', () async {
      await repository.saveEntry(
        '2026-10-11',
        food('Skyr natur', meal: NutritionMeal.snacks),
      );
      await repository.saveEntry(
        '2026-10-09',
        food('Hafer', meal: NutritionMeal.breakfast, source: null),
      );
      await repository.saveEntry(
        '2026-10-09',
        food('Banane', meal: NutritionMeal.breakfast, position: 1),
      );
      await repository.saveEntry(
        '2026-10-05',
        food('Lachs', meal: NutritionMeal.dinner),
      );

      final today = await repository.read('2026-10-12');
      final breakfast = today.previousMeals[NutritionMeal.breakfast]!;
      expect(breakfast.localDate, '2026-10-09');
      expect(breakfast.entries.map((e) => e.productName), ['Hafer', 'Banane']);
      expect(
        today.previousMeals[NutritionMeal.snacks]!.localDate,
        '2026-10-11',
      );
      // Sieben Tage zurück zählt nicht mehr.
      expect(today.previousMeals.containsKey(NutritionMeal.dinner), isFalse);

      final yesterday = await repository.read('2026-10-11');
      expect(yesterday.previousMeals, isEmpty);
    });

    test('copying a meal keeps amounts, pieces and source with new ids and '
        'appends after existing entries', () async {
      final manual = food(
        'Haferflocken mit Joghurt',
        meal: NutritionMeal.breakfast,
        source: null,
        grams: 300,
      );
      final egg = food(
        'Hühnerei',
        meal: NutritionMeal.breakfast,
        position: 1,
        grams: 120,
        pieces: 2,
        pieceGrams: 60,
      );
      await repository.saveEntry('2026-10-11', manual);
      await repository.saveEntry('2026-10-11', egg);
      await repository.saveEntry(
        '2026-10-11',
        food('Lachs', meal: NutritionMeal.dinner),
      );
      await repository.saveEntry(
        '2026-10-12',
        food('Kaffee', meal: NutritionMeal.breakfast, position: 4),
      );

      final copied = await repository.copyMealFromDay(
        fromDate: '2026-10-11',
        toDate: '2026-10-12',
        meal: NutritionMeal.breakfast,
      );

      final entries =
          (await repository.read('2026-10-12')).day.entries
              .where((e) => e.meal == NutritionMeal.breakfast)
              .toList()
            ..sort((a, b) => a.position.compareTo(b.position));
      expect(entries.map((e) => e.productName), [
        'Kaffee',
        'Haferflocken mit Joghurt',
        'Hühnerei',
      ]);
      // Genau die IDs der Kopien, in ihrer Reihenfolge.
      expect(copied, [entries[1].entryId, entries[2].entryId]);
      expect(
        entries.map((e) => e.position).toList(),
        orderedEquals([
          entries[0].position,
          entries[0].position + 1,
          entries[0].position + 2,
        ]),
      );
      final oats = entries[1];
      expect(oats.source, isNull);
      expect(oats.amountGrams, 300);
      expect(oats.entryId, isNot(manual.entryId));
      final copiedEgg = entries[2];
      expect(copiedEgg.pieceCount, 2);
      expect(copiedEgg.pieceGrams, 60);
      expect(copiedEgg.source?.basisGrams, 100);
      expect(copiedEgg.entryId, isNot(egg.entryId));
      // Die Quelle bleibt unverändert.
      expect((await repository.read('2026-10-11')).day.entries, hasLength(3));
    });

    test('copying a meal respects the 200-entry limit', () async {
      final entries = [
        for (var i = 0; i < 199; i++)
          food('Wasser $i', meal: NutritionMeal.snacks, position: i),
      ];
      await repository.saveEntry(
        '2026-10-11',
        food('Hafer', meal: NutritionMeal.breakfast),
      );
      await repository.saveEntry(
        '2026-10-11',
        food('Banane', meal: NutritionMeal.breakfast, position: 1),
      );
      for (final entry in entries) {
        await repository.saveEntry('2026-10-12', entry);
      }

      await expectLater(
        repository.copyMealFromDay(
          fromDate: '2026-10-11',
          toDate: '2026-10-12',
          meal: NutritionMeal.breakfast,
        ),
        throwsA(isA<NutritionValidationException>()),
      );
      expect((await repository.read('2026-10-12')).day.entries, hasLength(199));
    });
  });

  group('label scan confirmation', () {
    NutritionLabelFieldDraft field(double? per100) => NutritionLabelFieldDraft(
      originalValue: per100,
      per100Grams: per100,
      status: per100 == null ? 'Missing' : 'Read',
      evidence: per100 == null ? null : '$per100',
    );

    NutritionLabelScanDraft draft({
      required double? kcal,
      bool canConfirm = true,
    }) => NutritionLabelScanDraft(
      basis: 'Per100Grams',
      servingMassGrams: null,
      kilocalories: field(kcal),
      proteinGrams: field(null),
      carbohydrateGrams: field(null),
      fatGrams: field(null),
      canConfirm: canConfirm,
      provider: 'OpenAI',
      providerModelVersion: 'model',
      parserVersion: 'nutrition-label-v1',
      scannedAtUtc: now,
    );

    test('accepts 0 kcal per 100 g, e.g. a zero drink', () {
      final totals = draft(kcal: 0).confirmedPer100Grams;
      expect(totals, isNotNull);
      expect(totals!.kilocalories, 0);
    });

    test('rejects negative, non-finite and missing energy', () {
      expect(draft(kcal: -1).confirmedPer100Grams, isNull);
      expect(draft(kcal: double.nan).confirmedPer100Grams, isNull);
      expect(draft(kcal: double.infinity).confirmedPer100Grams, isNull);
      expect(draft(kcal: null).confirmedPer100Grams, isNull);
      expect(draft(kcal: 0, canConfirm: false).confirmedPer100Grams, isNull);
    });
  });
}
