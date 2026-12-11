import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition_averages.dart';

NutritionDay day(
  String date,
  double kcal, {
  double protein = 100,
  double carbs = 200,
  double fat = 60,
  double? fiber,
}) => NutritionDay(
  localDate: date,
  entries: [
    NutritionEntry(
      entryId:
          '00000000-0000-4000-8000-${date.replaceAll('-', '').padLeft(12, '0')}',
      meal: NutritionMeal.lunch,
      position: 0,
      productName: 'Essen',
      brand: null,
      amountGrams: 100,
      per100Grams: NutritionTotals(
        kilocalories: kcal,
        proteinGrams: protein,
        carbohydrateGrams: carbs,
        fatGrams: fat,
        fiberGrams: fiber,
      ),
      source: null,
    ),
  ],
);

NutritionTargetVersion target(
  String id,
  double kcal, {
  required String from,
  String? until,
}) => NutritionTargetVersion(
  targetVersionId: id,
  name: 'Ziel $id',
  category: NutritionTargetCategory.custom,
  effectiveFrom: from,
  effectiveUntil: until,
  inputMode: NutritionTargetInputMode.grams,
  kilocalories: kcal,
  proteinGrams: 150,
  carbohydrateGrams: 250,
  fatGrams: 70,
  proteinPercent: null,
  carbohydratePercent: null,
  fatPercent: null,
);

void main() {
  const today = '2026-10-19';
  final schedule = NutritionTargetSchedule(
    versions: [target('a', 2300, from: '2026-09-01')],
  );

  // Arbeitsbeispiel aus der Spezifikation: 5 von 7 Tagen erfasst.
  final week = [
    day('2026-10-13', 2000, protein: 120, carbs: 250, fat: 70),
    day('2026-10-14', 2300, protein: 150, carbs: 260, fat: 80),
    day('2026-10-15', 2530, protein: 160, carbs: 300, fat: 90),
    day('2026-10-17', 2070, protein: 140, carbs: 230, fat: 70),
    day('2026-10-19', 1900, protein: 130, carbs: 200, fat: 60),
  ];

  test('fiber is averaged only over logged days with fiber', () {
    final result = NutritionAverages.compute(
      days: [
        day('2026-10-13', 2000, fiber: 20),
        day('2026-10-14', 2000, fiber: 25),
        day('2026-10-15', 2000, fiber: 30),
        day('2026-10-16', 2000),
        day('2026-10-17', 2000),
        day('2026-10-18', 2000),
        day('2026-10-19', 2000),
      ],
      schedule: schedule,
      today: today,
      windowDays: 7,
    );
    expect(result.loggedDays, 7);
    expect(result.averageFiberGrams, 25);
  });

  test('an empty stored today (all entries removed) does not count', () {
    final result = NutritionAverages.compute(
      days: [
        ...week.take(4),
        NutritionDay(localDate: today, entries: const []),
      ],
      schedule: schedule,
      today: today,
      windowDays: 7,
    );
    expect(result.includesToday, isFalse);
    expect(result.loggedDays, 4);
  });

  test('just outside the 10 percent band is not within target', () {
    final result = NutritionAverages.compute(
      days: [day('2026-10-18', 2531), day('2026-10-17', 2069)],
      schedule: schedule,
      today: today,
      windowDays: 7,
    );
    expect(result.daysWithinTarget, 0);
    expect(result.daysWithTarget, 2);
  });

  test('shiftLocalDate crosses month and year borders', () {
    expect(shiftLocalDate('2026-03-01', -1), '2026-02-28');
    expect(shiftLocalDate('2026-01-01', -1), '2025-12-31');
    expect(shiftLocalDate('2026-10-19', -29), '2026-09-20');
  });
}
