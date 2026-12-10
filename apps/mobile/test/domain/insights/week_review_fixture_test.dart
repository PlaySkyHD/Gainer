import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/domain/models/health/daily_activity.dart';
import 'package:gainer_mobile/domain/models/insights/week_review.dart';
import 'package:gainer_mobile/domain/models/nutrition/day_target.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/domain/models/training/exercise_catalog_model.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';

import '../../support/contract_fixture.dart';

/// Die Wochenrückschau rechnet wie der Server (`get_week_review`).
void main() {
  test('Fixture hat die Version des Modells', () {
    final fixture = jsonDecode(
      File('../../contracts/fixtures/week-review.json').readAsStringSync(),
    ) as Map<String, Object?>;
    expect(fixture['algorithmVersion'], WeekReview.algorithmVersion);
  });

  for (final testCase in loadFixtureCases('week-review.json')) {
    test('Fall ${testCase['name']}', () => _verify(testCase));
  }
}

void _verify(Map<String, Object?> testCase) {
  expect(testCase['timeZone'], 'Europe/Berlin');
  final review = computeWeekReview(_input(testCase));
  final expected = testCase['expected']! as Map<String, Object?>;

  expect(review.weekEnd.toIso(), expected['weekEnd']);
  expect(review.hasData, expected['hasData']);
  _expectTraining(review.training, expected['training']);
  _expectNutrition(review.nutrition, expected['nutrition']);
  _expectWeight(review.weight, expected['weight']);
  _expectCardio(review.cardio, expected['cardio']);
  _expectAverage(review.steps, expected['steps'], 'averageSteps');
  _expectAverage(review.water, expected['water'], 'averageMilliliters');
  final unit = testCase['weightUnit'] == 'lb' ? WeightUnit.lbs : WeightUnit.kg;
  expect(weekReviewSummary(review, unit), expected['summary']);
  _expectDays(review.days, expected['days']);
  _expectDaysMatchWeek(review);
}

void _expectDays(List<WeekReviewDay> actual, Object? expected) {
  final want = fixtureList(expected);
  expect(actual, hasLength(want.length), reason: 'days');
  for (final (index, item) in want.indexed) {
    final day = actual[index];
    expect(
      {
        'date': day.date.toIso(),
        'workouts': day.workouts,
        'kilocalories': day.kilocalories,
        'proteinGrams': day.proteinGrams,
        'calories': day.calories?.name,
        'protein': day.protein?.name,
        'steps': day.steps,
        'cardioMinutes': day.cardioMinutes,
      },
      item,
      reason: 'days[$index]',
    );
  }
}

/// Die Tage ergeben die Wochenwerte: Trainingstage, Zieltage, Schritt- und
/// Ernährungstage.
void _expectDaysMatchWeek(WeekReview review) {
  final days = review.days;
  int count(bool Function(WeekReviewDay day) test) => days.where(test).length;
  bool rated(WeekReviewTargetStatus? status) =>
      status == WeekReviewTargetStatus.hit ||
      status == WeekReviewTargetStatus.missed;
  expect(
    [for (final day in days) day.date],
    [for (var i = 0; i < 7; i++) review.weekStart.addDays(i)],
  );
  expect(count((day) => day.workouts > 0), review.training?.trainingDays ?? 0);
  expect(
    days.fold(0, (sum, day) => sum + day.workouts),
    review.training?.workouts ?? 0,
  );
  final nutrition = review.nutrition;
  expect(count((day) => day.kilocalories != null), nutrition?.loggedDays ?? 0);
  expect(
    count((day) => day.calories == WeekReviewTargetStatus.hit),
    nutrition?.caloriesHitDays ?? 0,
  );
  expect(
    count((day) => rated(day.calories)),
    nutrition?.caloriesTargetDays ?? 0,
  );
  expect(
    count((day) => day.protein == WeekReviewTargetStatus.hit),
    nutrition?.proteinHitDays ?? 0,
  );
  expect(count((day) => rated(day.protein)), nutrition?.proteinTargetDays ?? 0);
  expect(count((day) => day.steps != null), review.steps?.days ?? 0);
  expect(days.any((day) => day.cardioMinutes != null), review.cardio != null);
}

WeekReviewInput _input(Map<String, Object?> testCase) {
  final targets = [
    for (final (index, item) in fixtureList(
      testCase['nutritionTargets'],
    ).indexed)
      _target('$index', item! as Map<String, Object?>),
  ];
  return WeekReviewInput(
    weekStart: LocalDay.parse(testCase['weekStart']! as String),
    workouts: [
      for (final item in fixtureList(testCase['workouts']))
        Workout.fromJson({
          ...item! as Map<String, Object?>,
          'previousValueSource': 'exercise',
        }),
    ],
    catalog: [
      for (final item in fixtureList(testCase['exercises']))
        _exercise(item! as Map<String, Object?>),
    ],
    weeklyGoal: testCase['weeklyGoal'] as int?,
    nutritionDays: [
      for (final item in fixtureList(testCase['nutritionDays']))
        _day(item! as Map<String, Object?>),
    ],
    nutritionTargets: targets.isEmpty
        ? null
        : NutritionTargetSchedule(versions: targets),
    checkIns: [
      for (final item in fixtureList(testCase['checkIns']))
        _checkIn(item! as Map<String, Object?>),
    ],
    bodyGoals: [
      for (final item in fixtureList(testCase['bodyGoals']))
        _goal(item! as Map<String, Object?>),
    ],
    cardioSessions: [
      for (final item in fixtureList(testCase['cardioSessions']))
        _cardio(item! as Map<String, Object?>),
    ],
    dailySteps: [
      for (final item in fixtureList(testCase['dailyActivity']))
        if ((item! as Map<String, Object?>)['steps'] != null)
          _dayValue(item as Map<String, Object?>, 'steps'),
    ],
    activity: ActivityHistory.from(
      activity: [
        for (final item in fixtureList(testCase['dailyActivity']))
          DailyActivityDay.fromJson(item! as Map<String, dynamic>),
      ],
      days: [
        for (final item in fixtureList(testCase['nutritionDays']))
          _day(item! as Map<String, Object?>),
      ],
    ),
    water: [
      for (final item in fixtureList(testCase['water']))
        _dayValue(item! as Map<String, Object?>, 'milliliters'),
    ],
    dayOf: berlinDayOf,
  );
}

void _expectTraining(WeekReviewTraining? actual, Object? expected) {
  if (expected == null) {
    expect(actual, isNull, reason: 'training');
    return;
  }
  final want = expected as Map<String, Object?>;
  expect(actual, isNotNull, reason: 'training');
  expect(actual!.trainingDays, want['trainingDays']);
  expect(actual.weeklyGoal, want['weeklyGoal']);
  expect(actual.workouts, want['workouts']);
  expect(actual.sets, want['sets']);
  expectFixtureNumber(actual.volumeKg, want['volumeKg'], 'volumeKg');
  expectFixtureNumber(
    actual.previousVolumeKg,
    want['previousVolumeKg'],
    'previousVolumeKg',
  );
  expect(actual.volumeChangePercent, want['volumeChangePercent']);
  final records = fixtureList(want['records']);
  expect(actual.records, hasLength(records.length), reason: 'records');
  for (final (index, item) in records.indexed) {
    final record = item! as Map<String, Object?>;
    final got = actual.records[index];
    expect(got.exerciseId, record['exercise']);
    expect(got.exerciseName, record['exerciseName']);
    expect(got.kind.name, record['kind']);
    expectFixtureNumber(got.value, record['value'], 'record $index');
  }
}

void _expectNutrition(WeekReviewNutrition? actual, Object? expected) {
  if (expected == null) {
    expect(actual, isNull, reason: 'nutrition');
    return;
  }
  final want = expected as Map<String, Object?>;
  expect(actual, isNotNull, reason: 'nutrition');
  expect(actual!.loggedDays, want['loggedDays']);
  expect(actual.averageKilocalories, want['averageKilocalories']);
  expect(actual.averageProteinGrams, want['averageProteinGrams']);
  expect(actual.caloriesHitDays, want['caloriesHitDays']);
  expect(actual.caloriesTargetDays, want['caloriesTargetDays']);
  expect(actual.proteinHitDays, want['proteinHitDays']);
  expect(actual.proteinTargetDays, want['proteinTargetDays']);
}

void _expectWeight(WeekReviewWeight? actual, Object? expected) {
  if (expected == null) {
    expect(actual, isNull, reason: 'weight');
    return;
  }
  final want = expected as Map<String, Object?>;
  expect(actual, isNotNull, reason: 'weight');
  expectFixtureNumber(
    actual!.averageWeightKg,
    want['averageWeightKg'],
    'averageWeightKg',
  );
  expectFixtureNumber(actual.changeKg, want['changeKg'], 'changeKg');
  expect(actual.weighInDays, want['weighInDays']);
  final goal = want['goal'] as Map<String, Object?>?;
  if (goal == null) {
    expect(actual.goal, isNull, reason: 'goal');
    return;
  }
  final got = actual.goal;
  expect(got, isNotNull, reason: 'goal');
  final status = got!.status.name;
  expect(status[0].toUpperCase() + status.substring(1), goal['status']);
  expect(got.maintain, goal['maintain']);
  expect(got.hasTargetDate, goal['hasTargetDate']);
  expectFixtureNumber(got.remainingKg, goal['remainingKg'], 'remainingKg');
  expectFixtureNumber(
    got.offsetFromTargetKg,
    goal['offsetFromTargetKg'],
    'offsetFromTargetKg',
  );
}

void _expectCardio(WeekReviewCardio? actual, Object? expected) {
  if (expected == null) {
    expect(actual, isNull, reason: 'cardio');
    return;
  }
  final want = expected as Map<String, Object?>;
  expect(actual?.sessions, want['sessions']);
  expect(actual?.totalMinutes, want['totalMinutes']);
  expect(actual?.targetMinutes, want['targetMinutes']);
}

void _expectAverage(WeekReviewAverage? actual, Object? expected, String key) {
  if (expected == null) {
    expect(actual, isNull, reason: key);
    return;
  }
  final want = expected as Map<String, Object?>;
  expect(actual?.average, want[key], reason: key);
  expect(actual?.days, want['days'], reason: '$key days');
}

CatalogExercise _exercise(Map<String, Object?> json) => CatalogExercise(
  id: json['id']! as String,
  name: json['name']! as String,
  exerciseType: ExerciseKind.strength,
  isBase: true,
);

NutritionDay _day(Map<String, Object?> json) {
  final date = json['localDate']! as String;
  final totals = json['totals'] as Map<String, Object?>?;
  return NutritionDay(
    localDate: date,
    dayKind: nutritionDayKindFromWire(switch (json['dayKind']) {
      'training' => 'Training',
      'rest' => 'Rest',
      _ => null,
    }),
    entries: [
      if (totals != null)
        NutritionEntry(
          entryId:
              '00000000-0000-4000-8000-${date.replaceAll('-', '').padLeft(12, '0')}',
          meal: NutritionMeal.lunch,
          position: 0,
          productName: 'Essen',
          brand: null,
          amountGrams: 100,
          per100Grams: NutritionTotals.fromJson(totals),
          source: null,
        ),
    ],
  );
}

NutritionTargetVersion _target(String id, Map<String, Object?> json) {
  final rest = json['restDayKilocalories'] as num?;
  return NutritionTargetVersion(
    targetVersionId: '00000000-0000-4000-8000-00000000000$id',
    name: 'Ziel $id',
    category: NutritionTargetCategory.custom,
    effectiveFrom: json['effectiveFrom']! as String,
    effectiveUntil: json['effectiveUntil'] as String?,
    inputMode: NutritionTargetInputMode.grams,
    kilocalories: (json['kilocalories']! as num).toDouble(),
    proteinGrams: (json['proteinGrams'] as num?)?.toDouble() ?? 0,
    carbohydrateGrams: 250,
    fatGrams: 70,
    proteinPercent: null,
    carbohydratePercent: null,
    fatPercent: null,
    activityAdjustment: json['activityAdjustment'] == true,
    restDay: rest == null
        ? null
        : NutritionDayTarget(
            inputMode: NutritionTargetInputMode.grams,
            kilocalories: rest.toDouble(),
            proteinGrams:
                (json['restDayProteinGrams'] as num?)?.toDouble() ?? 0,
            carbohydrateGrams: 200,
            fatGrams: 60,
          ),
  );
}

/// Check-ins ohne Gewicht tragen 0 kg; die Rechnung liest nur Gewichte > 0.
DailyCheckIn _checkIn(Map<String, Object?> json) => DailyCheckIn(
  localDate: json['localDate']! as String,
  weightKg: (json['weightKg'] as num?)?.toDouble() ?? 0,
  caloriesKcal: null,
  proteinGrams: null,
  carbohydrateGrams: null,
  fatGrams: null,
  steps: json['steps'] as int?,
  sleepMinutes: null,
  createdAtUtc: '2026-01-01T00:00:00Z',
  updatedAtUtc: '2026-01-01T00:00:00Z',
);

WeekReviewGoal _goal(Map<String, Object?> json) => (
  goal: (
    kind: BodyGoalKind.values.byName(json['kind']! as String),
    startWeightKg: (json['startWeightKg']! as num).toDouble(),
    targetWeightKg: (json['targetWeightKg']! as num).toDouble(),
    startDate: json['startDate']! as String,
    targetDate: json['targetDate'] as String?,
  ),
  endedOn: json['endedDate'] as String?,
);

WeekReviewCardioSession _cardio(Map<String, Object?> json) => (
  startedAtUtc: DateTime.parse(json['startedAtUtc']! as String),
  endedAtUtc: DateTime.parse(json['endedAtUtc']! as String),
  paused: Duration(seconds: json['pausedSeconds'] as int? ?? 0),
  timeInZone: Duration(seconds: json['timeInZoneSeconds']! as int),
  deleted: json['deleted'] as bool? ?? false,
);

WeekReviewDayValue _dayValue(Map<String, Object?> json, String key) =>
    (date: json['localDate']! as String, value: json[key]! as int);
