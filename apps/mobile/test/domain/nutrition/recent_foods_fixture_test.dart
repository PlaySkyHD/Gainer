import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/domain/models/nutrition/recent_foods.dart';

import '../../support/contract_fixture.dart';

/// „Zuletzt verwendet“ rechnet wie der Server (`list_recent_foods`,
/// `GET /nutrition/recent`).
void main() {
  for (final testCase in loadFixtureCases('recent-foods.json')) {
    test('Fall ${testCase['name']}', () => _verify(testCase));
  }
}

void _verify(Map<String, Object?> testCase) {
  final result = recentFoodsFrom([
    for (final item in fixtureList(testCase['days']))
      _day(item! as Map<String, Object?>),
  ], limit: testCase['limit']! as int);
  final expected = fixtureList(testCase['expected']);
  expect(result, hasLength(expected.length));
  for (final (index, item) in expected.indexed) {
    final food = item! as Map<String, Object?>;
    final actual = result[index];
    final label = '${testCase['name']}[$index]';
    expect(actual.entryId, food['entryId'], reason: label);
    expect(actual.name, food['name'], reason: label);
    expect(actual.brand, food['brand'], reason: label);
    expect(actual.source?.barcode, food['barcode'], reason: label);
    expectFixtureNumber(
      actual.per100Grams.kilocalories,
      food['kcalPer100g'],
      '$label kcal',
    );
    expectFixtureNumber(actual.pieceGrams, food['pieceGrams'], '$label piece');
    _expectPortion(actual.last, food['last'], '$label last');
    final byMeal = food['byMeal']! as Map<String, Object?>;
    expect(
      actual.lastByMeal.keys.map(nutritionMealToWire).toSet(),
      byMeal.keys.toSet(),
      reason: label,
    );
    for (final MapEntry(:key, :value) in byMeal.entries) {
      _expectPortion(
        actual.lastByMeal[nutritionMealFromWire(key)]!,
        value,
        '$label $key',
      );
    }
  }
}

void _expectPortion(RecentPortion actual, Object? expected, String label) {
  final portion = expected! as Map<String, Object?>;
  expectFixtureNumber(actual.grams, portion['grams'], '$label grams');
  expectFixtureNumber(actual.pieces, portion['pieces'], '$label pieces');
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
  per100Grams: NutritionTotals(
    kilocalories: (json['kcalPer100g']! as num).toDouble(),
  ),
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
