import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/nutrition/caffeine_curve.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';

import '../../support/contract_fixture.dart';

/// Die Koffeinkurve der App rechnet wie `CaffeineCurve` im Backend
/// (`get_caffeine`); beide prüft `contracts/fixtures/caffeine-curve.json`.
void main() {
  for (final testCase in loadFixtureCases('caffeine-curve.json')) {
    test('Fall ${testCase['name']}', () => _verify(testCase));
  }

  test('ohne Uhrzeit zählt die Standardzeit der Mahlzeit', () {
    final curve = CaffeineCurve.fromEntries(
      day: [_entry('a', 0, null, 100, meal: NutritionMeal.lunch)],
      previousDay: const [],
      settings: const CaffeineSettings(),
    );

    expect(curve.milligramsAt(719), 0);
    expect(curve.milligramsAt(720), 100);
  });

  test('skaliert Koffein mit der Menge des Eintrags', () {
    final espresso = NutritionEntry(
      entryId: 'espresso',
      meal: NutritionMeal.breakfast,
      position: 0,
      productName: 'Espresso',
      brand: null,
      amountGrams: 60,
      per100Grams: const NutritionTotals(
        kilocalories: 2,
        caffeineMilligrams: 133,
      ),
      source: null,
      localTime: const NutritionTime(8, 0),
    );
    final curve = CaffeineCurve.fromEntries(
      day: [espresso],
      previousDay: const [],
      settings: const CaffeineSettings(),
    );

    expect(curve.remainingAt(480), closeTo(79.8, 1e-9));
    expect(curve.dailyTotalMilligrams, 80);
  });

  test('Punkte reichen von 00:00 bis zum Kurvenende', () {
    final curve = CaffeineCurve.fromEntries(
      day: [_entry('a', 0, const NutritionTime(15, 0), 150)],
      previousDay: const [],
      settings: const CaffeineSettings(bedtime: NutritionTime(1, 0)),
    );
    final samples = curve.samples();

    expect(samples.first.minute, 0);
    expect(samples.last.minute, 1560);
    expect(samples.map((s) => s.minute), contains(900));
  });
}

void _verify(Map<String, Object?> testCase) {
  final settings = CaffeineSettings(
    halfLifeHours: (testCase['halfLifeHours']! as num).toDouble(),
    bedtime: NutritionTime.parse(testCase['bedtime']! as String),
    toleranceMilligrams: testCase['toleranceMilligrams']! as int,
  );
  List<NutritionEntry> entries(String key) => [
    for (final (index, item) in fixtureList(testCase[key]).indexed)
      _fixtureEntry('$key-$index', index, item! as Map<String, Object?>),
  ];
  final curve = CaffeineCurve.fromEntries(
    day: entries('day'),
    previousDay: entries('previousDay'),
    settings: settings,
  );
  final expected = testCase['expected']! as Map<String, Object?>;

  expect(curve.dailyTotalMilligrams, expected['dailyTotalMilligrams']);
  expect(curve.visible, expected['visible']);
  expect(curve.bedtimeMinute, expected['bedtimeMinute']);
  expect(curve.bedtimeMilligrams, expected['bedtimeMilligrams']);
  expect(curve.endMinute, expected['endMinute']);
  expect(curve.overTolerance, expected['overTolerance']);
  expect(curve.overDailyLimit, expected['overDailyLimit']);
  for (final item in fixtureList(expected['samples'])) {
    final sample = item! as Map<String, Object?>;
    final minute = sample['minute']! as int;
    expect(
      curve.milligramsAt(minute),
      sample['milligrams'],
      reason: 'Minute $minute',
    );
  }
}

NutritionEntry _fixtureEntry(
  String id,
  int position,
  Map<String, Object?> item,
) => _entry(
  id,
  position,
  NutritionTime.parse(item['time']! as String),
  (item['caffeineMilligrams'] as num?)?.toDouble(),
);

/// Eintrag über 100 g, damit Koffein pro 100 g der Menge entspricht.
NutritionEntry _entry(
  String id,
  int position,
  NutritionTime? time,
  double? caffeine, {
  NutritionMeal meal = NutritionMeal.snacks,
}) => NutritionEntry(
  entryId: id,
  meal: meal,
  position: position,
  productName: 'Getränk',
  brand: null,
  amountGrams: 100,
  per100Grams: NutritionTotals(kilocalories: 0, caffeineMilligrams: caffeine),
  source: null,
  localTime: time,
);
