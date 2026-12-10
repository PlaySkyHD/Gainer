import '../../../domain/models/nutrition/nutrition.dart';
import '../../../domain/models/nutrition/saved_food.dart';
import '../../../domain/models/nutrition/saved_food_catalog.dart';
import 'nutrition_averages_view.dart' show formatNutritionNumber;
import 'nutrition_number_input.dart';

/// Nährwert je 100 g im Formular „Eigenes Lebensmittel“, in Anzeige-
/// Reihenfolge.
enum SavedFoodNutrient {
  kcal('Kalorien', 'kcal'),
  protein('Eiweiß', 'g'),
  carbs('Kohlenhydrate', 'g'),
  fat('Fett', 'g'),
  fiber('Ballaststoffe', 'g'),
  salt('Salz', 'g'),
  caffeine('Koffein', 'mg');

  const SavedFoodNutrient(this.label, this.unit);

  final String label;
  final String unit;

  /// Fehlerschlüssel des Felds.
  String get errorKey => 'nutrient.$name';

  /// Höchstwert je 100 g nach dem Vertrag aus #828.
  double get maximum => switch (this) {
    kcal => SavedFoodLimits.maxKilocaloriesPer100Grams,
    protein || carbs || fat => SavedFoodLimits.maxMacroGramsPer100Grams,
    fiber => SavedFoodLimits.maxFiberGramsPer100Grams,
    salt => SavedFoodLimits.maxSaltGramsPer100Grams,
    caffeine => NutritionTotals.maxCaffeineMilligramsPer100Grams,
  };

  /// Wert aus [totals] für die Vorbelegung.
  double? of(NutritionTotals totals) => switch (this) {
    kcal => totals.kilocalories,
    protein => totals.proteinGrams,
    carbs => totals.carbohydrateGrams,
    fat => totals.fatGrams,
    fiber => totals.fiberGrams,
    salt => totals.saltGrams,
    caffeine => totals.caffeineMilligrams,
  };
}

/// Eine Portionszeile als Text.
typedef SavedFoodPortionInput = ({String label, String grams});

/// Herkunft im Formular: Quelle und, bei Katalog-Herkunft, ob die Werte vor
/// dem ersten Speichern geändert wurden.
typedef SavedFoodFormOrigin = ({SavedFoodSource source, bool edited});

/// Eigenes Lebensmittel ohne Quelle.
const SavedFoodFormOrigin savedFoodOwnOrigin = (
  source: SavedFoodSource.own,
  edited: false,
);

/// Eingaben des Formulars als Text, wie sie in den Feldern stehen.
class SavedFoodFormInput {
  const SavedFoodFormInput({
    required this.name,
    required this.nutrients,
    this.brand = '',
    this.category = SavedFoodCategory.other,
    this.portions = const [],
    this.barcodes = const [],
    this.origin = savedFoodOwnOrigin,
  });

  final String name;
  final String brand;
  final SavedFoodCategory category;
  final Map<SavedFoodNutrient, String> nutrients;
  final List<SavedFoodPortionInput> portions;
  final List<String> barcodes;
  final SavedFoodFormOrigin origin;

  SavedFoodSource get source => origin.source;

  /// Bei Katalog-Herkunft: Werte wurden vor dem ersten Speichern geändert.
  bool get valuesEditedByUser => origin.edited;
}

/// Ergebnis der Prüfung: das gültige Lebensmittel oder Fehler je Feld
/// (`name`, `brand`, `nutrient.<name>`, `macroSum`, `portion.<i>.label`,
/// `portion.<i>.grams`, `barcode.<i>`, `form`).
class SavedFoodFormCheck {
  const SavedFoodFormCheck._(this.food, this.errors);

  final SavedFood? food;
  final Map<String, String> errors;

  bool get valid => food != null;
}

const savedFoodNumberMessage = 'Bitte eine Zahl eingeben.';

/// Bezeichnung der Portion, die ein bekanntes Stückgewicht beim Merken
/// erhält.
const savedFoodPiecePortionLabel = 'Stück';

/// Vorbelegung zum Bearbeiten eines gespeicherten Lebensmittels.
SavedFoodFormInput savedFoodFormInputOf(SavedFood food) => SavedFoodFormInput(
  name: food.name,
  brand: food.brand ?? '',
  category: food.category,
  nutrients: _nutrientTexts(food.per100Grams),
  portions: [
    for (final portion in food.portions)
      (label: portion.label, grams: formatNutritionInput(portion.grams)),
  ],
  barcodes: food.barcodes,
  origin: (source: food.source, edited: food.valuesEditedByUser),
);

/// Vorbelegung zum Merken einer Auswahl aus Katalog, Barcode oder „Zuletzt
/// verwendet“: Herkunft und Kategorie nach [savedFoodSourceFor] und
/// [savedFoodCategoryFor], der Barcode der Quelle und ein bekanntes
/// Stückgewicht als Portion „Stück“.
SavedFoodFormInput savedFoodFormInputForSelection({
  required String name,
  required String? brand,
  required NutritionTotals per100Grams,
  required NutritionSource? source,
  String? blsCode,
  double? pieceGrams,
}) {
  final origin = savedFoodSourceFor(source, blsCode: blsCode);
  return SavedFoodFormInput(
    name: name,
    brand: brand ?? '',
    category: savedFoodCategoryFor(origin.source),
    nutrients: _nutrientTexts(per100Grams),
    portions: [
      if (pieceGrams != null)
        (
          label: savedFoodPiecePortionLabel,
          grams: formatNutritionInput(pieceGrams),
        ),
    ],
    barcodes: [?source?.barcode],
    origin: origin,
  );
}

Map<SavedFoodNutrient, String> _nutrientTexts(NutritionTotals totals) => {
  for (final nutrient in SavedFoodNutrient.values)
    if (nutrient.of(totals) case final value?)
      nutrient: formatNutritionInput(value),
};

/// Prüft die Eingaben mit den Regeln aus #828 und nennt bei jedem Verstoß die
/// Grenze. Leere optionale Nährwerte bleiben fehlend (nicht 0); leere
/// Portions- und Barcodezeilen zählen nicht.
SavedFoodFormCheck checkSavedFoodForm(SavedFoodFormInput input) {
  final values = <SavedFoodNutrient, double?>{};
  final errors = <String, String>{
    ..._textErrors(input),
    ..._nutrientErrors(input.nutrients, values),
    ..._portionErrors(input.portions),
    ..._barcodeErrors(input.barcodes),
  };
  if (errors.isNotEmpty) return SavedFoodFormCheck._(null, errors);
  try {
    return SavedFoodFormCheck._(_food(input, values), const {});
  } on NutritionValidationException catch (error) {
    return SavedFoodFormCheck._(null, {
      'form': error.fields.values.firstOrNull ?? 'Die Angaben sind ungültig.',
    });
  }
}

SavedFood _food(
  SavedFoodFormInput input,
  Map<SavedFoodNutrient, double?> values,
) => SavedFood(
  name: input.name,
  brand: input.brand.trim().isEmpty ? null : input.brand.trim(),
  category: input.category,
  per100Grams: NutritionTotals(
    kilocalories: values[SavedFoodNutrient.kcal]!,
    proteinGrams: values[SavedFoodNutrient.protein],
    carbohydrateGrams: values[SavedFoodNutrient.carbs],
    fatGrams: values[SavedFoodNutrient.fat],
    fiberGrams: values[SavedFoodNutrient.fiber],
    saltGrams: values[SavedFoodNutrient.salt],
    caffeineMilligrams: values[SavedFoodNutrient.caffeine],
  ),
  source: input.source,
  portions: [
    for (final portion in _filledPortions(input.portions))
      SavedFoodPortion(
        label: portion.label,
        grams: parseNutritionInput(portion.grams)!,
      ),
  ],
  barcodes: _filledBarcodes(input.barcodes),
).withValuesEditedByUser(input.valuesEditedByUser);

Map<String, String> _textErrors(SavedFoodFormInput input) {
  final name = input.name.trim();
  final brand = input.brand.trim();
  return {
    if (name.isEmpty)
      'name': 'Name fehlt.'
    else if (name.length > SavedFoodLimits.maxNameLength)
      'name': 'Höchstens ${SavedFoodLimits.maxNameLength} Zeichen.',
    if (brand.length > SavedFoodLimits.maxBrandLength)
      'brand': 'Höchstens ${SavedFoodLimits.maxBrandLength} Zeichen.',
  };
}

/// Prüft jeden Nährwert und legt die gelesenen Werte in [values] ab.
Map<String, String> _nutrientErrors(
  Map<SavedFoodNutrient, String> nutrients,
  Map<SavedFoodNutrient, double?> values,
) {
  final errors = <String, String>{};
  for (final nutrient in SavedFoodNutrient.values) {
    final text = nutrients[nutrient]?.trim() ?? '';
    final error = _nutrientError(nutrient, text, values);
    if (error != null) errors[nutrient.errorKey] = error;
  }
  final macroSum = [
    SavedFoodNutrient.protein,
    SavedFoodNutrient.carbs,
    SavedFoodNutrient.fat,
  ].fold<double>(0, (sum, nutrient) => sum + (values[nutrient] ?? 0));
  if (errors.isEmpty &&
      roundNutrition(macroSum) > SavedFoodLimits.maxMacroSumGramsPer100Grams) {
    errors['macroSum'] =
        'Eiweiß, Kohlenhydrate und Fett zusammen höchstens '
        '${_number(SavedFoodLimits.maxMacroSumGramsPer100Grams)} g je 100 g.';
  }
  return errors;
}

String? _nutrientError(
  SavedFoodNutrient nutrient,
  String text,
  Map<SavedFoodNutrient, double?> values,
) {
  if (text.isEmpty) {
    values[nutrient] = null;
    return nutrient == SavedFoodNutrient.kcal
        ? 'Kalorien je 100 g fehlen.'
        : null;
  }
  final value = parseNutritionInput(text);
  if (value == null || !value.isFinite) return savedFoodNumberMessage;
  if (value < 0) return 'Mindestens 0.';
  final rounded = roundNutrition(value);
  values[nutrient] = rounded;
  if (rounded > nutrient.maximum) {
    return 'Höchstens ${_number(nutrient.maximum)} ${nutrient.unit} je 100 g.';
  }
  return null;
}

Iterable<({int index, String label, String grams})> _indexedPortions(
  List<SavedFoodPortionInput> portions,
) sync* {
  for (final (index, portion) in portions.indexed) {
    if (portion.label.trim().isEmpty && portion.grams.trim().isEmpty) continue;
    yield (index: index, label: portion.label.trim(), grams: portion.grams);
  }
}

List<SavedFoodPortionInput> _filledPortions(
  List<SavedFoodPortionInput> portions,
) => [
  for (final portion in _indexedPortions(portions))
    (label: portion.label, grams: portion.grams),
];

Map<String, String> _portionErrors(List<SavedFoodPortionInput> portions) {
  final errors = <String, String>{};
  final seen = <String>{};
  final filled = _indexedPortions(portions).toList();
  if (filled.length > SavedFoodLimits.maxPortions) {
    errors['portions'] = 'Höchstens ${SavedFoodLimits.maxPortions} Portionen.';
  }
  for (final portion in filled) {
    final key = 'portion.${portion.index}';
    final labelError = _portionLabelError(portion.label, seen);
    if (labelError != null) errors['$key.label'] = labelError;
    final gramsError = _portionGramsError(portion.grams);
    if (gramsError != null) errors['$key.grams'] = gramsError;
  }
  return errors;
}

String? _portionLabelError(String label, Set<String> seen) {
  if (label.isEmpty) return 'Bezeichnung fehlt.';
  if (label.length > SavedFoodLimits.maxPortionLabelLength) {
    return 'Höchstens ${SavedFoodLimits.maxPortionLabelLength} Zeichen.';
  }
  if (!seen.add(label.toLowerCase())) return 'Diese Bezeichnung gibt es schon.';
  return null;
}

String? _portionGramsError(String text) {
  if (text.trim().isEmpty) return 'Gramm fehlen.';
  final value = parseNutritionInput(text);
  if (value == null || !value.isFinite) return savedFoodNumberMessage;
  final rounded = value < 0 ? -1.0 : roundNutrition(value);
  if (rounded < SavedFoodLimits.minPortionGrams ||
      rounded > SavedFoodLimits.maxPortionGrams) {
    return '${_number(SavedFoodLimits.minPortionGrams)} bis '
        '${_number(SavedFoodLimits.maxPortionGrams)} g.';
  }
  return null;
}

List<String> _filledBarcodes(List<String> barcodes) => [
  for (final barcode in barcodes)
    if (barcode.trim().isNotEmpty) barcode.trim(),
];

final _barcodePattern = RegExp(r'^[0-9]+$');

Map<String, String> _barcodeErrors(List<String> barcodes) {
  final errors = <String, String>{};
  final seen = <String>{};
  var count = 0;
  for (final (index, raw) in barcodes.indexed) {
    final barcode = raw.trim();
    if (barcode.isEmpty) continue;
    count++;
    if (!_barcodePattern.hasMatch(barcode) ||
        barcode.length < SavedFoodLimits.minBarcodeLength ||
        barcode.length > SavedFoodLimits.maxBarcodeLength) {
      errors['barcode.$index'] =
          '${SavedFoodLimits.minBarcodeLength} bis '
          '${SavedFoodLimits.maxBarcodeLength} Ziffern.';
    } else if (!seen.add(barcode)) {
      errors['barcode.$index'] = 'Diesen Barcode gibt es schon.';
    }
  }
  if (count > SavedFoodLimits.maxBarcodes) {
    errors['barcodes'] = 'Höchstens ${SavedFoodLimits.maxBarcodes} Barcodes.';
  }
  return errors;
}

String _number(double value) => formatNutritionNumber(value, decimals: 2);
