/// Bedarfsrechner `kcal-calc-v1` als reine Funktion. Der Server rechnet gleich
/// (`EnergyCalculator.cs`); beide prüft
/// `contracts/fixtures/energy-calculator.json`. Gleiche Reihenfolge der
/// Rechenschritte in `double`; gerundet werden nur die ausgegebenen kcal und
/// Gramm (halbe Werte weg von null).
library;

import 'dart:math' as math;

import '../german_number_format.dart';

// Die Namen der Enum-Werte sind die Werte in der JSON-Herleitung.

enum EnergySex { male, female }

/// Schnell: ein Aktivitätsfaktor samt Sport. Genau: Alltag und Sport getrennt.
enum EnergyMode { quick, detailed }

/// Aktivitätsfaktor des Schnell-Modus, Sport eingeschlossen.
enum EnergyPalLevel { sedentary, light, moderate, very, extreme }

/// Alltag ohne Sport (Genau-Modus).
enum EnergyDailyActivityLevel { sedentary, light, active, veryActive }

enum EnergyIntensity { light, moderate, high }

enum EnergyGoal { lose, maintain, gain }

enum EnergyRate { slow, moderate, fast }

/// MET einer Aktivität je Intensität.
class EnergyMet {
  const EnergyMet({
    required this.light,
    required this.moderate,
    required this.high,
  });

  final double light, moderate, high;

  double of(EnergyIntensity intensity) => switch (intensity) {
    EnergyIntensity.light => light,
    EnergyIntensity.moderate => moderate,
    EnergyIntensity.high => high,
  };
}

/// Arten der Einheiten mit ihren MET-Werten. Der Rechner führt eine eigene
/// Liste, weil er mehr Arten kennt als die erfassten Cardio-Einheiten.
/// In Klammern: Code im 2024 Adult Compendium of Physical Activities.
abstract final class EnergyActivityKinds {
  static const strength = 'strength';
  static const indoorCycling = 'IndoorCycling';
  static const running = 'Running';
  static const walking = 'Walking';
  static const hiking = 'Hiking';
  static const outdoorCycling = 'OutdoorCycling';
  static const rowing = 'Rowing';
  static const elliptical = 'Elliptical';
  static const skiErgometer = 'SkiErgometer';
  static const stairStepper = 'StairStepper';
  static const treadmill = 'Treadmill';

  static const _rowingMet = EnergyMet(
    light: 5.0, // 02071
    moderate: 7.3, // 02070
    high: 11.0, // 02073
  );

  static const _ellipticalMet = EnergyMet(
    light: 5.0, // Näherung, kein Compendium-Code
    moderate: 7.0, // Näherung, kein Compendium-Code
    high: 9.0, // Näherung, kein Compendium-Code
  );

  static const met = <String, EnergyMet>{
    strength: EnergyMet(
      light: 3.5, // 02054
      moderate: 5.0, // 02052
      high: 6.0, // 02050
    ),
    indoorCycling: EnergyMet(
      light: 4.0, // 01214
      moderate: 6.8, // 01224
      high: 10.3, // 01232
    ),
    running: EnergyMet(
      light: 8.5, // 12030
      moderate: 9.3, // 12050
      high: 11.8, // 12080
    ),
    walking: EnergyMet(
      light: 3.0, // 17170
      moderate: 3.8, // 17190
      high: 4.8, // 17200
    ),
    hiking: EnergyMet(
      light: 3.8, // 17081
      moderate: 5.3, // 17082
      high: 6.0, // 17080
    ),
    outdoorCycling: EnergyMet(
      light: 4.3, // 01015
      moderate: 7.0, // 01016
      high: 9.0, // 01017
    ),
    rowing: _rowingMet,
    elliptical: _ellipticalMet,
    // Näherung, kein Compendium-Code (wie Rowing)
    skiErgometer: _rowingMet,
    // Näherung, kein Compendium-Code (wie Elliptical)
    stairStepper: _ellipticalMet,
    treadmill: EnergyMet(
      light: 3.8, // 17190
      moderate: 4.8, // 17200
      high: 8.5, // 12030
    ),
  };
}

/// Eine regelmäßige Einheit; [kind] ist eine der [EnergyActivityKinds].
class EnergySession {
  const EnergySession({
    required this.kind,
    required this.perWeek,
    required this.minutes,
    required this.intensity,
  });

  final String kind;
  final double perWeek;
  final int minutes;
  final EnergyIntensity intensity;

  Map<String, Object?> toJson() => {
    'kind': kind,
    'perWeek': perWeek,
    'minutes': minutes,
    'intensity': intensity.name,
  };
}

/// Eingabe von [EnergyCalculator.calculate]. Werte, die Modus und Ziel nicht
/// brauchen, werden ignoriert.
class EnergyCalculatorInput {
  const EnergyCalculatorInput({
    this.person = const EnergyPersonInput(),
    this.activity = const EnergyActivityInput(),
    this.target = const EnergyTargetInput(),
  });

  final EnergyPersonInput person;
  final EnergyActivityInput activity;
  final EnergyTargetInput target;
}

/// Angaben zur Person. Von den Daten zählt nur der Kalendertag.
class EnergyPersonInput {
  const EnergyPersonInput({
    this.sex,
    this.birthDate,
    this.onDate,
    this.heightCm,
    this.weightKg,
    this.bodyFatPercent,
  });

  final EnergySex? sex;
  final DateTime? birthDate;

  /// Stichtag für das Alter.
  final DateTime? onDate;
  final double? heightCm, weightKg, bodyFatPercent;
}

/// Modus und Aktivität; im Genau-Modus zählen Alltagsstufe und Einheiten, im
/// Schnell-Modus die Aktivitätsstufe.
class EnergyActivityInput {
  const EnergyActivityInput({
    this.mode,
    this.palLevel,
    this.dailyActivityLevel,
    this.sessions = const [],
  });

  final EnergyMode? mode;
  final EnergyPalLevel? palLevel;
  final EnergyDailyActivityLevel? dailyActivityLevel;
  final List<EnergySession> sessions;
}

/// Ziel, Rate und Eiweiß je Kilogramm.
class EnergyTargetInput {
  const EnergyTargetInput({
    this.goal,
    this.rate,
    this.customRatePercent,
    this.proteinGPerKg = defaultProteinGPerKg,
  });

  static const defaultProteinGPerKg = 2.0;

  final EnergyGoal? goal;
  final EnergyRate? rate;

  /// Eigenes Tempo statt [rate]: Defizit oder Überschuss in ganzen Prozent des
  /// Gesamtumsatzes, als Betrag; die Richtung kommt aus [goal].
  final int? customRatePercent;
  final double proteinGPerKg;
}

/// Nachvollziehbares Ergebnis des Rechners. Mit einem beobachteten
/// Gesamtumsatz ([observed]) sind [results] die gemischten Ergebnisse und
/// [formulaResults] die reinen; ohne ihn sind beide gleich.
class EnergyDerivation {
  const EnergyDerivation({
    required this.algorithmVersion,
    required this.inputs,
    required this.results,
    required this.warnings,
    required this.sources,
    this._formulaResults,
    this.observed,
  });

  final String algorithmVersion;
  final EnergyDerivationInputs inputs;
  final EnergyDerivationResults results;
  final List<String> warnings, sources;
  final EnergyDerivationResults? _formulaResults;

  /// Der beobachtete Wert, mit dem gemischt wurde; null ohne Mischung.
  final EnergyObservedBlend? observed;

  /// Die reinen Ergebnisse der Formel.
  EnergyDerivationResults get formulaResults => _formulaResults ?? results;

  // Die Reihenfolge der Felder ist dieselbe wie auf dem Server.
  Map<String, Object?> toJson() => {
    'algorithmVersion': algorithmVersion,
    'inputs': inputs.toJson(),
    if (observed != null) 'formulaResults': formulaResults.toJson(),
    'results': results.toJson(),
    'warnings': warnings,
    'sources': sources,
    if (observed case final blend?) 'observed': blend.toJson(),
  };
}

/// Ein beobachteter Gesamtumsatz (`tdee-observed-v1`) als Eingabe des
/// Rechners: das Fenster, aus dem er stammt, der Wert in kcal und sein
/// Gewicht in der Mischung (0 bis 1).
class EnergyObservedInput {
  const EnergyObservedInput({
    required this.windowFrom,
    required this.windowThrough,
    required this.completeDays,
    required this.weighIns,
    required this.observedTdeeKcal,
    required this.observedWeight,
    this.algorithmVersion = observedAlgorithmVersion,
  });

  static const observedAlgorithmVersion = 'tdee-observed-v1';

  final String algorithmVersion;

  /// Kalendertage als `yyyy-MM-dd`.
  final String windowFrom, windowThrough;
  final int completeDays, weighIns;
  final double observedTdeeKcal, observedWeight;

  Map<String, Object?> toJson() => {
    'algorithmVersion': algorithmVersion,
    'windowFrom': windowFrom,
    'windowThrough': windowThrough,
    'completeDays': completeDays,
    'weighIns': weighIns,
    'observedTdeeKcal': _plainNumber(observedTdeeKcal),
    'observedWeight': _plainNumber(observedWeight),
  };
}

/// Was die Herleitung über die Mischung festhält: der beobachtete Wert samt
/// Fenster und die für diese Rechnung verwendeten Werte, ungerundet.
class EnergyObservedBlend {
  const EnergyObservedBlend({
    required this.input,
    required this.formulaTdeeKcal,
    required this.blendedTdeeKcal,
  });

  final EnergyObservedInput input;

  /// Reiner und gemischter Gesamtumsatz dieser Rechnung, ungerundet.
  final double formulaTdeeKcal, blendedTdeeKcal;

  Map<String, Object?> toJson() => {
    ...input.toJson(),
    'formulaTdeeKcal': _plainNumber(formulaTdeeKcal),
    'blendedTdeeKcal': _plainNumber(blendedTdeeKcal),
  };
}

/// Ganze Zahlen ohne „.0“, wie der Server sie schreibt.
num _plainNumber(double value) =>
    value == value.truncateToDouble() ? value.toInt() : value;

/// Die in die Rechnung eingegangenen Werte; ungenutzte sind null oder leer.
/// Im JSON stehen alle Felder nebeneinander.
class EnergyDerivationInputs {
  const EnergyDerivationInputs({
    required this.person,
    required this.activity,
    required this.target,
  });

  final EnergyPerson person;
  final EnergyActivity activity;
  final EnergyTarget target;

  Map<String, Object?> toJson() => {
    ...person.toJson(),
    ...activity.toJson(),
    ...target.toJson(),
  };
}

class EnergyPerson {
  const EnergyPerson({
    required this.sex,
    required this.ageYears,
    required this.heightCm,
    required this.weightKg,
    required this.bodyFatPercent,
  });

  final EnergySex sex;
  final int ageYears;
  final double heightCm, weightKg;
  final double? bodyFatPercent;

  Map<String, Object?> toJson() => {
    'sex': sex.name,
    'ageYears': ageYears,
    'heightCm': heightCm,
    'weightKg': weightKg,
    'bodyFatPercent': bodyFatPercent,
  };
}

class EnergyActivity {
  const EnergyActivity({
    required this.mode,
    required this.dailyActivityLevel,
    required this.palLevel,
    required this.sessions,
  });

  final EnergyMode mode;
  final EnergyDailyActivityLevel? dailyActivityLevel;
  final EnergyPalLevel? palLevel;
  final List<EnergySession> sessions;

  Map<String, Object?> toJson() => {
    'mode': mode.name,
    'dailyActivityLevel': dailyActivityLevel?.name,
    'palLevel': palLevel?.name,
    'sessions': [for (final session in sessions) session.toJson()],
  };
}

class EnergyTarget {
  const EnergyTarget({
    required this.goal,
    required this.rate,
    required this.proteinGPerKg,
    this.customRatePercent,
  });

  final EnergyGoal goal;

  /// Null beim Ziel Halten und beim eigenen Tempo.
  final EnergyRate? rate;

  /// Eigenes Tempo in Prozent des Gesamtumsatzes (Betrag); sonst null und
  /// nicht im JSON, damit Herleitungen mit [rate] unverändert bleiben.
  final int? customRatePercent;
  final double proteinGPerKg;

  Map<String, Object?> toJson() => {
    'goal': goal.name,
    'rate': rate?.name,
    'customRatePercent': ?customRatePercent,
    'proteinGPerKg': proteinGPerKg,
  };
}

/// Schätzungen anderer Formeln; sie ändern das Ergebnis nicht.
class EnergyComparisons {
  const EnergyComparisons({
    required this.harrisBenedictKcal,
    required this.katchMcArdleKcal,
  });

  final int harrisBenedictKcal;

  /// Null ohne Körperfett.
  final int? katchMcArdleKcal;

  Map<String, Object?> toJson() => {
    'harrisBenedictKcal': harrisBenedictKcal,
    'katchMcArdleKcal': katchMcArdleKcal,
  };
}

/// Gerundete kcal und Gramm: Verbrauch, Gesamtumsatz mit Anpassung und Ziele.
/// Im JSON stehen alle Felder nebeneinander.
class EnergyDerivationResults {
  const EnergyDerivationResults({
    required this.expenditure,
    required this.total,
    required this.targets,
  });

  final EnergyExpenditure expenditure;
  final EnergyTotal total;
  final EnergyDayTargets targets;

  Map<String, Object?> toJson() => {
    ...expenditure.toJson(),
    ...total.toJson(),
    ...targets.toJson(),
  };
}

class EnergyExpenditure {
  const EnergyExpenditure({
    required this.bmrKcal,
    required this.comparisons,
    required this.factor,
    required this.restTdeeKcal,
    required this.sportKcalPerDay,
    required this.sessionNetKcal,
  });

  final int bmrKcal;
  final EnergyComparisons comparisons;

  /// PAL im Schnell-Modus, Basisfaktor des Alltags im Genau-Modus.
  final double factor;

  /// Im Schnell-Modus sind Ruhetag-Umsatz und Sportwerte null.
  final int? restTdeeKcal, sportKcalPerDay;

  /// Netto-kcal einer typischen Einheit.
  final int? sessionNetKcal;

  Map<String, Object?> toJson() => {
    'bmrKcal': bmrKcal,
    'comparisons': comparisons.toJson(),
    'factor': factor,
    'restTdeeKcal': restTdeeKcal,
    'sportKcalPerDay': sportKcalPerDay,
    'sessionNetKcal': sessionNetKcal,
  };
}

class EnergyTotal {
  const EnergyTotal({
    required this.tdeeKcal,
    required this.formulaTdeeKcal,
    required this.tdeeSource,
    required this.ratePercent,
    required this.adjustmentKcal,
  });

  final int tdeeKcal;

  /// Der reine Formelwert; bleibt, wenn [tdeeKcal] später gemischt wird.
  final int formulaTdeeKcal;
  final String tdeeSource;

  /// Mit Vorzeichen: negativ beim Abnehmen, positiv beim Zunehmen.
  final int ratePercent;
  final int adjustmentKcal;

  Map<String, Object?> toJson() => {
    'tdeeKcal': tdeeKcal,
    'formulaTdeeKcal': formulaTdeeKcal,
    'tdeeSource': tdeeSource,
    'ratePercent': ratePercent,
    'adjustmentKcal': adjustmentKcal,
  };
}

/// Der Schnell-Modus kennt keinen Ruhetag: Sein einziges Ziel steht in
/// [trainingDayKcal] und [trainingDayCarbsG], die Ruhetag-Werte sind null.
class EnergyDayTargets {
  const EnergyDayTargets({
    required this.restDayKcal,
    required this.trainingDayKcal,
    required this.proteinG,
    required this.fatG,
    required this.restDayCarbsG,
    required this.trainingDayCarbsG,
  });

  final int? restDayKcal;
  final int trainingDayKcal, proteinG, fatG;
  final int? restDayCarbsG;
  final int trainingDayCarbsG;

  Map<String, Object?> toJson() => {
    'restDayKcal': restDayKcal,
    'trainingDayKcal': trainingDayKcal,
    'proteinG': proteinG,
    'fatG': fatG,
    'restDayCarbsG': restDayCarbsG,
    'trainingDayCarbsG': trainingDayCarbsG,
  };
}

abstract final class EnergyCalculationErrors {
  static const missingInput = 'missingInput';
  static const invalidInput = 'invalidInput';
  static const ageBelow18 = 'ageBelow18';
  static const macrosExceedEnergy = 'macrosExceedEnergy';

  /// Ein eigenes Tempo zum Abnehmen läge über 1 % des Körpergewichts je
  /// Woche; [EnergyCalculationException.maxCustomRatePercent] nennt das
  /// höchste erlaubte.
  static const rateAboveLimit = 'rateAboveLimit';
}

/// Warnungen verhindern kein Ergebnis.
abstract final class EnergyWarnings {
  static const fastRate = 'fastRate';
  static const cutAboveOnePercentPerWeek = 'cutAboveOnePercentPerWeek';
  static const gainAboveHalfPercentPerWeek = 'gainAboveHalfPercentPerWeek';
}

/// Kein Ergebnis; [code] ist einer der [EnergyCalculationErrors].
class EnergyCalculationException implements Exception {
  const EnergyCalculationException(
    this.code, [
    this.fields = const [],
    this.maxCustomRatePercent,
  ]);

  final String code;

  /// Namen der fehlenden oder ungültigen Eingaben, sonst leer.
  final List<String> fields;

  /// Nur bei [EnergyCalculationErrors.rateAboveLimit]: das höchste eigene
  /// Tempo innerhalb der Grenze, 0 wenn keines passt.
  final int? maxCustomRatePercent;

  @override
  String toString() => 'EnergyCalculationException($code, $fields)';
}

abstract final class EnergyCalculator {
  static const algorithmVersion = 'kcal-calc-v1';
  static const _formulaSource = 'formula';
  static const _blendedSource = 'blended';
  static const _adultAge = 18;

  // Alle Grenzen gelten einschließlich, nur das Gewicht muss über 0 liegen.
  static const _minHeightCm = 100.0;
  static const _maxHeightCm = 250.0;

  /// Derselbe Wert wie `BodyTrackingLimits.MaxWeightKg` auf dem Server. Die
  /// App hat sonst keine Obergrenze für das Körpergewicht.
  static const _maxBodyWeightKg = 1000.0;
  static const _minBodyFatPercent = 2.0;
  static const _maxBodyFatPercent = 70.0;
  static const _maxSessions = 16;
  static const _maxPerWeek = 21.0;
  static const _minSessionMinutes = 5;
  static const _maxSessionMinutes = 180;

  /// Grenzen des eigenen Tempos in ganzen Prozent des Gesamtumsatzes. Beim
  /// Aufbau gilt höchstens das Tempo „schnell“ (+15 %); beim Abnehmen begrenzt
  /// zusätzlich [_maxLossPerWeekFraction] des Körpergewichts.
  static const _maxCustomLossPercent = 40;
  static const _maxCustomGainPercent = 15;

  /// Geplanter Verlust höchstens 1 % des Körpergewichts je Woche.
  static const _maxLossPerWeekFraction = 0.01;

  /// Wirft [EnergyCalculationException] bei fehlenden oder ungültigen Werten,
  /// unter 18 Jahren oder wenn die Makros das effektive Ziel übersteigen.
  ///
  /// Mit [observed] mischt der Rechner den Gesamtumsatz:
  /// `formel · (1 − Gewicht) + beobachtet · Gewicht`. Der Ruhetag-Umsatz
  /// verschiebt sich um denselben Betrag, die Netto-Energie einer Einheit
  /// bleibt. Anpassung, Tagesziele und Makros folgen dem gemischten Wert;
  /// [EnergyDerivation.formulaResults] bleiben die reinen Ergebnisse, mit
  /// 0 g Kohlenhydraten, wenn die reine Formel keine übrig lässt.
  static EnergyDerivation calculate(
    EnergyCalculatorInput input, {
    EnergyObservedInput? observed,
  }) {
    final inputs = _normalize(input);
    if (observed != null && !_isValidObserved(observed)) {
      throw const EnergyCalculationException(
        EnergyCalculationErrors.invalidInput,
        ['observed'],
      );
    }
    return derive(inputs, observed: observed);
  }

  /// Rechnet aus bereits geprüften Eingaben, etwa denen einer gespeicherten
  /// Herleitung, ohne Alter und Grenzen erneut zu prüfen.
  static EnergyDerivation derive(
    EnergyDerivationInputs inputs, {
    EnergyObservedInput? observed,
  }) {
    // Die Ziele folgen der gemischten Rechnung, wenn es sie gibt: Nur sie
    // prüft die Verlustgrenze, und zwar zuerst, und die Makros.
    final blended = observed == null
        ? null
        : _results(inputs, observed: observed, effective: true);
    final formula = _results(inputs, effective: blended == null);
    final results = (blended ?? formula).results;
    return EnergyDerivation(
      algorithmVersion: algorithmVersion,
      inputs: inputs,
      results: results,
      formulaResults: blended == null ? null : formula.results,
      observed: switch ((observed, blended)) {
        (final input?, final mixed?) => EnergyObservedBlend(
          input: input,
          formulaTdeeKcal: mixed.formulaTdee,
          blendedTdeeKcal: mixed.effectiveTdee,
        ),
        _ => null,
      },
      warnings: _warnings(inputs, results.total.adjustmentKcal),
      sources: _sources(inputs),
    );
  }

  /// Größter beobachteter Gesamtumsatz, wie das Tageslimit einer Zielphase.
  static const _maxObservedKcal = 20000.0;

  static bool _isValidObserved(EnergyObservedInput observed) =>
      observed.observedTdeeKcal > 0 &&
      observed.observedTdeeKcal <= _maxObservedKcal &&
      _isWithin(observed.observedWeight, 0, 1);

  /// Eine deutsche Zeile für die Begründung einer Zielphase.
  static String reasonText(EnergyDerivation derivation) {
    final expenditure = derivation.results.expenditure;
    final factor = _german(expenditure.factor);
    final activity = derivation.inputs.activity.mode == EnergyMode.quick
        ? 'PAL ×$factor'
        : 'Alltag ×$factor + Sport '
              '${_german(expenditure.sportKcalPerDay ?? 0)}';
    final goal = _goalText(
      derivation.inputs.target,
      derivation.results.total.ratePercent,
    );
    final observed = switch (derivation.observed) {
      final blend? =>
        ' · Verlauf ${_german(blend.input.observedTdeeKcal.round())} kcal '
            '(Anteil ${_german((blend.input.observedWeight * 100).round())} %)',
      null => '',
    };
    return 'Mifflin-St Jeor ${_german(expenditure.bmrKcal)} · $activity · '
        '$goal$observed';
  }

  static String _goalText(EnergyTarget target, int ratePercent) {
    if (target.goal == EnergyGoal.maintain) return '±0 % (Halten)';
    final sign = ratePercent < 0 ? '−' : '+';
    final goal = target.goal == EnergyGoal.lose ? 'Diät' : 'Aufbau';
    final rate = switch (target.rate) {
      _ when target.customRatePercent != null => 'eigenes Tempo',
      EnergyRate.slow => 'langsam',
      EnergyRate.moderate => 'moderat',
      _ => 'schnell',
    };
    return '$sign${_german(ratePercent.abs())} % ($goal, $rate)';
  }

  static String _german(num value) => formatGermanNumber(value, maxDecimals: 3);

  /// Prüft die Eingabe (fehlend, ungültig, Alter) und lässt Ungenutztes weg,
  /// auch Einheiten ohne Häufigkeit. Werte außerhalb der Grenzen werden
  /// abgelehnt, nicht gekürzt.
  static EnergyDerivationInputs _normalize(EnergyCalculatorInput input) {
    _require(EnergyCalculationErrors.missingInput, _missingFields(input));
    _require(EnergyCalculationErrors.invalidInput, _invalidFields(input));
    final person = input.person;
    final age = _ageInYears(person.birthDate!, person.onDate!);
    if (age < _adultAge) {
      throw const EnergyCalculationException(
        EnergyCalculationErrors.ageBelow18,
      );
    }

    final activity = input.activity;
    final target = input.target;
    final detailed = activity.mode == EnergyMode.detailed;
    return EnergyDerivationInputs(
      person: EnergyPerson(
        sex: person.sex!,
        ageYears: age,
        heightCm: person.heightCm!,
        weightKg: person.weightKg!,
        bodyFatPercent: person.bodyFatPercent,
      ),
      activity: EnergyActivity(
        mode: activity.mode!,
        dailyActivityLevel: detailed ? activity.dailyActivityLevel : null,
        palLevel: detailed ? null : activity.palLevel,
        sessions: List.unmodifiable([
          if (detailed)
            ...activity.sessions.where((session) => session.perWeek > 0),
        ]),
      ),
      target: EnergyTarget(
        goal: target.goal!,
        rate: target.goal == EnergyGoal.maintain ? null : target.rate,
        customRatePercent: target.goal == EnergyGoal.maintain
            ? null
            : target.customRatePercent,
        proteinGPerKg: target.proteinGPerKg,
      ),
    );
  }

  /// Volle Jahre; das Jahr zählt ab dem Geburtstag.
  static int _ageInYears(DateTime birthDate, DateTime onDate) {
    final beforeBirthday =
        onDate.month < birthDate.month ||
        (onDate.month == birthDate.month && onDate.day < birthDate.day);
    return onDate.year - birthDate.year - (beforeBirthday ? 1 : 0);
  }

  static List<String> _missingFields(EnergyCalculatorInput input) {
    final EnergyCalculatorInput(:person, :activity, :target) = input;
    final mode = activity.mode;
    return _matching({
      'sex': person.sex == null,
      'birthDate': person.birthDate == null,
      'onDate': person.onDate == null,
      'heightCm': person.heightCm == null,
      'weightKg': person.weightKg == null,
      'mode': mode == null,
      'palLevel': mode == EnergyMode.quick && activity.palLevel == null,
      'dailyActivityLevel':
          mode == EnergyMode.detailed && activity.dailyActivityLevel == null,
      'goal': target.goal == null,
      'rate':
          _needsRate(target.goal) &&
          target.rate == null &&
          target.customRatePercent == null,
    });
  }

  static bool _needsRate(EnergyGoal? goal) =>
      goal == EnergyGoal.lose || goal == EnergyGoal.gain;

  static List<String> _invalidFields(EnergyCalculatorInput input) {
    final EnergyCalculatorInput(:person, :activity, :target) = input;
    final bodyFat = person.bodyFatPercent;
    // Jeder Vergleich ist für NaN falsch; verneint zählen so nur endliche
    // Zahlen als gültig.
    return _matching({
      'birthDate': _isLaterDay(person.birthDate!, person.onDate!),
      'heightCm': !_isWithin(person.heightCm!, _minHeightCm, _maxHeightCm),
      'weightKg':
          !(person.weightKg! > 0 && person.weightKg! <= _maxBodyWeightKg),
      'bodyFatPercent':
          bodyFat != null &&
          !_isWithin(bodyFat, _minBodyFatPercent, _maxBodyFatPercent),
      'sessions':
          activity.mode == EnergyMode.detailed && !_areValid(activity.sessions),
      'customRatePercent': !_isValidCustomRate(target),
      'proteinGPerKg': !_isWithin(target.proteinGPerKg, 1.6, 2.2),
    });
  }

  /// Ein eigenes Tempo nur ohne [EnergyTargetInput.rate] und in den Grenzen
  /// der Richtung; beim Halten wird es ignoriert.
  static bool _isValidCustomRate(EnergyTargetInput target) {
    final percent = target.customRatePercent;
    if (percent == null || !_needsRate(target.goal)) return true;
    final max = target.goal == EnergyGoal.lose
        ? _maxCustomLossPercent
        : _maxCustomGainPercent;
    return target.rate == null && _isWithin(percent, 1, max);
  }

  /// Vergleicht nur die Kalendertage, nicht die Uhrzeit.
  static bool _isLaterDay(DateTime day, DateTime other) => DateTime.utc(
    day.year,
    day.month,
    day.day,
  ).isAfter(DateTime.utc(other.year, other.month, other.day));

  static bool _isWithin(num value, num min, num max) =>
      value >= min && value <= max;

  /// Einheiten ohne Häufigkeit zählen für die Höchstzahl und müssen auch
  /// gültig sein.
  static bool _areValid(List<EnergySession> sessions) =>
      sessions.length <= _maxSessions && sessions.every(_isValid);

  static bool _isValid(EnergySession session) =>
      EnergyActivityKinds.met.containsKey(session.kind) &&
      _isWithin(session.perWeek, 0, _maxPerWeek) &&
      _hasAtMostTwoDecimals(session.perWeek) &&
      _isWithin(session.minutes, _minSessionMinutes, _maxSessionMinutes);

  /// Lässt den Binärfehler zweier Nachkommastellen zu (1,15 · 100 ist nicht
  /// genau 115). Die Toleranz ist relativ, so zählt nur eine echte 0 als 0.
  static bool _hasAtMostTwoDecimals(double value) {
    final hundredths = value * 100;
    final whole = hundredths.roundToDouble();
    return (hundredths - whole).abs() <= 1e-12 * whole;
  }

  /// Die zutreffenden Namen in der Reihenfolge der Prüfungen.
  static List<String> _matching(Map<String, bool> checks) => [
    for (final MapEntry(:key, :value) in checks.entries)
      if (value) key,
  ];

  static void _require(String code, List<String> fields) {
    if (fields.isNotEmpty) throw EnergyCalculationException(code, fields);
  }

  /// Ergebnisse der Formel, mit [observed] gemischt. Gerundet wird erst hier
  /// bei der Ausgabe. Die [effective] Rechnung prüft die Verlustgrenze des
  /// eigenen Tempos vor den Makros, da sie das passende Tempo nennt; die reine
  /// Formel neben einer Mischung prüft beides nicht und begrenzt ihre
  /// Kohlenhydrate auf 0 g.
  static ({
    EnergyDerivationResults results,
    double formulaTdee,
    double effectiveTdee,
  })
  _results(
    EnergyDerivationInputs inputs, {
    EnergyObservedInput? observed,
    required bool effective,
  }) {
    final person = inputs.person;
    final bmr = _mifflinStJeor(person);
    final activity = inputs.activity.mode == EnergyMode.quick
        ? _quickActivity(inputs.activity, bmr)
        : _detailedActivity(inputs.activity, person.weightKg, bmr);
    final formulaTdee = activity.tdee;
    final effectiveTdee = observed == null
        ? formulaTdee
        : (formulaTdee * (1 - observed.observedWeight)) +
              (observed.observedTdeeKcal * observed.observedWeight);
    final shift = effectiveTdee - formulaTdee;
    final ratePercent = _ratePercent(inputs.target);
    final adjustment = (effectiveTdee * ratePercent / 100).round();
    if (effective) _checkLossLimit(inputs, effectiveTdee, adjustment);
    final tdee = effectiveTdee.round();
    final detail = activity.detail;
    final restTdee = detail == null ? null : detail.restTdee + shift;
    final restDay = restTdee == null ? null : restTdee.round() + adjustment;
    final trainingDay = restTdee == null
        ? tdee + adjustment
        : (restTdee + detail!.sessionNet).round() + adjustment;
    final macros = _macrosFor(
      inputs,
      restDay ?? trainingDay,
      effective: effective,
    );
    final results = EnergyDerivationResults(
      expenditure: EnergyExpenditure(
        bmrKcal: bmr.round(),
        comparisons: _comparisons(person),
        factor: activity.factor,
        restTdeeKcal: restTdee?.round(),
        sportKcalPerDay: detail?.sportPerDay.round(),
        sessionNetKcal: detail?.sessionNet.round(),
      ),
      total: EnergyTotal(
        tdeeKcal: tdee,
        formulaTdeeKcal: formulaTdee.round(),
        tdeeSource: observed == null ? _formulaSource : _blendedSource,
        ratePercent: ratePercent,
        adjustmentKcal: adjustment,
      ),
      targets: EnergyDayTargets(
        restDayKcal: restDay,
        trainingDayKcal: trainingDay,
        proteinG: macros.protein,
        fatG: macros.fat,
        restDayCarbsG: restDay == null ? null : macros.carbsFor(restDay),
        trainingDayCarbsG: macros.carbsFor(trainingDay),
      ),
    );
    return (
      results: results,
      formulaTdee: formulaTdee,
      effectiveTdee: effectiveTdee,
    );
  }

  static double _mifflinStJeor(EnergyPerson person) =>
      (10 * person.weightKg) +
      (6.25 * person.heightCm) -
      (5 * person.ageYears) +
      (person.sex == EnergySex.male ? 5 : -161);

  static EnergyComparisons _comparisons(EnergyPerson person) {
    final harrisBenedict = person.sex == EnergySex.male
        ? 66.47 +
              (13.7 * person.weightKg) +
              (5 * person.heightCm) -
              (6.8 * person.ageYears)
        : 665.1 +
              (9.6 * person.weightKg) +
              (1.8 * person.heightCm) -
              (4.78 * person.ageYears);
    final bodyFat = person.bodyFatPercent;
    return EnergyComparisons(
      harrisBenedictKcal: harrisBenedict.round(),
      katchMcArdleKcal: bodyFat == null
          ? null
          : (370 + (21.6 * (person.weightKg * (1 - (bodyFat / 100))))).round(),
    );
  }

  static _Activity _quickActivity(EnergyActivity activity, double bmr) {
    final factor = switch (activity.palLevel!) {
      EnergyPalLevel.sedentary => 1.2,
      EnergyPalLevel.light => 1.375,
      EnergyPalLevel.moderate => 1.55,
      EnergyPalLevel.very => 1.725,
      EnergyPalLevel.extreme => 1.9,
    };
    return (factor: factor, tdee: bmr * factor, detail: null);
  }

  static _Activity _detailedActivity(
    EnergyActivity activity,
    double weightKg,
    double bmr,
  ) {
    final factor = switch (activity.dailyActivityLevel!) {
      EnergyDailyActivityLevel.sedentary => 1.35,
      EnergyDailyActivityLevel.light => 1.45,
      EnergyDailyActivityLevel.active => 1.55,
      EnergyDailyActivityLevel.veryActive => 1.65,
    };
    var weeklySport = 0.0;
    var sessionsPerWeek = 0.0;
    for (final session in activity.sessions) {
      weeklySport += session.perWeek * _sessionNetKcal(session, weightKg, bmr);
      sessionsPerWeek += session.perWeek;
    }

    final detail = (
      restTdee: bmr * factor,
      sportPerDay: weeklySport / 7,
      sessionNet: sessionsPerWeek > 0 ? weeklySport / sessionsPerWeek : 0.0,
    );
    return (
      factor: factor,
      tdee: detail.restTdee + detail.sportPerDay,
      detail: detail,
    );
  }

  /// Energie über dem Grundumsatz, damit die Ruheenergie nicht doppelt zählt.
  static double _sessionNetKcal(
    EnergySession session,
    double weightKg,
    double bmr,
  ) =>
      session.minutes /
      60.0 *
      math.max(
        0.0,
        (EnergyActivityKinds.met[session.kind]!.of(session.intensity) *
                weightKg) -
            (bmr / 24),
      );

  /// Ein eigenes Tempo zum Abnehmen darf 1 % des Körpergewichts je Woche
  /// nicht überschreiten (gleiche Rechnung wie die Warnung); die festen Stufen
  /// behalten ihre Warnung.
  static void _checkLossLimit(
    EnergyDerivationInputs inputs,
    double tdee,
    int adjustmentKcal,
  ) {
    final EnergyTarget(:goal, :customRatePercent) = inputs.target;
    final weightKg = inputs.person.weightKg;
    if (goal != EnergyGoal.lose || customRatePercent == null) return;
    if (!_exceedsLossLimit(adjustmentKcal, weightKg)) return;
    var allowed = customRatePercent - 1;
    while (allowed > 0 &&
        _exceedsLossLimit((tdee * -allowed / 100).round(), weightKg)) {
      allowed--;
    }
    throw EnergyCalculationException(
      EnergyCalculationErrors.rateAboveLimit,
      const ['customRatePercent'],
      allowed,
    );
  }

  static bool _exceedsLossLimit(int adjustmentKcal, double weightKg) =>
      adjustmentKcal.abs() * 7.0 / 7700 > _maxLossPerWeekFraction * weightKg;

  /// Prozent des Gesamtumsatzes der Stufe „schnell“; ab hier warnt auch ein
  /// eigenes Tempo.
  static int _fastPercent(EnergyGoal goal) => goal == EnergyGoal.lose ? 20 : 15;

  static int _ratePercent(EnergyTarget target) =>
      switch ((target.goal, target.rate)) {
        (EnergyGoal.lose, _) when target.customRatePercent != null =>
          -target.customRatePercent!,
        (EnergyGoal.gain, _) when target.customRatePercent != null =>
          target.customRatePercent!,
        (EnergyGoal.lose, EnergyRate.slow) => -10,
        (EnergyGoal.lose, EnergyRate.moderate) => -15,
        (EnergyGoal.lose, EnergyRate.fast) => -20,
        (EnergyGoal.gain, EnergyRate.slow) => 5,
        (EnergyGoal.gain, EnergyRate.moderate) => 10,
        (EnergyGoal.gain, EnergyRate.fast) => 15,
        _ => 0,
      };

  /// Fett in Gramm: ein Viertel des niedrigeren Ziels, mindestens 0,8 g je kg.
  static int fatFor(double weightKg, num lowerKcal) =>
      math.max(0.8 * weightKg, 0.25 * lowerKcal / 9).round();

  /// Eiweiß und Fett gelten an beiden Tagen; Fett folgt dem niedrigeren Ziel.
  /// Nur [effective] Ziele müssen Kohlenhydrate übrig lassen, die reine Formel
  /// neben einer Mischung nennt stattdessen 0 g.
  static _Macros _macrosFor(
    EnergyDerivationInputs inputs,
    int lowerKcal, {
    required bool effective,
  }) {
    final weightKg = inputs.person.weightKg;
    final macros = _Macros(
      (inputs.target.proteinGPerKg * weightKg).round(),
      fatFor(weightKg, lowerKcal),
      atLeastZero: !effective,
    );
    // Der andere Tag hat mindestens so viele kcal, das niedrigere Ziel zählt.
    if (macros.carbsFor(lowerKcal) < 0) {
      throw const EnergyCalculationException(
        EnergyCalculationErrors.macrosExceedEnergy,
      );
    }
    return macros;
  }

  static List<String> _warnings(
    EnergyDerivationInputs inputs,
    int adjustmentKcal,
  ) {
    final weeklyKcal = adjustmentKcal.abs() * 7.0;
    final EnergyTarget(:goal, :rate, :customRatePercent) = inputs.target;
    final weightKg = inputs.person.weightKg;
    final customFast =
        customRatePercent != null && customRatePercent >= _fastPercent(goal);
    return [
      if (rate == EnergyRate.fast || customFast) EnergyWarnings.fastRate,
      if (goal == EnergyGoal.lose && weeklyKcal / 7700 > 0.01 * weightKg)
        EnergyWarnings.cutAboveOnePercentPerWeek,
      if (goal == EnergyGoal.gain && weeklyKcal / 5500 > 0.005 * weightKg)
        EnergyWarnings.gainAboveHalfPercentPerWeek,
    ];
  }

  static List<String> _sources(EnergyDerivationInputs inputs) => [
    'Mifflin 1990',
    if (inputs.activity.mode == EnergyMode.detailed) ...[
      'NASEM 2023',
      'Herrmann 2024',
    ],
    if (inputs.target.goal == EnergyGoal.gain) ...['Iraki 2019', 'Helms 2023'],
    if (inputs.target.goal == EnergyGoal.lose) ...['Helms 2014', 'Garthe 2011'],
    if (inputs.person.bodyFatPercent != null) 'Katch-McArdle',
  ];
}

/// Ungerundete Aktivität; [detail] ist im Schnell-Modus null.
typedef _Activity = ({
  double factor,
  double tdee,
  ({double restTdee, double sportPerDay, double sessionNet})? detail,
});

class _Macros {
  const _Macros(this.protein, this.fat, {required this.atLeastZero});

  final int protein, fat;
  final bool atLeastZero;

  int carbsFor(int kilocalories) {
    final carbs = ((kilocalories - (4 * protein) - (9 * fat)) / 4.0).floor();
    return atLeastZero ? math.max(0, carbs) : carbs;
  }
}
