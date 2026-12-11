import 'dart:convert';
import 'dart:math' as math;

enum NutritionMeal { breakfast, lunch, dinner, snacks }

enum NutritionTargetInputMode { grams, percent }

enum NutritionTargetCategory { custom, cut, maintenance, bulk }

/// Ob ein Tag für sein Ernährungsziel als Trainings- oder Ruhetag zählt.
enum NutritionDayKind { training, rest }

NutritionDayKind? nutritionDayKindFromWire(Object? value) => switch (value) {
  null => null,
  'Training' => NutritionDayKind.training,
  'Rest' => NutritionDayKind.rest,
  _ => throw FormatException('Unbekannte Tagesart: $value'),
};

String nutritionDayKindToWire(NutritionDayKind value) => switch (value) {
  NutritionDayKind.training => 'Training',
  NutritionDayKind.rest => 'Rest',
};

/// Lokale Uhrzeit eines Ernährungseintrags mit Minutengenauigkeit; auf dem
/// Draht als „HH:mm“ (24 Stunden, zweistellig).
class NutritionTime implements Comparable<NutritionTime> {
  const NutritionTime(this.hour, this.minute)
    : assert(hour >= 0 && hour < 24),
      assert(minute >= 0 && minute < 60);

  /// Uhrzeit von [value] in dessen Zeitzone, Sekunden abgeschnitten.
  factory NutritionTime.fromDateTime(DateTime value) =>
      NutritionTime(value.hour, value.minute);

  /// Liest „HH:mm“; alles andere (Sekunden, einstellige Stunde, 24:00) wirft
  /// eine [FormatException].
  factory NutritionTime.parse(String value) {
    final match = _pattern.firstMatch(value);
    if (match == null) {
      throw FormatException('Ungültige Uhrzeit: $value');
    }
    final hour = int.parse(match.group(1)!);
    final minute = int.parse(match.group(2)!);
    if (hour > 23 || minute > 59) {
      throw FormatException('Ungültige Uhrzeit: $value');
    }
    return NutritionTime(hour, minute);
  }

  static final _pattern = RegExp(r'^(\d{2}):(\d{2})$');

  /// Standardzeit je Mahlzeit; Spiegel von `NutritionMealTimes` im Backend.
  static NutritionTime defaultFor(NutritionMeal meal) => switch (meal) {
    NutritionMeal.breakfast => const NutritionTime(8, 0),
    NutritionMeal.lunch => const NutritionTime(12, 0),
    NutritionMeal.dinner => const NutritionTime(19, 0),
    NutritionMeal.snacks => const NutritionTime(15, 0),
  };

  final int hour;
  final int minute;

  /// „HH:mm“, zugleich die Anzeige in der App.
  String format() =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  /// Dieser Zeitpunkt am Kalendertag von [day] (lokal).
  DateTime onDay(DateTime day) =>
      DateTime(day.year, day.month, day.day, hour, minute);

  @override
  int compareTo(NutritionTime other) =>
      (hour * 60 + minute).compareTo(other.hour * 60 + other.minute);

  @override
  bool operator ==(Object other) =>
      other is NutritionTime && other.hour == hour && other.minute == minute;

  @override
  int get hashCode => Object.hash(hour, minute);

  @override
  String toString() => format();
}

class NutritionValidationException implements Exception {
  const NutritionValidationException(this.fields);
  final Map<String, String> fields;

  @override
  String toString() => 'NutritionValidationException($fields)';
}

class NutritionTotals {
  const NutritionTotals({
    required this.kilocalories,
    this.proteinGrams,
    this.carbohydrateGrams,
    this.fatGrams,
    this.saltGrams,
    this.fiberGrams,
    this.caffeineMilligrams,
  });

  final double kilocalories;
  final double? proteinGrams;
  final double? carbohydrateGrams;
  final double? fatGrams;

  /// Salz in Gramm; fehlt bei Einträgen ohne Salzangabe.
  final double? saltGrams;

  /// Ballaststoffe in Gramm; fehlt bei Einträgen ohne Angabe.
  final double? fiberGrams;

  /// Koffein in Milligramm; fehlt bei Einträgen ohne Angabe (zählt nicht als
  /// 0 mg).
  final double? caffeineMilligrams;

  /// Obergrenze für Koffein pro 100 g; Spiegel von
  /// `NutritionLimits.MaxCaffeineMilligramsPer100Grams` im Backend.
  static const maxCaffeineMilligramsPer100Grams = 100000.0;

  factory NutritionTotals.fromJson(Map<String, dynamic> json) =>
      NutritionTotals(
        kilocalories: _number(json, 'kilocalories'),
        proteinGrams: _nullableNumber(json, 'proteinGrams'),
        carbohydrateGrams: _nullableNumber(json, 'carbohydrateGrams'),
        fatGrams: _nullableNumber(json, 'fatGrams'),
        saltGrams: _nullableNumber(json, 'saltGrams'),
        fiberGrams: _nullableNumber(json, 'fiberGrams'),
        caffeineMilligrams: _nullableNumber(json, 'caffeineMilligrams'),
      );

  Map<String, Object?> toJson() => {
    'kilocalories': kilocalories,
    'proteinGrams': proteinGrams,
    'carbohydrateGrams': carbohydrateGrams,
    'fatGrams': fatGrams,
    if (saltGrams != null) 'saltGrams': saltGrams,
    if (fiberGrams != null) 'fiberGrams': fiberGrams,
    if (caffeineMilligrams != null) 'caffeineMilligrams': caffeineMilligrams,
  };

  NutritionTotals scaled(double factor) => NutritionTotals(
    kilocalories: roundNutrition(kilocalories * factor),
    proteinGrams: _scale(proteinGrams, factor),
    carbohydrateGrams: _scale(carbohydrateGrams, factor),
    fatGrams: _scale(fatGrams, factor),
    saltGrams: _scale(saltGrams, factor),
    fiberGrams: _scale(fiberGrams, factor),
    caffeineMilligrams: _scale(caffeineMilligrams, factor),
  );

  static NutritionTotals get zero => const NutritionTotals(kilocalories: 0);
}

class NutritionSource {
  const NutritionSource({
    this.provider,
    this.barcode,
    this.retrievedAtUtc,
    required this.basisGrams,
  });

  final String? provider;
  final String? barcode;
  final DateTime? retrievedAtUtc;
  final double basisGrams;

  factory NutritionSource.fromJson(Map<String, dynamic> json) =>
      NutritionSource(
        provider: json['provider'] as String?,
        barcode: json['barcode'] as String?,
        retrievedAtUtc: json['retrievedAtUtc'] == null
            ? null
            : DateTime.parse(json['retrievedAtUtc'] as String).toUtc(),
        basisGrams: _number(json, 'basisGrams'),
      );

  Map<String, Object?> toJson() => {
    'provider': provider,
    'barcode': barcode,
    'retrievedAtUtc': retrievedAtUtc?.toUtc().toIso8601String(),
    'basisGrams': basisGrams,
  };
}

class NutritionEntry {
  NutritionEntry({
    required this.entryId,
    required this.meal,
    required this.position,
    required String productName,
    required String? brand,
    required this.amountGrams,
    required this.per100Grams,
    required this.source,
    this.pieceGrams,
    this.pieceCount,
    this.localTime,
  }) : productName = productName.trim(),
       brand = brand?.trim().isEmpty == true ? null : brand?.trim() {
    validateNutritionEntry(this);
  }

  final String entryId;
  final NutritionMeal meal;
  final int position;
  final String productName;
  final String? brand;
  final double amountGrams;
  final NutritionTotals per100Grams;
  final NutritionSource? source;

  /// Gewicht eines Stücks (Ei, Scheibe, Brötchen); bleibt gemerkt, auch wenn
  /// die Menge in Gramm eingegeben wurde.
  final double? pieceGrams;

  /// Stückzahl, wenn die Menge in Stück eingegeben wurde; dann gilt
  /// [amountGrams] = [pieceCount] × [pieceGrams].
  final double? pieceCount;

  /// Lokale Uhrzeit des Eintrags. Tageseinträge tragen sie; Vorlagen-Einträge
  /// und Einträge aus einem Stand vor der Uhrzeit nicht (dann ergänzt der
  /// Server sie).
  final NutritionTime? localTime;

  NutritionTotals get totals => per100Grams.scaled(amountGrams / 100);

  factory NutritionEntry.fromJson(Map<String, dynamic> json) => NutritionEntry(
    entryId: _requiredString(json, 'entryId'),
    meal: nutritionMealFromWire(_requiredString(json, 'meal')),
    position: json['position'] as int,
    productName: _requiredString(json, 'productName'),
    brand: json['brand'] as String?,
    amountGrams: _number(json, 'amountGrams'),
    per100Grams: NutritionTotals.fromJson(
      _object(json['per100Grams'], 'per100Grams'),
    ),
    source: json['source'] == null
        ? null
        : NutritionSource.fromJson(_object(json['source'], 'source')),
    pieceGrams: _portionValue(json, 'pieceGrams'),
    pieceCount: _portionValue(json, 'pieceCount'),
    localTime: switch (json['localTime']) {
      null => null,
      final String value => NutritionTime.parse(value),
      _ => throw const FormatException('Invalid localTime.'),
    },
  );

  Map<String, Object?> toJson() => {
    'entryId': entryId,
    'meal': nutritionMealToWire(meal),
    'position': position,
    'productName': productName,
    'brand': brand,
    'amountGrams': amountGrams,
    'totals': totals.toJson(),
    'per100Grams': per100Grams.toJson(),
    'source': source?.toJson(),
    if (pieceGrams != null) 'pieceGrams': pieceGrams,
    if (pieceCount != null) 'pieceCount': pieceCount,
    if (localTime case final time?) 'localTime': time.format(),
  };

  NutritionEntry copyWith({
    NutritionMeal? meal,
    int? position,
    String? productName,
    String? brand,
    bool clearBrand = false,
    double? amountGrams,
    NutritionTotals? per100Grams,
    NutritionSource? source,
    bool clearSource = false,
    double? pieceGrams,
    double? pieceCount,
    bool clearPieces = false,
    NutritionTime? localTime,
    bool clearLocalTime = false,
  }) => NutritionEntry(
    entryId: entryId,
    meal: meal ?? this.meal,
    position: position ?? this.position,
    productName: productName ?? this.productName,
    brand: clearBrand ? null : brand ?? this.brand,
    amountGrams: amountGrams ?? this.amountGrams,
    per100Grams: per100Grams ?? this.per100Grams,
    source: clearSource ? null : source ?? this.source,
    pieceGrams: clearPieces ? pieceGrams : pieceGrams ?? this.pieceGrams,
    pieceCount: clearPieces ? pieceCount : pieceCount ?? this.pieceCount,
    localTime: clearLocalTime ? null : localTime ?? this.localTime,
  );

  /// Kopie mit neuer ID für eine Tagesvorlage; Vorlagen speichern keine
  /// Uhrzeit.
  NutritionEntry forTemplate(String entryId) => NutritionEntry(
    entryId: entryId,
    meal: meal,
    position: position,
    productName: productName,
    brand: brand,
    amountGrams: amountGrams,
    per100Grams: per100Grams,
    source: source,
    pieceGrams: pieceGrams,
    pieceCount: pieceCount,
  );
}

class NutritionDay {
  NutritionDay({
    required this.localDate,
    required List<NutritionEntry> entries,
    this.dayKind,
  }) : entries = List.unmodifiable(_orderedEntries(entries)) {
    if (!isValidLocalDate(localDate)) {
      throw const NutritionValidationException({
        'localDate': 'Ungültiger Kalendertag.',
      });
    }
    if (entries.length > 200) {
      throw const NutritionValidationException({
        'entries': 'Maximal 200 Einträge pro Tag.',
      });
    }
    final ids = entries.map((item) => item.entryId).toSet();
    if (ids.length != entries.length) {
      throw const NutritionValidationException({
        'entries': 'Eintrags-IDs müssen eindeutig sein.',
      });
    }
    for (final meal in NutritionMeal.values) {
      final positions = entries
          .where((item) => item.meal == meal)
          .map((item) => item.position)
          .toList();
      if (positions.toSet().length != positions.length ||
          positions.any((value) => value < 0)) {
        throw const NutritionValidationException({
          'entries': 'Positionen innerhalb einer Mahlzeit müssen eindeutig und gültig sein.',
        });
      }
    }
  }

  final String localDate;
  final List<NutritionEntry> entries;

  /// Vom Nutzer festgelegte Tagesart; null heißt automatisch.
  final NutritionDayKind? dayKind;

  NutritionTotals get totals {
    double? sum(double? Function(NutritionTotals) select) {
      final values = entries
          .map((item) => select(item.totals))
          .whereType<double>()
          .toList();
      return values.isEmpty
          ? null
          : roundNutrition(values.fold<double>(0, (a, b) => a + b));
    }

    return NutritionTotals(
      kilocalories: roundNutrition(
        entries.fold<double>(0, (a, item) => a + item.totals.kilocalories),
      ),
      proteinGrams: sum((v) => v.proteinGrams),
      carbohydrateGrams: sum((v) => v.carbohydrateGrams),
      fatGrams: sum((v) => v.fatGrams),
      saltGrams: sum((v) => v.saltGrams),
      fiberGrams: sum((v) => v.fiberGrams),
      caffeineMilligrams: sum((v) => v.caffeineMilligrams),
    );
  }

  factory NutritionDay.fromJson(Map<String, dynamic> json) => NutritionDay(
    localDate: _requiredString(json, 'localDate'),
    entries: _objectList(
      json['entries'],
      'entries',
    ).map(NutritionEntry.fromJson).toList(),
    dayKind: nutritionDayKindFromWire(json['dayKind']),
  );

  Map<String, Object?> toJson() => {
    'localDate': localDate,
    'entries': [for (final entry in entries) entry.toJson()],
    if (dayKind case final kind?) 'dayKind': nutritionDayKindToWire(kind),
  };

  NutritionDay withEntries(List<NutritionEntry> entries) =>
      NutritionDay(localDate: localDate, entries: entries, dayKind: dayKind);

  NutritionDay withDayKind(NutritionDayKind? dayKind) =>
      NutritionDay(localDate: localDate, entries: entries, dayKind: dayKind);

  NutritionDay replace(NutritionEntry entry) {
    final index = entries.indexWhere((item) => item.entryId == entry.entryId);
    final next = [...entries];
    if (index == -1) {
      next.add(entry.copyWith(position: _nextPosition(entry.meal)));
    } else {
      next[index] = entry;
    }
    return withEntries(next);
  }

  NutritionDay remove(String entryId) => withEntries(
    _reindex(entries.where((item) => item.entryId != entryId).toList()),
  );

  NutritionDay move(String entryId, NutritionMeal meal, int targetPosition) {
    final matches = entries.where((item) => item.entryId == entryId);
    final moving = matches.isEmpty ? null : matches.first;
    if (moving == null) {
      throw StateError('Der Ernährungseintrag ist nicht verfügbar.');
    }
    final items = entries.where((item) => item.entryId != entryId).toList();
    final destination = items.where((item) => item.meal == meal).toList()
      ..sort((a, b) => a.position.compareTo(b.position));
    if (targetPosition < 0 || targetPosition > destination.length) {
      throw RangeError.range(
        targetPosition,
        0,
        destination.length,
        'targetPosition',
      );
    }
    destination.insert(
      targetPosition,
      moving.copyWith(meal: meal, position: targetPosition),
    );
    final other = items.where((item) => item.meal != meal);
    return withEntries([...other, ..._reindex(destination)]);
  }

  int _nextPosition(NutritionMeal meal) => entries
      .where((item) => item.meal == meal)
      .fold<int>(0, (max, item) => math.max(max, item.position + 1));
}

/// Benannte Kopie der Einträge eines Ernährungstags, die sich auf andere Tage
/// anwenden lässt. Angewendete Einträge sind Kopien mit neuen IDs.
class NutritionDayTemplate {
  NutritionDayTemplate({
    required this.templateId,
    required String name,
    required this.dayKind,
    required List<NutritionEntry> entries,
    this.updatedAtUtc,
  }) : name = name.trim(),
       entries = List.unmodifiable(
         _orderedEntries([
           for (final entry in entries)
             entry.localTime == null
                 ? entry
                 : entry.copyWith(clearLocalTime: true),
         ]),
       ) {
    if (templateId.isEmpty) {
      throw const NutritionValidationException({
        'templateId': 'Vorlage ohne ID.',
      });
    }
    if (this.name.isEmpty || this.name.length > maxNameLength) {
      throw const NutritionValidationException({
        'name': 'Der Name muss 1 bis 80 Zeichen haben.',
      });
    }
    if (entries.isEmpty || entries.length > maxEntriesPerDay) {
      throw const NutritionValidationException({
        'entries': 'Eine Vorlage braucht 1 bis 200 Einträge.',
      });
    }
    if (entries.map((item) => item.entryId).toSet().length != entries.length) {
      throw const NutritionValidationException({
        'entries': 'Eintrags-IDs müssen eindeutig sein.',
      });
    }
  }

  factory NutritionDayTemplate.fromJson(Map<String, dynamic> json) =>
      NutritionDayTemplate(
        templateId: _requiredString(json, 'templateId'),
        name: _requiredString(json, 'name'),
        dayKind: nutritionDayKindFromWire(json['dayKind']),
        entries: _objectList(
          json['entries'],
          'entries',
        ).map(NutritionEntry.fromJson).toList(),
        updatedAtUtc: DateTime.tryParse((json['updatedAtUtc'] as String?) ?? '')
            ?.toUtc(),
      );

  static const maxNameLength = 80;
  static const maxTemplates = 50;

  final String templateId;
  final String name;
  final NutritionDayKind? dayKind;
  final List<NutritionEntry> entries;
  final DateTime? updatedAtUtc;

  NutritionTotals get totals =>
      NutritionDay(localDate: '2000-01-01', entries: entries).totals;

  Map<String, Object?> toJson() => {
    'templateId': templateId,
    'name': name,
    'dayKind': dayKind == null ? null : nutritionDayKindToWire(dayKind!),
    'entries': [for (final entry in entries) entry.toJson()],
    if (updatedAtUtc case final stamp?)
      'updatedAtUtc': stamp.toUtc().toIso8601String(),
  };
}

/// Höchstzahl der Einträge eines Tages, auch nach dem Anwenden einer Vorlage.
const maxEntriesPerDay = 200;

class ReusableMealComponent {
  ReusableMealComponent({
    required this.componentId,
    required this.position,
    required String name,
    required String? brand,
    required this.amountGrams,
    required this.per100Grams,
    required this.source,
    this.pieceGrams,
    this.pieceCount,
  }) : name = name.trim(),
       brand = brand?.trim().isEmpty == true ? null : brand?.trim() {
    if (componentId.isEmpty ||
        position < 0 ||
        this.name.isEmpty ||
        this.name.length > maxFoodNameLength ||
        !amountGrams.isFinite ||
        amountGrams <= 0) {
      throw const NutritionValidationException({
        'components': 'Gerichtseintrag ist ungültig.',
      });
    }
    _validateTotals(per100Grams);
    validatePortion(amountGrams, pieceGrams, pieceCount);
  }

  final String componentId;
  final int position;
  final String name;
  final String? brand;
  final double amountGrams;
  final NutritionTotals per100Grams;
  final NutritionSource? source;
  final double? pieceGrams;
  final double? pieceCount;
  NutritionTotals get totals => per100Grams.scaled(amountGrams / 100);

  factory ReusableMealComponent.fromJson(Map<String, dynamic> json) =>
      ReusableMealComponent(
        componentId: _requiredString(json, 'componentId'),
        position: json['position'] as int,
        name: _requiredString(json, 'name'),
        brand: json['brand'] as String?,
        amountGrams: _number(json, 'amountGrams'),
        per100Grams: NutritionTotals.fromJson(
          _object(json['per100Grams'], 'per100Grams'),
        ),
        source: json['source'] == null
            ? null
            : NutritionSource.fromJson(_object(json['source'], 'source')),
        pieceGrams: _portionValue(json, 'pieceGrams'),
        pieceCount: _portionValue(json, 'pieceCount'),
      );

  Map<String, Object?> toJson() => {
    'componentId': componentId,
    'position': position,
    'name': name,
    'brand': brand,
    'amountGrams': amountGrams,
    'totals': totals.toJson(),
    'per100Grams': per100Grams.toJson(),
    'source': source?.toJson(),
    if (pieceGrams != null) 'pieceGrams': pieceGrams,
    if (pieceCount != null) 'pieceCount': pieceCount,
  };
}

class ReusableMeal {
  ReusableMeal({
    required String name,
    required String? description,
    required this.standardPortion,
    required List<ReusableMealComponent> components,
    this.status = 'Active',
    this.createdAtUtc,
    this.updatedAtUtc,
    String? preparationNotes,
  }) : name = name.trim(),
       description = description?.trim().isEmpty == true
           ? null
           : description?.trim(),
       preparationNotes = preparationNotes?.trim().isEmpty == true
           ? null
           : preparationNotes?.trim(),
       components = List.unmodifiable(
         <ReusableMealComponent>[...components]
           ..sort((a, b) => a.position.compareTo(b.position)),
       ) {
    if (this.name.isEmpty || this.name.length > 120) {
      throw const NutritionValidationException({
        'name': 'Name erforderlich (maximal 120 Zeichen).',
      });
    }
    if ((this.preparationNotes?.length ?? 0) > maxPreparationNotesLength) {
      throw const NutritionValidationException({
        'preparationNotes': 'Zubereitung: maximal 4.000 Zeichen.',
      });
    }
    if (!standardPortion.isFinite ||
        standardPortion < .01 ||
        standardPortion > 100) {
      throw const NutritionValidationException({
        'standardPortion': 'Portion muss zwischen 0,01 und 100 liegen.',
      });
    }
    if (this.components.isEmpty || this.components.length > 50) {
      throw const NutritionValidationException({
        'components': 'Ein Gericht benötigt 1 bis 50 Bestandteile.',
      });
    }
    if (this.components.map((e) => e.componentId).toSet().length !=
            this.components.length ||
        this.components.map((e) => e.position).toSet().length !=
            this.components.length) {
      throw const NutritionValidationException({
        'components': 'Bestandteil-IDs und Positionen müssen eindeutig sein.',
      });
    }
    if (status != 'Active' && status != 'Archived') {
      throw const NutritionValidationException({
        'status': 'Ungültiger Gerichtstatus.',
      });
    }
  }

  /// Längste Zubereitung eines Gerichts (Zeichen); der Server prüft dasselbe.
  static const maxPreparationNotesLength = 4000;

  final String name;
  final String? description;

  /// Mehrzeilige Zubereitung; `null`, wenn leer. Wird nicht in Einträge kopiert.
  final String? preparationNotes;
  final double standardPortion;
  final List<ReusableMealComponent> components;
  final String status;
  final String? createdAtUtc;
  final String? updatedAtUtc;

  factory ReusableMeal.fromJson(Map<String, dynamic> json) => ReusableMeal(
    name: _requiredString(json, 'name'),
    description: json['description'] as String?,
    preparationNotes: json['preparationNotes'] as String?,
    standardPortion: _number(json, 'standardPortion'),
    components: _objectList(
      json['components'],
      'components',
    ).map(ReusableMealComponent.fromJson).toList(),
    status: json['status'] as String? ?? 'Active',
    createdAtUtc: json['createdAtUtc'] as String?,
    updatedAtUtc: json['updatedAtUtc'] as String?,
  );

  Map<String, Object?> toJson() => {
    'name': name,
    'description': description,
    'preparationNotes': preparationNotes,
    'standardPortion': standardPortion,
    'status': status,
    'components': [for (final item in components) item.toJson()],
    'createdAtUtc': createdAtUtc,
    'updatedAtUtc': updatedAtUtc,
  };

  ReusableMeal archived() => ReusableMeal(
    name: name,
    description: description,
    preparationNotes: preparationNotes,
    standardPortion: standardPortion,
    components: components,
    status: 'Archived',
    createdAtUtc: createdAtUtc,
    updatedAtUtc: updatedAtUtc,
  );
}

class NutritionTargetVersion {
  const NutritionTargetVersion({
    required this.targetVersionId,
    required this.name,
    required this.category,
    required this.effectiveFrom,
    required this.effectiveUntil,
    required this.inputMode,
    required this.kilocalories,
    required this.proteinGrams,
    required this.carbohydrateGrams,
    required this.fatGrams,
    required this.proteinPercent,
    required this.carbohydratePercent,
    required this.fatPercent,
    this.origin = manualOrigin,
    this.algorithmVersion,
    this.reason,
    this.saltGrams,
    this.restDay,
    this.fiberGrams,
    this.bodyGoalId,
    this.derivation,
    this.activityAdjustment = false,
  });

  /// Liest eine Zielphase aus dem lokalen oder dem Server-Stand. Unbekannte
  /// Kategorien und Eingabearten sind ein [FormatException].
  factory NutritionTargetVersion.fromJson(Map<String, dynamic> json) =>
      NutritionTargetVersion(
        targetVersionId: json['targetVersionId'] as String,
        name: json['name'] as String,
        category: _enumByName(
          NutritionTargetCategory.values,
          json['category'] as String,
          (e) => e.name,
        ),
        effectiveFrom: json['effectiveFrom'] as String,
        effectiveUntil: json['effectiveUntil'] as String?,
        inputMode: _enumByName(
          NutritionTargetInputMode.values,
          json['inputMode'] as String,
          (e) => e.name,
        ),
        kilocalories: (json['kilocalories'] as num).toDouble(),
        proteinGrams: (json['proteinGrams'] as num).toDouble(),
        carbohydrateGrams: (json['carbohydrateGrams'] as num).toDouble(),
        fatGrams: (json['fatGrams'] as num).toDouble(),
        proteinPercent: (json['proteinPercent'] as num?)?.toDouble(),
        carbohydratePercent: (json['carbohydratePercent'] as num?)?.toDouble(),
        fatPercent: (json['fatPercent'] as num?)?.toDouble(),
        origin: _targetOrigin(json['origin'] as String?),
        algorithmVersion: json['algorithmVersion'] as String?,
        reason: json['reason'] as String?,
        saltGrams: (json['saltGrams'] as num?)?.toDouble(),
        fiberGrams: (json['fiberGrams'] as num?)?.toDouble(),
        restDay: json['restDay'] is Map<String, dynamic>
            ? NutritionDayTarget.fromJson(
                json['restDay'] as Map<String, dynamic>,
              )
            : null,
        bodyGoalId: json['bodyGoalId'] as String?,
        derivation: json['derivation'] as Map<String, Object?>?,
        activityAdjustment: json['activityAdjustment'] == true,
      );

  /// Vom Nutzer eingegebenes Ziel.
  static const manualOrigin = 'Manual';

  /// Vom Nutzer aus dem Bedarfsrechner übernommenes Ziel.
  static const calculatedOrigin = 'Calculated';

  /// Höchstgröße der Herleitung als kompaktes UTF-8-JSON, wie der Server sie prüft.
  static const maxDerivationBytes = 8192;

  /// Standard-Salzgrenze, wenn eine Zielphase keine eigene hat (DGE-Richtwert).
  static const defaultSaltGrams = 6.0;

  /// Standard-Ballaststoffziel als Mindestwert, wenn eine Zielphase keines hat (DGE-Richtwert).
  static const defaultFiberGrams = 30.0;

  final String targetVersionId, name, effectiveFrom;
  final String? effectiveUntil;
  final NutritionTargetCategory category;
  final NutritionTargetInputMode inputMode;
  final double kilocalories, proteinGrams, carbohydrateGrams, fatGrams;
  final double? proteinPercent, carbohydratePercent, fatPercent;
  final String origin;
  final String? algorithmVersion, reason;

  /// Körperziel, für das ein berechnetes Ziel entstand. Kein Verweis, der
  /// gepflegt wird: Der Verlauf bleibt, auch wenn das Körperziel endet.
  final String? bodyGoalId;

  /// Herleitung eines berechneten Ziels als JSON-Objekt; den Inhalt legt der
  /// Bedarfsrechner fest.
  final Map<String, Object?>? derivation;

  /// Stammt das Ziel aus dem Bedarfsrechner?
  bool get isCalculated => origin == calculatedOrigin;

  /// Passt die Bewegung des Vortags das Tagesziel an
  /// (`activity-adjustment-v1`)? Gehört zur Version, damit vergangene Tage
  /// ihr Ziel behalten.
  final bool activityAdjustment;

  /// Eigene Salzgrenze in Gramm; null bedeutet [defaultSaltGrams].
  final double? saltGrams;

  double get effectiveSaltGrams => saltGrams ?? defaultSaltGrams;

  /// Eigenes Ballaststoffziel (Mindestwert) in Gramm; null bedeutet [defaultFiberGrams].
  final double? fiberGrams;

  double get effectiveFiberGrams => fiberGrams ?? defaultFiberGrams;

  /// Eigenes Ziel für Ruhetage; ohne gilt das Ziel der Version an allen Tagen.
  final NutritionDayTarget? restDay;

  /// Das Ziel der Version selbst, das an Trainingstagen gilt.
  NutritionDayTarget get trainingDay => NutritionDayTarget(
    inputMode: inputMode,
    kilocalories: kilocalories,
    proteinGrams: proteinGrams,
    carbohydrateGrams: carbohydrateGrams,
    fatGrams: fatGrams,
    proteinPercent: proteinPercent,
    carbohydratePercent: carbohydratePercent,
    fatPercent: fatPercent,
  );

  /// Sind das die Werte dieses Ziels? Verglichen wird, wie der Editor sie
  /// zeigt: mit zwei Nachkommastellen, bei Prozenteingabe ohne die daraus
  /// berechneten Gramm.
  bool hasSameTargets({
    required NutritionDayTarget training,
    required NutritionDayTarget? restDay,
    required double? saltGrams,
    required double? fiberGrams,
  }) =>
      training._enteredValues == trainingDay._enteredValues &&
      restDay?._enteredValues == this.restDay?._enteredValues &&
      _entered(saltGrams) == _entered(this.saltGrams) &&
      _entered(fiberGrams) == _entered(this.fiberGrams);

  /// Kopie mit geänderten Werten. Herkunft und Herleitung bleiben erhalten;
  /// [asManual] macht die Kopie zu einem manuellen Ziel ohne Rechner-Angaben.
  NutritionTargetVersion copyWith({
    String? targetVersionId,
    String? name,
    NutritionTargetCategory? category,
    String? effectiveFrom,
    String? effectiveUntil,
    bool clearEffectiveUntil = false,
    NutritionDayTarget? trainingDay,
    double? saltGrams,
    bool clearSaltGrams = false,
    double? fiberGrams,
    bool clearFiberGrams = false,
    NutritionDayTarget? restDay,
    bool clearRestDay = false,
    bool? activityAdjustment,
    bool asManual = false,
  }) {
    final training = trainingDay ?? this.trainingDay;
    return NutritionTargetVersion(
      targetVersionId: targetVersionId ?? this.targetVersionId,
      name: name ?? this.name,
      category: category ?? this.category,
      effectiveFrom: effectiveFrom ?? this.effectiveFrom,
      effectiveUntil: clearEffectiveUntil
          ? null
          : effectiveUntil ?? this.effectiveUntil,
      inputMode: training.inputMode,
      kilocalories: training.kilocalories,
      proteinGrams: training.proteinGrams,
      carbohydrateGrams: training.carbohydrateGrams,
      fatGrams: training.fatGrams,
      proteinPercent: training.proteinPercent,
      carbohydratePercent: training.carbohydratePercent,
      fatPercent: training.fatPercent,
      origin: asManual ? manualOrigin : origin,
      algorithmVersion: asManual ? null : algorithmVersion,
      reason: asManual ? null : reason,
      saltGrams: clearSaltGrams ? null : saltGrams ?? this.saltGrams,
      restDay: clearRestDay ? null : restDay ?? this.restDay,
      fiberGrams: clearFiberGrams ? null : fiberGrams ?? this.fiberGrams,
      bodyGoalId: asManual ? null : bodyGoalId,
      derivation: asManual ? null : derivation,
      activityAdjustment: activityAdjustment ?? this.activityAdjustment,
    );
  }

  double get macroEnergyKilocalories =>
      proteinGrams * 4 + carbohydrateGrams * 4 + fatGrams * 9;

  Map<String, Object?> toJson() => {
    'targetVersionId': targetVersionId,
    'name': name,
    'category': _title(category.name),
    'effectiveFrom': effectiveFrom,
    'effectiveUntil': effectiveUntil,
    'inputMode': _title(inputMode.name),
    'kilocalories': kilocalories,
    'proteinGrams': proteinGrams,
    'carbohydrateGrams': carbohydrateGrams,
    'fatGrams': fatGrams,
    'proteinPercent': proteinPercent,
    'carbohydratePercent': carbohydratePercent,
    'fatPercent': fatPercent,
    'origin': origin,
    'algorithmVersion': algorithmVersion,
    'reason': reason,
    if (saltGrams != null) 'saltGrams': saltGrams,
    if (restDay case final rest?) 'restDay': rest.toJson(),
    if (fiberGrams != null) 'fiberGrams': fiberGrams,
    if (bodyGoalId != null) 'bodyGoalId': bodyGoalId,
    if (derivation != null) 'derivation': derivation,
    if (activityAdjustment) 'activityAdjustment': true,
  };
}

/// Angaben des Bedarfsrechners zu einem berechneten Ziel.
class NutritionTargetCalculation {
  const NutritionTargetCalculation({
    required this.algorithmVersion,
    required this.reason,
    required this.derivation,
    this.bodyGoalId,
    this.category = NutritionTargetCategory.custom,
  });

  /// Version des Rechners, z. B. `kcal-calc-v1`.
  final String algorithmVersion;

  /// Kurze Begründung, die die App unter dem Ziel zeigt.
  final String reason;

  /// Herleitung als JSON-Objekt (höchstens 8 KB).
  final Map<String, Object?> derivation;

  /// Körperziel, für das gerechnet wurde.
  final String? bodyGoalId;

  /// Kategorie der neuen Zielphase.
  final NutritionTargetCategory category;
}

/// kcal und Makros eines Tagesziels (Trainings- oder Ruhetag).
class NutritionDayTarget {
  const NutritionDayTarget({
    required this.inputMode,
    required this.kilocalories,
    required this.proteinGrams,
    required this.carbohydrateGrams,
    required this.fatGrams,
    this.proteinPercent,
    this.carbohydratePercent,
    this.fatPercent,
  });

  factory NutritionDayTarget.fromJson(Map<String, dynamic> json) =>
      NutritionDayTarget(
        inputMode: NutritionTargetInputMode.values.firstWhere(
          (e) =>
              e.name.toLowerCase() ==
              ((json['inputMode'] as String?) ?? 'Grams').toLowerCase(),
        ),
        kilocalories: _number(json, 'kilocalories'),
        proteinGrams: _number(json, 'proteinGrams'),
        carbohydrateGrams: _number(json, 'carbohydrateGrams'),
        fatGrams: _number(json, 'fatGrams'),
        proteinPercent: (json['proteinPercent'] as num?)?.toDouble(),
        carbohydratePercent: (json['carbohydratePercent'] as num?)?.toDouble(),
        fatPercent: (json['fatPercent'] as num?)?.toDouble(),
      );

  final NutritionTargetInputMode inputMode;
  final double kilocalories, proteinGrams, carbohydrateGrams, fatGrams;
  final double? proteinPercent, carbohydratePercent, fatPercent;

  double get macroEnergyKilocalories =>
      proteinGrams * 4 + carbohydrateGrams * 4 + fatGrams * 9;

  /// Was der Nutzer eingibt, in der Genauigkeit des Editors.
  (NutritionTargetInputMode, String?, String?, String?, String?)
  get _enteredValues {
    final percent = inputMode == NutritionTargetInputMode.percent;
    return (
      inputMode,
      _entered(kilocalories),
      _entered(percent ? proteinPercent : proteinGrams),
      _entered(percent ? carbohydratePercent : carbohydrateGrams),
      _entered(percent ? fatPercent : fatGrams),
    );
  }

  Map<String, Object?> toJson() => {
    'inputMode': _title(inputMode.name),
    'kilocalories': kilocalories,
    'proteinGrams': proteinGrams,
    'carbohydrateGrams': carbohydrateGrams,
    'fatGrams': fatGrams,
    'proteinPercent': proteinPercent,
    'carbohydratePercent': carbohydratePercent,
    'fatPercent': fatPercent,
  };
}

/// Ein Zielwert mit zwei Nachkommastellen, wie der Ziel-Editor ihn zeigt.
String? _entered(double? value) => value?.toStringAsFixed(2);

class NutritionTargetSchedule {
  NutritionTargetSchedule({required List<NutritionTargetVersion> versions})
    : versions = List.unmodifiable(
        <NutritionTargetVersion>[...versions]
          ..sort((a, b) => a.effectiveFrom.compareTo(b.effectiveFrom)),
      ) {
    validateTargetSchedule(this.versions);
  }
  final List<NutritionTargetVersion> versions;

  /// Zielphase, die an [localDate] gilt: die zuletzt beginnende passende.
  NutritionTargetVersion? targetOn(String localDate) => versions
      .where(
        (phase) =>
            phase.effectiveFrom.compareTo(localDate) <= 0 &&
            (phase.effectiveUntil == null ||
                phase.effectiveUntil!.compareTo(localDate) >= 0),
      )
      .lastOrNull;

  Map<String, Object?> toJson() => {
    'versions': [for (final item in versions) item.toJson()],
  };
}

NutritionTotals calculatePer100Totals({
  required double amountGrams,
  required NutritionTotals totals,
}) {
  if (!amountGrams.isFinite || amountGrams <= 0) {
    throw const NutritionValidationException({
      'amountGrams': 'Menge muss positiv sein.',
    });
  }
  return NutritionTotals(
    kilocalories: roundNutrition(totals.kilocalories * 100 / amountGrams),
    proteinGrams: _scale(totals.proteinGrams, 100 / amountGrams),
    carbohydrateGrams: _scale(totals.carbohydrateGrams, 100 / amountGrams),
    fatGrams: _scale(totals.fatGrams, 100 / amountGrams),
    saltGrams: _scale(totals.saltGrams, 100 / amountGrams),
    fiberGrams: _scale(totals.fiberGrams, 100 / amountGrams),
    caffeineMilligrams: _scale(totals.caffeineMilligrams, 100 / amountGrams),
  );
}

double? _scale(double? value, double factor) =>
    value == null ? null : roundNutrition(value * factor);
double roundNutrition(double value) =>
    ((value * 100) + 1e-9).roundToDouble() / 100;

NutritionTotals macroGramsFromPercent({
  required double kilocalories,
  required double proteinPercent,
  required double carbohydratePercent,
  required double fatPercent,
}) {
  final values = [
    kilocalories,
    proteinPercent,
    carbohydratePercent,
    fatPercent,
  ];
  if (!values.every((value) => value.isFinite) ||
      kilocalories <= 0 ||
      [
        proteinPercent,
        carbohydratePercent,
        fatPercent,
      ].any((value) => value < 0) ||
      (proteinPercent + carbohydratePercent + fatPercent - 100).abs() > .01) {
    throw const NutritionValidationException({
      'percentages': 'Kalorien und Makroanteile müssen gültig sein und zusammen 100 % ergeben.',
    });
  }
  return NutritionTotals(
    kilocalories: roundNutrition(kilocalories),
    proteinGrams: roundNutrition(kilocalories * proteinPercent / 100 / 4),
    carbohydrateGrams: roundNutrition(
      kilocalories * carbohydratePercent / 100 / 4,
    ),
    fatGrams: roundNutrition(kilocalories * fatPercent / 100 / 9),
  );
}

/// Stückwerte lokal flach, vom Server als `portion`-Objekt.
double? _portionValue(Map<String, dynamic> json, String key) {
  final portion = json['portion'];
  final value = portion is Map ? portion[key] : json[key];
  return value is num ? value.toDouble() : null;
}

/// Gramm für [count] Stück zu je [pieceGrams], auf zwei Stellen gerundet.
double gramsForPieces(double count, double pieceGrams) =>
    roundNutrition(count * pieceGrams);

void validatePortion(
  double amountGrams,
  double? pieceGrams,
  double? pieceCount,
) {
  if (pieceGrams == null && pieceCount == null) return;
  if (pieceGrams == null ||
      !pieceGrams.isFinite ||
      pieceGrams <= 0 ||
      pieceGrams > 5000) {
    throw const NutritionValidationException({
      'pieceGrams': 'Das Gewicht pro Stück muss zwischen 0 und 5.000 g liegen.',
    });
  }
  if (pieceCount == null) return;
  if (!pieceCount.isFinite || pieceCount <= 0 || pieceCount > 1000) {
    throw const NutritionValidationException({
      'pieceCount': 'Die Stückzahl muss zwischen 0 und 1.000 liegen.',
    });
  }
  if ((gramsForPieces(pieceCount, pieceGrams) - amountGrams).abs() > 0.01) {
    throw const NutritionValidationException({
      'amountGrams': 'Die Menge passt nicht zur Stückzahl.',
    });
  }
}

/// Längster Name eines Eintrags oder Gericht-Bestandteils (Zeichen), wie auf
/// dem Server; ein gespeichertes Lebensmittel ergibt damit immer einen
/// gültigen Snapshot.
const maxFoodNameLength = 200;

/// Längste Marke eines Eintrags (Zeichen), wie auf dem Server.
const maxFoodBrandLength = 160;

void validateNutritionEntry(NutritionEntry entry) {
  if (entry.entryId.isEmpty ||
      entry.position < 0 ||
      entry.productName.isEmpty ||
      entry.productName.length > maxFoodNameLength) {
    throw const NutritionValidationException({
      'entry': 'Eintrag ist ungültig.',
    });
  }
  if (!entry.amountGrams.isFinite ||
      entry.amountGrams <= 0 ||
      entry.amountGrams > 100000) {
    throw const NutritionValidationException({
      'amountGrams': 'Menge muss positiv und plausibel sein.',
    });
  }
  if (entry.brand != null && entry.brand!.length > maxFoodBrandLength) {
    throw const NutritionValidationException({'brand': 'Marke ist zu lang.'});
  }
  _validateTotals(entry.per100Grams);
  validatePortion(entry.amountGrams, entry.pieceGrams, entry.pieceCount);
  if (entry.source case final source?) {
    if (!source.basisGrams.isFinite || source.basisGrams <= 0) {
      throw const NutritionValidationException({
        'source': 'Quellenbasis muss positiv sein.',
      });
    }
  }
}

/// 0 kcal ist gültig, z. B. für Salz, Wasser oder Zero-Getränke.
void _validateTotals(NutritionTotals totals) {
  if (!totals.kilocalories.isFinite || totals.kilocalories < 0) {
    throw const NutritionValidationException({
      'kilocalories': 'Kalorien dürfen nicht negativ sein.',
    });
  }
  for (final (key, value) in [
    ('proteinGrams', totals.proteinGrams),
    ('carbohydrateGrams', totals.carbohydrateGrams),
    ('fatGrams', totals.fatGrams),
    ('saltGrams', totals.saltGrams),
    ('fiberGrams', totals.fiberGrams),
    ('caffeineMilligrams', totals.caffeineMilligrams),
  ]) {
    if (value != null && (!value.isFinite || value < 0)) {
      throw NutritionValidationException({
        key: 'Nährwerte dürfen nicht negativ sein.',
      });
    }
  }
  if ((totals.caffeineMilligrams ?? 0) >
      NutritionTotals.maxCaffeineMilligramsPer100Grams) {
    throw const NutritionValidationException({
      'caffeineMilligrams': caffeineLimitMessage,
    });
  }
}

/// Meldung, wenn Koffein pro 100 g über der Obergrenze liegt.
const caffeineLimitMessage =
    'Koffein kann höchstens 100.000 mg pro 100 g betragen.';

void validateTargetSchedule(List<NutritionTargetVersion> versions) {
  final errors = <String, String>{};
  if (versions.map((e) => e.targetVersionId).toSet().length !=
      versions.length) {
    errors['versions'] = 'Zielversionen müssen eindeutige IDs besitzen.';
  }
  for (var index = 0; index < versions.length; index++) {
    final target = versions[index];
    _validateTargetVersion(target, index, errors);
    if (index > 0) {
      _validateTargetOverlap(versions[index - 1], target, index, errors);
    }
  }
  if (errors.isNotEmpty) throw NutritionValidationException(errors);
}

void _validateTargetVersion(
  NutritionTargetVersion target,
  int index,
  Map<String, String> errors,
) {
  if (target.name.trim().isEmpty ||
      !isValidLocalDate(target.effectiveFrom) ||
      (target.effectiveUntil != null &&
          !isValidLocalDate(target.effectiveUntil!))) {
    errors['versions.$index'] = 'Name oder Datum ungültig.';
  }
  if (target.effectiveUntil != null &&
      target.effectiveUntil!.compareTo(target.effectiveFrom) < 0) {
    errors['versions.$index.effectiveUntil'] = 'Enddatum liegt vor Beginn.';
  }
  _validateDayTarget(target.trainingDay, 'versions.$index', errors);
  if (target.restDay case final rest?) {
    _validateDayTarget(rest, 'versions.$index.restDay', errors);
  }
  final salt = target.saltGrams;
  if (salt != null && (!salt.isFinite || salt <= 0 || salt > 100)) {
    errors['versions.$index.saltGrams'] =
        'Die Salzgrenze muss zwischen 0 und 100 g liegen.';
  }
  final fiber = target.fiberGrams;
  if (fiber != null && (!fiber.isFinite || fiber <= 0 || fiber > 100)) {
    errors['versions.$index.fiberGrams'] =
        'Das Ballaststoffziel muss zwischen 0 und 100 g liegen.';
  }
  switch (target.origin) {
    case NutritionTargetVersion.manualOrigin:
      _validateManualTarget(target, 'versions.$index', errors);
    case NutritionTargetVersion.calculatedOrigin:
      _validateCalculatedTarget(target, 'versions.$index', errors);
    default:
      errors['versions.$index.origin'] =
          'Die Herkunft des Ziels ist unbekannt.';
  }
}

/// Manuelle Ziele haben keine Angaben aus dem Bedarfsrechner (wie der Server).
void _validateManualTarget(
  NutritionTargetVersion target,
  String prefix,
  Map<String, String> errors,
) {
  if (_hasText(target.algorithmVersion)) {
    errors['$prefix.algorithmVersion'] =
        'Manuelle Ziele haben keine Rechner-Version.';
  }
  if (_hasText(target.reason)) {
    errors['$prefix.reason'] = 'Manuelle Ziele haben keine Begründung.';
  }
  if (target.bodyGoalId != null) {
    errors['$prefix.bodyGoalId'] =
        'Manuelle Ziele verweisen auf kein Körperziel.';
  }
  if (target.derivation != null) {
    errors['$prefix.derivation'] = 'Manuelle Ziele haben keine Herleitung.';
  }
}

/// Eine UUID in der Schreibweise, die der Server als `Guid` liest.
final _guidPattern = RegExp(
  r'^[0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$',
);
const _emptyGuid = '00000000-0000-0000-0000-000000000000';

bool _isBodyGoalId(String value) =>
    value != _emptyGuid && _guidPattern.hasMatch(value);

/// Berechnete Ziele brauchen Rechner-Version, Begründung und Herleitung; das
/// Körperziel ist optional.
void _validateCalculatedTarget(
  NutritionTargetVersion target,
  String prefix,
  Map<String, String> errors,
) {
  if (target.bodyGoalId case final id? when !_isBodyGoalId(id)) {
    errors['$prefix.bodyGoalId'] = 'Das Körperziel ist ungültig.';
  }
  final algorithm = target.algorithmVersion?.trim() ?? '';
  if (algorithm.isEmpty || algorithm.length > 80) {
    errors['$prefix.algorithmVersion'] = 'Berechnete Ziele brauchen eine Rechner-Version mit höchstens 80 Zeichen.';
  }
  final reason = target.reason?.trim() ?? '';
  if (reason.isEmpty || reason.length > 500) {
    errors['$prefix.reason'] =
        'Berechnete Ziele brauchen eine Begründung mit höchstens 500 Zeichen.';
  }
  final derivation = target.derivation;
  if (derivation == null) {
    errors['$prefix.derivation'] = 'Berechnete Ziele brauchen eine Herleitung.';
  } else if (utf8.encode(jsonEncode(derivation)).length >
      NutritionTargetVersion.maxDerivationBytes) {
    errors['$prefix.derivation'] = 'Die Herleitung ist größer als 8 KB.';
  }
}

bool _hasText(String? value) => value != null && value.trim().isNotEmpty;

/// Herkunft wie der Server ohne Rücksicht auf Groß- und Kleinschreibung;
/// fehlt sie, ist das Ziel manuell.
String _targetOrigin(String? wire) => switch (wire?.toLowerCase()) {
  null || 'manual' => NutritionTargetVersion.manualOrigin,
  'calculated' => NutritionTargetVersion.calculatedOrigin,
  _ => wire!,
};

/// Prüft kcal, Makros und Prozentanteile eines Tagesziels.
void _validateDayTarget(
  NutritionDayTarget target,
  String prefix,
  Map<String, String> errors,
) {
  if (![
        target.kilocalories,
        target.proteinGrams,
        target.carbohydrateGrams,
        target.fatGrams,
      ].every((v) => v.isFinite && v >= 0) ||
      target.kilocalories <= 0) {
    errors['$prefix.nutrients'] =
        'Zielwerte müssen gültig und Kalorien positiv sein.';
  }
  if (target.inputMode == NutritionTargetInputMode.percent) {
    final p = target.proteinPercent,
        c = target.carbohydratePercent,
        f = target.fatPercent;
    if (p == null ||
        c == null ||
        f == null ||
        ![p, c, f].every((v) => v.isFinite && v >= 0) ||
        (p + c + f - 100).abs() > 0.01) {
      errors['$prefix.percentages'] =
          'Makroanteile müssen zusammen 100 % ergeben.';
    }
  }
}

/// Prüft ein Tagesziel einzeln, z. B. im Editor vor dem Speichern.
Map<String, String> validateDayTarget(NutritionDayTarget target) {
  final errors = <String, String>{};
  _validateDayTarget(target, 'target', errors);
  return errors;
}

void _validateTargetOverlap(
  NutritionTargetVersion previous,
  NutritionTargetVersion target,
  int index,
  Map<String, String> errors,
) {
  if (previous.effectiveUntil == null ||
      previous.effectiveUntil!.compareTo(target.effectiveFrom) >= 0) {
    errors['versions.$index.effectiveFrom'] = 'Zielphasen dürfen sich nicht überschneiden; die vorherige Phase braucht ein Enddatum.';
  }
}

NutritionMeal nutritionMealFromWire(String value) =>
    NutritionMeal.values.firstWhere(
      (item) => _title(item.name) == value,
      orElse: () => throw FormatException('Unbekannte Mahlzeit: $value'),
    );
String nutritionMealToWire(NutritionMeal value) => _title(value.name);

/// Wert aus [values], dessen Name [wire] ohne Groß- und Kleinschreibung
/// entspricht.
T _enumByName<T>(List<T> values, String wire, String Function(T) name) {
  final lower = wire.toLowerCase();
  for (final value in values) {
    if (name(value).toLowerCase() == lower) return value;
  }
  throw const FormatException('Unknown enum value.');
}

String _title(String value) => value[0].toUpperCase() + value.substring(1);
bool isValidLocalDate(String value) {
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) return false;
  final parsed = DateTime.tryParse(value);
  return parsed != null &&
      '${parsed.year.toString().padLeft(4, '0')}-${parsed.month.toString().padLeft(2, '0')}-${parsed.day.toString().padLeft(2, '0')}' ==
          value;
}

List<NutritionEntry> _orderedEntries(List<NutritionEntry> entries) =>
    [...entries]..sort((a, b) {
      final meal = a.meal.index.compareTo(b.meal.index);
      return meal == 0 ? a.position.compareTo(b.position) : meal;
    });
List<NutritionEntry> _reindex(List<NutritionEntry> entries) {
  final counters = <NutritionMeal, int>{};
  return entries.map((item) {
    final position = counters[item.meal] ?? 0;
    counters[item.meal] = position + 1;
    return item.copyWith(position: position);
  }).toList();
}

Map<String, dynamic> _object(Object? value, String name) =>
    value is Map<String, dynamic>
    ? value
    : throw FormatException('Invalid $name.');
List<Map<String, dynamic>> _objectList(Object? value, String name) =>
    value is List && value.every((e) => e is Map<String, dynamic>)
    ? value.cast<Map<String, dynamic>>()
    : throw FormatException('Invalid $name.');
String _requiredString(Map<String, dynamic> json, String key) =>
    json[key] is String && (json[key] as String).isNotEmpty
    ? json[key] as String
    : throw FormatException('Invalid $key.');
double _number(Map<String, dynamic> json, String key) =>
    json[key] is num && (json[key] as num).toDouble().isFinite
    ? (json[key] as num).toDouble()
    : throw FormatException('Invalid $key.');
double? _nullableNumber(Map<String, dynamic> json, String key) =>
    json[key] == null ? null : _number(json, key);
