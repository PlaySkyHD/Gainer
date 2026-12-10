import 'food_search.dart' show normalizeFoodText;
import 'nutrition.dart';
import 'saved_food.dart';

/// Ein gespeichertes Lebensmittel mit seiner ID.
typedef SavedFoodWithId = ({String id, SavedFood value});

/// Kategorie eines BLS-Lebensmittels nach dem Präfix seines Codes
/// (Hauptgruppe und erste Ziffer); ohne oder mit unbekanntem Code
/// „Sonstiges“.
SavedFoodCategory savedFoodCategoryForBlsCode(String? code) {
  final value = code?.trim().toUpperCase() ?? '';
  if (value.isEmpty) return SavedFoodCategory.other;
  final group = value[0];
  final digit = value.length > 1 ? int.tryParse(value[1]) : null;
  return switch (group) {
    'F' || 'G' => SavedFoodCategory.fruitVegetables,
    'K' => _vegetableGroup(digit),
    'H' when digit == 6 => SavedFoodCategory.fruitVegetables,
    'H' => SavedFoodCategory.legumesNutsTofu,
    'B' || 'C' => SavedFoodCategory.breadGrainsSides,
    'E' => _eggGroup(digit),
    'M' => SavedFoodCategory.dairyEggs,
    'T' || 'U' || 'V' || 'W' => SavedFoodCategory.meatFish,
    'D' || 'S' => SavedFoodCategory.snacksSweets,
    'N' || 'P' => SavedFoodCategory.drinks,
    _ => SavedFoodCategory.other,
  };
}

/// K1–K5 sind Kartoffeln und Beilagen, K7 Pilze und Gemüse, der Rest
/// sonstiges.
SavedFoodCategory _vegetableGroup(int? digit) => switch (digit) {
  7 => SavedFoodCategory.fruitVegetables,
  final value? when value >= 1 && value <= 5 =>
    SavedFoodCategory.breadGrainsSides,
  _ => SavedFoodCategory.other,
};

/// E1 sind Eier, E4–E9 Teigwaren und Getreideerzeugnisse.
SavedFoodCategory _eggGroup(int? digit) => switch (digit) {
  1 => SavedFoodCategory.dairyEggs,
  final value? when value >= 4 => SavedFoodCategory.breadGrainsSides,
  _ => SavedFoodCategory.other,
};

/// Herkunft und Quelle für ein Lesezeichen auf ein Lebensmittel mit
/// [source]: `BLS…` wird `Bls` (mit [blsCode], falls gültig), `Open Food
/// Facts…` wird `OpenFoodFacts` mit Abrufzeit, alles andere ein eigenes
/// Lebensmittel ohne Quelle. Ein Zusatz „ (von dir geändert)“ wird entfernt
/// und setzt [edited].
({SavedFoodSource source, bool edited}) savedFoodSourceFor(
  NutritionSource? source, {
  String? blsCode,
}) {
  final raw = source?.provider?.trim();
  if (raw == null || raw.isEmpty) {
    return (source: SavedFoodSource.own, edited: false);
  }
  final edited = raw.endsWith(savedFoodEditedSuffix.trim());
  final provider = edited
      ? raw
            .substring(0, raw.length - savedFoodEditedSuffix.trim().length)
            .trim()
      : raw;
  if (provider.startsWith('BLS')) {
    final code = blsCode?.trim();
    return (
      source: SavedFoodSource(
        origin: SavedFoodOrigin.bls,
        provider: provider,
        code: code != null && _blsCode.hasMatch(code) ? code : null,
      ),
      edited: edited,
    );
  }
  if (provider.startsWith('Open Food Facts')) {
    return (
      source: SavedFoodSource(
        origin: SavedFoodOrigin.openFoodFacts,
        provider: provider,
        retrievedAtUtc: source?.retrievedAtUtc,
      ),
      edited: edited,
    );
  }
  return (source: SavedFoodSource.own, edited: false);
}

final _blsCode = RegExp(r'^[A-Za-z0-9]{7}$');

/// Startkategorie beim Merken: BLS mit Code nach [savedFoodCategoryForBlsCode],
/// alles andere „Sonstiges“.
SavedFoodCategory savedFoodCategoryFor(SavedFoodSource source) =>
    source.origin == SavedFoodOrigin.bls
    ? savedFoodCategoryForBlsCode(source.code)
    : SavedFoodCategory.other;

/// Das aktive gespeicherte Lebensmittel zu einer Auswahl: gleiche
/// [savedFoodId], sonst gleicher [blsCode], sonst ein gemeinsamer [barcode],
/// sonst – nur bei einer Auswahl ohne Code und Barcode und gespeicherten
/// ohne Code und Barcode – gleicher Name und gleiche Marke (getrimmt, ohne
/// Groß-/Kleinschreibung). Ein Katalog-Treffer mit Code oder Barcode passt
/// also nie über den Namen zu einem eigenen Lebensmittel.
///
/// Eine BLS-Auswahl ohne Code ([fromBls], etwa aus „Zuletzt verwendet“:
/// Einträge speichern den BLS-Code nicht) passt über Name und Marke auch zu
/// einem gemerkten BLS-Lebensmittel mit Code.
SavedFoodWithId? matchingSavedFood(
  Iterable<SavedFoodWithId> foods, {
  required String name,
  String? brand,
  String? savedFoodId,
  String? blsCode,
  String? barcode,
  bool fromBls = false,
}) {
  final active = [
    for (final food in foods)
      if (!food.value.isArchived) food,
  ];
  if (savedFoodId != null) {
    final byId = active.where((food) => food.id == savedFoodId).firstOrNull;
    if (byId != null) return byId;
  }
  final duplicate = savedCatalogDuplicate(
    active,
    blsCode: blsCode,
    barcode: barcode,
  );
  if (duplicate != null || _filled(blsCode) || _filled(barcode)) {
    return duplicate;
  }
  final key = _nameKey(name, brand);
  return active
      .where(
        (food) =>
            _nameKey(food.value.name, food.value.brand) == key &&
            ((food.value.sourceCode == null && food.value.barcodes.isEmpty) ||
                (fromBls && food.value.origin == SavedFoodOrigin.bls)),
      )
      .firstOrNull;
}

bool _filled(String? value) => value?.trim().isNotEmpty ?? false;

/// Das aktive gespeicherte Lebensmittel mit gleichem [blsCode] oder einem
/// gemeinsamen [barcode]; so erscheint ein Katalog-Treffer in der Suche nur
/// einmal.
SavedFoodWithId? savedCatalogDuplicate(
  Iterable<SavedFoodWithId> foods, {
  String? blsCode,
  String? barcode,
}) {
  final code = blsCode?.trim().toUpperCase();
  final scanned = barcode?.trim();
  for (final food in foods) {
    if (food.value.isArchived) continue;
    if (code != null &&
        code.isNotEmpty &&
        food.value.sourceCode?.toUpperCase() == code) {
      return food;
    }
    if (scanned != null &&
        scanned.isNotEmpty &&
        food.value.barcodes.contains(scanned)) {
      return food;
    }
  }
  return null;
}

String _nameKey(String name, String? brand) =>
    '${name.trim().toLowerCase()}|${brand?.trim().toLowerCase() ?? ''}';

/// Sucht in [foods] über Name und Marke, ohne Groß-/Kleinschreibung und
/// Umlaute, auch offline. Jedes Wort der Anfrage muss in einem Wort
/// vorkommen oder ab vier Buchstaben mit höchstens einer Abweichung ein Wort
/// oder dessen Anfang treffen („skir“ findet „Skyr“). Direkte Treffer stehen
/// vor tolerierten, sonst gilt die Reihenfolge von [foods]. Eine leere
/// Anfrage liefert alle.
List<SavedFoodWithId> searchSavedFoods(
  Iterable<SavedFoodWithId> foods,
  String query,
) {
  final terms = _words(query);
  if (terms.isEmpty) return foods.toList();
  final direct = <SavedFoodWithId>[];
  final tolerant = <SavedFoodWithId>[];
  for (final food in foods) {
    final words = _words('${food.value.name} ${food.value.brand ?? ''}');
    switch (_match(terms, words)) {
      case _Match.direct:
        direct.add(food);
      case _Match.tolerant:
        tolerant.add(food);
      case _Match.none:
        break;
    }
  }
  return [...direct, ...tolerant];
}

enum _Match { direct, tolerant, none }

List<String> _words(String text) => [
  for (final word in normalizeFoodText(text).split(' '))
    if (word.isNotEmpty) word,
];

_Match _match(List<String> terms, List<String> words) {
  var result = _Match.direct;
  for (final term in terms) {
    if (words.any((word) => word.contains(term))) continue;
    if (term.length < 4 || !words.any((word) => _closeTo(term, word))) {
      return _Match.none;
    }
    result = _Match.tolerant;
  }
  return result;
}

/// [term] weicht höchstens um eine Stelle von [word] oder dessen Anfang ab.
bool _closeTo(String term, String word) {
  if (_withinOneEdit(term, word)) return true;
  for (var length = term.length - 1; length <= term.length + 1; length++) {
    if (length < word.length &&
        _withinOneEdit(term, word.substring(0, length))) {
      return true;
    }
  }
  return false;
}

bool _withinOneEdit(String a, String b) {
  if ((a.length - b.length).abs() > 1) return false;
  var i = 0;
  var j = 0;
  var edits = 0;
  while (i < a.length && j < b.length) {
    if (a[i] != b[j]) {
      edits++;
      if (edits > 1) return false;
      if (a.length >= b.length) i++;
      if (b.length >= a.length) j++;
      continue;
    }
    i++;
    j++;
  }
  return edits + (a.length - i) + (b.length - j) <= 1;
}

/// [food] mit anderer [category]; alles andere bleibt.
SavedFood savedFoodWithCategory(SavedFood food, SavedFoodCategory category) =>
    SavedFood(
      name: food.name,
      brand: food.brand,
      category: category,
      per100Grams: food.per100Grams,
      source: food.source,
      portions: food.portions,
      barcodes: food.barcodes,
    ).withValuesEditedByUser(food.valuesEditedByUser);
