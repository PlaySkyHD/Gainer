import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/muscle_regions.dart';
import 'package:gainer_mobile/domain/models/training/muscles.dart';

import '../../support/contract_fixture.dart';

/// Die Körperregionen folgen wie im Backend aus den Primärmuskeln
/// (`contracts/fixtures/muscle-regions.json`).
void main() {
  test('Regionen und Muskeln stimmen mit der Fixture überein', () {
    final fixture = jsonDecode(
      File('../../contracts/fixtures/muscle-regions.json').readAsStringSync(),
    ) as Map<String, Object?>;
    final regions = [
      for (final item in fixture['regions']! as List<Object?>)
        item! as Map<String, Object?>,
    ];

    expect(
      [for (final region in MuscleRegion.values) region.wireValue],
      [for (final region in regions) region['key']],
    );
    for (final region in regions) {
      final actual = MuscleRegion.values.byName(region['key']! as String);
      expect(actual.label, region['label']);
      expect([
        for (final muscle in actual.muscles) muscle.wireValue,
      ], region['muscles']);
    }
  });

  test('Jeder Muskel gehört zu genau einer Region', () {
    for (final muscle in Muscle.values) {
      final owners = [
        for (final region in MuscleRegion.values)
          if (region.muscles.contains(muscle)) region,
      ];
      expect(owners, [MuscleRegion.of(muscle)], reason: muscle.name);
    }
  });

  for (final testCase in loadFixtureCases('muscle-regions.json')) {
    test('Fall ${testCase['name']}', () {
      final primary = Muscle.listFromJson(testCase['primaryMuscles']);
      expect([
        for (final region in MuscleRegion.ofPrimary(primary)) region.wireValue,
      ], testCase['expected']);
    });
  }
}
