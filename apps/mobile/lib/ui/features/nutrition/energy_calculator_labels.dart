import '../../../domain/models/body/body_tracking.dart';
import '../../../domain/models/german_number_format.dart';
import '../../../domain/models/nutrition/energy_calculator.dart';
import '../../../domain/models/nutrition/energy_derivation_record.dart';
import '../../../domain/models/nutrition/rate_miss_hint.dart';
import '../../../domain/models/nutrition/recalculation_hint.dart';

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
    EnergyActivityKinds.hiking,
    EnergyActivityKinds.indoorCycling,
    EnergyActivityKinds.outdoorCycling,
    EnergyActivityKinds.rowing,
    EnergyActivityKinds.elliptical,
    EnergyActivityKinds.skiErgometer,
    EnergyActivityKinds.stairStepper,
    EnergyActivityKinds.treadmill,
  ];

  static String sessionKind(String kind) => switch (kind) {
    EnergyActivityKinds.strength => 'Krafttraining',
    EnergyActivityKinds.running => 'Laufen',
    EnergyActivityKinds.walking => 'Gehen',
    EnergyActivityKinds.hiking => 'Wandern',
    EnergyActivityKinds.indoorCycling => 'Rad-Ergometer',
    EnergyActivityKinds.outdoorCycling => 'Rad draußen',
    EnergyActivityKinds.rowing => 'Rudergerät',
    EnergyActivityKinds.elliptical => 'Crosstrainer',
    EnergyActivityKinds.skiErgometer => 'Skiergometer',
    EnergyActivityKinds.stairStepper => 'Stepper',
    EnergyActivityKinds.treadmill => 'Laufband',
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
    EnergyValueOrigin.previousTarget => 'Aus dem bisherigen Ziel',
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

  /// „69 %“.
  static String percent(int value) => '${formatGermanNumber(value)} %';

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

  /// Frage des Hinweises zur Neuberechnung.
  static const recalculationQuestion = 'Kalorienziel neu berechnen?';

  /// Erklärung der Begrenzung im Übernahme-Schritt.
  static const limitExplanation =
      'Große Sprünge schrittweise, nächste Prüfung in 2 Wochen.';

  /// Der genannte Grund eines Hinweises, z. B. „Gewicht −2,3 kg seit der
  /// Berechnung.“
  static String recalculationReason(RecalculationHint hint) =>
      switch (hint.reason) {
        RecalculationReason.bodyGoal => 'Dein Körperziel hat sich geändert.',
        RecalculationReason.weight =>
          'Gewicht ${_signedDecimal(hint.weightChangeKg ?? 0)} kg seit der '
              'Berechnung.',
        RecalculationReason.expenditure =>
          'Gesamtumsatz ${_signed(hint.expenditureChangeKcal ?? 0)} kcal seit '
              'der Berechnung.',
        RecalculationReason.dailyActivity => _dailyActivityText(
          hint.dailyActivityLevel,
        ),
        RecalculationReason.step => 'Nächster Schritt zum berechneten Ziel.',
        RecalculationReason.rateMiss => switch (hint.rateMiss) {
          final miss? => RateMissHints.reason(miss),
          null => 'Dein Gewicht folgt nicht dem geplanten Tempo.',
        },
        RecalculationReason.age =>
          'Letzte Berechnung vor ${hint.ageDays ~/ 7} Wochen.',
      };

  static String _dailyActivityText(EnergyDailyActivityLevel? level) =>
      level == null
      ? 'Deine Alltagsstufe hat sich geändert.'
      : 'Alltag jetzt „${dailyLevel(level)}“.';

  /// „+2,5“ oder „−2,3“ mit einer Nachkommastelle.
  static String _signedDecimal(double value) {
    final text = formatGermanNumber(value);
    return value > 0 && text != '0' ? '+$text' : text;
  }

  /// „Trainingstag 3.138 kcal, Ruhetag 2.730 kcal“ oder „3.138 kcal“.
  static String dayKilocalories(EnergyAdoptedTargets targets) {
    final training = formatGermanNumber(
      targets.trainingDay.kilocalories,
      maxDecimals: 2,
    );
    final rest = targets.restDay;
    if (rest == null) return '$training kcal';
    return 'Trainingstag $training kcal, Ruhetag '
        '${formatGermanNumber(rest.kilocalories, maxDecimals: 2)} kcal';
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
