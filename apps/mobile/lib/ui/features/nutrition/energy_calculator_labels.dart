import '../../../domain/models/body/body_tracking.dart';
import '../../../domain/models/german_number_format.dart';
import '../../../domain/models/nutrition/energy_calculator.dart';
import '../../../domain/models/nutrition/energy_derivation_record.dart';

/// Deutsche Beschriftungen des Bedarfsrechners für Rechner- und
/// Herleitungs-Sheet.
abstract final class EnergyLabels {
  static const disclaimer =
      'Schätzung, keine Messung und keine medizinische Empfehlung.';

  static String dailyLevel(EnergyDailyActivityLevel level) => switch (level) {
    EnergyDailyActivityLevel.sedentary => 'Überwiegend sitzend',
    EnergyDailyActivityLevel.light => 'Leicht aktiv',
    EnergyDailyActivityLevel.active => 'Aktiv',
    EnergyDailyActivityLevel.veryActive => 'Sehr aktiv',
  };

  /// Schrittbereich einer Alltagsstufe.
  static String dailyLevelSteps(EnergyDailyActivityLevel level) =>
      switch (level) {
        EnergyDailyActivityLevel.sedentary => 'unter 5.000 Schritte',
        EnergyDailyActivityLevel.light => '5.000–7.499 Schritte',
        EnergyDailyActivityLevel.active => '7.500–9.999 Schritte',
        EnergyDailyActivityLevel.veryActive => 'ab 10.000 Schritte',
      };

  static String palLevel(EnergyPalLevel level) => switch (level) {
    EnergyPalLevel.sedentary => 'Sitzend, kaum Bewegung',
    EnergyPalLevel.light => 'Leicht aktiv',
    EnergyPalLevel.moderate => 'Mäßig aktiv',
    EnergyPalLevel.very => 'Sehr aktiv',
    EnergyPalLevel.extreme => 'Extrem aktiv',
  };

  /// Faktor einer Aktivitätsstufe, z. B. „×1,55“.
  static String palFactor(EnergyPalLevel level) => factor(switch (level) {
    EnergyPalLevel.sedentary => 1.2,
    EnergyPalLevel.light => 1.375,
    EnergyPalLevel.moderate => 1.55,
    EnergyPalLevel.very => 1.725,
    EnergyPalLevel.extreme => 1.9,
  });

  static String factor(double value) =>
      '×${formatGermanNumber(value, maxDecimals: 3)}';

  static String intensity(EnergyIntensity intensity) => switch (intensity) {
    EnergyIntensity.light => 'Leicht',
    EnergyIntensity.moderate => 'Moderat',
    EnergyIntensity.high => 'Hoch',
  };

  static String rate(EnergyRate rate) => switch (rate) {
    EnergyRate.slow => 'Langsam',
    EnergyRate.moderate => 'Moderat',
    EnergyRate.fast => 'Schnell',
  };

  static String goal(EnergyGoal goal) => switch (goal) {
    EnergyGoal.gain => 'Zunehmen',
    EnergyGoal.lose => 'Abnehmen',
    EnergyGoal.maintain => 'Halten',
  };

  /// Art des Körperziels wie im Körperziel-Editor.
  static String bodyGoal(BodyGoalKind kind) => switch (kind) {
    BodyGoalKind.bulk => 'Aufbau',
    BodyGoalKind.maintain => 'Halten',
    BodyGoalKind.cut => 'Abnehmen',
  };

  /// Die Arten, die der Rechner kennt, in der Reihenfolge der Auswahl.
  static const sessionKinds = [
    EnergyActivityKinds.strength,
    EnergyActivityKinds.running,
    EnergyActivityKinds.walking,
    EnergyActivityKinds.indoorCycling,
    EnergyActivityKinds.rowing,
    EnergyActivityKinds.elliptical,
    EnergyActivityKinds.skiErgometer,
    EnergyActivityKinds.stairStepper,
  ];

  static String sessionKind(String kind) => switch (kind) {
    EnergyActivityKinds.strength => 'Krafttraining',
    EnergyActivityKinds.running => 'Laufen',
    EnergyActivityKinds.walking => 'Gehen',
    EnergyActivityKinds.indoorCycling => 'Rad-Ergometer',
    EnergyActivityKinds.rowing => 'Rudergerät',
    EnergyActivityKinds.elliptical => 'Crosstrainer',
    EnergyActivityKinds.skiErgometer => 'Skiergometer',
    EnergyActivityKinds.stairStepper => 'Stepper',
    _ => kind,
  };

  /// „2× pro Woche · 75 min · Moderat“.
  static String session(EnergySession session) =>
      '${formatGermanNumber(session.perWeek, maxDecimals: 2)}× pro Woche · '
      '${session.minutes} min · ${intensity(session.intensity)}';

  static String origin(EnergyValueOrigin origin) => switch (origin) {
    EnergyValueOrigin.checkIn => 'Aus dem Check-in',
    EnergyValueOrigin.suggested => 'Vorschlag',
    EnergyValueOrigin.manual => 'Eigene Angabe',
  };

  static String warning(String code) => switch (code) {
    EnergyWarnings.fastRate =>
      'Schnelles Tempo: Halte es nur für kurze Zeit durch.',
    EnergyWarnings.cutAboveOnePercentPerWeek =>
      'Mehr als 1 % Körpergewicht pro Woche abnehmen kostet eher Muskeln.',
    EnergyWarnings.gainAboveHalfPercentPerWeek =>
      'Mehr als 0,5 % Körpergewicht pro Woche zunehmen bringt vor allem Fett.',
    _ => code,
  };

  /// „1.830 kcal“.
  static String kcal(num value) =>
      '${formatGermanNumber(value, maxDecimals: 0)} kcal';

  /// „161 g“; übernommene Werte können zwei Nachkommastellen haben.
  static String grams(num value) =>
      '${formatGermanNumber(value, maxDecimals: 2)} g';

  /// „+10 % · +259 kcal“.
  static String adjustment(int ratePercent, int adjustmentKcal) =>
      '${_signed(ratePercent)} % · ${_signed(adjustmentKcal)} kcal';

  static String _signed(int value) {
    final sign = value > 0 ? '+' : '';
    return '$sign${formatGermanNumber(value, maxDecimals: 0)}';
  }

  /// „Kalorienziel ab heute: 3.138 / 2.730 kcal“ (Trainings- vor Ruhetag).
  static String adopted(EnergyAdoptedTargets targets) {
    final training = formatGermanNumber(
      targets.trainingDay.kilocalories,
      maxDecimals: 2,
    );
    final rest = targets.restDay;
    final values = rest == null
        ? training
        : '$training / ${formatGermanNumber(rest.kilocalories, maxDecimals: 2)}';
    return 'Kalorienziel ab heute: $values kcal';
  }
}
