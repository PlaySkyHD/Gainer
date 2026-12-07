import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/api/api_models.dart';
import 'package:gainer_mobile/data/repositories/nutrition/bls_food_catalog.dart';
import 'package:gainer_mobile/data/repositories/nutrition/caffeine_reference_values.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_payload_codec.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/nutrition/food_search.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_view_model.dart';

const _accountId = '00000000-0000-4000-8000-000000000709';
const _today = '2026-12-06';
const _yesterday = '2026-12-05';

String _id(int value) =>
    '00000000-0000-4000-8000-${value.toString().padLeft(12, '0')}';

NutritionEntry _entry(
  int id, {
  double? caffeine,
  double amountGrams = 100,
  NutritionTime localTime = const NutritionTime(8, 0),
}) => NutritionEntry(
  entryId: _id(id),
  meal: NutritionMeal.breakfast,
  position: 0,
  productName: 'Getränk $id',
  brand: null,
  amountGrams: amountGrams,
  per100Grams: NutritionTotals(kilocalories: 2, caffeineMilligrams: caffeine),
  source: null,
  localTime: localTime,
);

void main() {
  group('Nährwert', () {
    test('Espresso: 60 g mit 133 mg pro 100 g zählen 79,8 mg', () {
      final entry = _entry(1, caffeine: 133, amountGrams: 60);
      expect(entry.totals.caffeineMilligrams, 79.8);
    });

    test('Einträge ohne Angabe zählen nicht als 0 mg', () {
      final day = NutritionDay(
        localDate: _today,
        entries: [_entry(1), _entry(2, caffeine: 80).copyWith(position: 1)],
      );
      expect(day.totals.caffeineMilligrams, 80);
      expect(
        NutritionDay(
          localDate: _today,
          entries: [_entry(1)],
        ).totals.caffeineMilligrams,
        isNull,
      );
    });

    test('−1 und 100.001 mg pro 100 g sind ungültig, 100.000 gilt', () {
      expect(
        () => _entry(1, caffeine: -1),
        throwsA(isA<NutritionValidationException>()),
      );
      expect(
        () => _entry(1, caffeine: 100001),
        throwsA(
          isA<NutritionValidationException>().having(
            (error) => error.fields.keys,
            'fields',
            contains('caffeineMilligrams'),
          ),
        ),
      );
      expect(
        _entry(1, caffeine: 100000).per100Grams.caffeineMilligrams,
        100000,
      );
    });

    test('pro 100 g aus einer Gesamtmenge', () {
      final per100 = calculatePer100Totals(
        amountGrams: 250,
        totals: const NutritionTotals(kilocalories: 0, caffeineMilligrams: 80),
      );
      expect(per100.caffeineMilligrams, 32);
    });
  });

  group('Quellen', () {
    test('Open Food Facts über den Server bringt Koffein pro 100 g mit', () {
      final product = ApiFoodProduct.fromJson({
        'barcode': '4001234567890',
        'productName': 'Energy',
        'basisGrams': 100,
        'kilocaloriesPer100Grams': 45,
        'caffeineMilligramsPer100Grams': 32,
        'qualityIndicators': <String>[],
        'retrievedAtUtc': '2026-12-06T10:00:00Z',
        'isStale': false,
        'source': 'OpenFoodFacts',
      });
      expect(product.caffeineMilligramsPer100Grams, 32);
    });

    LocalFood food(FoodSearchIndex index, String query, String code) =>
        index.search(query).foods.firstWhere((item) => item.code == code);

    test('BLS: Espresso trägt 133 mg, entkoffeinierter Kaffee keinen Wert', () {
      final index = parseBlsCatalog(
        File(BlsFoodCatalog.asset).readAsStringSync(),
      );
      expect(
        food(index, 'Espresso', 'N411100').per100Grams.caffeineMilligrams,
        133,
      );
      final decaf = food(index, 'Kaffee entkoffeiniert', 'N415000');
      expect(decaf.name, 'Kaffee (Getränk) entkoffeiniert');
      expect(decaf.per100Grams.caffeineMilligrams, isNull);
    });

    test('jeder Richtwert-Code steht im BLS-Auszug', () {
      final json = jsonDecode(
        File(BlsFoodCatalog.asset).readAsStringSync(),
      ) as Map<String, dynamic>;
      final codes = {
        for (final row in json['foods'] as List) (row as List).first,
      };
      expect(codes, containsAll(caffeineReferenceValues.keys));
      expect(caffeineReferenceValues, hasLength(8));
    });

    test('andere BLS-Codes bleiben ohne Koffein', () {
      final index = parseBlsCatalog(
        jsonEncode({
          'foods': [
            ['N411100', 'Espresso (Getränk)', 2, 0.4, 0, 0, 0.42, 0.02],
            ['N411200', 'Espresso (Getränk) mit Zucker', 43, 0.4, 10, 0, 0, 0],
          ],
        }),
      );
      expect(
        food(
          index,
          'Espresso Zucker',
          'N411200',
        ).per100Grams.caffeineMilligrams,
        isNull,
      );
    });
  });

  group('Speichern und Sync', () {
    late LocalDatabase database;
    late NutritionRepository repository;
    var nextId = 1000;

    setUp(() {
      database = LocalDatabase(NativeDatabase.memory());
      repository = NutritionRepository(
        store: LocalSyncStore(database: database, accountId: _accountId),
        ids: () => _id(nextId++),
        clock: () => DateTime(2026, 12, 6, 14),
      );
    });

    tearDown(() => database.close());

    test(
      'Koffein kommt im Sync-Payload an, ohne Wert fehlt der Schlüssel',
      () async {
        await repository.saveEntry(_today, _entry(1, caffeine: 133));
        await repository.saveEntry(_today, _entry(2));
        final outbox = await repository.store.readOutbox(
          aggregateType: 'nutrition-day',
        );
        final mutation = outbox.last;
        final payload =
            SyncPayloadCodec.serverPayload(
                  mutation,
                  Map<String, dynamic>.from(mutation.body! as Map),
                  1,
                )!
                as Map<String, dynamic>;
        final entries = {
          for (final entry in (payload['entries'] as List).cast<Map>())
            entry['entryId']: entry,
        };
        expect(entries[_id(1)]!['caffeineMilligramsPer100Grams'], 133);
        expect(
          entries[_id(2)]!.containsKey('caffeineMilligramsPer100Grams'),
          isFalse,
        );
      },
    );

    test('Bereich und Koffein-Grenzen werden lokal gelesen', () async {
      expect(await repository.readCaffeineBounds(), (first: null, last: null));
      await repository.saveEntry(
        '2026-11-20',
        _entry(1, caffeine: 200, localTime: const NutritionTime(22, 0)),
      );
      await repository.saveEntry('2026-11-25', _entry(2));
      await repository.saveEntry(_yesterday, _entry(3, caffeine: 80));
      await repository.saveEntry('2026-12-24', _entry(4, caffeine: 0));

      final days = await repository.readDaysBetween('2026-11-28', _today);
      expect(days.map((day) => day.localDate), [_yesterday]);
      // Ein Tag ohne Koffeinwert zählt nicht, ein Eintrag mit 0 mg schon.
      expect(await repository.readCaffeineBounds(), (
        first: '2026-11-20',
        last: '2026-12-24',
      ));
    });

    test('Restkoffein von vor drei Tagen zählt im View-Model', () async {
      // Bisher zählte nur der Vortag; jetzt das 7-Tage-Fenster.
      await repository.saveEntry(
        '2026-12-03',
        _entry(1, caffeine: 25600, localTime: const NutritionTime(0, 0)),
      );
      final viewModel = NutritionViewModel(
        repository: repository,
        localDate: _today,
      );
      addTearDown(viewModel.dispose);
      await viewModel.load();

      // 25.600 mg · 0,5^(72 / 5) ≈ 1,2 mg um 00:00 von heute.
      final curve = viewModel.caffeineCurve!;
      expect(curve.milligramsAt(0), 1);
      expect(curve.visible, isTrue);
    });

    test('das View-Model rechnet die Kurve mit dem Vortag', () async {
      await repository.saveEntry(
        _yesterday,
        _entry(1, caffeine: 200, localTime: const NutritionTime(22, 0)),
      );
      final viewModel = NutritionViewModel(
        repository: repository,
        localDate: _today,
      );
      addTearDown(viewModel.dispose);
      await viewModel.load();

      final curve = viewModel.caffeineCurve!;
      expect(curve.visible, isTrue);
      expect(curve.dailyTotalMilligrams, 0);
      expect(curve.milligramsAt(0), 152);
    });
  });
}
