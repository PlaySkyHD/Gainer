import 'package:gainer_mobile/domain/models/nutrition/energy_calculator.dart';

import 'contract_fixture.dart';

/// Eingabe des Bedarfsrechners aus einem Fixture-Objekt, wie in
/// `contracts/fixtures/energy-calculator.json`.
EnergyCalculatorInput energyInputFromFixture(Map<String, Object?> json) {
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
      customRatePercent: (json['customRatePercent'] as num?)?.toInt(),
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

/// Beobachteter Gesamtumsatz eines Fixture-Falls (`observed`), sonst null.
EnergyObservedInput? energyObservedFromFixture(Object? json) {
  if (json is! Map<String, Object?>) return null;
  return EnergyObservedInput(
    algorithmVersion: json['algorithmVersion']! as String,
    windowFrom: json['windowFrom']! as String,
    windowThrough: json['windowThrough']! as String,
    completeDays: json['completeDays']! as int,
    weighIns: json['weighIns']! as int,
    observedTdeeKcal: (json['observedTdeeKcal']! as num).toDouble(),
    observedWeight: (json['observedWeight']! as num).toDouble(),
  );
}
