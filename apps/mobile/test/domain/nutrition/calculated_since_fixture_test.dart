import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/domain/models/nutrition/recalculation_hint.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';

import '../../support/contract_fixture.dart';

/// Umschalten des Aktivitätsausgleichs setzt eine berechnete Zielphase fort,
/// in App und Server gleich (`contracts/fixtures/calculated-since.json`,
/// Server: `CalculatedSinceFixtureTests`).
void main() {
  for (final testCase in loadFixtureCases('calculated-since.json')) {
    test('Fall ${testCase['name']}', () {
      final schedule = NutritionTargetSchedule(
        versions: [
          for (final (index, item)
              in (testCase['versions']! as List<Object?>).indexed)
            _version(index, item! as Map<String, Object?>),
        ],
      );

      expect(
        RecalculationHints.phaseStart(
          schedule,
          LocalDay.parse(testCase['today']! as String),
        )?.effectiveFrom,
        testCase['expected'],
      );
    });
  }
}

NutritionTargetVersion _version(int index, Map<String, Object?> item) {
  final calculated = item['origin'] == 'calculated';
  return NutritionTargetVersion(
    targetVersionId: '00000000-0000-4000-8000-00000000000$index',
    name: 'Ziel',
    category: NutritionTargetCategory.values.first,
    effectiveFrom: item['effectiveFrom']! as String,
    effectiveUntil: item['effectiveUntil'] as String?,
    inputMode: NutritionTargetInputMode.grams,
    kilocalories: 2000,
    proteinGrams: 150,
    carbohydrateGrams: 200,
    fatGrams: 60,
    proteinPercent: null,
    carbohydratePercent: null,
    fatPercent: null,
    origin: calculated
        ? NutritionTargetVersion.calculatedOrigin
        : NutritionTargetVersion.manualOrigin,
    algorithmVersion: calculated ? 'kcal-calc-v1' : null,
    reason: calculated ? 'Berechnet' : null,
    derivation: item['derivation'] as Map<String, Object?>?,
    activityAdjustment: item['activityAdjustment']! as bool,
  );
}
