import '../german_number_format.dart';
import '../training/workout_input.dart';
import 'body_tracking.dart';

/// Körpergewicht in der Gewichtseinheit des Kontos, z. B. „82,5 kg“ oder
/// „181,9 lbs“. Gespeichert wird immer in kg.
String formatBodyWeight(double kg, WeightUnit unit) =>
    '${formatGermanNumber(unit.fromKg(kg))} ${unit.label}';

/// Wochentrend in der Kontoeinheit mit Vorzeichen, z. B. „+0,3 kg/Woche“.
/// Der Ziel-Fortschritt zeigt Trend und nötige Rate mit [maxDecimals] 2
/// („−0,29 kg/Woche“), weil kleine Raten sonst auf 0 fallen.
String formatBodyWeightTrend(
  double kgPerWeek,
  WeightUnit unit, {
  int maxDecimals = 1,
}) {
  final value = unit.fromKg(kgPerWeek);
  final text = formatGermanNumber(value, maxDecimals: maxDecimals);
  final sign = value > 0 && text != '0' ? '+' : '';
  return '$sign$text ${unit.label}/Woche';
}

/// Eingabeeinheit des Check-ins zur Kontoeinheit.
BodyWeightUnit bodyWeightUnitOf(WeightUnit unit) =>
    unit == WeightUnit.kg ? BodyWeightUnit.kilograms : BodyWeightUnit.pounds;

/// Körperfett in Prozent, z. B. „15,2 %“.
String formatBodyFatPercent(double percent) =>
    '${formatGermanNumber(percent)} %';

/// Körperzusammensetzung eines Check-ins als Beschriftung und Wert. Fehlt
/// einer der beiden Werte, steht der andere aus Gewicht berechnet da, mit dem
/// Zusatz „berechnet“. Berechnete Werte werden nie gespeichert.
List<({String label, String value})> bodyCompositionLines(
  DailyCheckIn checkIn,
  WeightUnit unit,
) {
  final fat = checkIn.bodyFatPercent;
  final lean = checkIn.leanBodyMassKg;
  final weight = checkIn.weightKg;
  final derivedFat = fat == null && lean != null && weight > 0
      ? bodyFatFromLeanBodyMass(weight, lean)
      : null;
  final derivedLean = lean == null && fat != null
      ? leanBodyMassFromBodyFat(weight, fat)
      : null;
  return [
    if (fat != null)
      (label: 'Körperfett', value: formatBodyFatPercent(fat))
    else if (derivedFat != null)
      (
        label: 'Körperfett',
        value: '${formatBodyFatPercent(derivedFat)} (berechnet)',
      ),
    if (lean != null)
      (label: 'Fettfreie Masse', value: formatBodyWeight(lean, unit))
    else if (derivedLean != null)
      (
        label: 'Fettfreie Masse',
        value: '${formatBodyWeight(derivedLean, unit)} (berechnet)',
      ),
  ];
}
