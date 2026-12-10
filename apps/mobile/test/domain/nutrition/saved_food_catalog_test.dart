import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/domain/models/nutrition/saved_food.dart';
import 'package:gainer_mobile/domain/models/nutrition/saved_food_catalog.dart';

const _per100 = NutritionTotals(kilocalories: 63);

SavedFoodWithId _food(
  String id,
  String name, {
  String? brand,
  SavedFoodSource source = SavedFoodSource.own,
  List<String> barcodes = const [],
  bool archived = false,
}) {
  final food = SavedFood(
    name: name,
    brand: brand,
    per100Grams: _per100,
    source: source,
    barcodes: barcodes,
  );
  return (
    id: id,
    value: archived ? food.withStatus(SavedFoodStatus.archived) : food,
  );
}

void main() {
  group('BLS-Kategoriezuordnung', () {
    const cases = {
      'F110100': SavedFoodCategory.fruitVegetables,
      'G310000': SavedFoodCategory.fruitVegetables,
      'K710000': SavedFoodCategory.fruitVegetables,
      'H610000': SavedFoodCategory.fruitVegetables,
      'B110000': SavedFoodCategory.breadGrainsSides,
      'C131000': SavedFoodCategory.breadGrainsSides,
      'E410000': SavedFoodCategory.breadGrainsSides,
      'E910000': SavedFoodCategory.breadGrainsSides,
      'K110000': SavedFoodCategory.breadGrainsSides,
      'K510000': SavedFoodCategory.breadGrainsSides,
      'M110000': SavedFoodCategory.dairyEggs,
      'E111100': SavedFoodCategory.dairyEggs,
      'T110000': SavedFoodCategory.meatFish,
      'U110000': SavedFoodCategory.meatFish,
      'V410000': SavedFoodCategory.meatFish,
      'W210000': SavedFoodCategory.meatFish,
      'H110000': SavedFoodCategory.legumesNutsTofu,
      'H710000': SavedFoodCategory.legumesNutsTofu,
      'D410000': SavedFoodCategory.snacksSweets,
      'S210000': SavedFoodCategory.snacksSweets,
      'N210000': SavedFoodCategory.drinks,
      'P353100': SavedFoodCategory.drinks,
      'Q110000': SavedFoodCategory.other,
      'R123100': SavedFoodCategory.other,
      'X310000': SavedFoodCategory.other,
      'Y810000': SavedFoodCategory.other,
      'K810000': SavedFoodCategory.other,
      'E210000': SavedFoodCategory.other,
      'E310000': SavedFoodCategory.other,
    };
    for (final MapEntry(key: code, value: category) in cases.entries) {
      test('$code → ${category.label}', () {
        expect(savedFoodCategoryForBlsCode(code), category);
      });
    }

    test('Kleinschreibung und Leerraum zählen nicht', () {
      expect(
        savedFoodCategoryForBlsCode(' f110100 '),
        SavedFoodCategory.fruitVegetables,
      );
    });

    test('ohne Code „Sonstiges“', () {
      expect(savedFoodCategoryForBlsCode(null), SavedFoodCategory.other);
      expect(savedFoodCategoryForBlsCode(''), SavedFoodCategory.other);
    });
  });

  group('Herkunft eines Lesezeichens', () {
    test('BLS mit Code', () {
      final result = savedFoodSourceFor(
        const NutritionSource(provider: 'BLS 4.0', basisGrams: 100),
        blsCode: 'F110100',
      );
      expect(result.source.origin, SavedFoodOrigin.bls);
      expect(result.source.provider, 'BLS 4.0');
      expect(result.source.code, 'F110100');
      expect(result.edited, isFalse);
      expect(
        savedFoodCategoryFor(result.source),
        SavedFoodCategory.fruitVegetables,
      );
    });

    test('BLS aus einem Eintrag ohne Code beginnt mit „Sonstiges“', () {
      final result = savedFoodSourceFor(
        const NutritionSource(provider: 'BLS 4.0', basisGrams: 100),
      );
      expect(result.source.origin, SavedFoodOrigin.bls);
      expect(result.source.code, isNull);
      expect(savedFoodCategoryFor(result.source), SavedFoodCategory.other);
    });

    test('Open Food Facts mit Abrufzeit', () {
      final at = DateTime.utc(2026, 12, 1);
      final result = savedFoodSourceFor(
        NutritionSource(
          provider: 'Open Food Facts',
          barcode: '4012345678901',
          retrievedAtUtc: at,
          basisGrams: 100,
        ),
      );
      expect(result.source.origin, SavedFoodOrigin.openFoodFacts);
      expect(result.source.retrievedAtUtc, at);
      expect(savedFoodCategoryFor(result.source), SavedFoodCategory.other);
    });

    test('Zusatz „von dir geändert“ wird entfernt und gemerkt', () {
      final result = savedFoodSourceFor(
        const NutritionSource(
          provider: 'Open Food Facts (von dir geändert)',
          basisGrams: 100,
        ),
      );
      expect(result.source.provider, 'Open Food Facts');
      expect(result.edited, isTrue);
    });

    test('ohne Quelle, eigenes Lebensmittel oder KI-Schätzung → eigenes', () {
      for (final source in [
        null,
        const NutritionSource(
          provider: 'Eigenes Lebensmittel',
          basisGrams: 100,
        ),
        const NutritionSource(provider: 'OpenAI · fddb.info', basisGrams: 80),
      ]) {
        final result = savedFoodSourceFor(source);
        expect(result.source.origin, SavedFoodOrigin.own);
        expect(result.source.provider, isNull);
        expect(result.edited, isFalse);
      }
    });
  });

  group('Abgleich mit gespeicherten', () {
    final foods = [
      _food(
        'a',
        'Apfel roh',
        source: const SavedFoodSource(
          origin: SavedFoodOrigin.bls,
          provider: 'BLS 4.0',
          code: 'F110100',
        ),
      ),
      _food('b', 'Skyr natur', brand: 'Arla', barcodes: ['4012345678901']),
      _food('c', 'Porridge', brand: 'Eigen'),
      _food('d', 'Müsli', barcodes: ['9999'], archived: true),
    ];

    test('nach ID, BLS-Code und Barcode', () {
      expect(matchingSavedFood(foods, name: 'x', savedFoodId: 'c')?.id, 'c');
      expect(matchingSavedFood(foods, name: 'x', blsCode: 'f110100')?.id, 'a');
      expect(
        matchingSavedFood(foods, name: 'x', barcode: '4012345678901')?.id,
        'b',
      );
    });

    test('Name und Marke nur bei gespeicherten ohne Code und Barcode', () {
      expect(
        matchingSavedFood(foods, name: ' porridge ', brand: 'EIGEN')?.id,
        'c',
      );
      expect(
        matchingSavedFood(foods, name: 'Skyr natur', brand: 'Arla'),
        isNull,
      );
      expect(matchingSavedFood(foods, name: 'Apfel roh'), isNull);
    });

    test('Katalog-Treffer mit Code oder Barcode nie über den Namen', () {
      expect(
        matchingSavedFood(
          foods,
          name: 'Porridge',
          brand: 'Eigen',
          blsCode: 'C130000',
          fromBls: true,
        ),
        isNull,
      );
      expect(
        matchingSavedFood(
          foods,
          name: 'Porridge',
          brand: 'Eigen',
          barcode: '4000000000017',
        ),
        isNull,
      );
    });

    test('BLS-Auswahl ohne Code (Zuletzt verwendet) über Name und Marke', () {
      expect(
        matchingSavedFood(foods, name: 'apfel roh ', fromBls: true)?.id,
        'a',
      );
      expect(
        matchingSavedFood(foods, name: 'Skyr natur', brand: 'Arla'),
        isNull,
      );
      expect(
        matchingSavedFood(
          foods,
          name: 'Apfel roh',
          blsCode: 'F110400',
          fromBls: true,
        ),
        isNull,
      );
    });

    test('archivierte zählen nicht', () {
      expect(matchingSavedFood(foods, name: 'Müsli', barcode: '9999'), isNull);
      expect(savedCatalogDuplicate(foods, barcode: '9999'), isNull);
    });

    test('Dublette nur über BLS-Code oder Barcode', () {
      expect(savedCatalogDuplicate(foods, blsCode: 'F110100')?.id, 'a');
      expect(savedCatalogDuplicate(foods, barcode: '4012345678901')?.id, 'b');
      expect(savedCatalogDuplicate(foods, blsCode: 'F110400'), isNull);
    });
  });

  group('Fabrik SavedFood', () {
    test(
      'vor dem ersten Speichern geänderte Katalogwerte bleiben markiert',
      () {
        final food = SavedFood(
          name: 'Skyr',
          per100Grams: _per100,
          source: const SavedFoodSource(
            origin: SavedFoodOrigin.openFoodFacts,
            provider: 'Open Food Facts',
          ),
        ).withValuesEditedByUser(true);
        expect(food.valuesEditedByUser, isTrue);
        expect(
          food.entryFood().source.provider,
          'Open Food Facts (von dir geändert)',
        );
        final saved = food.savedOver(
          null,
          updatedAtUtc: '2026-12-10T10:00:00Z',
        );
        expect(saved.valuesEditedByUser, isTrue);
      },
    );

    test('eigene Lebensmittel sind nie „von dir geändert“', () {
      final food = SavedFood(
        name: 'Porridge',
        per100Grams: _per100,
      ).withValuesEditedByUser(true);
      expect(food.valuesEditedByUser, isFalse);
    });
  });

  group('Suche in gespeicherten', () {
    final foods = [
      _food('a', 'Apfel'),
      _food('b', 'Skyr natur', brand: 'Arla'),
      _food('c', 'Müsli Schoko'),
      _food('d', 'Apfelmus'),
    ];

    List<String> ids(String query) =>
        searchSavedFoods(foods, query).map((food) => food.id).toList();

    test('leer liefert alle in Reihenfolge', () {
      expect(ids(''), ['a', 'b', 'c', 'd']);
    });

    test(
      'Teilwort in Name oder Marke, ohne Umlaute und Groß-/Kleinschreibung',
      () {
        expect(ids('apfel'), ['a', 'd']);
        expect(ids('ARLA'), ['b']);
        expect(ids('musli'), ['c']);
        expect(ids('skyr arla'), ['b']);
      },
    );

    test('ab vier Buchstaben eine Abweichung', () {
      expect(ids('skir'), ['b']);
      expect(ids('schoco'), ['c']);
      expect(ids('sky'), ['b']);
      expect(ids('ski'), isEmpty);
      expect(ids('quark'), isEmpty);
    });

    test('direkte Treffer vor tolerierten', () {
      final mixed = [_food('x', 'Apfl'), _food('y', 'Apfel')];
      expect(searchSavedFoods(mixed, 'apfel').map((food) => food.id), [
        'y',
        'x',
      ]);
    });
  });
}
