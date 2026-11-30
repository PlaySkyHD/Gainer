import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/nutrition/energy_calculator.dart';

import '../../support/contract_fixture.dart';

/// Der Bedarfsrechner rechnet wie der Server (`EnergyCalculator.cs`).
///
/// Fall `rundung-halbe-weg-von-null` der Fixture trifft exakt die Mitte:
/// Mifflin 10·70 + 6,25·180 − 5·30 + 5 = 1680; · 1,375 = 2310;
/// · (−15) / 100 = −346,5. Alle Zwischenwerte sind binär exakt. Kaufmännisch,
/// also weg von null, ergibt −347; zur geraden Zahl wäre es −346.
void main() {
  const fileName = 'energy-calculator.json';
  final cases = loadFixtureCases(fileName);
  Map<String, Object?> fixtureCase(String name) =>
      cases.singleWhere((item) => item['name'] == name);

  for (final testCase in cases) {
    test('Fall ${testCase['name']}', () => _verify(testCase));
  }

  test('Fall 4 ergibt das erwartete JSON mit Feldern in fester Reihenfolge', () {
    final expected = fixtureCase('genau-kraft-aufbau')['expected']!;
    final json = jsonEncode(
      EnergyCalculator.calculate(_input(fixtureCase('genau-kraft-aufbau')))
          .toJson(),
    );
    final actual = jsonDecode(json) as Map<String, Object?>;

    expect(actual, equals(expected));
    _expectSameFieldOrder(actual, expected, 'derivation');
    expect(
      actual.keys.join(','),
      'algorithmVersion,inputs,results,warnings,sources',
    );
    expect(
      (actual['results']! as Map<String, Object?>).keys.join(','),
      'bmrKcal,comparisons,factor,restTdeeKcal,sportKcalPerDay,sessionNetKcal,'
      'tdeeKcal,formulaTdeeKcal,tdeeSource,ratePercent,adjustmentKcal,'
      'restDayKcal,trainingDayKcal,proteinG,fatG,restDayCarbsG,'
      'trainingDayCarbsG',
    );
  });

  test('die MET-Tabelle entspricht der Fixture', () {
    final fixture = jsonDecode(
      File('../../contracts/fixtures/$fileName').readAsStringSync(),
    ) as Map<String, Object?>;
    final expected = fixture['met']! as Map<String, Object?>;

    expect(EnergyActivityKinds.met.keys, unorderedEquals(expected.keys));
    for (final MapEntry(:key, :value) in EnergyActivityKinds.met.entries) {
      expect(
        [for (final intensity in EnergyIntensity.values) value.of(intensity)],
        expected[key],
        reason: key,
      );
    }
  });

  test('das Alter zählt ab dem Geburtstag', () {
    EnergyCalculatorInput born(DateTime onDate) => _validInput(
      person: _person(birthDate: DateTime(2008, 11, 30), onDate: onDate),
    );

    expect(
      () => EnergyCalculator.calculate(born(DateTime(2026, 11, 29, 23, 59))),
      _throwsCode(EnergyCalculationErrors.ageBelow18),
    );
    final adult = EnergyCalculator.calculate(born(DateTime(2026, 11, 30)));
    expect(adult.inputs.person.ageYears, 18);
  });

  test('ein fehlendes Geburtsdatum wird genannt', () {
    expect(
      () => EnergyCalculator.calculate(
        _validInput(person: _person(hasBirthDate: false)),
      ),
      throwsA(
        isA<EnergyCalculationException>()
            .having(
              (error) => error.code,
              'code',
              EnergyCalculationErrors.missingInput,
            )
            .having((error) => error.fields, 'fields', ['birthDate']),
      ),
    );
  });

  test('ein nicht endliches Gewicht ist ungültig', () {
    for (final weight in [double.nan, double.infinity]) {
      expect(
        () => EnergyCalculator.calculate(
          _validInput(person: _person(weightKg: weight)),
        ),
        _throwsCode(EnergyCalculationErrors.invalidInput),
      );
    }
  });

  test('Einheiten außerhalb der Grenzen sind ungültig', () {
    for (final (perWeek, minutes) in [
      (-1.0, 60),
      (101.0, 60),
      (1.0, -1),
      (1.0, 1441),
    ]) {
      expect(
        () => EnergyCalculator.calculate(
          _detailedInput(perWeek: perWeek, minutes: minutes),
        ),
        _throwsCode(EnergyCalculationErrors.invalidInput),
        reason: '$perWeek x $minutes min',
      );
    }
  });

  test('Einheiten ohne Häufigkeit zählen nicht', () {
    final results = EnergyCalculator.calculate(
      _detailedInput(perWeek: 0, minutes: 60),
    ).results;

    expect(results.expenditure.sportKcalPerDay, 0);
    expect(results.expenditure.sessionNetKcal, 0);
    expect(results.targets.trainingDayKcal, results.targets.restDayKcal);
  });

  test('der Schnell-Modus ignoriert Einheiten', () {
    final derivation = EnergyCalculator.calculate(
      _validInput(
        sessions: const [
          EnergySession(
            kind: 'unknown',
            perWeek: 1,
            minutes: 60,
            intensity: EnergyIntensity.high,
          ),
        ],
      ),
    );

    expect(derivation.inputs.activity.sessions, isEmpty);
  });
}

void _verify(Map<String, Object?> testCase) {
  final error = testCase['expectedError'] as Map<String, Object?>?;
  if (error != null) {
    expect(
      () => EnergyCalculator.calculate(_input(testCase)),
      throwsA(
        isA<EnergyCalculationException>()
            .having((e) => e.code, 'code', error['code'])
            .having((e) => e.fields, 'fields', error['fields']),
      ),
    );
    return;
  }

  final derivation = EnergyCalculator.calculate(_input(testCase));
  final actual =
      jsonDecode(jsonEncode(derivation.toJson())) as Map<String, Object?>;
  expect(actual, equals(testCase['expected']));
  _expectSameFieldOrder(actual, testCase['expected'], '${testCase['name']}');
  final reason = EnergyCalculator.reasonText(derivation);
  expect(reason, testCase['reasonText']);
  expect(reason.length, lessThan(500));
}

/// `equals` ignoriert die Reihenfolge der Schlüssel, deshalb eigens geprüft.
void _expectSameFieldOrder(Object? actual, Object? expected, String path) {
  if (expected is Map<String, Object?>) {
    final map = actual! as Map<String, Object?>;
    expect(map.keys.toList(), expected.keys.toList(), reason: path);
    for (final key in expected.keys) {
      _expectSameFieldOrder(map[key], expected[key], '$path.$key');
    }
  } else if (expected is List<Object?>) {
    for (var i = 0; i < expected.length; i++) {
      _expectSameFieldOrder(
        (actual! as List<Object?>)[i],
        expected[i],
        '$path[$i]',
      );
    }
  }
}

Matcher _throwsCode(String code) => throwsA(
  isA<EnergyCalculationException>().having((e) => e.code, 'code', code),
);

EnergyCalculatorInput _input(Map<String, Object?> testCase) {
  final json = testCase['input']! as Map<String, Object?>;
  T? named<T extends Enum>(List<T> values, String key) =>
      json[key] == null ? null : values.byName(json[key]! as String);
  DateTime? date(String key) =>
      json[key] == null ? null : DateTime.parse(json[key]! as String);
  double? number(String key) => (json[key] as num?)?.toDouble();

  return EnergyCalculatorInput(
    person: EnergyPersonInput(
      sex: named(EnergySex.values, 'sex'),
      birthDate: date('birthDate'),
      onDate: date('onDate'),
      heightCm: number('heightCm'),
      weightKg: number('weightKg'),
      bodyFatPercent: number('bodyFatPercent'),
    ),
    activity: EnergyActivityInput(
      mode: named(EnergyMode.values, 'mode'),
      palLevel: named(EnergyPalLevel.values, 'palLevel'),
      dailyActivityLevel: named(
        EnergyDailyActivityLevel.values,
        'dailyActivityLevel',
      ),
      sessions: [
        for (final item in fixtureList(json['sessions']))
          _session(item! as Map<String, Object?>),
      ],
    ),
    target: EnergyTargetInput(
      goal: named(EnergyGoal.values, 'goal'),
      rate: named(EnergyRate.values, 'rate'),
      proteinGPerKg:
          number('proteinGPerKg') ?? EnergyTargetInput.defaultProteinGPerKg,
    ),
  );
}

EnergySession _session(Map<String, Object?> json) => EnergySession(
  kind: json['kind']! as String,
  perWeek: (json['perWeek']! as num).toDouble(),
  minutes: json['minutes']! as int,
  intensity: EnergyIntensity.values.byName(json['intensity']! as String),
);

EnergyPersonInput _person({
  bool hasBirthDate = true,
  DateTime? birthDate,
  DateTime? onDate,
  double weightKg = 80,
}) => EnergyPersonInput(
  sex: EnergySex.male,
  birthDate: hasBirthDate ? birthDate ?? DateTime(1996, 1, 15) : null,
  onDate: onDate ?? DateTime(2026, 11, 30),
  heightCm: 180,
  weightKg: weightKg,
);

/// Gültige Eingabe im Schnell-Modus.
EnergyCalculatorInput _validInput({
  EnergyPersonInput? person,
  List<EnergySession> sessions = const [],
}) => EnergyCalculatorInput(
  person: person ?? _person(),
  activity: EnergyActivityInput(
    mode: EnergyMode.quick,
    palLevel: EnergyPalLevel.moderate,
    sessions: sessions,
  ),
  target: const EnergyTargetInput(goal: EnergyGoal.maintain),
);

/// Gültige Eingabe im Genau-Modus mit einer Krafteinheit.
EnergyCalculatorInput _detailedInput({
  required double perWeek,
  required int minutes,
}) => EnergyCalculatorInput(
  person: _person(),
  activity: EnergyActivityInput(
    mode: EnergyMode.detailed,
    dailyActivityLevel: EnergyDailyActivityLevel.light,
    sessions: [
      EnergySession(
        kind: EnergyActivityKinds.strength,
        perWeek: perWeek,
        minutes: minutes,
        intensity: EnergyIntensity.high,
      ),
    ],
  ),
  target: const EnergyTargetInput(goal: EnergyGoal.maintain),
);
