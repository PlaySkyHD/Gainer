/// Beobachteter Gesamtumsatz (`tdee-observed-v1`) vom Server, wie die App ihn
/// nutzt: anzeigen, mit der aktuellen Rechnung mischen und den Verlauf mit
/// dem Zieltempo vergleichen. Die Schätzung selbst rechnet nur der Server.
library;

import '../german_number_format.dart';
import 'energy_calculator.dart';

/// Ein Fenster der Schätzung, wie der Server es liefert (kcal ganz, Trend und
/// Gewicht mit zwei Nachkommastellen).
class ObservedExpenditureWindow {
  const ObservedExpenditureWindow({
    required this.algorithmVersion,
    required this.windowFrom,
    required this.windowThrough,
    required this.completeDays,
    required this.weighIns,
    this.avgIntakeKcal,
    this.trendKgPerWeek,
    this.energyDensityKcalPerKg,
    this.observedTdeeKcal,
    this.formulaTdeeKcal,
    this.observedWeight,
    this.blendedTdeeKcal,
    this.reasons = const [],
  });

  final String algorithmVersion;

  /// Kalendertage als `yyyy-MM-dd`.
  final String windowFrom, windowThrough;
  final int completeDays, weighIns;
  final int? avgIntakeKcal;
  final double? trendKgPerWeek;
  final int? energyDensityKcalPerKg;

  /// Null, wenn die Daten nicht reichen; der Grund steht in [reasons].
  final int? observedTdeeKcal;
  final int? formulaTdeeKcal;
  final double? observedWeight;
  final int? blendedTdeeKcal;
  final List<String> reasons;
}

/// Das Fenster bis gestern und das 7 Tage früher endende.
class ObservedExpenditure {
  const ObservedExpenditure({
    required this.current,
    required this.previousWeek,
  });

  final ObservedExpenditureWindow current, previousWeek;
}

abstract final class ObservedExpenditures {
  static const algorithmVersion = EnergyObservedInput.observedAlgorithmVersion;

  /// Fenster in Tagen und Mindestdaten von `tdee-observed-v1`.
  static const windowDays = 28;
  static const minCompleteDays = 14;
  static const minWeighIns = 8;

  /// Vollständige Tage über dem Minimum, bis der beobachtete Wert sein volles
  /// Gewicht hat, und dieses Gewicht.
  static const blendRampDays = 14;
  static const maxObservedWeight = 0.8;

  static const notEnoughCompleteDays = 'notEnoughCompleteDays';
  static const notEnoughWeighIns = 'notEnoughWeighIns';
  static const invalidObservedEstimate = 'invalidObservedEstimate';

  /// Gewicht des beobachteten Werts nach der Zahl vollständiger Tage, wie der
  /// Server mit Formelwert mischt.
  static double weightFor(int completeDays) =>
      ((completeDays - minCompleteDays) / blendRampDays).clamp(0.0, 1.0) *
      maxObservedWeight;

  /// Was der Rechner mit dem Fenster mischt; null ohne beobachteten Wert
  /// oder mit einer anderen Algorithmus-Version. Hatte der Server keinen
  /// Formelwert (Gewicht 1), gilt das Gewicht nach der Zahl vollständiger
  /// Tage, denn die App rechnet ihre eigene Formel.
  static EnergyObservedInput? blendInput(ObservedExpenditureWindow window) {
    final observed = window.observedTdeeKcal;
    if (observed == null || window.algorithmVersion != algorithmVersion) {
      return null;
    }
    final weight = window.formulaTdeeKcal == null
        ? weightFor(window.completeDays)
        : window.observedWeight;
    if (weight == null) return null;
    return EnergyObservedInput(
      windowFrom: window.windowFrom,
      windowThrough: window.windowThrough,
      completeDays: window.completeDays,
      weighIns: window.weighIns,
      observedTdeeKcal: observed.toDouble(),
      observedWeight: weight,
    );
  }

  /// „28 Tage, 26 vollständig, 24 Wiegungen“.
  static String windowText(ObservedExpenditureWindow window) =>
      '$windowDays Tage, ${window.completeDays} vollständig, '
      '${window.weighIns} ${window.weighIns == 1 ? 'Wiegung' : 'Wiegungen'}';

  /// Warum es keinen beobachteten Wert gibt, als eine Zeile; der erste Grund
  /// zählt.
  static String missingText(ObservedExpenditureWindow window) {
    final reasons = window.reasons;
    if (reasons.contains(notEnoughCompleteDays)) {
      return 'Noch zu wenige vollständige Tage '
          '(${window.completeDays} von $minCompleteDays)';
    }
    if (reasons.contains(notEnoughWeighIns)) {
      return 'Noch zu wenige Wiegungen (${window.weighIns} von $minWeighIns)';
    }
    return 'Der Verlauf ergibt noch keinen plausiblen Wert';
  }

  /// Auf 10 kcal gerundet, halbe Schritte weg von null.
  static int round10(num value) => (value / 10).round() * 10;

  /// „2.570 kcal“ für die Körperziel-Karte.
  static String roundedKcalText(int kilocalories) =>
      '${formatGermanNumber(round10(kilocalories))} kcal';
}
