import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/previous_values.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';

import '../../support/contract_fixture.dart';

/// Die Vorwerte rechnen wie der Server (`PreviousValues.For`, Teilen-Seite).
void main() {
  for (final testCase in loadFixtureCases('previous-values.json')) {
    test('Fall ${testCase['name']}', () => _verify(testCase));
  }
}

void _verify(Map<String, Object?> testCase) {
  final current = Workout.fromJson(
    testCase['current']! as Map<String, Object?>,
  );
  final history = [
    for (final item in fixtureList(testCase['history']))
      Workout.fromJson(item! as Map<String, Object?>),
  ];

  final previous = previousValuesFor(current, history);

  final expected = testCase['expected']! as Map<String, Object?>;
  expect(previous.keys.toSet(), expected.keys.toSet());
  for (final MapEntry(key: blockId, value: sets) in expected.entries) {
    final want = fixtureList(sets);
    final actual = previous[blockId]!;
    expect(actual, hasLength(want.length), reason: blockId);
    for (var i = 0; i < want.length; i++) {
      final label = '$blockId[$i]';
      final item = want[i] as Map<String, Object?>?;
      if (item == null) {
        expect(actual[i], isNull, reason: label);
        continue;
      }
      final set = actual[i];
      expect(set, isNotNull, reason: label);
      expect(set!.setType.wireValue, item['setType'], reason: label);
      expectFixtureNumber(set.weightKg, item['weightKg'], '$label weightKg');
      expect(set.repetitions, item['repetitions'], reason: label);
      expect(set.durationSeconds, item['durationSeconds'], reason: label);
      expect(set.distanceMeters, item['distanceMeters'], reason: label);
    }
  }
}
