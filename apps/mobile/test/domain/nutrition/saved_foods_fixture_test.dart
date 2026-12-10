import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/domain/models/nutrition/saved_food.dart';

import '../../support/contract_fixture.dart';

/// Gespeicherte Lebensmittel prüfen und rechnen wie der Server
/// (`SavedFoodsFixtureTests`): Validierung, Standardmenge, Snapshot,
/// `valuesEditedByUser` und Liste.
void main() {
  final baseFood =
      (jsonDecode(
            File('../../contracts/fixtures/saved-foods.json')
                .readAsStringSync(),
          ) as Map<String, Object?>)['baseFood']!
          as Map<String, Object?>;

  for (final testCase in loadFixtureCases('saved-foods.json')) {
    test('Fall ${testCase['name']}', () {
      switch (testCase['kind']) {
        case 'validate':
          _verifyValidation(testCase, baseFood);
        case 'defaultAmount':
          _verifyDefaultAmount(testCase);
        case 'entryFood':
          _verifyEntryFood(testCase);
        case 'valuesEdited':
          _verifyValuesEdited(testCase);
        case 'list':
          _verifyList(testCase);
        case 'rounded':
          _verifyRounded(testCase, baseFood);
        default:
          fail('Unbekannte Art ${testCase['kind']}');
      }
    });
  }

  test('Text wird getrimmt, fehlende Werte bleiben fehlend', () {
    final food = SavedFood(
      name: '  Skyr  ',
      brand: '   ',
      per100Grams: const NutritionTotals(kilocalories: 63),
      portions: const [SavedFoodPortion(label: ' Becher ', grams: 150)],
      barcodes: const [' 4006040000001 '],
    );

    expect(food.name, 'Skyr');
    expect(food.brand, isNull);
    expect(food.category, SavedFoodCategory.other);
    expect(food.per100Grams.proteinGrams, isNull);
    expect(food.portions.single.label, 'Becher');
    expect(food.barcodes, ['4006040000001']);
    final json = food.toJson();
    expect(json['per100Grams'], containsPair('proteinGrams', null));
    expect(SavedFood.fromJson(_decoded(json)).toJson(), json);
  });

  test('Kategorien haben deutsche Namen in Vertragsreihenfolge', () {
    expect(
      [for (final c in SavedFoodCategory.values) c.wireName],
      [
        'FruitVegetables',
        'BreadGrainsSides',
        'DairyEggs',
        'MeatFish',
        'LegumesNutsTofu',
        'SnacksSweets',
        'Drinks',
        'Supplements',
        'Other',
      ],
    );
    expect(
      SavedFoodCategory.legumesNutsTofu.label,
      'Hülsenfrüchte, Nüsse & Tofu',
    );
    expect(SavedFoodCategory.other.label, 'Sonstiges');
  });
}

void _verifyValidation(
  Map<String, Object?> testCase,
  Map<String, Object?> baseFood,
) {
  final food = {...baseFood, ...(testCase['changes']! as Map<String, Object?>)};
  final expected = [
    for (final key in fixtureList(testCase['errors'])) key! as String,
  ];
  try {
    SavedFood.fromJson(_decoded(_expanded(food)));
    expect(<String>[], expected, reason: '${testCase['name']}');
  } on NutritionValidationException catch (error) {
    expect(
      error.fields.keys.toList()..sort(),
      expected,
      reason: '${testCase['name']}',
    );
  }
}

void _verifyRounded(
  Map<String, Object?> testCase,
  Map<String, Object?> baseFood,
) {
  final food = SavedFood.fromJson(
    _decoded({...baseFood, ...(testCase['changes']! as Map<String, Object?>)}),
  );

  final expected = testCase['expected']! as Map<String, Object?>;
  final per100 = expected['per100Grams']! as Map<String, Object?>;
  final label = '${testCase['name']}';
  // Exakt, ohne die Rundung von expectFixtureNumber: Sie verdeckte sonst
  // eine fehlende Rundung im Modell.
  final values = food.per100Grams;
  expect(
    {
      'kilocalories': values.kilocalories,
      'proteinGrams': values.proteinGrams,
      'carbohydrateGrams': values.carbohydrateGrams,
      'fatGrams': values.fatGrams,
      'saltGrams': values.saltGrams,
      'fiberGrams': values.fiberGrams,
      'caffeineMilligrams': values.caffeineMilligrams,
    },
    {
      for (final MapEntry(:key, :value) in per100.entries)
        key: (value as num?)?.toDouble(),
    },
    reason: label,
  );
  expect(
    [
      for (final portion in food.portions)
        {'label': portion.label, 'grams': portion.grams},
    ],
    [
      for (final item in fixtureList(
        expected['portions'],
      ).cast<Map<String, Object?>>())
        {'label': item['label'], 'grams': (item['grams']! as num).toDouble()},
    ],
    reason: label,
  );
}

void _verifyDefaultAmount(Map<String, Object?> testCase) {
  final food = testCase['food']! as Map<String, Object?>;
  final saved = SavedFood(
    name: food['name']! as String,
    brand: food['brand'] as String?,
    per100Grams: const NutritionTotals(kilocalories: 100),
    portions: [
      for (final item in fixtureList(
        food['portions'],
      ).cast<Map<String, Object?>>())
        SavedFoodPortion(
          label: item['label']! as String,
          grams: (item['grams']! as num).toDouble(),
        ),
    ],
    barcodes: [
      for (final item in fixtureList(food['barcodes'])) item! as String,
    ],
  );
  final days = [
    for (final item in fixtureList(testCase['days']))
      _day(item! as Map<String, Object?>),
  ];

  final amount = savedFoodDefaultAmounts([
    (id: 'food', value: saved),
  ], days)['food']!;

  final expected = testCase['expected']! as Map<String, Object?>;
  final label = '${testCase['name']}';
  expectFixtureNumber(amount.grams, expected['grams'], '$label grams');
  expectFixtureNumber(amount.pieces, expected['pieces'], '$label pieces');
  expectFixtureNumber(
    amount.pieceGrams,
    expected['pieceGrams'],
    '$label piece',
  );
}

void _verifyEntryFood(Map<String, Object?> testCase) {
  final food = SavedFood.fromJson(_decoded(testCase['food']));
  final result = food.entryFood(
    scannedBarcode: testCase['scannedBarcode'] as String?,
  );

  final expected = testCase['expected']! as Map<String, Object?>;
  final label = '${testCase['name']}';
  expect(result.name, expected['name'], reason: label);
  expect(result.brand, expected['brand'], reason: label);
  expect(result.source.provider, expected['provider'], reason: label);
  expect(result.source.barcode, expected['barcode'], reason: label);
  expect(result.source.retrievedAtUtc, switch (expected['retrievedAtUtc']) {
    null => isNull,
    final String value => DateTime.parse(value),
    _ => fail('$label: retrievedAtUtc'),
  }, reason: label);
  expectFixtureNumber(
    result.source.basisGrams,
    expected['basisGrams'],
    '$label basis',
  );
  _expectPer100(
    result.per100Grams,
    expected['per100Grams']! as Map<String, Object?>,
    label,
  );
}

void _verifyValuesEdited(Map<String, Object?> testCase) {
  final origin = SavedFoodOrigin.fromWire(testCase['origin'])!;
  SavedFood withOrigin(Object? json) => SavedFood.fromJson(
    _decoded({
      ...(json! as Map<String, Object?>),
      'origin': origin.wireName,
      'sourceProvider': origin == SavedFoodOrigin.own
          ? null
          : 'Open Food Facts',
    }),
  );
  final previous = testCase['previous'] == null
      ? null
      : withOrigin(testCase['previous']);
  final next = withOrigin(testCase['next']);

  expect(
    savedFoodValuesEditedByUser(origin, next, previous),
    testCase['expected'],
    reason: '${testCase['name']}',
  );
}

void _verifyList(Map<String, Object?> testCase) {
  final query = testCase['query'] as String?;
  final foods = [
    for (final item in fixtureList(
      testCase['foods'],
    ).cast<Map<String, Object?>>())
      (
        id: item['savedFoodId']! as String,
        value: SavedFood(
          name: item['name']! as String,
          brand: item['brand'] as String?,
          category: SavedFoodCategory.fromWire(item['category'])!,
          per100Grams: const NutritionTotals(kilocalories: 100),
        ),
      ),
  ];

  final result = foods.where((food) => food.value.matchesQuery(query)).toList()
    ..sort(compareSavedFoods);

  expect(
    [for (final food in result) food.id],
    fixtureList(testCase['expected']),
    reason: '${testCase['name']}',
  );
}

void _expectPer100(
  NutritionTotals actual,
  Map<String, Object?> expected,
  String label,
) {
  expectFixtureNumber(actual.kilocalories, expected['kilocalories'], label);
  expectFixtureNumber(actual.proteinGrams, expected['proteinGrams'], label);
  expectFixtureNumber(
    actual.carbohydrateGrams,
    expected['carbohydrateGrams'],
    label,
  );
  expectFixtureNumber(actual.fatGrams, expected['fatGrams'], label);
  expectFixtureNumber(actual.saltGrams, expected['saltGrams'], label);
  expectFixtureNumber(actual.fiberGrams, expected['fiberGrams'], label);
  expectFixtureNumber(
    actual.caffeineMilligrams,
    expected['caffeineMilligrams'],
    label,
  );
}

NutritionDay _day(Map<String, Object?> json) => NutritionDay(
  localDate: json['localDate']! as String,
  entries: [
    for (final item in fixtureList(json['entries']))
      _entry(item! as Map<String, Object?>),
  ],
);

NutritionEntry _entry(Map<String, Object?> json) => NutritionEntry(
  entryId: json['entryId']! as String,
  meal: nutritionMealFromWire(json['meal']! as String),
  position: json['position']! as int,
  productName: json['name']! as String,
  brand: json['brand'] as String?,
  amountGrams: (json['grams']! as num).toDouble(),
  per100Grams: const NutritionTotals(kilocalories: 100),
  source: json['manual'] == true
      ? null
      : NutritionSource(
          provider: 'Open Food Facts',
          barcode: json['barcode'] as String?,
          basisGrams: 100,
        ),
  pieceGrams: (json['pieceGrams'] as num?)?.toDouble(),
  pieceCount: (json['pieces'] as num?)?.toDouble(),
);

/// Ersetzt `{"repeat": z, "count": n}` durch n-mal z, auch in Listen und
/// verschachtelten Objekten.
Object? _expanded(Object? value) => switch (value) {
  {'repeat': final String character, 'count': final int count} =>
    character * count,
  final Map<String, Object?> map => {
    for (final entry in map.entries) entry.key: _expanded(entry.value),
  },
  final List<Object?> list => [for (final item in list) _expanded(item)],
  _ => value,
};

/// Wie vom Server oder aus der Datenbank gelesen.
Map<String, dynamic> _decoded(Object? value) =>
    jsonDecode(jsonEncode(value)) as Map<String, dynamic>;
