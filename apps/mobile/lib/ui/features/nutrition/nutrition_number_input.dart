import 'nutrition_averages_view.dart' show formatNutritionNumber;

/// Tausenderpunkte ohne führende Null: „1.250“, aber nicht „0.250“.
final _thousandsOnly = RegExp(r'^[1-9]\d{0,2}(\.\d{3})+$');

/// Liest eine Zahleneingabe deutsch: Komma als Dezimalzeichen, Punkt als
/// Tausendertrenner („2.400“, „1.234,5“). Ohne Komma gilt ein Punkt nur bei
/// Dreiergruppen als Tausenderpunkt; sonst ist er ein Dezimalpunkt („82.4“,
/// „0.250“), wie ihn eine englische Tastatur liefert.
double? parseNutritionInput(String input) {
  final text = input.trim().replaceAll(' ', '');
  if (text.isEmpty) return null;
  if (text.contains(',')) {
    return double.tryParse(text.replaceAll('.', '').replaceAll(',', '.'));
  }
  if (_thousandsOnly.hasMatch(text)) {
    return double.tryParse(text.replaceAll('.', ''));
  }
  return double.tryParse(text);
}

/// Vorbelegung eines Eingabefelds: deutsches Komma, Tausenderpunkt, höchstens
/// zwei Nachkommastellen und keine Nullen am Ende („2.400“, „82,4“).
String formatNutritionInput(double value) =>
    formatNutritionNumber(value, decimals: 2);
