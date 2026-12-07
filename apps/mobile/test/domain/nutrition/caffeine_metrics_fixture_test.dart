import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/nutrition/caffeine_curve.dart';
import 'package:gainer_mobile/domain/models/nutrition/caffeine_metrics.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';

import '../../support/contract_fixture.dart';

/// Die Koffein-Kennzahlen der App rechnen wie `CaffeineMetrics` im Backend
/// (`get_caffeine_timeline` `summary`); beide prüft
/// `contracts/fixtures/caffeine-metrics.json`.
void main() {
  for (final testCase in loadFixtureCases('caffeine-metrics.json')) {
    test('Fall ${testCase['name']}', () => _verify(testCase));
  }
}

/// Beliebiger Bezugstag; die Fixture legt alles relativ zu ihm fest.
final _anchor = CaffeineTimeline.dayNumberOf('2026-12-07');

int _minute(Object? value) {
  final map = value! as Map<String, Object?>;
  final time = NutritionTime.parse(map['time']! as String);
  return (_anchor + (map['dayOffset']! as int)) *
          CaffeineTimeline.minutesPerDay +
      time.hour * 60 +
      time.minute;
}

void _verify(Map<String, Object?> testCase) {
  final settings = CaffeineSettings(
    halfLifeHours: (testCase['halfLifeHours']! as num).toDouble(),
    bedtime: NutritionTime.parse(testCase['bedtime']! as String),
    toleranceMilligrams: testCase['toleranceMilligrams']! as int,
  );
  final timeline = CaffeineTimeline(
    doses: [
      for (final entry in fixtureList(testCase['entries']))
        if ((entry! as Map<String, Object?>)['caffeineMilligrams']
            case final num milligrams)
          (minute: _minute(entry), milligrams: milligrams.toDouble()),
    ],
    settings: settings,
    now: _minute(testCase['now']),
  );
  final period = testCase['period']! as Map<String, Object?>;
  final first = testCase['firstCaffeineDayOffset'] as int?;
  final metrics = CaffeineMetrics.compute(
    timeline: timeline,
    firstDay: _anchor + (period['firstDayOffset']! as int),
    dayCount: period['dayCount']! as int,
    firstCaffeineDay: first == null ? null : _anchor + first,
  );

  final expected = testCase['expected'] as Map<String, Object?>?;
  if (expected == null) {
    expect(metrics, isNull);
    return;
  }
  expect(metrics, isNotNull);
  final actual = metrics!;
  expect(
    actual.averageLevel,
    closeTo((expected['exactAverageLevel']! as num).toDouble(), 1e-4),
  );
  expect(actual.averageLevelMilligrams, expected['averageLevelMilligrams']);
  expect(actual.nightsOverTolerance, expected['nightsOverTolerance']);
  expect(actual.nightsCounted, expected['nightsCounted']);
  expect(actual.daysNeverZero, expected['daysNeverZero']);
  expect(actual.daysCounted, expected['daysCounted']);
  expect(
    actual.averageDailyTotalMilligrams,
    expected['averageDailyTotalMilligrams'],
  );
  expect(actual.daysWithCaffeine, expected['daysWithCaffeine']);
}
