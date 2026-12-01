/// Auslöser „Rate verfehlt Zielband“ als reine Funktion: Verfehlt der
/// Gewichtstrend im aktuellen Fenster und in der Vorwoche das Zieltempo der
/// berechneten Zielphase, schlägt die App eine Änderung beider Tagesziele
/// vor. Nur die App prüft das; der Trend kommt vom Server.
library;

import '../german_number_format.dart';
import 'energy_calculator.dart';
import 'energy_derivation_record.dart';
import 'observed_expenditure.dart';

/// Der Vorschlag: beide Tagesziele um [deltaKcal] ändern.
class RateMissHint {
  const RateMissHint({
    required this.goal,
    required this.expectedKgPerWeek,
    required this.trendKgPerWeek,
    required this.previousTrendKgPerWeek,
    required this.deltaKcal,
  });

  final EnergyGoal goal;

  /// Zieltempo der Zielphase in kg je Woche; 0 beim Halten.
  final double expectedKgPerWeek;

  /// Trend des aktuellen Fensters und der Vorwoche in kg je Woche.
  final double trendKgPerWeek, previousTrendKgPerWeek;

  /// Vorgeschlagene Änderung, auf 10 kcal gerundet und gedeckelt.
  final int deltaKcal;

  /// Der Schritt, den „Anpassen“ in der Herleitung festhält.
  EnergyObservedAdjustment adjustmentOn(String date) =>
      EnergyObservedAdjustment(
        date: date,
        deltaKcal: deltaKcal,
        trendKgPerWeek: trendKgPerWeek,
        expectedKgPerWeek: expectedKgPerWeek,
      );
}

abstract final class RateMissHints {
  /// Energiedichte eines Kilogramms beim Aufbau, sonst (Abnahme, Halten).
  static const gainDensityKcalPerKg = 5500;
  static const lossDensityKcalPerKg = 7700;

  /// Zielband: halbe erwartete Rate, mindestens 0,25 % des Gewichts je Woche.
  static const relativeTolerance = 0.5;
  static const bodyWeightTolerance = 0.0025;

  /// Größte vorgeschlagene Änderung eines Tagesziels.
  static const maxDeltaKcal = 200;

  /// Die Energiedichte folgt dem gespeicherten Ziel, nicht dem Trend.
  static int densityFor(EnergyGoal goal) =>
      goal == EnergyGoal.gain ? gainDensityKcalPerKg : lossDensityKcalPerKg;

  /// Null, wenn ein Fenster keinen beobachteten Wert oder Trend hat oder
  /// eines das Zielband trifft.
  static RateMissHint? evaluate({
    required EnergyDerivationRecord record,
    required ObservedExpenditure observed,
  }) {
    final goal = record.formula.inputs.target.goal;
    final expected = goal == EnergyGoal.maintain
        ? 0.0
        : record.rateTargetKgPerWeek;
    final weightKg = record.formula.inputs.person.weightKg;
    final trend = _trend(observed.current);
    final previous = _trend(observed.previousWeek);
    if (trend == null ||
        previous == null ||
        !misses(trend, expected, weightKg) ||
        !misses(previous, expected, weightKg)) {
      return null;
    }
    final delta = deltaFor(goal, expected, trend);
    if (delta == 0) return null;
    return RateMissHint(
      goal: goal,
      expectedKgPerWeek: expected,
      trendKgPerWeek: trend,
      previousTrendKgPerWeek: previous,
      deltaKcal: delta,
    );
  }

  /// `|trend − erwartet| > max(0,5 · |erwartet|, 0,0025 · Gewicht)`, in
  /// ganzen Zehntausendsteln verglichen, damit die Grenze exakt gilt.
  static bool misses(double trend, double expected, double weightKg) {
    int units(double value) => (value * 10000).round();
    final difference = units(trend - expected).abs();
    final tolerance = units(relativeTolerance * expected.abs());
    final floor = units(bodyWeightTolerance * weightKg);
    return difference > (tolerance > floor ? tolerance : floor);
  }

  /// `round10((erwartet − trend) · Dichte / 7)`, gedeckelt auf ±200 kcal.
  static int deltaFor(EnergyGoal goal, double expected, double trend) {
    final raw = ObservedExpenditures.round10(
      (expected - trend) * densityFor(goal) / 7,
    );
    return raw.clamp(-maxDeltaKcal, maxDeltaKcal);
  }

  /// Ein beobachteter Trend zählt nur mit beobachtetem Wert.
  static double? _trend(ObservedExpenditureWindow window) =>
      window.observedTdeeKcal == null ? null : window.trendKgPerWeek;

  /// „Gewicht steigt langsamer als geplant (+0,12 statt +0,33 kg/Woche).“
  static String reason(RateMissHint hint) {
    final trend = _kg(hint.trendKgPerWeek);
    if (hint.goal == EnergyGoal.maintain) {
      final verb = hint.trendKgPerWeek > 0 ? 'steigt' : 'sinkt';
      return 'Gewicht $verb statt zu halten ($trend kg/Woche).';
    }
    final expectedSign = hint.expectedKgPerWeek.sign;
    final trendSign = (hint.trendKgPerWeek * 100).round().sign;
    final planned = '($trend statt ${_kg(hint.expectedKgPerWeek)} kg/Woche).';
    final goalVerb = hint.goal == EnergyGoal.gain ? 'steigen' : 'sinken';
    if (trendSign == 0) {
      return 'Gewicht bleibt gleich statt zu $goalVerb $planned';
    }
    if (trendSign != expectedSign) {
      final verb = trendSign > 0 ? 'steigt' : 'sinkt';
      return 'Gewicht $verb statt zu $goalVerb $planned';
    }
    final faster = hint.trendKgPerWeek.abs() > hint.expectedKgPerWeek.abs();
    final verb = hint.goal == EnergyGoal.gain ? 'steigt' : 'sinkt';
    final pace = faster ? 'schneller' : 'langsamer';
    return 'Gewicht $verb $pace als geplant $planned';
  }

  /// „Ziel um +160 kcal anheben?“
  static String question(RateMissHint hint) {
    final action = hint.deltaKcal > 0 ? 'anheben' : 'senken';
    return 'Ziel um ${EnergyDerivationRecord.signedKcal(hint.deltaKcal)} kcal '
        '$action?';
  }

  /// Grund und Frage in einem Satz, wie der Hinweis sie zeigt.
  static String text(RateMissHint hint) => '${reason(hint)} ${question(hint)}';

  /// Mit Vorzeichen und zwei Nachkommastellen: „+0,12“, „−0,21“, „±0,00“.
  static String _kg(double value) {
    final hundredths = (value * 100).round();
    final sign = hundredths > 0
        ? '+'
        : hundredths < 0
        ? '−'
        : '±';
    final text = formatGermanNumber(hundredths.abs() / 100, maxDecimals: 2);
    final parts = text.split(',');
    final decimals = parts.length > 1 ? parts[1].padRight(2, '0') : '00';
    return '$sign${parts.first},$decimals';
  }
}
