import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/health/recovery_baseline.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';

import '../../support/contract_fixture.dart';
import '../training/analysis_fixture_support.dart';

/// Der Vergleich mit dem eigenen Schnitt rechnet wie der Server
/// (`get_recovery`).
void main() {
  for (final testCase in loadFixtureCases('recovery-baseline.json')) {
    test('Fall ${testCase['name']}', () {
      final assessment = RecoveryAssessment.of(
        LocalDay.parse(testCase['today']! as String),
        checkIns: [
          for (final item in fixtureList(testCase['checkIns']))
            fixtureCheckIn(item! as Map<String, Object?>),
        ],
        recoveryDays: fixtureRecoveryDays(testCase),
      );

      expectFixtureMatches('expected', testCase['expected'], {
        'sleep': _json(assessment.sleep),
        'restingHeartRate': _json(assessment.restingHeartRate),
        'hrvSdnn': _json(assessment.hrvSdnn),
        'sleepFromCheckIn': assessment.sleepFromCheckIn,
        'heartRateAndHrvWorse': assessment.heartRateAndHrvWorse,
      });
    });
  }
}

Map<String, Object?> _json(RecoveryComparison comparison) => {
  'value': comparison.value,
  'average': comparison.average,
  'difference': comparison.difference,
  'observedDays': comparison.observedDays,
  'status': comparison.status.name,
};
