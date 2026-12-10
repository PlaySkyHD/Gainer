import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/nutrition/activity_adjustment.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';

import '../../support/contract_fixture.dart';

/// App und Server rechnen den Aktivitätsausgleich gleich
/// (`contracts/fixtures/activity-adjustment.json`, Server:
/// `ActivityAdjustmentFixtureTests`).
void main() {
  for (final testCase in loadFixtureCases('activity-adjustment.json')) {
    test('Fall ${testCase['name']}', () => _verify(testCase));
  }

  final fixture = jsonDecode(
    File('../../contracts/fixtures/activity-adjustment.json')
        .readAsStringSync(),
  ) as Map<String, Object?>;
  for (final item in fixtureList(fixture['series'])) {
    final series = item! as Map<String, Object?>;
    test('Serie ${series['name']}', () => _verifySeries(series));
  }

  test('Algorithmus wie in der Fixture', () {
    expect(fixture['algorithm'], activityAdjustmentAlgorithm);
  });
}

typedef _Inputs = ({
  int? Function(String) energy,
  NutritionDayKind? Function(String) kind,
});

_Inputs _inputs(Object? days) {
  final energy = <String, int>{};
  final kinds = <String, NutritionDayKind>{};
  for (final item in fixtureList(days)) {
    final day = item! as Map<String, Object?>;
    final date = day['date']! as String;
    if (day['activeEnergyKcal'] case final int value) energy[date] = value;
    if (day['kind'] case final String kind) {
      kinds[date] = NutritionDayKind.values.byName(kind);
    }
  }
  return (energy: (date) => energy[date], kind: (date) => kinds[date]);
}

void _verify(Map<String, Object?> testCase) {
  final inputs = _inputs(testCase['days']);
  final result = computeActivityAdjustment(
    enabled: testCase['enabled']! as bool,
    localDate: testCase['date']! as String,
    activeEnergyKcal: inputs.energy,
    dayKind: inputs.kind,
  );
  final expected = testCase['expected']! as Map<String, Object?>;
  expect(result.status.name, expected['status']);
  expect(result.adjustmentKcal, expected['adjustmentKcal']);
  if (result.isOff) {
    expect(result.referenceDate, isNull);
  } else {
    expect(result.referenceDate, expected['referenceDate']);
    expect(result.referenceKind?.name, expected['referenceKind']);
  }
  expect(result.activeEnergyKcal, expected['activeEnergyKcal']);
  expect(result.baselineDays, expected['baselineDays']);
  expect(result.deviationKcal, expected['deviationKcal']);
  expect(result.limited, expected['limited'] ?? false);
  final baseline = expected['baselineKcal'] as num?;
  if (baseline == null) {
    expect(result.baselineKcal, isNull);
  } else {
    expect(result.baselineKcal, closeTo(baseline.toDouble(), 1e-9));
  }
  _verifyTarget(result, testCase['base'], expected['target']);
}

void _verifyTarget(ActivityAdjustment result, Object? base, Object? expected) {
  if (base == null) {
    expect(expected, isNull);
    return;
  }
  final values = base as Map<String, Object?>;
  double number(String key) => (values[key]! as num).toDouble();
  final target = result.applyTo(
    NutritionDayTarget(
      inputMode: NutritionTargetInputMode.grams,
      kilocalories: number('kilocalories'),
      proteinGrams: number('proteinGrams'),
      carbohydrateGrams: number('carbohydrateGrams'),
      fatGrams: number('fatGrams'),
    ),
  );
  final want = expected! as Map<String, Object?>;
  expect(target.kilocalories, (want['kilocalories']! as num).toDouble());
  expect(
    target.carbohydrateGrams,
    (want['carbohydrateGrams']! as num).toDouble(),
  );
  expect(target.proteinGrams, (want['proteinGrams']! as num).toDouble());
  expect(target.fatGrams, (want['fatGrams']! as num).toDouble());
}

void _verifySeries(Map<String, Object?> series) {
  final inputs = _inputs(series['days']);
  // Kalendertage in UTC: Die CI rechnet auch unter TZ=Europe/Berlin, und
  // ein lokales `through` läge dort vor dem UTC-Tag gleichen Datums.
  final from = DateTime.parse('${series['from']! as String}T00:00:00Z');
  final through = DateTime.parse('${series['through']! as String}T00:00:00Z');
  final adjustments = <int>[];
  for (
    var day = from;
    !day.isAfter(through);
    day = DateTime.utc(day.year, day.month, day.day + 1)
  ) {
    final date = day.toIso8601String().substring(0, 10);
    adjustments.add(
      computeActivityAdjustment(
        enabled: series['enabled']! as bool,
        localDate: date,
        activeEnergyKcal: inputs.energy,
        dayKind: inputs.kind,
      ).adjustmentKcal,
    );
  }
  final expected = series['expected']! as Map<String, Object?>;
  expect(adjustments, expected['adjustments']);
  expect(adjustments.fold<int>(0, (a, b) => a + b), expected['sum']);
}
