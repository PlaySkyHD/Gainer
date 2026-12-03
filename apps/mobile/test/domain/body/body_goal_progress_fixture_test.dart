import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/body/body_goal_progress.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';

import '../../support/contract_fixture.dart';

/// Ziel-Fortschritt wie im Backend (`BodyGoalProgressCalculator`): jeder Fall
/// aus `contracts/fixtures/body-goal-progress.json` (R5 F.1, F.4).
const _fixtureFile = 'body-goal-progress.json';

const _statusNames = {
  'OnTrack': BodyGoalPace.onTrack,
  'TooSlow': BodyGoalPace.tooSlow,
  'WrongDirection': BodyGoalPace.wrongDirection,
  'Reached': BodyGoalPace.reached,
  'InsufficientData': BodyGoalPace.insufficientData,
};

const _kindNames = {
  'Bulk': BodyGoalKind.bulk,
  'Maintain': BodyGoalKind.maintain,
  'Cut': BodyGoalKind.cut,
};

BodyGoalTarget? _goal(Object? json) {
  if (json == null) return null;
  final goal = json as Map<String, Object?>;
  return (
    kind: _kindNames[goal['kind']]!,
    startWeightKg: (goal['startWeightKg']! as num).toDouble(),
    targetWeightKg: (goal['targetWeightKg']! as num).toDouble(),
    startDate: goal['startDate']! as String,
    targetDate: goal['targetDate'] as String?,
  );
}

List<({String date, double weightKg})> _weights(Object? json) => [
  for (final item in fixtureList(json).cast<Map<String, Object?>>())
    (
      date: item['date']! as String,
      weightKg: (item['weightKg']! as num).toDouble(),
    ),
];

/// Dezimalwerte als Hundertstel, wie im Backend-Test.
int? _hundredths(Object? value) =>
    value == null ? null : ((value as num) * 100).round();

void main() {
  final cases = loadFixtureCases(_fixtureFile);

  test('Kopf der Fixture passt zur Rechnung der App', () {
    final fixture = jsonDecode(
      File('../../contracts/fixtures/$_fixtureFile').readAsStringSync(),
    ) as Map<String, Object?>;
    expect(fixture['algorithmVersion'], BodyGoalProgress.algorithmVersion);
    expect(fixture['windowDays'], BodyGoalProgress.windowDays);
    expect(fixture['minWeighInDays'], BodyGoalProgress.minWeighInDays);
    expect(cases, hasLength(32));
  });

  for (final item in cases) {
    test('${item['name']}: ${item['note']}', () {
      final actual = BodyGoalProgress.evaluate(
        goal: _goal(item['goal']),
        weights: _weights(item['weights']),
        today: item['today']! as String,
      );
      final expected = item['expected'] as Map<String, Object?>?;
      if (expected == null) {
        expect(actual, isNull);
        return;
      }
      expect(actual, isNotNull);
      final progress = actual!;
      expect(progress.status, _statusNames[expected['status']]);
      expect(
        _hundredths(progress.current?.weightKg),
        _hundredths(expected['currentWeightKg']),
        reason: 'currentWeightKg',
      );
      expect(progress.current?.date, expected['currentDate']);
      expect(
        _hundredths(progress.remainingKg),
        _hundredths(expected['remainingKg']),
        reason: 'remainingKg',
      );
      expect(
        _hundredths(progress.offsetFromTargetKg),
        _hundredths(expected['offsetFromTargetKg']),
        reason: 'offsetFromTargetKg',
      );
      expect(progress.achievedPercent, expected['achievedPercent']);
      expect(
        _hundredths(progress.rate.trendKgPerWeek),
        _hundredths(expected['trendKgPerWeek']),
        reason: 'trendKgPerWeek',
      );
      expect(
        _hundredths(progress.rate.requiredKgPerWeek),
        _hundredths(expected['requiredKgPerWeek']),
        reason: 'requiredKgPerWeek',
      );
      expect(progress.weighInDays, expected['weighInDays']);
    });
  }

  test('Gewichte ohne Wert über null zählen nicht als Messpunkt', () {
    final progress = BodyGoalProgress.evaluate(
      goal: (
        kind: BodyGoalKind.cut,
        startWeightKg: 84,
        targetWeightKg: 78,
        startDate: '2026-11-01',
        targetDate: null,
      ),
      weights: const [
        (date: '2026-12-01', weightKg: 82),
        (date: '2026-12-03', weightKg: 0),
      ],
      today: '2026-12-03',
    );

    expect(progress!.current, (date: '2026-12-01', weightKg: 82.0));
    expect(progress.weighInDays, 1);
  });
}
