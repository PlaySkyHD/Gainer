import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_pause.dart';
import 'package:gainer_mobile/domain/models/training/strength_active_time.dart';

import '../../support/contract_fixture.dart';

/// Die Zeit eines Krafttrainings ohne Cardio rechnet wie der Server.
void main() {
  for (final testCase in loadFixtureCases('strength-active-time.json')) {
    test('Fall ${testCase['name']}', () {
      final seconds = strengthActiveSeconds(
        DateTime.parse(testCase['startedAtUtc']! as String),
        DateTime.parse(testCase['endedAtUtc']! as String),
        [
          for (final item in fixtureList(testCase['cardio']))
            if (item case final Map<String, dynamic> session)
              (
                startedAtUtc: DateTime.parse(session['startedAtUtc'] as String),
                endedAtUtc: DateTime.parse(session['endedAtUtc'] as String),
                pauses: [
                  for (final pause in fixtureList(session['pauses']))
                    CardioPause.fromJson(pause! as Map<String, dynamic>),
                ],
              ),
        ],
      );

      expect(seconds, testCase['expectedSeconds']);
    });
  }
}
