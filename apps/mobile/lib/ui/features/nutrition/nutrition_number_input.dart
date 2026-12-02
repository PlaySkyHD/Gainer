import 'nutrition_averages_view.dart' show formatNutritionNumber;

final _thousandsOnly = RegExp(r'^\d{1,3}(\.\d{3})+$');

/// Liest eine Zahleneingabe deutsch: Komma als Dezimalzeichen, Punkt als
/// Tausendertrenner („2.400“, „1.234,5“). Ohne Komma gilt ein Punkt nur bei
/// Dreiergruppen als Tausenderpunkt; sonst ist er ein Dezimalpunkt („82.4“),
/// wie ihn eine englische Tastatur liefert.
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
