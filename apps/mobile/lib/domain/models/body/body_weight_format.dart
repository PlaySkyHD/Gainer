import '../german_number_format.dart';
import '../training/workout_input.dart';
import 'body_tracking.dart';

/// Körpergewicht in der Gewichtseinheit des Kontos, z. B. „82,5 kg“ oder
/// „181,9 lbs“. Gespeichert wird immer in kg.
String formatBodyWeight(double kg, WeightUnit unit) =>
    '${formatGermanNumber(unit.fromKg(kg))} ${unit.label}';

/// Wochentrend in der Kontoeinheit mit Vorzeichen, z. B. „+0,3 kg/Woche“.
String formatBodyWeightTrend(double kgPerWeek, WeightUnit unit) {
  final value = unit.fromKg(kgPerWeek);
  final sign = value > 0 && formatGermanNumber(value) != '0' ? '+' : '';
  return '$sign${formatGermanNumber(value)} ${unit.label}/Woche';
}

/// Eingabeeinheit des Check-ins zur Kontoeinheit.
BodyWeightUnit bodyWeightUnitOf(WeightUnit unit) =>
    unit == WeightUnit.kg ? BodyWeightUnit.kilograms : BodyWeightUnit.pounds;

/// Körperfett, z. B. „23 %“ oder „23,4 %“.
String formatBodyFatPercent(double percent) =>
    '${formatGermanNumber(percent)} %';

/// Kurzform der Körperzusammensetzung eines Check-ins für Verlaufszeilen,
/// z. B. „Körperfett 23 % · Magermasse 62,8 kg“; null ohne Messung.
String? bodyCompositionSummary(DailyCheckIn checkIn, WeightUnit unit) {
  final parts = [
    if (checkIn.bodyFatPercent case final fat?)
      'Körperfett ${formatBodyFatPercent(fat)}',
    if (checkIn.leanBodyMassKg case final lean?)
      'Magermasse ${formatBodyWeight(lean, unit)}',
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}
