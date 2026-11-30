import '../training/workout_input.dart';
import 'body_tracking.dart';

/// Zahl mit Komma, Tausenderpunkt und höchstens [maxDecimals]
/// Nachkommastellen ohne überflüssige Nullen, z. B. „82,5“, „82“, „1.102,3“.
String formatBodyNumber(double value, {int maxDecimals = 1}) {
  var text = value.abs().toStringAsFixed(maxDecimals);
  if (text.contains('.')) {
    text = text
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
  }
  final parts = text.split('.');
  final grouped = parts.first.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '.',
  );
  final result = parts.length > 1 ? '$grouped,${parts[1]}' : grouped;
  return value < 0 && double.parse(text) != 0 ? '−$result' : result;
}

/// Körpergewicht in der Gewichtseinheit des Kontos, z. B. „82,5 kg“ oder
/// „181,9 lbs“. Gespeichert wird immer in kg.
String formatBodyWeight(double kg, WeightUnit unit) =>
    '${formatBodyNumber(unit.fromKg(kg))} ${unit.label}';

/// Wochentrend in der Kontoeinheit mit Vorzeichen, z. B. „+0,3 kg/Woche“.
String formatBodyWeightTrend(double kgPerWeek, WeightUnit unit) {
  final value = unit.fromKg(kgPerWeek);
  final sign = value > 0 && formatBodyNumber(value) != '0' ? '+' : '';
  return '$sign${formatBodyNumber(value)} ${unit.label}/Woche';
}

/// Eingabeeinheit des Check-ins zur Kontoeinheit.
BodyWeightUnit bodyWeightUnitOf(WeightUnit unit) =>
    unit == WeightUnit.kg ? BodyWeightUnit.kilograms : BodyWeightUnit.pounds;
