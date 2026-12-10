// Parität zwischen serialisierten Ernährungsmodellen und dem Server-Payload
// des Sync-Codecs (Issue #715). Jeder Schlüssel, den `toJson()` ausgibt, muss
// in der Zuordnung unten stehen; ein neues Feld ohne Zuordnung lässt den Test
// mit seinem Feldpfad scheitern, statt still verloren zu gehen.
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/local/local_mutation.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_payload_codec.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/domain/models/nutrition/saved_food.dart';

/// Wie ein serialisierter Modellschlüssel im Server-Payload erscheint.
enum _Kind {
  /// Gleicher Name, Wert tief verglichen (auch `source` als Objekt).
  direct,

  /// Container, dessen Nährwerte zu `<name>Per100Grams` abgeflacht werden.
  per100Grams,

  /// Wird absichtlich nicht gesendet.
  omitted,
}

class _Rule {
  const _Rule(this.kind, {this.omitWhenNull = false});

  final _Kind kind;

  /// Fehlt im Payload, wenn der Modellwert fehlt oder `null` ist; gesetzte
  /// Werte (auch 0) werden gesendet. Ohne dieses Flag sendet der Codec `null`.
  final bool omitWhenNull;
}

const _direct = _Rule(_Kind.direct);
const _optional = _Rule(_Kind.direct, omitWhenNull: true);

/// Gemeinsame Zuordnung der Felder, die Einträge und Gerichtsbestandteile
/// gleich übertragen.
const _sharedRules = <String, _Rule>{
  'position': _direct,
  'brand': _direct,
  'amountGrams': _direct,
  'source': _direct,
  'per100Grams': _Rule(_Kind.per100Grams),
  // Berechnet aus Menge und Nährwerten pro 100 g; der Server rechnet selbst.
  'totals': _Rule(_Kind.omitted),
  'pieceGrams': _optional,
  'pieceCount': _optional,
};

const _entryRules = <String, _Rule>{
  ..._sharedRules,
  'entryId': _direct,
  'meal': _direct,
  'productName': _direct,
  'localTime': _optional,
};

const _componentRules = <String, _Rule>{
  ..._sharedRules,
  'componentId': _direct,
  'name': _direct,
};

/// `per100Grams.<name>` wird zu `<name>Per100Grams`; für Einträge und
/// Bestandteile gemeinsam.
const _nutrientRules = <String, _Rule>{
  'kilocalories': _direct,
  'proteinGrams': _direct,
  'carbohydrateGrams': _direct,
  'fatGrams': _direct,
  'saltGrams': _optional,
  'fiberGrams': _optional,
  'caffeineMilligrams': _optional,
};

typedef _Parity = ({List<String> problems, Set<String> usedRules});

/// Vergleicht ein Modell-JSON mit seinem Payload-Objekt anhand von [rules].
/// Liefert Abweichungen mit Feldpfad und die tatsächlich genutzten Regeln
/// (`per100Grams.<name>` für Nährwerte).
_Parity _parity(
  Map<String, dynamic> model,
  Map<String, dynamic> payload,
  Map<String, _Rule> rules,
) {
  final problems = <String>[];
  final used = <String>{};
  final expected = <String, Object?>{};
  for (final MapEntry(:key, :value) in model.entries) {
    final rule = rules[key];
    if (rule == null) {
      problems.add('$key: serialisiert, aber nicht zugeordnet');
      continue;
    }
    used.add(key);
    switch (rule.kind) {
      case _Kind.omitted:
        break;
      case _Kind.direct:
        _expect(expected, key, value, rule);
      case _Kind.per100Grams:
        _expectNutrients(value, expected, problems, used);
    }
  }
  _compare(expected, payload, problems);
  return (problems: problems, usedRules: used);
}

void _expect(
  Map<String, Object?> expected,
  String key,
  Object? value,
  _Rule r,
) {
  if (value == null && r.omitWhenNull) return;
  expected[key] = value;
}

void _expectNutrients(
  Object? container,
  Map<String, Object?> expected,
  List<String> problems,
  Set<String> used,
) {
  if (container is! Map<String, dynamic>) {
    problems.add('per100Grams: kein Objekt ($container)');
    return;
  }
  for (final MapEntry(:key, :value) in container.entries) {
    final rule = _nutrientRules[key];
    if (rule == null) {
      problems.add('per100Grams.$key: serialisiert, aber nicht zugeordnet');
      continue;
    }
    used.add('per100Grams.$key');
    _expect(expected, '${key}Per100Grams', value, rule);
  }
}

void _compare(
  Map<String, Object?> expected,
  Map<String, dynamic> payload,
  List<String> problems,
) {
  for (final MapEntry(:key, :value) in expected.entries) {
    if (!payload.containsKey(key)) {
      problems.add('$key: fehlt im Payload');
    } else if (!equals(value).matches(payload[key], {})) {
      problems.add('$key: Payload ${payload[key]} statt $value');
    }
  }
  for (final key in payload.keys) {
    if (!expected.containsKey(key)) {
      problems.add('$key: im Payload ohne Modellschlüssel');
    }
  }
}

/// Alle Regeln einer Zuordnung, Nährwerte als `per100Grams.<name>`.
Set<String> _allRules(Map<String, _Rule> rules) => {
  ...rules.keys,
  for (final key in _nutrientRules.keys) 'per100Grams.$key',
};

/// Regeln, die bei fehlenden optionalen Werten ungenutzt bleiben dürfen.
Set<String> _optionalRules(Map<String, _Rule> rules) => {
  for (final MapEntry(:key, :value) in rules.entries)
    if (value.omitWhenNull) key,
  for (final MapEntry(:key, :value) in _nutrientRules.entries)
    if (value.omitWhenNull) 'per100Grams.$key',
};

LocalMutation _mutation(String aggregateType, Map<String, dynamic> body) =>
    LocalMutation(
      mutationId: '33333333-3333-4333-8333-333333333333',
      accountId: '11111111-1111-4111-8111-111111111111',
      aggregateType: aggregateType,
      aggregateId: '22222222-2222-4222-8222-222222222222',
      sequence: 1,
      status: LocalMutationStatus.pending,
      createdAtUtc: DateTime.utc(2026),
      operation: LocalMutationOperation.update,
      baseVersion: 4,
      body: body,
    );

/// Übersetzt [body] über den öffentlichen Codec und prüft die Operation.
List<Map<String, dynamic>> _sent(
  String aggregateType,
  Map<String, dynamic> body,
  String listKey,
  String operation,
) {
  final mutation = _mutation(aggregateType, body);
  expect(SyncPayloadCodec.serverOperation(mutation, body), operation);
  final payload =
      SyncPayloadCodec.serverPayload(mutation, body, 4)!
          as Map<String, dynamic>;
  return (payload[listKey] as List).cast<Map<String, dynamic>>();
}

List<Map<String, dynamic>> _sentDay(List<Map<String, dynamic>> entries) =>
    _sent(
      'nutrition-day',
      {'localDate': '2026-12-06', 'entries': entries},
      'entries',
      'saveNutritionDay',
    );

List<Map<String, dynamic>> _sentTemplate(Map<String, dynamic> body) => _sent(
  'nutrition-day-template',
  body,
  'entries',
  'saveNutritionDayTemplate',
);

List<Map<String, dynamic>> _sentMeal(Map<String, dynamic> body) =>
    _sent('reusable-meal', body, 'components', 'saveReusableMeal');

Map<String, dynamic> _json(Map<String, Object?> value) =>
    Map<String, dynamic>.from(value);

const _fullPer100 = NutritionTotals(
  kilocalories: 120,
  proteinGrams: 10,
  carbohydrateGrams: 15,
  fatGrams: 4,
  saltGrams: 0.5,
  fiberGrams: 3,
  caffeineMilligrams: 40,
);

final _fullSource = NutritionSource(
  provider: 'openFoodFacts',
  barcode: '4000000000001',
  retrievedAtUtc: DateTime.utc(2026, 12, 1, 8, 30),
  basisGrams: 100,
);

// 150 g = 2 × 75 g, damit Pro-100-Werte und skalierte totals verschieden sind.
NutritionEntry _fullEntry() => NutritionEntry(
  entryId: 'entry-full',
  meal: NutritionMeal.lunch,
  position: 2,
  productName: 'Haferriegel',
  brand: 'Hofmühle',
  amountGrams: 150,
  per100Grams: _fullPer100,
  source: _fullSource,
  pieceGrams: 75,
  pieceCount: 2,
  localTime: const NutritionTime(7, 45),
);

NutritionEntry _minimalEntry() => NutritionEntry(
  entryId: 'entry-min',
  meal: NutritionMeal.snacks,
  position: 0,
  productName: 'Apfel',
  brand: null,
  amountGrams: 80,
  per100Grams: const NutritionTotals(kilocalories: 52),
  source: null,
);

ReusableMealComponent _fullComponent() => ReusableMealComponent(
  componentId: 'component-full',
  position: 1,
  name: 'Haferriegel',
  brand: 'Hofmühle',
  amountGrams: 150,
  per100Grams: _fullPer100,
  source: _fullSource,
  pieceGrams: 75,
  pieceCount: 2,
);

SavedFood _fullSavedFood() => SavedFood(
  name: 'Skyr Natur',
  brand: 'Arla',
  category: SavedFoodCategory.dairyEggs,
  per100Grams: const NutritionTotals(
    kilocalories: 63,
    proteinGrams: 11,
    carbohydrateGrams: 4,
    fatGrams: 0.2,
    saltGrams: 0.5,
    fiberGrams: 0,
  ),
  source: SavedFoodSource(
    origin: SavedFoodOrigin.openFoodFacts,
    provider: 'Open Food Facts',
    retrievedAtUtc: DateTime.utc(2026, 12, 1, 8, 30),
  ),
  portions: const [SavedFoodPortion(label: 'Becher', grams: 150)],
  barcodes: const ['4006040000001'],
);

ReusableMealComponent _minimalComponent() => ReusableMealComponent(
  componentId: 'component-min',
  position: 0,
  name: 'Apfel',
  brand: null,
  amountGrams: 80,
  per100Grams: const NutritionTotals(kilocalories: 52),
  source: null,
);

Map<String, dynamic> _mealBody(List<ReusableMealComponent> components) => _json(
  ReusableMeal(
    name: 'Frühstück',
    description: null,
    standardPortion: 1,
    components: components,
  ).toJson(),
);

void _expectFullParity(
  Map<String, dynamic> model,
  Map<String, dynamic> sent,
  Map<String, _Rule> rules,
) {
  final result = _parity(model, sent, rules);
  expect(result.problems, isEmpty);
  // Gegen vollständig befüllte Fixtures ist jede Regel in Gebrauch; eine
  // verwaiste Regel deutet auf ein entferntes oder umbenanntes Feld.
  expect(_allRules(rules).difference(result.usedRules), isEmpty);
}

void _expectMinimalParity(
  Map<String, dynamic> model,
  Map<String, dynamic> sent,
  Map<String, _Rule> rules,
) {
  final result = _parity(model, sent, rules);
  expect(result.problems, isEmpty);
  expect(
    _allRules(rules).difference(result.usedRules),
    everyElement(isIn(_optionalRules(rules))),
  );
}

void main() {
  group('Tageseintrag', () {
    test('überträgt jedes serialisierte Feld einschließlich Uhrzeit', () {
      final model = _json(_fullEntry().toJson());
      final sent = _sentDay([model]).single;

      _expectFullParity(model, sent, _entryRules);
      expect(sent['localTime'], '07:45');
      expect(sent.containsKey('totals'), isFalse);
      expect(sent['kilocaloriesPer100Grams'], 120);
      expect(sent['caffeineMilligramsPer100Grams'], 40);
    });

    test('lässt fehlende optionale Werte weg und behält 0-Nährwerte', () {
      final minimal = _json(_minimalEntry().toJson());
      final zero = _json(
        _minimalEntry()
            .copyWith(
              per100Grams: const NutritionTotals(
                kilocalories: 0,
                proteinGrams: 0,
                saltGrams: 0,
                fiberGrams: 0,
                caffeineMilligrams: 0,
              ),
            )
            .toJson(),
      );
      final sent = _sentDay([minimal, zero]);

      _expectMinimalParity(minimal, sent[0], _entryRules);
      _expectMinimalParity(zero, sent[1], _entryRules);
      for (final key in [
        'saltGramsPer100Grams',
        'fiberGramsPer100Grams',
        'caffeineMilligramsPer100Grams',
        'pieceGrams',
        'pieceCount',
        'localTime',
      ]) {
        expect(sent[0].containsKey(key), isFalse, reason: key);
      }
      expect(sent[0], containsPair('brand', null));
      expect(sent[0], containsPair('source', null));
      expect(sent[0], containsPair('proteinGramsPer100Grams', null));
      expect(sent[1], containsPair('fiberGramsPer100Grams', 0));
      expect(sent[1], containsPair('saltGramsPer100Grams', 0));
      expect(sent[1], containsPair('caffeineMilligramsPer100Grams', 0));
    });

    test('ältere JSON-Formen ohne bzw. mit null senden dasselbe', () {
      final missing = <String, dynamic>{
        'entryId': 'entry-old',
        'meal': 'Breakfast',
        'position': 0,
        'productName': 'Brot',
        'amountGrams': 60,
        'per100Grams': {'kilocalories': 250},
      };
      final explicitNull = <String, dynamic>{
        ...missing,
        'brand': null,
        'source': null,
        'per100Grams': {
          'kilocalories': 250,
          'proteinGrams': null,
          'carbohydrateGrams': null,
          'fatGrams': null,
          'saltGrams': null,
          'fiberGrams': null,
          'caffeineMilligrams': null,
        },
        'pieceGrams': null,
        'pieceCount': null,
        'localTime': null,
      };
      final fromMissing = _json(NutritionEntry.fromJson(missing).toJson());
      final fromNull = _json(NutritionEntry.fromJson(explicitNull).toJson());
      final sent = _sentDay([fromMissing, fromNull, explicitNull]);

      _expectMinimalParity(fromMissing, sent[0], _entryRules);
      _expectMinimalParity(fromNull, sent[1], _entryRules);
      // Auch ein roher älterer Outbox-Body mit null (ohne totals) wird
      // korrekt übersetzt.
      expect(_parity(explicitNull, sent[2], _entryRules).problems, isEmpty);
      expect(sent[1], sent[0]);
      expect(sent[2], sent[0]);
    });
  });

  group('Tagesvorlage', () {
    test('überträgt alle Daten des Eintrags, aber keine Uhrzeit', () {
      final dayEntry = _json(_fullEntry().toJson());
      final template = NutritionDayTemplate(
        templateId: 'template-1',
        name: 'Arbeitstag',
        dayKind: null,
        entries: [_fullEntry()],
      );
      final model = _json(template.entries.single.toJson());
      final sent = _sentTemplate(_json(template.toJson())).single;

      final result = _parity(model, sent, _entryRules);
      expect(result.problems, isEmpty);
      expect(_allRules(_entryRules).difference(result.usedRules), {
        'localTime',
      });
      expect(sent.containsKey('localTime'), isFalse);
      expect(model, {...dayEntry}..remove('localTime'));
    });
  });

  group('Gerichtsbestandteil', () {
    test('überträgt jedes serialisierte Feld', () {
      final model = _json(_fullComponent().toJson());
      final sent = _sentMeal(_mealBody([_fullComponent()])).single;

      _expectFullParity(model, sent, _componentRules);
      expect(sent.containsKey('totals'), isFalse);
      expect(sent['fiberGramsPer100Grams'], 3);
    });

    test('lässt fehlende optionale Werte weg', () {
      final model = _json(_minimalComponent().toJson());
      final sent = _sentMeal(_mealBody([_minimalComponent()])).single;

      _expectMinimalParity(model, sent, _componentRules);
      expect(sent.containsKey('fiberGramsPer100Grams'), isFalse);
      expect(sent.containsKey('pieceGrams'), isFalse);
    });

    test('ältere JSON-Formen ohne bzw. mit null senden dasselbe', () {
      final missing = <String, dynamic>{
        'componentId': 'component-old',
        'position': 0,
        'name': 'Brot',
        'amountGrams': 60,
        'per100Grams': {'kilocalories': 250},
      };
      final explicitNull = <String, dynamic>{
        ...missing,
        'brand': null,
        'source': null,
        'per100Grams': {
          'kilocalories': 250,
          'proteinGrams': null,
          'carbohydrateGrams': null,
          'fatGrams': null,
          'saltGrams': null,
          'fiberGrams': null,
          'caffeineMilligrams': null,
        },
        'pieceGrams': null,
        'pieceCount': null,
      };
      final fromMissing = ReusableMealComponent.fromJson(missing);
      final fromNull = ReusableMealComponent.fromJson(explicitNull);
      final sent = _sentMeal(_mealBody([fromMissing]));
      final sentNull = _sentMeal(_mealBody([fromNull]));

      _expectMinimalParity(
        _json(fromMissing.toJson()),
        sent[0],
        _componentRules,
      );
      expect(sentNull, sent);
      // Auch ein roher älterer Outbox-Body mit null (ohne totals) wird
      // korrekt übersetzt.
      final sentRaw = _sentMeal({
        ..._mealBody([fromMissing]),
        'components': [explicitNull],
      });
      expect(
        _parity(explicitNull, sentRaw[0], _componentRules).problems,
        isEmpty,
      );
      expect(sentRaw, sent);
    });
  });

  group('Gespeichertes Lebensmittel', () {
    // Schlüssel der Arbeitskopie, die der Server selbst führt.
    const serverOwned = {'status', 'createdAtUtc', 'updatedAtUtc'};

    test('sendet jedes Feld der Arbeitskopie außer Status und Zeit', () {
      final model = _json(_fullSavedFood().toJson());
      final mutation = _mutation('saved-food', model);

      expect(
        SyncPayloadCodec.serverOperation(mutation, model),
        'saveSavedFood',
      );
      final sent =
          SyncPayloadCodec.serverPayload(mutation, model, 4)!
              as Map<String, dynamic>;

      expect(sent['savedFoodId'], mutation.aggregateId);
      expect(sent['baseVersion'], 4);
      for (final key in model.keys) {
        if (serverOwned.contains(key)) {
          expect(sent.containsKey(key), isFalse, reason: key);
        } else {
          // Auch ein null-Wert muss als Schlüssel ankommen.
          expect(sent.containsKey(key), isTrue, reason: key);
          expect(sent[key], model[key], reason: key);
        }
      }
      expect(
        sent.keys.toSet().difference({
          ...model.keys,
          'savedFoodId',
          'baseVersion',
        }),
        isEmpty,
      );
      // Werte je 100 g bleiben verschachtelt; fehlende bleiben null.
      expect(sent['per100Grams'], containsPair('caffeineMilligrams', null));
      expect(sent['per100Grams'], containsPair('saltGrams', 0.5));
    });

    test('Archivieren sendet nur ID und Basis', () {
      final model = _json(
        _fullSavedFood().withStatus(SavedFoodStatus.archived).toJson(),
      );
      final mutation = _mutation('saved-food', model);

      expect(
        SyncPayloadCodec.serverOperation(mutation, model),
        'archiveSavedFood',
      );
      expect(SyncPayloadCodec.serverPayload(mutation, model, 4), {
        'savedFoodId': mutation.aggregateId,
        'baseVersion': 4,
      });
    });

    test('der Snapshot wird ohne ID und Version zur Arbeitskopie', () {
      final snapshot = {
        ..._fullSavedFood().toJson(),
        'savedFoodId': '22222222-2222-4222-8222-222222222222',
        'version': 3,
      };

      final normalized =
          SyncPayloadCodec.normalizeSnapshot('SavedFood', snapshot)!
              as Map<String, dynamic>;

      expect(
        SyncPayloadCodec.aggregateTypeForResource('SavedFood'),
        'saved-food',
      );
      expect(normalized.containsKey('savedFoodId'), isFalse);
      expect(normalized.containsKey('version'), isFalse);
      expect(
        SavedFood.fromJson(normalized).toJson(),
        _fullSavedFood().toJson(),
      );
    });
  });

  group('Prüfhelfer', () {
    late Map<String, dynamic> model;
    late Map<String, dynamic> sent;

    setUp(() {
      model = _json(_fullEntry().toJson());
      sent = _sentDay([model]).single;
    });

    test('meldet einen unbekannten Top-Level-Schlüssel mit Pfad', () {
      final extended = {...model, 'moodScore': 3};
      final result = _parity(
        extended,
        _sentDay([extended]).single,
        _entryRules,
      );

      expect(result.problems, [
        'moodScore: serialisiert, aber nicht zugeordnet',
      ]);
    });

    test('meldet einen unbekannten Nährwertschlüssel mit Pfad', () {
      final extended = {
        ...model,
        'per100Grams': {
          ...(model['per100Grams'] as Map<String, dynamic>),
          'sugarGrams': 5,
        },
      };
      final result = _parity(
        extended,
        _sentDay([extended]).single,
        _entryRules,
      );

      expect(result.problems, [
        'per100Grams.sugarGrams: serialisiert, aber nicht zugeordnet',
      ]);
    });

    test('erkennt einen veränderten oder fehlenden Payload-Wert', () {
      final altered = {...sent, 'fiberGramsPer100Grams': 99}
        ..remove('localTime');
      final source = Map<String, dynamic>.from(sent['source'] as Map)
        ..['barcode'] = '0';
      final result = _parity(model, {
        ...altered,
        'source': source,
      }, _entryRules);

      expect(
        result.problems,
        unorderedEquals([
          'fiberGramsPer100Grams: Payload 99 statt 3.0',
          startsWith('source: Payload'),
          'localTime: fehlt im Payload',
        ]),
      );
    });

    test('meldet einen Nährwert-Container, der kein Objekt ist', () {
      final broken = {...model, 'per100Grams': null};

      expect(
        _parity(broken, sent, _entryRules).problems,
        contains('per100Grams: kein Objekt (null)'),
      );
    });

    test('meldet überzählige Payload-Schlüssel und verwaiste Regeln', () {
      final rules = {..._entryRules, 'legacyNote': _direct};
      final result = _parity(model, {...sent, 'legacyNote': 'x'}, rules);

      expect(result.problems, ['legacyNote: im Payload ohne Modellschlüssel']);
      expect(_allRules(rules).difference(result.usedRules), {'legacyNote'});
    });
  });
}
