import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/nutrition/activity_suggestions.dart';
import 'package:gainer_mobile/domain/models/nutrition/energy_calculator.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';

import '../../support/contract_fixture.dart';

/// Die Aktivitätsvorschläge rechnen wie der Server
/// (`ActivitySuggestions.cs`).
void main() {
  final cases = loadFixtureCases('activity-suggestions.json');

  for (final testCase in cases) {
    test('Fall ${testCase['name']}', () {
      final suggestion = _suggest(testCase);

      final actual =
          jsonDecode(jsonEncode(suggestion.toJson())) as Map<String, Object?>;
      final expected = testCase['expected']! as Map<String, Object?>;
      expect(actual, equals(expected));
      expect(actual.keys.toList(), expected.keys.toList());
      expect(ActivitySuggestions.stepText(suggestion), testCase['stepText']);
      expect([
        for (final session in suggestion.sessions)
          ActivitySuggestions.sessionText(suggestion, session),
      ], testCase['sessionTexts']);
    });

    test('Fall ${testCase['name']} ist eine gültige Rechner-Eingabe', () {
      final suggestion = _suggest(testCase);

      final derivation = EnergyCalculator.calculate(
        EnergyCalculatorInput(
          person: EnergyPersonInput(
            sex: EnergySex.male,
            birthDate: DateTime(1996, 1, 15),
            onDate: DateTime(2026, 11, 29),
            heightCm: 180,
            weightKg: 80,
          ),
          activity: EnergyActivityInput(
            mode: EnergyMode.detailed,
            dailyActivityLevel:
                suggestion.dailyActivityLevel ?? EnergyDailyActivityLevel.light,
            sessions: suggestion.sessions,
          ),
          target: const EnergyTargetInput(goal: EnergyGoal.maintain),
        ),
      );

      expect(
        derivation.inputs.activity.sessions.length,
        suggestion.sessions.length,
      );
    });
  }

  test('die Reihenfolge der Eingabe ändert nichts', () {
    final testCase = cases.singleWhere(
      (item) => item['name'] == 'alle-arten-in-fester-reihenfolge',
    );

    final reversed = ActivitySuggestions.suggest(
      stepDays: _stepDays(testCase).reversed,
      activities: _activities(testCase).reversed,
      onDate: LocalDay.parse(testCase['onDate']! as String),
    );

    expect(reversed.toJson(), _suggest(testCase).toJson());
  });
}

ActivitySuggestion _suggest(Map<String, Object?> testCase) =>
    ActivitySuggestions.suggest(
      stepDays: _stepDays(testCase),
      activities: _activities(testCase),
      onDate: LocalDay.parse(testCase['onDate']! as String),
    );

List<ActivityStepDay> _stepDays(Map<String, Object?> testCase) => [
  for (final block in fixtureList(
    testCase['stepDays'],
  ).cast<Map<String, Object?>>())
    for (var offset = 0; offset < (block['count']! as int); offset++)
      ActivityStepDay(
        localDate: LocalDay.parse(block['from']! as String).addDays(offset),
        steps: block['steps'] as int?,
      ),
];

List<RecordedActivity> _activities(Map<String, Object?> testCase) => [
  for (final entry in fixtureList(
    testCase['activities'],
  ).cast<Map<String, Object?>>())
    for (var i = 0; i < (entry['repeat'] as int? ?? 1); i++)
      RecordedActivity(
        kind: entry['kind']! as String,
        startedAtUtc: DateTime.parse(entry['startedAtUtc']! as String),
        endedAtUtc: entry['endedAtUtc'] == null
            ? null
            : DateTime.parse(entry['endedAtUtc']! as String),
        localDate: LocalDay.parse(entry['localDate']! as String),
        paused: Duration(seconds: entry['pausedSeconds'] as int? ?? 0),
      ),
];
