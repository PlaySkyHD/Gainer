import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/nutrition/caffeine_curve.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition_averages.dart'
    show shiftLocalDate;

import '../../support/contract_fixture.dart';

/// Die Koffeinkurve der App rechnet wie `CaffeineTimeline` im Backend
/// (`get_caffeine`, `get_caffeine_timeline`); beide prüft
/// `contracts/fixtures/caffeine-curve.json`.
void main() {
  for (final testCase in loadFixtureCases('caffeine-curve.json')) {
    test('Fall ${testCase['name']}', () => _verify(testCase));
  }

  const day = '2026-10-12';

  test('ohne Uhrzeit zählt die Standardzeit der Mahlzeit', () {
    final curve = _timeline([
      NutritionDay(
        localDate: day,
        entries: [_entry('a', 0, null, 100, meal: NutritionMeal.lunch)],
      ),
    ]).day(day);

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
    final curve = _timeline([
      NutritionDay(localDate: day, entries: [espresso]),
    ]).day(day);

    expect(curve.remainingAt(480), closeTo(79.8, 1e-9));
    expect(curve.dailyTotalMilligrams, 80);
  });

  test('Punkte setzen den Sprung genau auf die Dose und auf jetzt', () {
    final timeline = _timeline([
      NutritionDay(
        localDate: day,
        entries: [_entry('a', 0, const NutritionTime(15, 0), 150)],
      ),
    ], now: DateTime(2026, 10, 12, 12));
    final start = CaffeineTimeline.minuteOfDate(day);
    final samples = timeline.samples(
      from: start,
      to: start + 1560,
      step: 10,
      value: timeline.withPlannedAt,
    );

    expect(samples.first.minute, start);
    expect(samples.last.minute, start + 1560);
    expect(
      samples.map((s) => s.minute),
      containsAll([start + 899, start + 900]),
    );
    expect(samples.map((s) => s.minute), contains(start + 720));
    expect(timeline.hasPlannedThrough(start + 899), isFalse);
    expect(timeline.hasPlannedThrough(start + 900), isTrue);
  });

  test('gezeichnet liegt die Kurve unter 0,5 mg auf der Nulllinie', () {
    expect(CaffeineTimeline.plotted(0.49), 0);
    expect(CaffeineTimeline.plotted(0.5), 0.5);
  });

  test('Tageszahl und Datum sind umkehrbar, auch über die Zeitumstellung', () {
    for (final date in ['2026-03-29', '2026-10-25', '2024-02-29']) {
      expect(
        CaffeineTimeline.dateOfDayNumber(CaffeineTimeline.dayNumberOf(date)),
        date,
      );
    }
    expect(
      CaffeineTimeline.dayNumberOf('2026-03-30') -
          CaffeineTimeline.dayNumberOf('2026-03-29'),
      1,
    );
  });
}

CaffeineTimeline _timeline(List<NutritionDay> days, {DateTime? now}) =>
    CaffeineTimeline.fromDays(
      days: days,
      settings: const CaffeineSettings(),
      now: now ?? DateTime(2026, 10, 13, 23),
    );

const _fixtureDay = '2026-10-12';

void _verify(Map<String, Object?> testCase) {
  final settings = CaffeineSettings(
    halfLifeHours: (testCase['halfLifeHours']! as num).toDouble(),
    bedtime: NutritionTime.parse(testCase['bedtime']! as String),
    toleranceMilligrams: testCase['toleranceMilligrams']! as int,
  );
  final byOffset = <int, List<NutritionEntry>>{};
  for (final (index, item) in fixtureList(testCase['entries']).indexed) {
    final entry = item! as Map<String, Object?>;
    (byOffset[entry['dayOffset']! as int] ??= []).add(
      _entry(
        'e-$index',
        index,
        NutritionTime.parse(entry['time']! as String),
        (entry['caffeineMilligrams'] as num?)?.toDouble(),
      ),
    );
  }
  final days = [
    for (final MapEntry(key: offset, value: entries) in byOffset.entries)
      NutritionDay(
        localDate: shiftLocalDate(_fixtureDay, offset),
        entries: entries,
      ),
  ];
  final start = CaffeineTimeline.minuteOfDate(_fixtureDay);
  final probe = CaffeineTimeline(
    doses: [for (final day in days) ...CaffeineTimeline.dosesOf(day)],
    settings: settings,
    now: 0,
  ).day(_fixtureDay);
  final now = switch (testCase['now']) {
    final Map<String, Object?> value =>
      start +
          (value['dayOffset']! as int) * CaffeineTimeline.minutesPerDay +
          _minuteOf(value['time']! as String),
    _ => [
      start + probe.endMinute,
      for (final day in days)
        ...CaffeineTimeline.dosesOf(day).map((d) => d.minute),
    ].reduce((a, b) => a > b ? a : b),
  };
  final timeline = CaffeineTimeline(
    doses: [for (final day in days) ...CaffeineTimeline.dosesOf(day)],
    settings: settings,
    now: now,
  );
  final curve = timeline.day(_fixtureDay);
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
  for (final item in fixtureList(expected['lines'] ?? const <Object?>[])) {
    final line = item! as Map<String, Object?>;
    final minute = start + (line['minute']! as int);
    final reason = 'Minute ${line['minute']}';
    expect(timeline.actualAt(minute).round(), line['actual'], reason: reason);
    expect(timeline.mainAt(minute).round(), line['main'], reason: reason);
    expect(
      timeline.withPlannedAt(minute).round(),
      line['withPlanned'],
      reason: reason,
    );
  }
  for (final item in fixtureList(expected['exact'] ?? const <Object?>[])) {
    final exact = item! as Map<String, Object?>;
    final minute = start + (exact['minute']! as int);
    expect(
      timeline.actualAt(minute),
      closeTo((exact['actual']! as num).toDouble(), 1e-4),
      reason: 'Minute ${exact['minute']}',
    );
  }
}

int _minuteOf(String time) {
  final parsed = NutritionTime.parse(time);
  return parsed.hour * 60 + parsed.minute;
}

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
