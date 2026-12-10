import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/nutrition/saved_food.dart';
import 'package:gainer_mobile/ui/features/nutrition/saved_food_form_model.dart';

SavedFoodFormInput _input({
  String name = 'Porridge',
  String brand = '',
  Map<SavedFoodNutrient, String> nutrients = const {
    SavedFoodNutrient.kcal: '372',
  },
  List<SavedFoodPortionInput> portions = const [],
  List<String> barcodes = const [],
  SavedFoodSource source = SavedFoodSource.own,
  bool valuesEditedByUser = false,
}) => SavedFoodFormInput(
  name: name,
  brand: brand,
  nutrients: nutrients,
  portions: portions,
  barcodes: barcodes,
  origin: (source: source, edited: valuesEditedByUser),
);

void main() {
  test('gültige Eingaben ergeben das Lebensmittel', () {
    final check = checkSavedFoodForm(
      _input(
        name: ' Porridge ',
        brand: ' ',
        nutrients: const {
          SavedFoodNutrient.kcal: '372',
          SavedFoodNutrient.protein: '13,5',
          SavedFoodNutrient.carbs: '58',
          SavedFoodNutrient.fat: '7',
          SavedFoodNutrient.caffeine: '',
        },
        portions: const [
          (label: 'Schale', grams: '60'),
          (label: '', grams: ''),
        ],
        barcodes: const ['', ' 4012345678901 '],
      ),
    );

    expect(check.valid, isTrue);
    final food = check.food!;
    expect(food.name, 'Porridge');
    expect(food.brand, isNull);
    expect(food.per100Grams.kilocalories, 372);
    expect(food.per100Grams.proteinGrams, 13.5);
    expect(food.per100Grams.caffeineMilligrams, isNull);
    expect(food.per100Grams.saltGrams, isNull);
    expect(food.portions.single.label, 'Schale');
    expect(food.portions.single.grams, 60);
    expect(food.barcodes, ['4012345678901']);
  });

  test('Pflichtfelder und Zahlen', () {
    final check = checkSavedFoodForm(
      _input(
        name: '  ',
        nutrients: const {
          SavedFoodNutrient.kcal: '',
          SavedFoodNutrient.protein: 'viel',
          SavedFoodNutrient.fat: '-1',
        },
      ),
    );

    expect(check.valid, isFalse);
    expect(check.errors, {
      'name': 'Name fehlt.',
      'nutrient.kcal': 'Kalorien je 100 g fehlen.',
      'nutrient.protein': savedFoodNumberMessage,
      'nutrient.fat': 'Mindestens 0.',
    });
  });

  test('Grenzen werden genannt', () {
    final check = checkSavedFoodForm(
      _input(
        name: 'x' * 201,
        brand: 'y' * 161,
        nutrients: const {
          SavedFoodNutrient.kcal: '951',
          SavedFoodNutrient.carbs: '100,01',
          SavedFoodNutrient.salt: '101',
          SavedFoodNutrient.caffeine: '100001',
        },
      ),
    );

    expect(check.errors, {
      'name': 'Höchstens 200 Zeichen.',
      'brand': 'Höchstens 160 Zeichen.',
      'nutrient.kcal': 'Höchstens 950 kcal je 100 g.',
      'nutrient.carbs': 'Höchstens 100 g je 100 g.',
      'nutrient.salt': 'Höchstens 100 g je 100 g.',
      'nutrient.caffeine': 'Höchstens 100.000 mg je 100 g.',
    });
  });

  test('Makrosumme über 105 g', () {
    final check = checkSavedFoodForm(
      _input(
        nutrients: const {
          SavedFoodNutrient.kcal: '400',
          SavedFoodNutrient.protein: '40',
          SavedFoodNutrient.carbs: '40',
          SavedFoodNutrient.fat: '25,1',
        },
      ),
    );

    expect(check.errors, {
      'macroSum':
          'Eiweiß, Kohlenhydrate und Fett zusammen höchstens 105 g je 100 g.',
    });
  });

  test('Portionen: Bezeichnung, Gramm, Dubletten und Anzahl', () {
    final check = checkSavedFoodForm(
      _input(
        portions: [
          (label: 'Becher', grams: '150'),
          (label: 'becher', grams: '0'),
          (label: '', grams: '20'),
          (label: 'Riegel', grams: ''),
          (label: 'z' * 41, grams: '5001'),
          for (var i = 0; i < 6; i++) (label: 'P$i', grams: '1'),
        ],
      ),
    );

    expect(check.errors, {
      'portions': 'Höchstens 10 Portionen.',
      'portion.1.label': 'Diese Bezeichnung gibt es schon.',
      'portion.1.grams': '0,01 bis 5.000 g.',
      'portion.2.label': 'Bezeichnung fehlt.',
      'portion.3.grams': 'Gramm fehlen.',
      'portion.4.label': 'Höchstens 40 Zeichen.',
      'portion.4.grams': '0,01 bis 5.000 g.',
    });
  });

  test('Barcodes: Ziffern, Länge, Dubletten und Anzahl', () {
    final check = checkSavedFoodForm(
      _input(
        barcodes: const [
          '123',
          '12ab5678',
          '4012345678901',
          '4012345678901',
          '1234',
          '12345',
        ],
      ),
    );

    expect(check.errors, {
      'barcode.0': '4 bis 32 Ziffern.',
      'barcode.1': '4 bis 32 Ziffern.',
      'barcode.3': 'Diesen Barcode gibt es schon.',
      'barcodes': 'Höchstens 5 Barcodes.',
    });
  });

  test('Katalog-Herkunft behält „von dir geändert“', () {
    final check = checkSavedFoodForm(
      _input(
        source: const SavedFoodSource(
          origin: SavedFoodOrigin.openFoodFacts,
          provider: 'Open Food Facts',
        ),
        valuesEditedByUser: true,
      ),
    );

    expect(check.food!.valuesEditedByUser, isTrue);
    expect(check.food!.source.origin, SavedFoodOrigin.openFoodFacts);
  });
}
