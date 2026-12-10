import 'nutrition.dart';

/// Herkunft eines gespeicherten Lebensmittels: eigenes Lebensmittel oder
/// gemerktes Katalog-Lebensmittel (BLS, Open Food Facts).
enum SavedFoodOrigin {
  own('Own'),
  bls('Bls'),
  openFoodFacts('OpenFoodFacts');

  const SavedFoodOrigin(this.wireName);

  /// Name im Sync-Vertrag.
  final String wireName;

  /// Herkunft zu [value]; `null` bei unbekanntem Wert.
  static SavedFoodOrigin? fromWire(Object? value) =>
      values.where((origin) => origin.wireName == value).firstOrNull;
}

/// Feste Kategorien gespeicherter Lebensmittel in Anzeige-Reihenfolge.
enum SavedFoodCategory {
  fruitVegetables('FruitVegetables', 'Obst & Gemüse'),
  breadGrainsSides('BreadGrainsSides', 'Brot, Getreide & Beilagen'),
  dairyEggs('DairyEggs', 'Milchprodukte & Eier'),
  meatFish('MeatFish', 'Fleisch & Fisch'),
  legumesNutsTofu('LegumesNutsTofu', 'Hülsenfrüchte, Nüsse & Tofu'),
  snacksSweets('SnacksSweets', 'Snacks & Süßes'),
  drinks('Drinks', 'Getränke'),
  supplements('Supplements', 'Supplements'),
  other('Other', 'Sonstiges');

  const SavedFoodCategory(this.wireName, this.label);

  /// Name im Sync-Vertrag.
  final String wireName;

  /// Deutscher Anzeigename.
  final String label;

  /// Kategorie zu [value]; `null` bei unbekanntem Wert.
  static SavedFoodCategory? fromWire(Object? value) =>
      values.where((category) => category.wireName == value).firstOrNull;
}

enum SavedFoodStatus {
  active('Active'),
  archived('Archived');

  const SavedFoodStatus(this.wireName);

  /// Name im Sync-Vertrag.
  final String wireName;

  static SavedFoodStatus? fromWire(Object? value) =>
      values.where((status) => status.wireName == value).firstOrNull;
}

/// Grenzen gespeicherter Lebensmittel; Spiegel von `NutritionLimits` im
/// Backend (Fixture `contracts/fixtures/saved-foods.json`).
abstract final class SavedFoodLimits {
  /// Höchstens so viele aktive Lebensmittel je Nutzer; archivierte zählen
  /// nicht.
  static const maxActiveFoods = 1000;
  static const maxNameLength = maxFoodNameLength;
  static const maxBrandLength = maxFoodBrandLength;
  static const maxKilocaloriesPer100Grams = 950.0;
  static const maxMacroGramsPer100Grams = 100.0;
  static const maxMacroSumGramsPer100Grams = 105.0;
  static const maxSaltGramsPer100Grams = 100.0;
  static const maxFiberGramsPer100Grams = 100.0;
  static const maxPortions = 10;
  static const maxPortionLabelLength = 40;
  static const minPortionGrams = .01;
  static const maxPortionGrams = 5000.0;
  static const maxBarcodes = 5;
  static const minBarcodeLength = 4;
  static const maxBarcodeLength = 32;
  static const maxSourceProviderLength = 45;
  static const blsCodeLength = 7;
}

/// Eine benannte Portion, z. B. „Becher“ mit 150 g.
class SavedFoodPortion {
  const SavedFoodPortion({required this.label, required this.grams});

  final String label;
  final double grams;

  Map<String, Object?> toJson() => {'label': label, 'grams': grams};

  @override
  bool operator ==(Object other) =>
      other is SavedFoodPortion && other.label == label && other.grams == grams;

  @override
  int get hashCode => Object.hash(label, grams);
}

/// Herkunft und Quelle eines gespeicherten Lebensmittels. Eigene Lebensmittel
/// haben keine Quelle; BLS-Lebensmittel optional einen Code, Open Food Facts
/// eine Abrufzeit.
class SavedFoodSource {
  const SavedFoodSource({
    required this.origin,
    this.provider,
    this.code,
    this.retrievedAtUtc,
  });

  /// Eigenes Lebensmittel ohne Quelle.
  static const own = SavedFoodSource(origin: SavedFoodOrigin.own);

  final SavedFoodOrigin origin;

  /// Quelle zum Zeitpunkt des Merkens, z. B. „BLS 4.0“ oder „Open Food Facts“.
  final String? provider;

  /// BLS-Code (7 Buchstaben oder Ziffern).
  final String? code;

  /// Abrufzeit bei Open Food Facts.
  final DateTime? retrievedAtUtc;
}

/// Menge eines Eintrags aus einem gespeicherten Lebensmittel: Gramm und, wenn
/// in Stück erfasst, Stückzahl und Stückgewicht.
class SavedFoodAmount {
  const SavedFoodAmount({required this.grams, this.pieces, this.pieceGrams});

  final double grams;
  final double? pieces;
  final double? pieceGrams;
}

/// Name, Marke, Werte je 100 g und Quelle eines Eintrags oder
/// Gericht-Bestandteils aus einem gespeicherten Lebensmittel. Der Snapshot
/// verweist nicht auf das Lebensmittel.
class SavedFoodEntryFood {
  const SavedFoodEntryFood({
    required this.name,
    required this.brand,
    required this.per100Grams,
    required this.source,
  });

  final String name;
  final String? brand;
  final NutritionTotals per100Grams;
  final NutritionSource source;
}

/// Quelle eines Eintrags aus einem eigenen Lebensmittel.
const savedFoodOwnProvider = 'Eigenes Lebensmittel';

/// Zusatz zur Katalogquelle, wenn der Nutzer Name, Marke oder Werte geändert
/// hat.
const savedFoodEditedSuffix = ' (von dir geändert)';

/// Ein gespeichertes Lebensmittel: eigenes Lebensmittel oder gemerktes
/// Katalog-Lebensmittel mit bearbeitbaren Werten. Die lokale Arbeitskopie ist
/// der Server-Snapshot ohne `savedFoodId` und `version`; die ID führt die
/// Ressource.
class SavedFood {
  /// Prüft alle Felder mit denselben Regeln wie der Server und wirft
  /// [NutritionValidationException] mit allen Feldfehlern. Vor dem ersten
  /// Speichern geänderte Katalogwerte markiert [withValuesEditedByUser].
  factory SavedFood({
    required String name,
    String? brand,
    SavedFoodCategory category = SavedFoodCategory.other,
    required NutritionTotals per100Grams,
    SavedFoodSource source = SavedFoodSource.own,
    List<SavedFoodPortion> portions = const [],
    List<String> barcodes = const [],
  }) => _validated((
    origin: source.origin,
    provider: source.provider,
    code: source.code,
    retrievedAtUtc: source.retrievedAtUtc,
    valuesEditedByUser: false,
    name: name,
    brand: brand,
    category: category,
    per100: _Per100.of(per100Grams),
    portions: portions,
    barcodes: barcodes,
    status: SavedFoodStatus.active,
    createdAtUtc: null,
    updatedAtUtc: null,
  ));

  /// Liest die Arbeitskopie oder einen Server-Snapshot. Unbekannte Herkunft,
  /// Kategorie oder fehlende kcal sind Feldfehler wie auf dem Server.
  factory SavedFood.fromJson(Map<String, dynamic> json) => _validated((
    origin: json['origin'] == null
        ? SavedFoodOrigin.own
        : SavedFoodOrigin.fromWire(json['origin']),
    provider: _optionalText(json, 'sourceProvider'),
    code: _optionalText(json, 'sourceCode'),
    retrievedAtUtc: switch (json['sourceRetrievedAtUtc']) {
      null => null,
      final String value => DateTime.parse(value).toUtc(),
      _ => throw const FormatException('Invalid sourceRetrievedAtUtc.'),
    },
    valuesEditedByUser: json['valuesEditedByUser'] == true,
    name: _optionalText(json, 'name') ?? '',
    brand: _optionalText(json, 'brand'),
    category: json['category'] == null
        ? SavedFoodCategory.other
        : SavedFoodCategory.fromWire(json['category']),
    per100: _Per100.fromJson(json['per100Grams']),
    portions: [
      for (final item in _objects(json['portions']))
        SavedFoodPortion(
          label: _optionalText(item, 'label') ?? '',
          grams: _optionalNumber(item, 'grams') ?? 0,
        ),
    ],
    barcodes: [
      for (final item in _values(json['barcodes']))
        item is String
            ? item
            : throw const FormatException('Invalid barcode value.'),
    ],
    status: json['status'] == null
        ? SavedFoodStatus.active
        : SavedFoodStatus.fromWire(json['status']),
    createdAtUtc: _optionalText(json, 'createdAtUtc'),
    updatedAtUtc: _optionalText(json, 'updatedAtUtc'),
  ));

  SavedFood._(_Fields fields)
    : origin = fields.origin!,
      sourceProvider = _trimmedOrNull(fields.provider),
      sourceCode = _trimmedOrNull(fields.code),
      sourceRetrievedAtUtc = fields.retrievedAtUtc?.toUtc(),
      // Eigene Lebensmittel haben keine Katalogwerte, die geändert sein
      // könnten.
      valuesEditedByUser =
          fields.origin != SavedFoodOrigin.own && fields.valuesEditedByUser,
      name = fields.name.trim(),
      brand = _trimmedOrNull(fields.brand),
      category = fields.category!,
      per100Grams = fields.per100.totals,
      portions = List.unmodifiable([
        for (final portion in fields.portions)
          SavedFoodPortion(label: portion.label.trim(), grams: portion.grams),
      ]),
      barcodes = List.unmodifiable([
        for (final barcode in fields.barcodes) barcode.trim(),
      ]),
      status = fields.status!,
      createdAtUtc = fields.createdAtUtc,
      updatedAtUtc = fields.updatedAtUtc;

  final SavedFoodOrigin origin;
  final String? sourceProvider;
  final String? sourceCode;
  final DateTime? sourceRetrievedAtUtc;

  /// Bei Katalog-Herkunft: Der Nutzer hat Name, Marke oder einen Wert je
  /// 100 g geändert. Bleibt danach gesetzt.
  final bool valuesEditedByUser;
  final String name;
  final String? brand;
  final SavedFoodCategory category;
  final NutritionTotals per100Grams;
  final List<SavedFoodPortion> portions;
  final List<String> barcodes;
  final SavedFoodStatus status;
  final String? createdAtUtc;
  final String? updatedAtUtc;

  bool get isArchived => status == SavedFoodStatus.archived;

  SavedFoodSource get source => SavedFoodSource(
    origin: origin,
    provider: sourceProvider,
    code: sourceCode,
    retrievedAtUtc: sourceRetrievedAtUtc,
  );

  Map<String, Object?> toJson() => {
    'origin': origin.wireName,
    'sourceProvider': sourceProvider,
    'sourceCode': sourceCode,
    'sourceRetrievedAtUtc': sourceRetrievedAtUtc?.toIso8601String(),
    'valuesEditedByUser': valuesEditedByUser,
    'name': name,
    'brand': brand,
    'category': category.wireName,
    'per100Grams': {
      'kilocalories': per100Grams.kilocalories,
      'proteinGrams': per100Grams.proteinGrams,
      'carbohydrateGrams': per100Grams.carbohydrateGrams,
      'fatGrams': per100Grams.fatGrams,
      'saltGrams': per100Grams.saltGrams,
      'fiberGrams': per100Grams.fiberGrams,
      'caffeineMilligrams': per100Grams.caffeineMilligrams,
    },
    'portions': [for (final portion in portions) portion.toJson()],
    'barcodes': [...barcodes],
    'status': status.wireName,
    'createdAtUtc': createdAtUtc,
    'updatedAtUtc': updatedAtUtc,
  };

  /// Dieser Stand als Speicherung über [previous]: Herkunft und Quelle sowie
  /// Anlagezeit bleiben die von [previous], `valuesEditedByUser` folgt
  /// [savedFoodValuesEditedByUser], und das Lebensmittel ist aktiv
  /// (Speichern stellt ein archiviertes wieder her). [updatedAtUtc] ist die
  /// lokale Änderungszeit, bis der Server seine liefert.
  SavedFood savedOver(SavedFood? previous, {required String updatedAtUtc}) {
    final kept = previous ?? this;
    return _copy(
      source: kept.source,
      valuesEditedByUser: savedFoodValuesEditedByUser(
        kept.origin,
        this,
        previous,
      ),
      status: SavedFoodStatus.active,
      createdAtUtc: previous?.createdAtUtc ?? updatedAtUtc,
      updatedAtUtc: updatedAtUtc,
    );
  }

  /// Archiviert bzw. wiederhergestellt, sonst unverändert.
  SavedFood withStatus(SavedFoodStatus status, {String? updatedAtUtc}) => _copy(
    source: source,
    valuesEditedByUser: valuesEditedByUser,
    status: status,
    createdAtUtc: createdAtUtc,
    updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
  );

  /// Derselbe Stand mit [edited] als `valuesEditedByUser`: Der Nutzer hat
  /// Name, Marke oder Werte eines Katalog-Lebensmittels schon vor dem ersten
  /// Speichern geändert. Wirkt nur bei Katalog-Herkunft.
  SavedFood withValuesEditedByUser(bool edited) => _copy(
    source: source,
    valuesEditedByUser: edited,
    status: status,
    createdAtUtc: createdAtUtc,
    updatedAtUtc: updatedAtUtc,
  );

  SavedFood _copy({
    required SavedFoodSource source,
    required bool valuesEditedByUser,
    required SavedFoodStatus status,
    required String? createdAtUtc,
    required String? updatedAtUtc,
  }) => _validated((
    origin: source.origin,
    provider: source.provider,
    code: source.code,
    retrievedAtUtc: source.retrievedAtUtc,
    valuesEditedByUser: valuesEditedByUser,
    name: name,
    brand: brand,
    category: category,
    per100: _Per100.of(per100Grams),
    portions: portions,
    barcodes: barcodes,
    status: status,
    createdAtUtc: createdAtUtc,
    updatedAtUtc: updatedAtUtc,
  ));

  /// Snapshot für einen Eintrag oder Gericht-Bestandteil: Name, Marke und
  /// Werte je 100 g auf Basis 100 g. Quelle „Eigenes Lebensmittel“ bei eigenen
  /// Lebensmitteln, sonst die gemerkte Quelle, bei geänderten Werten mit
  /// Zusatz. Barcode ist [scannedBarcode], sonst der erste.
  SavedFoodEntryFood entryFood({String? scannedBarcode}) {
    final suffix = valuesEditedByUser ? savedFoodEditedSuffix : '';
    final provider = origin == SavedFoodOrigin.own
        ? savedFoodOwnProvider
        : '${sourceProvider ?? ''}$suffix';
    final scanned = scannedBarcode?.trim();
    return SavedFoodEntryFood(
      name: name,
      brand: brand,
      per100Grams: per100Grams,
      source: NutritionSource(
        provider: provider,
        barcode: scanned == null || scanned.isEmpty
            ? barcodes.firstOrNull
            : scanned,
        retrievedAtUtc: sourceRetrievedAtUtc,
        basisGrams: 100,
      ),
    );
  }

  /// Leere [query] oder Teil von Name oder Marke (siehe [savedFoodSearchKey]).
  bool matchesQuery(String? query) {
    final key = savedFoodSearchKey(query);
    return key.isEmpty ||
        savedFoodSearchKey(name).contains(key) ||
        savedFoodSearchKey(brand).contains(key);
  }
}

/// Gespeicherter Wert von `valuesEditedByUser`: `false` bei eigenen
/// Lebensmitteln; sonst `true`, wenn [next] ihn setzt, [previous] ihn hatte
/// oder [next] Name, Marke oder einen Wert je 100 g gegenüber [previous]
/// ändert. Kategorie, Portionen, Barcodes und Status zählen nicht. Der Server
/// rechnet dieselbe Regel.
bool savedFoodValuesEditedByUser(
  SavedFoodOrigin origin,
  SavedFood next,
  SavedFood? previous,
) {
  if (origin == SavedFoodOrigin.own) return false;
  if (next.valuesEditedByUser || (previous?.valuesEditedByUser ?? false)) {
    return true;
  }
  return previous != null &&
      (previous.name != next.name ||
          previous.brand != next.brand ||
          !_samePer100(previous.per100Grams, next.per100Grams));
}

/// Standardmenge je Lebensmittel (ID → Menge): Gramm und Stück des neuesten
/// Eintrags in der Reihenfolge von „Zuletzt verwendet“, dessen Barcode einer
/// der Barcodes des Lebensmittels ist, bei einem Lebensmittel ohne Barcode
/// mit gleichem Namen und gleicher Marke (getrimmt, ohne Groß-/Kleinschreibung).
/// Ohne Treffer die erste Portion mit einem Stück, sonst 100 g.
Map<String, SavedFoodAmount> savedFoodDefaultAmounts(
  Iterable<({String id, SavedFood value})> foods,
  List<NutritionDay> days,
) {
  final byBarcode = <String, ({NutritionEntry entry, int rank})>{};
  final byName = <String, NutritionEntry>{};
  for (final (rank, entry) in _newestFirst(days).indexed) {
    final barcode = entry.source?.barcode;
    if (barcode != null && barcode.isNotEmpty) {
      byBarcode.putIfAbsent(barcode, () => (entry: entry, rank: rank));
    }
    byName.putIfAbsent(_nameKey(entry.productName, entry.brand), () => entry);
  }
  return {
    for (final food in foods)
      food.id: switch (_match(food.value, byBarcode, byName)) {
        final NutritionEntry entry => SavedFoodAmount(
          grams: entry.amountGrams,
          pieces: entry.pieceCount,
          pieceGrams: entry.pieceGrams,
        ),
        null => _portionAmount(food.value),
      },
  };
}

/// Suchschlüssel: klein geschrieben, ä, ö, ü und ß als ae, oe, ue und ss.
String savedFoodSearchKey(String? value) => (value ?? '')
    .trim()
    .toLowerCase()
    .replaceAll('ä', 'ae')
    .replaceAll('ö', 'oe')
    .replaceAll('ü', 'ue')
    .replaceAll('ß', 'ss');

/// Reihenfolge der Liste: Kategorie, dann Name klein geschrieben, dann ID.
/// Der Server sortiert gleich.
int compareSavedFoods(
  ({String id, SavedFood value}) a,
  ({String id, SavedFood value}) b,
) {
  final byCategory = a.value.category.index.compareTo(b.value.category.index);
  if (byCategory != 0) return byCategory;
  final byName = a.value.name.toLowerCase().compareTo(
    b.value.name.toLowerCase(),
  );
  return byName != 0 ? byName : a.id.compareTo(b.id);
}

NutritionEntry? _match(
  SavedFood food,
  Map<String, ({NutritionEntry entry, int rank})> byBarcode,
  Map<String, NutritionEntry> byName,
) {
  if (food.barcodes.isEmpty) return byName[_nameKey(food.name, food.brand)];
  final matches = [for (final barcode in food.barcodes) ?byBarcode[barcode]]
    ..sort((a, b) => a.rank.compareTo(b.rank));
  return matches.firstOrNull?.entry;
}

SavedFoodAmount _portionAmount(SavedFood food) =>
    switch (food.portions.firstOrNull) {
      final SavedFoodPortion portion => SavedFoodAmount(
        grams: portion.grams,
        pieces: 1,
        pieceGrams: portion.grams,
      ),
      null => const SavedFoodAmount(grams: 100),
    };

/// Einträge in der Reihenfolge von „Zuletzt verwendet“: Kalendertag, dann
/// Mahlzeit, dann Position, jeweils absteigend.
List<NutritionEntry> _newestFirst(List<NutritionDay> days) {
  final uses =
      [
        for (final day in days)
          for (final entry in day.entries) (date: day.localDate, entry: entry),
      ]..sort((a, b) {
        final byDate = b.date.compareTo(a.date);
        if (byDate != 0) return byDate;
        final byMeal = b.entry.meal.index.compareTo(a.entry.meal.index);
        if (byMeal != 0) return byMeal;
        return b.entry.position.compareTo(a.entry.position);
      });
  return [for (final use in uses) use.entry];
}

String _nameKey(String name, String? brand) =>
    '${name.trim().toLowerCase()}|${brand?.trim().toLowerCase() ?? ''}';

bool _samePer100(NutritionTotals a, NutritionTotals b) =>
    a.kilocalories == b.kilocalories &&
    a.proteinGrams == b.proteinGrams &&
    a.carbohydrateGrams == b.carbohydrateGrams &&
    a.fatGrams == b.fatGrams &&
    a.saltGrams == b.saltGrams &&
    a.fiberGrams == b.fiberGrams &&
    a.caffeineMilligrams == b.caffeineMilligrams;

/// Ungeprüfte Felder; `null` bei Herkunft, Kategorie oder Status heißt
/// „unbekannter Wert“.
typedef _Fields = ({
  SavedFoodOrigin? origin,
  String? provider,
  String? code,
  DateTime? retrievedAtUtc,
  bool valuesEditedByUser,
  String name,
  String? brand,
  SavedFoodCategory? category,
  _Per100 per100,
  List<SavedFoodPortion> portions,
  List<String> barcodes,
  SavedFoodStatus? status,
  String? createdAtUtc,
  String? updatedAtUtc,
});

/// Werte je 100 g vor der Prüfung; kcal darf hier noch fehlen.
class _Per100 {
  const _Per100(this.kilocalories, this.values);

  factory _Per100.of(NutritionTotals totals) => _Per100(totals.kilocalories, {
    _protein: totals.proteinGrams,
    _carbohydrates: totals.carbohydrateGrams,
    _fat: totals.fatGrams,
    _salt: totals.saltGrams,
    _fiber: totals.fiberGrams,
    _caffeine: totals.caffeineMilligrams,
  });

  factory _Per100.fromJson(Object? value) {
    if (value == null) return const _Per100(null, {});
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Invalid per100Grams.');
    }
    return _Per100(_optionalNumber(value, 'kilocalories'), {
      for (final (key, field) in _per100Keys)
        field: _optionalNumber(value, key),
    });
  }

  final double? kilocalories;

  /// Optionale Werte nach Fehlerschlüssel.
  final Map<String, double?> values;

  _Per100 rounded() {
    final kilocalories = this.kilocalories;
    return _Per100(kilocalories == null ? null : _hundredths(kilocalories), {
      for (final MapEntry(:key, :value) in values.entries)
        key: value == null ? null : _hundredths(value),
    });
  }

  NutritionTotals get totals => NutritionTotals(
    kilocalories: kilocalories!,
    proteinGrams: values[_protein],
    carbohydrateGrams: values[_carbohydrates],
    fatGrams: values[_fat],
    saltGrams: values[_salt],
    fiberGrams: values[_fiber],
    caffeineMilligrams: values[_caffeine],
  );
}

const _kilocalories = 'kilocaloriesPer100Grams';
const _protein = 'proteinGramsPer100Grams';
const _carbohydrates = 'carbohydrateGramsPer100Grams';
const _fat = 'fatGramsPer100Grams';
const _salt = 'saltGramsPer100Grams';
const _fiber = 'fiberGramsPer100Grams';
const _caffeine = 'caffeineMilligramsPer100Grams';

/// JSON-Schlüssel je 100 g und ihr Fehlerschlüssel.
const _per100Keys = [
  ('proteinGrams', _protein),
  ('carbohydrateGrams', _carbohydrates),
  ('fatGrams', _fat),
  ('saltGrams', _salt),
  ('fiberGrams', _fiber),
  ('caffeineMilligrams', _caffeine),
];

/// Höchstwerte der optionalen Werte je 100 g.
const _per100Maximums = {
  _protein: SavedFoodLimits.maxMacroGramsPer100Grams,
  _carbohydrates: SavedFoodLimits.maxMacroGramsPer100Grams,
  _fat: SavedFoodLimits.maxMacroGramsPer100Grams,
  _salt: SavedFoodLimits.maxSaltGramsPer100Grams,
  _fiber: SavedFoodLimits.maxFiberGramsPer100Grams,
  _caffeine: NutritionTotals.maxCaffeineMilligramsPer100Grams,
};

/// Spielraum für Rundungsfehler in `double` beim Vergleich mit Grenzen in
/// Hundertsteln.
const _epsilon = 1e-9;

/// Wie der Server (`decimal.Round(x, 2, MidpointRounding.AwayFromZero)`) und
/// seine numeric(…, 2)-Spalten: Hundertstel, die Mitte von null weg.
double _hundredths(double value) =>
    value < 0 ? -roundNutrition(-value) : roundNutrition(value);

/// Rundet Werte je 100 g und Portionsgramm vor jeder Prüfung und jedem
/// Vergleich, damit App, Server und Datenbank dieselben Werte halten.
_Fields _rounded(_Fields fields) => (
  origin: fields.origin,
  provider: fields.provider,
  code: fields.code,
  retrievedAtUtc: fields.retrievedAtUtc,
  valuesEditedByUser: fields.valuesEditedByUser,
  name: fields.name,
  brand: fields.brand,
  category: fields.category,
  per100: fields.per100.rounded(),
  portions: [
    for (final portion in fields.portions)
      SavedFoodPortion(label: portion.label, grams: _hundredths(portion.grams)),
  ],
  barcodes: fields.barcodes,
  status: fields.status,
  createdAtUtc: fields.createdAtUtc,
  updatedAtUtc: fields.updatedAtUtc,
);

SavedFood _validated(_Fields raw) {
  final fields = _rounded(raw);
  final errors = <String, String>{
    ..._textErrors(fields),
    ..._per100Errors(fields.per100),
    ..._portionErrors(fields.portions),
    ..._barcodeErrors(fields.barcodes),
    ..._sourceErrors(fields),
    if (fields.status == null) 'status': 'Ungültiger Status.',
  };
  if (errors.isNotEmpty) throw NutritionValidationException(errors);
  return SavedFood._(fields);
}

Map<String, String> _textErrors(_Fields fields) {
  final name = fields.name.trim();
  final brand = fields.brand?.trim() ?? '';
  return {
    if (name.isEmpty || name.length > SavedFoodLimits.maxNameLength)
      'name': 'Name erforderlich (maximal 200 Zeichen).',
    if (brand.length > SavedFoodLimits.maxBrandLength)
      'brand': 'Marke: maximal 160 Zeichen.',
    if (fields.category == null) 'category': 'Unbekannte Kategorie.',
  };
}

Map<String, String> _per100Errors(_Per100 per100) {
  final kilocalories = per100.kilocalories;
  final errors = <String, String>{
    if (kilocalories == null)
      _kilocalories: 'Kalorien je 100 g erforderlich.'
    else if (!_within(kilocalories, SavedFoodLimits.maxKilocaloriesPer100Grams))
      _kilocalories: 'Kalorien je 100 g: 0 bis 950.',
  };
  for (final MapEntry(key: field, value: maximum) in _per100Maximums.entries) {
    final value = per100.values[field];
    if (value != null && !_within(value, maximum)) {
      errors[field] = 'Wert je 100 g außerhalb des erlaubten Bereichs.';
    }
  }
  final macroSum = [
    _protein,
    _carbohydrates,
    _fat,
  ].fold<double>(0, (sum, field) => sum + (per100.values[field] ?? 0));
  if (macroSum > SavedFoodLimits.maxMacroSumGramsPer100Grams + _epsilon) {
    errors['macroSum'] =
        'Eiweiß, Kohlenhydrate und Fett zusammen höchstens 105 g je 100 g.';
  }
  return errors;
}

bool _within(double value, double maximum) =>
    value.isFinite && value >= 0 && value <= maximum + _epsilon;

Map<String, String> _portionErrors(List<SavedFoodPortion> portions) {
  final labels = [for (final portion in portions) portion.label.trim()];
  final String? error;
  if (portions.length > SavedFoodLimits.maxPortions) {
    error = 'Höchstens 10 Portionen.';
  } else if (labels.any(
    (label) =>
        label.isEmpty || label.length > SavedFoodLimits.maxPortionLabelLength,
  )) {
    error = 'Jede Portion braucht eine Bezeichnung mit 1 bis 40 Zeichen.';
  } else if ({for (final label in labels) label.toLowerCase()}.length !=
      labels.length) {
    error = 'Portionsbezeichnungen müssen verschieden sein.';
  } else if (portions.any(
    (portion) =>
        !portion.grams.isFinite ||
        portion.grams < SavedFoodLimits.minPortionGrams - _epsilon ||
        portion.grams > SavedFoodLimits.maxPortionGrams + _epsilon,
  )) {
    error = 'Jede Portion wiegt 0,01 bis 5.000 g.';
  } else {
    error = null;
  }
  return {'portions': ?error};
}

final _barcodePattern = RegExp(r'^[0-9]{4,32}$');

Map<String, String> _barcodeErrors(List<String> barcodes) {
  final trimmed = [for (final barcode in barcodes) barcode.trim()];
  final String? error;
  if (trimmed.length > SavedFoodLimits.maxBarcodes) {
    error = 'Höchstens 5 Barcodes.';
  } else if (!trimmed.every(_barcodePattern.hasMatch)) {
    error = 'Ein Barcode besteht aus 4 bis 32 Ziffern.';
  } else if (trimmed.toSet().length != trimmed.length) {
    error = 'Jeder Barcode darf nur einmal vorkommen.';
  } else {
    error = null;
  }
  return {'barcodes': ?error};
}

final _blsCodePattern = RegExp(r'^[A-Za-z0-9]{7}$');

Map<String, String> _sourceErrors(_Fields fields) {
  final provider = _trimmedOrNull(fields.provider);
  final code = _trimmedOrNull(fields.code);
  final retrieved = fields.retrievedAtUtc;
  final String? error = switch (fields.origin) {
    null => null,
    SavedFoodOrigin.own =>
      provider == null && code == null && retrieved == null
          ? null
          : 'Ein eigenes Lebensmittel hat keine Quelle.',
    final SavedFoodOrigin origin => _catalogSourceError(
      origin,
      provider,
      code,
      retrieved,
    ),
  };
  return {
    if (fields.origin == null) 'origin': 'Unbekannte Herkunft.',
    'source': ?error,
  };
}

String? _catalogSourceError(
  SavedFoodOrigin origin,
  String? provider,
  String? code,
  DateTime? retrievedAtUtc,
) {
  if (provider == null ||
      provider.length > SavedFoodLimits.maxSourceProviderLength) {
    return 'Ein Katalog-Lebensmittel braucht eine Quelle (1 bis 45 Zeichen).';
  }
  if (origin == SavedFoodOrigin.bls) {
    if (retrievedAtUtc != null) {
      return 'Nur Open-Food-Facts-Lebensmittel haben eine Abrufzeit.';
    }
    return code == null || _blsCodePattern.hasMatch(code)
        ? null
        : 'Ein BLS-Code hat 7 Buchstaben oder Ziffern.';
  }
  return code == null ? null : 'Nur BLS-Lebensmittel haben einen Code.';
}

String? _trimmedOrNull(String? value) {
  final trimmed = value?.trim();
  return trimmed == null || trimmed.isEmpty ? null : trimmed;
}

String? _optionalText(Map<String, dynamic> json, String key) =>
    switch (json[key]) {
      null => null,
      final String value => value,
      _ => throw FormatException('Invalid $key.'),
    };

double? _optionalNumber(Map<String, dynamic> json, String key) =>
    switch (json[key]) {
      null => null,
      final num value => value.toDouble(),
      _ => throw FormatException('Invalid $key.'),
    };

List<Object?> _values(Object? value) => switch (value) {
  null => const [],
  final List<Object?> list => list,
  _ => throw const FormatException('Expected a list.'),
};

List<Map<String, dynamic>> _objects(Object? value) => [
  for (final item in _values(value))
    item is Map<String, dynamic>
        ? item
        : throw const FormatException('Expected a list of objects.'),
];
