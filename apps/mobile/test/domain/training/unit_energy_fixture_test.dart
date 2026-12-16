import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/body/user_profile.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_pause.dart';
import 'package:gainer_mobile/domain/models/training/unit_energy.dart';

import '../../support/contract_fixture.dart';

/// Dieselben Fälle prüft `UnitEnergyFixtureTests` im Backend.
void main() {
  for (final testCase in loadFixtureCases('unit-energy.json')) {
    test('${testCase['name']}: ${testCase['description']}', () {
      final input = testCase['input']! as Map<String, Object?>;
      final expected = testCase['expected']! as Map<String, Object?>;

      final actual = _resolve(input);

      expect(
        actual.energyKcal,
        (expected['energyKcal'] as num?)?.toDouble(),
        reason: 'energyKcal',
      );
      expect(actual.method?.wireName, expected['energyMethod']);
      expect(actual.algorithm, expected['energyAlgorithm']);
    });
  }

  test('unbekannte Cardio-Art schätzt wie Krafttraining mit MET', () {
    final value = UnitEnergy.resolve(
      kind: 'Swimming',
      activeSeconds: 3480,
      person: _man,
      cardio: const UnitEnergyCardio(
        sampleIntervalSeconds: 5,
        heartRateBpm: [],
      ),
    );

    expect(value.energyKcal, 200);
    expect(value.method, UnitEnergyMethod.met);
  });

  test('unbekannte gespeicherte Methode wird neu geschätzt', () {
    final value = UnitEnergy.resolve(
      kind: UnitEnergy.strengthKind,
      activeSeconds: 3480,
      person: _man,
      current: UnitEnergyValue(
        energyKcal: 999,
        method: UnitEnergyMethod.tryFromWireName('guess'),
      ),
    );

    expect(
      value,
      const UnitEnergyValue(
        energyKcal: 200,
        method: UnitEnergyMethod.met,
        algorithm: UnitEnergy.algorithmVersion,
      ),
    );
  });

  test('Methoden in der Reihenfolge des Vorrangs wie auf dem Server', () {
    expect(
      [for (final method in UnitEnergyMethod.values) method.wireName],
      ['manual', 'watch', 'imported', 'power', 'heartRate', 'speed', 'met'],
    );
    expect(
      [
        for (final method in UnitEnergyMethod.values)
          if (method.isEstimate) method.wireName,
      ],
      ['power', 'heartRate', 'speed', 'met'],
    );
  });
}

const _man = UnitEnergyPerson(
  weightKg: 80,
  sex: ProfileSex.male,
  ageYears: 35,
  heightCm: 180,
);

/// Läufe `[Wert, Anzahl]` der Fixture als Pulsreihe.
List<int> _series(Map<String, Object?>? heartRate) {
  final series = <int>[];
  for (final run in fixtureList(heartRate?['runs'])) {
    final pair = run! as List<Object?>;
    series.addAll(
      List.filled((pair[1]! as num).toInt(), (pair[0]! as num).toInt()),
    );
  }
  return series;
}

UnitEnergyValue _resolve(Map<String, Object?> input) {
  final kind = input['kind']! as String;
  final heartRate = input['heartRate'] as Map<String, Object?>?;
  final current = input['current'] as Map<String, Object?>?;
  final pauses = [
    for (final pause in fixtureList(input['pauses']))
      CardioPause.fromJson(pause! as Map<String, dynamic>),
  ];
  return UnitEnergy.resolve(
    kind: kind,
    activeSeconds: (input['activeSeconds']! as num).toDouble(),
    person: UnitEnergyPerson(
      weightKg: (input['weightKg'] as num?)?.toDouble(),
      sex: switch (input['sex']) {
        'male' => ProfileSex.male,
        'female' => ProfileSex.female,
        _ => null,
      },
      ageYears: (input['ageYears'] as num?)?.toInt(),
      heightCm: (input['heightCm'] as num?)?.toDouble(),
    ),
    // Ein Krafttraining mit Pulsreihe bekommt sie, um zu zeigen, dass Puls dort
    // nie zählt.
    cardio: kind == UnitEnergy.strengthKind && heartRate == null
        ? null
        : UnitEnergyCardio(
            averagePowerWatts: (input['averagePowerWatts'] as num?)?.toDouble(),
            distanceKm: (input['distanceKm'] as num?)?.toDouble(),
            inclinePercent: (input['inclinePercent'] as num?)?.toDouble(),
            sampleIntervalSeconds:
                (heartRate?['sampleIntervalSeconds'] as num?)?.toInt() ?? 5,
            heartRateBpm: _series(heartRate),
            pauses: pauses,
          ),
    current: current == null
        ? null
        : UnitEnergyValue(
            energyKcal: (current['energyKcal'] as num?)?.toDouble(),
            method: UnitEnergyMethod.tryFromWireName(current['energyMethod']),
          ),
  );
}
