import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/training_analysis.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/domain/models/training/training_trends.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';

import '../../support/contract_fixture.dart';
import 'analysis_fixture_support.dart';

/// Die Trainingsanalyse rechnet wie der Server (`get_training_analysis`).
void main() {
  final cases = loadFixtureCases('training-analysis.json');
  for (final testCase in cases) {
    test('Fall ${testCase['name']}', () {
      final analysis = computeFixtureAnalysis(testCase);
      expectFixtureMatches(
        'expected',
        testCase['expected'],
        analysisJson(analysis),
      );
    });
  }

  test('jeder Status, jedes Signal, jede Empfehlung und jeder Grund ist '
      'abgedeckt', () {
    final seen = <String>{};
    for (final testCase in cases) {
      final expected = testCase['expected']! as Map<String, Object?>;
      for (final item in fixtureList(expected['exercises'])) {
        final exercise = item! as Map<String, Object?>;
        seen.add(exercise['status']! as String);
        final recommendation =
            exercise['recommendation']! as Map<String, Object?>;
        seen.add(recommendation['kind']! as String);
        if (recommendation['holdReason'] case final String reason) {
          seen.add(reason);
        }
        for (final signal in fixtureList(exercise['fatigueSignals'])) {
          seen.add((signal! as Map<String, Object?>)['kind']! as String);
        }
        for (final cause in fixtureList(exercise['causes'])) {
          seen.add((cause! as Map<String, Object?>)['kind']! as String);
        }
      }
    }
    for (final value in [
      ...ExerciseProgressStatus.values,
      ...FatigueSignalKind.values,
      ...RecommendationKind.values,
      ...HoldReason.values,
      ...AnalysisCauseKind.values,
    ]) {
      expect(seen, contains(value.name));
    }
  });

  test('Zeitraum „Alle“ ist nicht erlaubt', () {
    expect(
      () => TrainingAnalysis.compute(
        const [],
        checkIns: const [],
        catalog: const [],
        period: TrendPeriod.all,
        today: LocalDay(2026, 11, 25),
      ),
      throwsArgumentError,
    );
  });

  test('RIR mit Nachkommastellen bleibt erhalten', () {
    final set = LoggedSet.fromJson({'setId': 's', 'rir': 0.25});
    expect(set.rir, 0.25);
    expect(set.toJson()['rir'], 0.25);
  });

  test('Schlafdauer in Stunden und Minuten', () {
    expect(formatSleepDuration(340), '5 h 40 min');
    expect(formatSleepDuration(360), '6 h');
    expect(formatSleepDuration(45), '45 min');
  });

  test('Vorzeichen mit typografischem Minus', () {
    expect(formatSigned(-9.26, suffix: ' %'), '−9,26 %');
    expect(formatSigned(3), '+3');
    expect(formatSigned(0), '0');
  });

  test('Zahlen deutsch formatiert', () {
    expect(formatAnalysisNumber(1002.5), '1.002,5');
    expect(formatAnalysisNumber(92.5), '92,5');
    expect(formatAnalysisNumber(120), '120');
  });
}
