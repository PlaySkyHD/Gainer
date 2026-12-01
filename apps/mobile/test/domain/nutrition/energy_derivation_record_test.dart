import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/domain/models/nutrition/energy_calculator.dart';
import 'package:gainer_mobile/domain/models/nutrition/energy_derivation_record.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';

import '../../support/contract_fixture.dart';
import '../../support/energy_input_fixture.dart';

/// Die gespeicherte Herleitung ist dieselbe wie auf dem Server
/// (`EnergyDerivationRecords.cs`).
void main() {
  final cases = loadFixtureCases('energy-derivation-record.json');

  // Reine kcal-Änderungen folgen den Makro-Regeln des Rechners: P =
  // round(2·80,47) = 161 bleibt, F = round(max(0,8·kg, 0,25·Ruhetag-Ziel/9))
  // gilt an beiden Tagen.
  // genau-aufbau-nur-kcal, 3300/2800: F = round(max(64,4; 77,8)) = 78,
  //   KH floor((3300−644−702)/4) = 488 und floor((2800−644−702)/4) = 363.
  // genau-aufbau-nur-trainingstag-kcal, 3300/2730: F = round(75,8) = 76,
  //   KH 493 und 350.
  // schnell-halten-nur-kcal, 80 kg, 3200: F = round(88,9) = 89,
  //   KH floor((3200−640−801)/4) = 439.
  // kcal-unter-protein-und-fett, 80 kg, 1219: F = max(64; 33,9) = 64,
  //   KH floor((1219−640−576)/4) = 0.
  for (final testCase in cases) {
    test('Fall ${testCase['name']}', () => _verify(testCase));
  }

  group('Anpassung nach dem Verlauf', () {
    final fixture = jsonDecode(
      File('../../contracts/fixtures/energy-derivation-record.json')
          .readAsStringSync(),
    ) as Map<String, Object?>;
    final adjustmentCases = [
      for (final item in fixture['observedAdjustmentCases']! as List<Object?>)
        item! as Map<String, Object?>,
    ];

    EnergyDerivationRecord adjusted(Map<String, Object?> testCase) {
      var record = _create(testCase);
      for (final step in fixtureList(testCase['observedAdjustments'])) {
        final json = step! as Map<String, Object?>;
        record = record.withObservedAdjustment(
          EnergyObservedAdjustment(
            date: json['date']! as String,
            deltaKcal: json['deltaKcal']! as int,
            trendKgPerWeek: (json['trendKgPerWeek']! as num).toDouble(),
            expectedKgPerWeek: (json['expectedKgPerWeek']! as num).toDouble(),
          ),
        );
      }
      return record;
    }

    for (final testCase in adjustmentCases) {
      test('Fall ${testCase['name']}', () {
        final record = adjusted(testCase);
        final actual = _roundTrip(record);

        expect(actual, equals(testCase['expected']));
        expectSameFieldOrder(actual, testCase['expected'], 'record');
        expect(record.reason, testCase['reasonText']);
        expect(record.reason.length, lessThanOrEqualTo(500));
        expect(
          utf8.encode(jsonEncode(actual)).length,
          lessThanOrEqualTo(NutritionTargetVersion.maxDerivationBytes),
        );

        final read = EnergyDerivationRecord.fromJson(actual);
        expect(_roundTrip(read), equals(actual));
        expect(read.targets, record.targets);
        expect(read.baseTargets, record.baseTargets);
        expect(read.reason, record.reason);
      });
    }

    test('Formelbasis, Anpassung und Zieltempo bleiben', () {
      final testCase = adjustmentCases.firstWhere(
        (item) => item['name'] == 'verlauf-eine-anpassung',
      );
      final before = _create(testCase);
      final after = adjusted(testCase);

      expect(
        after.formula.formulaResults.toJson(),
        before.formula.formulaResults.toJson(),
      );
      expect(
        after.formula.results.total.adjustmentKcal,
        before.formula.results.total.adjustmentKcal,
      );
      expect(after.rateTargetKgPerWeek, before.rateTargetKgPerWeek);
      expect(after.targets.trainingDay.kilocalories, 3138 + 160);
      expect(after.targets.restDay!.kilocalories, 2730 + 160);
      expect(after.adjustedByUser, isFalse);
    });

    test('ein fünfter Schritt fasst den ältesten zusammen', () {
      final record = adjusted(
        adjustmentCases.firstWhere(
          (item) => item['name'] == 'verlauf-groesster-fall',
        ),
      );

      expect(record.observedAdjustments, hasLength(4));
      expect(record.earlierObservedAdjustments.count, 1);
      expect(record.earlierObservedAdjustments.deltaKcal, 200);
      expect(record.observedAdjustmentKcal, 200 - 200 + 150 - 120 + 90);
      expect(record.adjustedByUser, isTrue);
    });

    test('Ziele außerhalb der Regeln einer Zielphase werden abgelehnt', () {
      final base = _create(
        adjustmentCases.firstWhere(
          (item) => item['name'] == 'verlauf-eine-anpassung',
        ),
      );

      expect(
        () => base.withObservedAdjustment(
          const EnergyObservedAdjustment(
            date: '2026-12-14',
            deltaKcal: -3000,
            trendKgPerWeek: 1,
            expectedKgPerWeek: 0.33,
          ),
        ),
        throwsA(isA<EnergyCalculationException>()),
      );
    });
  });

  group('gespeicherte Herleitung lesen', () {
    // Die erwarteten Objekte schreibt auch der Server, also gilt das Lesen
    // auch für Zielphasen, die über MCP übernommen wurden.
    for (final testCase in cases.where((item) => item['expected'] != null)) {
      test('Fall ${testCase['name']} ergibt dasselbe JSON', () {
        final expected = testCase['expected']! as Map<String, Object?>;

        final record = EnergyDerivationRecord.fromJson(expected);

        expect(_roundTrip(record), equals(expected));
        expect(record.reason, testCase['reasonText']);
        expect(record.targets, _create(testCase).targets);
      });
    }

    test('was create baut, liest sich unverändert zurück', () {
      final record = _largestRecord();

      final read = EnergyDerivationRecord.fromJson(_roundTrip(record));

      expect(_roundTrip(read), _roundTrip(record));
      expect(read.targets, record.targets);
      expect(read.calculatedTargets, record.calculatedTargets);
      expect(read.adjustedByUser, isTrue);
      expect(read.inputOrigins.sessions, hasLength(16));
    });

    test('fremde oder unvollständige Herleitungen ergeben null', () {
      final valid = cases.first['expected']! as Map<String, Object?>;
      Map<String, Object?> without(String key) => Map.of(valid)..remove(key);
      Map<String, Object?> withInputs(String key, Object? value) => {
        ...valid,
        'inputs': {...valid['inputs']! as Map<String, Object?>, key: value},
      };

      expect(EnergyDerivationRecord.tryParse(null), isNull);
      expect(
        EnergyDerivationRecord.tryParse({
          'algorithmVersion': 'kcal-calc-v1',
          'inputs': <String, Object?>{},
          'results': {'tdeeKcal': 2587},
        }),
        isNull,
      );
      expect(EnergyDerivationRecord.tryParse(without('bodyGoal')), isNull);
      expect(EnergyDerivationRecord.tryParse(without('inputOrigins')), isNull);
      expect(
        EnergyDerivationRecord.tryParse(withInputs('mode', 'unknown')),
        isNull,
      );
      expect(
        EnergyDerivationRecord.tryParse(withInputs('ageYears', 22.5)),
        isNull,
      );
      expect(
        EnergyDerivationRecord.tryParse(withInputs('sessions', const [])),
        isNull,
        reason: 'Die Herkunft nennt eine Einheit mehr.',
      );
      expect(EnergyDerivationRecord.tryParse(valid), isNotNull);
    });
  });

  test('jede Richtung eines Körperziels hat ihr Rechner-Ziel', () {
    expect(
      [
        for (final kind in BodyGoalKind.values)
          EnergyDerivationRecord.goalFor(kind),
      ],
      [EnergyGoal.gain, EnergyGoal.maintain, EnergyGoal.lose],
    );
  });

  test('der größte Fall bleibt deutlich unter dem Limit', () {
    final record = _largestRecord();

    final bytes = utf8.encode(jsonEncode(record.toJson())).length;
    expect(record.adjustedByUser, isTrue);
    expect(bytes, lessThan(NutritionTargetVersion.maxDerivationBytes ~/ 2));
    expect(record.reason.length, lessThanOrEqualTo(500));
  });

  test('nicht endliche geänderte Werte sind ungültig', () {
    for (final value in [double.nan, double.infinity]) {
      expect(
        () => _largestRecord(
          adjustment: EnergyTargetAdjustment(
            trainingDay: EnergyDayAdjustment(proteinG: value),
          ),
        ),
        throwsA(
          isA<EnergyCalculationException>().having(
            (error) => error.fields,
            'fields',
            ['trainingDay.proteinG'],
          ),
        ),
        reason: '$value',
      );
    }
  });

  test('nicht endliche Ruhetag-kcal nennen nur die kcal', () {
    for (final value in [double.nan, double.infinity, -double.infinity]) {
      expect(
        () => _largestRecord(
          adjustment: EnergyTargetAdjustment(
            restDay: EnergyDayAdjustment(kilocalories: value),
          ),
        ),
        throwsA(
          isA<EnergyCalculationException>().having(
            (error) => error.fields,
            'fields',
            ['restDay.kcal'],
          ),
        ),
        reason: '$value',
      );
    }
  });
}

/// Wie gespeichert und wieder gelesen: kompaktes JSON.
Map<String, Object?> _roundTrip(EnergyDerivationRecord record) =>
    jsonDecode(jsonEncode(record.toJson())) as Map<String, Object?>;

/// 16 Einheiten, Körperfett, schnelle Diät, eine Begrenzung und eine
/// Anpassung beider Tage.
EnergyDerivationRecord _largestRecord({
  EnergyTargetAdjustment adjustment = const EnergyTargetAdjustment(
    trainingDay: EnergyDayAdjustment(
      kilocalories: 3333.33,
      proteinG: 222.22,
      fatG: 99.99,
    ),
    restDay: EnergyDayAdjustment(
      kilocalories: 2999.99,
      proteinG: 211.11,
      carbsG: 288.88,
      fatG: 88.88,
    ),
  ),
}) {
  final derivation = EnergyCalculator.calculate(
    EnergyCalculatorInput(
      person: EnergyPersonInput(
        sex: EnergySex.female,
        birthDate: DateTime(1990, 5, 17),
        onDate: DateTime(2026, 11, 30),
        heightCm: 172.5,
        weightKg: 98.76,
        bodyFatPercent: 28.35,
      ),
      activity: EnergyActivityInput(
        mode: EnergyMode.detailed,
        dailyActivityLevel: EnergyDailyActivityLevel.veryActive,
        sessions: [
          for (var index = 0; index < 16; index++)
            const EnergySession(
              kind: EnergyActivityKinds.indoorCycling,
              perWeek: 0.25,
              minutes: 180,
              intensity: EnergyIntensity.moderate,
            ),
        ],
      ),
      target: const EnergyTargetInput(
        goal: EnergyGoal.lose,
        rate: EnergyRate.fast,
        proteinGPerKg: 2.2,
      ),
    ),
  );
  return EnergyDerivationRecord.create(
    derivation: derivation,
    bodyGoal: const EnergyBodyGoalSnapshot(
      id: '3f6c2a10-8a51-4d0a-9d2e-6a1f0c7b5e21',
      kind: BodyGoalKind.cut,
      startWeightKg: 101.25,
      targetWeightKg: 88.75,
      startDate: '2026-11-01',
      targetDate: '2027-06-30',
    ),
    origins: EnergyInputOrigins(
      weightKg: EnergyValueOrigin.checkIn,
      bodyFatPercent: EnergyValueOrigin.suggested,
      dailyActivityLevel: EnergyValueOrigin.suggested,
      sessions: List.filled(16, EnergyValueOrigin.suggested),
    ),
    adjustment: adjustment,
    limit: const EnergyRecalculationLimit(previousKcal: 4444.44),
  );
}

void _verify(Map<String, Object?> testCase) {
  final error = testCase['expectedError'] as Map<String, Object?>?;
  if (error != null) {
    expect(
      () => _create(testCase),
      throwsA(
        isA<EnergyCalculationException>()
            .having((e) => e.code, 'code', error['code'])
            .having((e) => e.fields, 'fields', error['fields']),
      ),
    );
    return;
  }

  final record = _create(testCase);
  final actual =
      jsonDecode(jsonEncode(record.toJson())) as Map<String, Object?>;
  expect(actual, equals(testCase['expected']));
  expectSameFieldOrder(actual, testCase['expected'], '${testCase['name']}');
  expect(record.reason, testCase['reasonText']);
  expect(record.reason.length, lessThanOrEqualTo(500));
}

EnergyDerivationRecord _create(Map<String, Object?> testCase) {
  Map<String, Object?> object(String key) =>
      testCase[key]! as Map<String, Object?>;
  final goal = object('bodyGoal');
  final origins = object('inputOrigins');
  final adjustment = testCase['adjustment'] as Map<String, Object?>?;
  final limit = testCase['limit'] as Map<String, Object?>?;
  EnergyValueOrigin? origin(String key) => origins[key] == null
      ? null
      : EnergyValueOrigin.values.byName(origins[key]! as String);

  return EnergyDerivationRecord.create(
    derivation: EnergyCalculator.calculate(
      energyInputFromFixture(object('energyInput')),
      observed: energyObservedFromFixture(testCase['observed']),
    ),
    bodyGoal: EnergyBodyGoalSnapshot(
      id: goal['id']! as String,
      kind: BodyGoalKind.values.byName(goal['kind']! as String),
      startWeightKg: (goal['startWeightKg']! as num).toDouble(),
      targetWeightKg: (goal['targetWeightKg']! as num).toDouble(),
      startDate: goal['startDate']! as String,
      targetDate: goal['targetDate'] as String?,
    ),
    origins: EnergyInputOrigins(
      weightKg: origin('weightKg')!,
      bodyFatPercent: origin('bodyFatPercent'),
      dailyActivityLevel: origin('dailyActivityLevel'),
      palLevel: origin('palLevel'),
      sessions: [
        for (final item in fixtureList(origins['sessions']))
          EnergyValueOrigin.values.byName(item! as String),
      ],
    ),
    adjustment: adjustment == null
        ? null
        : EnergyTargetAdjustment(
            trainingDay: _day(adjustment['trainingDay']),
            restDay: _day(adjustment['restDay']),
          ),
    limit: limit == null
        ? null
        : EnergyRecalculationLimit(
            previousKcal: (limit['previousKcal']! as num).toDouble(),
          ),
  );
}

EnergyDayAdjustment? _day(Object? value) {
  if (value == null) return null;
  final json = value as Map<String, Object?>;
  double? number(String key) => (json[key] as num?)?.toDouble();
  return EnergyDayAdjustment(
    kilocalories: number('kcal'),
    proteinG: number('proteinG'),
    carbsG: number('carbsG'),
    fatG: number('fatG'),
  );
}
