import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/nutrition/api_nutrition_online_provider.dart'
    show NutritionOnlineException;
import 'package:gainer_mobile/data/repositories/nutrition/bls_food_catalog.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/nutrition/food_search.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_screen.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_view_model.dart';

const _accountId = '00000000-0000-4000-8000-000000000829';
const _today = '2026-10-12';
const _yesterday = '2026-10-11';
const _skyrBarcode = '4012345678901';
const _newBarcode = '4000000000017';

const _bls = SavedFoodSource(
  origin: SavedFoodOrigin.bls,
  provider: 'BLS 4.0',
  code: 'F110100',
);

SavedFood _skyr({List<String> barcodes = const []}) => SavedFood(
  name: 'Skyr natur',
  category: SavedFoodCategory.dairyEggs,
  per100Grams: const NutritionTotals(kilocalories: 63, proteinGrams: 11),
  barcodes: barcodes,
);

final _apple = SavedFood(
  name: 'Apfel',
  category: SavedFoodCategory.fruitVegetables,
  per100Grams: const NutritionTotals(kilocalories: 52),
  source: _bls,
);

final _ayran = SavedFood(
  name: 'Ayran',
  category: SavedFoodCategory.dairyEggs,
  per100Grams: const NutritionTotals(kilocalories: 35),
);

final _salt = SavedFood(
  name: 'Brühe',
  per100Grams: const NutritionTotals(kilocalories: 4),
);

/// Drei gespeicherte Lebensmittel in drei Kategorien und ein Eintrag von
/// gestern, der „Skyr natur“ die Standardmenge 150 g gibt.
Future<void> _seedThree(NutritionRepository repository) async {
  await repository.savedFoods.save(_skyr());
  await repository.savedFoods.save(_apple);
  await repository.savedFoods.save(_ayran);
  await repository.saveEntry(
    _yesterday,
    NutritionEntry(
      entryId: '00000000-0000-4000-8000-000000000300',
      meal: NutritionMeal.snacks,
      position: 0,
      productName: 'Skyr natur',
      brand: null,
      amountGrams: 150,
      per100Grams: const NutritionTotals(kilocalories: 63, proteinGrams: 11),
      source: null,
    ),
  );
}

void main() {
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  group('Liste im Hinzufügen-Sheet', () {
    testWidgets('the start page names the count before the saved meals', (
      tester,
    ) async {
      await _pump(tester, seed: _seedThree);
      await _openSheet(tester);

      final row = find.byKey(const ValueKey('nutrition-mode-saved'));
      expect(row, findsOneWidget);
      expect(
        find.descendant(
          of: row,
          matching: find.text('Gespeicherte Lebensmittel'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: row, matching: find.text('3')),
        findsOneWidget,
      );
      expect(
        tester.getTopLeft(row).dy,
        lessThan(
          tester
              .getTopLeft(find.byKey(const ValueKey('nutrition-mode-meals')))
              .dy,
        ),
      );
    });

    testWidgets('sections follow the contract order, names alphabetical', (
      tester,
    ) async {
      await _pump(tester, seed: _seedThree);
      await _openSaved(tester);

      double top(String key) => tester.getTopLeft(find.byKey(ValueKey(key))).dy;
      expect(
        top('saved-food-section-fruitVegetables'),
        lessThan(top('saved-food-section-dairyEggs')),
      );
      expect(top('saved-food-Ayran'), lessThan(top('saved-food-Skyr natur')));
      expect(
        find.byKey(const ValueKey('saved-food-section-other')),
        findsNothing,
      );
      // Herkunft „Eigenes“ und Standardmenge im Untertitel.
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('saved-food-Skyr natur')),
          matching: find.textContaining('Eigenes · 150 g'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('saved-food-Apfel')),
          matching: find.textContaining('Eigenes'),
        ),
        findsNothing,
      );
    });

    testWidgets('„+“ adds the default amount, closes the sheet and names '
        'the entry', (tester) async {
      final vm = await _pump(tester, seed: _seedThree);
      await tester.tap(find.byKey(const ValueKey('meal-add-snacks')));
      await tester.pumpAndSettle();
      await _tapRow(tester, 'nutrition-mode-saved');

      await tester.tap(find.byKey(const ValueKey('saved-food-add-Skyr natur')));
      await tester.pumpAndSettle();

      final added = vm.snapshot!.day.entries.single;
      expect(added.productName, 'Skyr natur');
      expect(added.meal, NutritionMeal.snacks);
      expect(added.amountGrams, 150);
      expect(added.source?.provider, 'Eigenes Lebensmittel');
      expect(vm.statusMessage, 'Skyr natur · 150 g zu den Snacks hinzugefügt.');
      expect(find.byKey(const ValueKey('nutrition-entry-close')), findsNothing);

      // „Rückgängig“ entfernt genau diesen Eintrag.
      await tester.tap(find.text('Rückgängig'));
      await tester.pumpAndSettle();
      expect(vm.snapshot!.day.entries, isEmpty);
    });

    testWidgets('entries are snapshots: editing or removing the food '
        'leaves them unchanged', (tester) async {
      final vm = await _pump(tester, seed: _seedThree);
      await tester.tap(find.byKey(const ValueKey('meal-add-snacks')));
      await tester.pumpAndSettle();
      await _tapRow(tester, 'nutrition-mode-saved');
      await tester.tap(find.byKey(const ValueKey('saved-food-add-Skyr natur')));
      await tester.pumpAndSettle();
      final id = vm.savedFoods
          .singleWhere((food) => food.value.name == 'Skyr natur')
          .id;

      await vm.saveSavedFood(
        SavedFood(
          name: 'Skyr natur',
          category: SavedFoodCategory.dairyEggs,
          per100Grams: const NutritionTotals(kilocalories: 65),
        ),
        id: id,
      );
      await vm.archiveSavedFood(id);

      final entry = vm.snapshot!.day.entries.single;
      expect(entry.productName, 'Skyr natur');
      expect(entry.per100Grams.kilocalories, 63);
      expect(entry.amountGrams, 150);
    });

    testWidgets('a tap opens the amount step with the saved source and a '
        'filled bookmark', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, seed: _seedThree);
      await _openSaved(tester);

      await tester.tap(find.byKey(const ValueKey('saved-food-Skyr natur')));
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('nutrition-amount-food')))
            .data,
        'Skyr natur',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('nutrition-amount-source')))
            .data,
        'Gespeichert · Eigenes Lebensmittel',
      );
      expect(
        tester.getSemantics(
          find.byKey(const ValueKey('nutrition-amount-bookmark')),
        ),
        isSemantics(label: 'Nicht mehr merken', isButton: true),
      );
      handle.dispose();
    });

    testWidgets('the search tolerates a typo offline and shows a flat list', (
      tester,
    ) async {
      await _pump(tester, seed: _seedThree);
      await _openSaved(tester);

      await tester.enterText(
        find.byKey(const ValueKey('nutrition-saved-search')),
        'skir',
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('saved-food-Skyr natur')), findsOne);
      expect(find.byKey(const ValueKey('saved-food-Apfel')), findsNothing);
      expect(
        find.byKey(const ValueKey('saved-food-section-dairyEggs')),
        findsNothing,
      );
    });

    testWidgets('without hits it offers the search in all foods', (
      tester,
    ) async {
      await _pump(tester, seed: _seedThree);
      await _openSaved(tester);

      await tester.enterText(
        find.byKey(const ValueKey('nutrition-saved-search')),
        'quark',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('nutrition-saved-no-hits')), findsOne);
      expect(find.byKey(const ValueKey('nutrition-saved-create')), findsOne);

      await tester.tap(
        find.byKey(const ValueKey('nutrition-saved-search-all')),
      );
      await tester.pumpAndSettle();

      final search = tester.widget<CupertinoSearchTextField>(
        find.descendant(
          of: find.byKey(const ValueKey('nutrition-entry-search')),
          matching: find.byType(CupertinoSearchTextField),
        ),
      );
      expect(search.controller!.text, 'quark');
    });

    testWidgets('the empty state explains the bookmark and offers creating', (
      tester,
    ) async {
      await _pump(tester);
      await _openSheet(tester);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('nutrition-mode-saved')),
          matching: find.text('0'),
        ),
        findsOneWidget,
      );
      await _tapRow(tester, 'nutrition-mode-saved');

      expect(find.byKey(const ValueKey('nutrition-saved-empty')), findsOne);
      expect(
        find.byKey(const ValueKey('nutrition-saved-search')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('nutrition-saved-create')), findsOne);
    });

    testWidgets('swiping asks first; cancel keeps the food, confirm removes '
        'it', (tester) async {
      final vm = await _pump(tester, seed: _seedThree);
      await _openSaved(tester);
      final row = find.byKey(const ValueKey('saved-food-Skyr natur'));

      await tester.drag(row, const Offset(-500, 0));
      await tester.pumpAndSettle();
      expect(find.text('„Skyr natur“ aus Gespeichert entfernen?'), findsOne);
      await tester.tap(find.text('Abbrechen'));
      await tester.pumpAndSettle();
      expect(row, findsOneWidget);
      expect(vm.savedFoods, hasLength(3));

      await tester.drag(row, const Offset(-500, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Entfernen').last);
      await tester.pumpAndSettle();

      expect(row, findsNothing);
      expect(vm.archivedSavedFoods.map((food) => food.value.name), [
        'Skyr natur',
      ]);
    });

    testWidgets('a long press changes the category', (tester) async {
      final vm = await _pump(tester, seed: _seedThree);
      await _openSaved(tester);

      await tester.longPress(find.byKey(const ValueKey('saved-food-Ayran')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kategorie ändern'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Getränke'));
      await tester.pump();

      expect(
        vm.savedFoods
            .singleWhere((food) => food.value.name == 'Ayran')
            .value
            .category,
        SavedFoodCategory.drinks,
      );
      expect(find.text('In „Gespeichert“ unter Getränke'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('saved-food-section-drinks')),
          matching: find.byKey(const ValueKey('saved-food-Ayran')),
        ),
        findsOneWidget,
      );
    });

    testWidgets('the header „+“ creates an own food and opens its amount '
        'step', (tester) async {
      final vm = await _pump(tester, seed: _seedThree);
      await _openSaved(tester);

      await tester.tap(find.byKey(const ValueKey('nutrition-saved-new')));
      await tester.pumpAndSettle();
      expect(find.text('Eigenes Lebensmittel'), findsWidgets);
      await tester.enterText(
        find.byKey(const ValueKey('saved-food-name')),
        'Quark',
      );
      await tester.enterText(
        find.byKey(const ValueKey('saved-food-kcal')),
        '67',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sichern'));
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('nutrition-amount-food')))
            .data,
        'Quark',
      );
      expect(vm.savedFoods.map((food) => food.value.name), contains('Quark'));
    });

    testWidgets('VoiceOver removes a row through its action after the '
        'question', (tester) async {
      final handle = tester.ensureSemantics();
      final vm = await _pump(tester, seed: _seedThree);
      await _openSaved(tester);
      final id = vm.savedFoods
          .singleWhere((food) => food.value.name == 'Skyr natur')
          .id;

      final node = tester.getSemantics(
        find.byKey(ValueKey('saved-food-swipe-$id')),
      );
      expect(
        node,
        isSemantics(
          customActions: const [CustomSemanticsAction(label: 'Entfernen')],
        ),
      );
      node.owner!.performAction(
        node.id,
        SemanticsAction.customAction,
        CustomSemanticsAction.getIdentifier(
          const CustomSemanticsAction(label: 'Entfernen'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('„Skyr natur“ aus Gespeichert entfernen?'), findsOne);
      await tester.tap(find.text('Entfernen').last);
      await tester.pumpAndSettle();

      expect(vm.archivedSavedFoods.map((food) => food.id), [id]);
      handle.dispose();
    });

    testWidgets('VoiceOver opens the context sheet of a row through '
        '„Optionen“', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, seed: _seedThree);
      await _openSaved(tester);

      final node = tester.getSemantics(
        find
            .descendant(
              of: find.byKey(const ValueKey('saved-food-Skyr natur')),
              matching: find.byType(GainerPressable),
            )
            .first,
      );
      expect(
        node,
        isSemantics(
          customActions: const [CustomSemanticsAction(label: 'Optionen')],
        ),
      );
      node.owner!.performAction(
        node.id,
        SemanticsAction.customAction,
        CustomSemanticsAction.getIdentifier(
          const CustomSemanticsAction(label: 'Optionen'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Bearbeiten'), findsOneWidget);
      expect(find.text('Kategorie ändern'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('„Mehrere hinzufügen“ shows „+“ and „Fertig“ in the header', (
      tester,
    ) async {
      await _pump(tester, seed: _seedThree);
      await tester.longPress(find.byKey(const ValueKey('nutrition-add-food')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mehrere hinzufügen'));
      await tester.pumpAndSettle();
      await _tapRow(tester, 'nutrition-mode-saved');

      expect(find.byKey(const ValueKey('nutrition-saved-new')), findsOne);
      expect(find.byKey(const ValueKey('nutrition-entry-done')), findsOne);
      expect(tester.takeException(), isNull);
    });

    testWidgets('an edited Open Food Facts food keeps its source with the '
        'note, also in the form', (tester) async {
      await _pump(
        tester,
        seed: (repository) => repository.savedFoods.save(
          SavedFood(
            name: 'Skyr',
            brand: 'Arla',
            category: SavedFoodCategory.dairyEggs,
            per100Grams: const NutritionTotals(kilocalories: 65),
            source: SavedFoodSource(
              origin: SavedFoodOrigin.openFoodFacts,
              provider: 'Open Food Facts',
              retrievedAtUtc: DateTime.utc(2026, 10, 1),
            ),
            barcodes: const [_skyrBarcode],
          ).withValuesEditedByUser(true),
        ),
      );
      await _openSaved(tester);
      await tester.tap(find.byKey(const ValueKey('saved-food-Skyr')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('nutrition-amount-source')))
            .data,
        'Gespeichert · Open Food Facts (von dir geändert)',
      );
    });

    testWidgets('a food that arrives later shows after loading', (
      tester,
    ) async {
      late NutritionRepository repository;
      final vm = await _pump(tester, seed: (value) async => repository = value);
      await repository.savedFoods.save(_skyr());
      await vm.load();
      await tester.pumpAndSettle();

      await _openSheet(tester);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('nutrition-mode-saved')),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );
    });
  });

  group('Lesezeichen im Mengenschritt', () {
    testWidgets('bookmarking a catalog hit keeps code, category and source; '
        'tapping again removes it with undo', (tester) async {
      final handle = tester.ensureSemantics();
      final vm = await _pump(tester, localFoods: _Catalog());
      await _searchFor(tester, 'Apfel');
      await tester.tap(find.text('Apfel, roh'));
      await tester.pumpAndSettle();
      final bookmark = find.byKey(const ValueKey('nutrition-amount-bookmark'));
      expect(
        tester.getSemantics(bookmark),
        isSemantics(label: 'Merken', isButton: true),
      );

      await tester.tap(bookmark);
      await tester.pump();
      await tester.pump();

      final saved = vm.savedFoods.single.value;
      expect(saved.name, 'Apfel, roh');
      expect(saved.category, SavedFoodCategory.fruitVegetables);
      expect(saved.origin, SavedFoodOrigin.bls);
      expect(saved.sourceCode, 'F110100');
      expect(find.text('In „Gespeichert“ unter Obst & Gemüse'), findsOne);
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(bookmark),
        isSemantics(label: 'Nicht mehr merken', isButton: true),
      );

      await tester.tap(bookmark);
      await tester.pump();
      await tester.pump();
      expect(vm.savedFoods, isEmpty);
      expect(find.text('Nicht mehr gespeichert'), findsOne);
      await tester.pumpAndSettle();
      handle.dispose();
    });

    testWidgets('„Ändern“ in the confirmation picks another category', (
      tester,
    ) async {
      final vm = await _pump(tester, localFoods: _Catalog());
      await _searchFor(tester, 'Apfel');
      await tester.tap(find.text('Apfel, roh'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('nutrition-amount-bookmark')));
      await tester.pump();
      await tester.pump();

      await tester.tap(find.text('Ändern'));
      await tester.pumpAndSettle();
      expect(find.text('Kategorie für „Apfel, roh“'), findsOneWidget);
      await tester.tap(find.text('Snacks & Süßes'));
      await tester.pumpAndSettle();

      expect(
        vm.savedFoods.single.value.category,
        SavedFoodCategory.snacksSweets,
      );
    });

    testWidgets('implausible catalog values open the form with the error', (
      tester,
    ) async {
      final vm = await _pump(tester, localFoods: _Catalog(kcal: 1200));
      await _searchFor(tester, 'Apfel');
      await tester.tap(find.text('Apfel, roh'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('nutrition-amount-bookmark')));
      await tester.pumpAndSettle();

      expect(find.text('Lebensmittel bearbeiten'), findsOneWidget);
      expect(find.text('Höchstens 950 kcal je 100 g.'), findsOneWidget);
      expect(_saveButton(tester).onPressed, isNull);

      await tester.tap(find.byKey(const ValueKey('saved-food-cancel')));
      await tester.pumpAndSettle();
      expect(vm.savedFoods, isEmpty);
    });

    testWidgets('„Alle“ shows saved hits first without catalog duplicates; '
        '„Lebensmittel“ marks them', (tester) async {
      late String appleId;
      await _pump(
        tester,
        localFoods: _Catalog(),
        seed: (repository) async {
          appleId = await repository.savedFoods.save(_apple);
        },
      );
      await _searchFor(tester, 'Apfel');

      final savedHit = find.byKey(ValueKey('nutrition-saved-hit-$appleId'));
      expect(savedHit, findsOneWidget);
      expect(find.text('Apfel, roh'), findsNothing);
      expect(
        tester.getTopLeft(savedHit).dy,
        lessThan(tester.getTopLeft(find.text('Apfelmus')).dy),
      );

      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('nutrition-search-source')),
          matching: find.text('Lebensmittel'),
        ),
      );
      await tester.pumpAndSettle();

      expect(savedHit, findsNothing);
      final row = find.ancestor(
        of: find.text('Apfel, roh'),
        matching: find.byType(GainerListRow),
      );
      expect(
        find.descendant(
          of: row,
          matching: find.byIcon(CupertinoIcons.bookmark_fill),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.ancestor(
            of: find.text('Apfelmus'),
            matching: find.byType(GainerListRow),
          ),
          matching: find.byIcon(CupertinoIcons.bookmark_fill),
        ),
        findsNothing,
      );
    });

    testWidgets('a saved food outside the saved hits does not hide its '
        'catalog hit under „Alle“', (tester) async {
      await _pump(
        tester,
        localFoods: _Catalog(),
        seed: (repository) => repository.savedFoods.save(
          SavedFood(
            name: 'Pink Lady',
            category: SavedFoodCategory.fruitVegetables,
            per100Grams: const NutritionTotals(kilocalories: 52),
            source: _bls,
          ),
        ),
      );
      await _searchFor(tester, 'Apfel');

      final row = find.ancestor(
        of: find.text('Apfel, roh'),
        matching: find.byType(GainerListRow),
      );
      expect(row, findsOneWidget);
      expect(
        find.descendant(
          of: row,
          matching: find.byIcon(CupertinoIcons.bookmark_fill),
        ),
        findsOneWidget,
      );
    });

    testWidgets('saved foods with the same name both show under „Alle“', (
      tester,
    ) async {
      final vm = await _pump(
        tester,
        seed: (repository) async {
          await repository.savedFoods.save(_skyr());
          await repository.savedFoods.save(
            SavedFood(
              name: 'Skyr natur',
              brand: 'Arla',
              category: SavedFoodCategory.dairyEggs,
              per100Grams: const NutritionTotals(kilocalories: 60),
            ),
          );
        },
      );
      await _searchFor(tester, 'skyr');

      expect(tester.takeException(), isNull);
      expect(vm.savedFoods, hasLength(2));
      for (final food in vm.savedFoods) {
        expect(
          find.byKey(ValueKey('nutrition-saved-hit-${food.id}')),
          findsOneWidget,
        );
      }
    });

    testWidgets('a bookmarked BLS food from „Zuletzt verwendet“ shows the '
        'filled bookmark and is not saved twice', (tester) async {
      final handle = tester.ensureSemantics();
      final vm = await _pump(
        tester,
        seed: (repository) async {
          await repository.savedFoods.save(
            SavedFood(
              name: 'Apfel, roh',
              category: SavedFoodCategory.fruitVegetables,
              per100Grams: const NutritionTotals(kilocalories: 52),
              source: _bls,
            ),
          );
          await repository.saveEntry(
            _yesterday,
            NutritionEntry(
              entryId: '00000000-0000-4000-8000-000000000301',
              meal: NutritionMeal.snacks,
              position: 0,
              productName: 'Apfel, roh',
              brand: null,
              amountGrams: 150,
              per100Grams: const NutritionTotals(kilocalories: 52),
              source: const NutritionSource(
                provider: 'BLS 4.0',
                basisGrams: 100,
              ),
            ),
          );
        },
      );
      await _openSheet(tester);
      await _tapRow(tester, 'nutrition-recent-Apfel, roh');

      final bookmark = find.byKey(const ValueKey('nutrition-amount-bookmark'));
      expect(
        tester.getSemantics(bookmark),
        isSemantics(label: 'Nicht mehr merken', isButton: true),
      );
      await tester.tap(bookmark);
      await tester.pump();
      await tester.pump();
      expect(vm.savedFoods, isEmpty);
      expect(vm.archivedSavedFoods, hasLength(1));
      await tester.pumpAndSettle();
      handle.dispose();
    });
  });

  group('Lesezeichen: Bearbeiten und Rückgängig', () {
    testWidgets('VoiceOver „Bearbeiten“ on the bookmark of a saved food edits '
        'it and the amount step shows the new values', (tester) async {
      final handle = tester.ensureSemantics();
      final vm = await _pump(tester, seed: _seedThree);
      await _openSaved(tester);
      await _tapRow(tester, 'saved-food-Ayran');

      final node = tester.getSemantics(
        find.byKey(const ValueKey('nutrition-amount-bookmark')),
      );
      expect(
        node,
        isSemantics(
          label: 'Nicht mehr merken',
          isButton: true,
          customActions: const [CustomSemanticsAction(label: 'Bearbeiten')],
        ),
      );
      node.owner!.performAction(
        node.id,
        SemanticsAction.customAction,
        CustomSemanticsAction.getIdentifier(
          const CustomSemanticsAction(label: 'Bearbeiten'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Lebensmittel bearbeiten'), findsWidgets);

      await tester.enterText(
        find.byKey(const ValueKey('saved-food-kcal')),
        '40',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sichern'));
      await tester.pumpAndSettle();

      expect(
        vm.savedFoods
            .singleWhere((food) => food.value.name == 'Ayran')
            .value
            .per100Grams
            .kilocalories,
        40,
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('nutrition-amount-food')))
            .data,
        'Ayran',
      );
      await tester.tap(find.byKey(const ValueKey('nutrition-amount-add')));
      await tester.pumpAndSettle();
      expect(vm.snapshot!.day.entries.single.per100Grams.kilocalories, 40);
      handle.dispose();
    });

    testWidgets('after „Bearbeiten“ the amount and time entered in the amount '
        'step stay', (tester) async {
      final handle = tester.ensureSemantics();
      final vm = await _pump(tester, seed: _seedThree);
      await _openSaved(tester);
      await _tapRow(tester, 'saved-food-Ayran');
      await tester.enterText(
        find.byKey(const ValueKey('nutrition-entry-amount')),
        '250',
      );
      tester
          .widget<GainerDateRow>(
            find.descendant(
              of: find.byKey(const ValueKey('nutrition-amount-time')),
              matching: find.byType(GainerDateRow),
            ),
          )
          .onChanged!(DateTime(2000, 1, 1, 9, 15));
      await tester.pumpAndSettle();

      final node = tester.getSemantics(
        find.byKey(const ValueKey('nutrition-amount-bookmark')),
      );
      node.owner!.performAction(
        node.id,
        SemanticsAction.customAction,
        CustomSemanticsAction.getIdentifier(
          const CustomSemanticsAction(label: 'Bearbeiten'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('saved-food-kcal')),
        '40',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sichern'));
      await tester.pumpAndSettle();

      expect(find.text('250'), findsOne);
      await tester.tap(find.byKey(const ValueKey('nutrition-amount-add')));
      await tester.pumpAndSettle();
      final entry = vm.snapshot!.day.entries.single;
      expect(entry.per100Grams.kilocalories, 40);
      expect(entry.amountGrams, 250);
      expect(entry.localTime, const NutritionTime(9, 15));
      handle.dispose();
    });

    testWidgets('after „Bearbeiten“ removes the portion, the pieces entered '
        'stay as grams', (tester) async {
      final handle = tester.ensureSemantics();
      final vm = await _pump(
        tester,
        seed: (repository) => repository.savedFoods.save(
          SavedFood(
            name: 'Ei',
            category: SavedFoodCategory.dairyEggs,
            per100Grams: const NutritionTotals(kilocalories: 150),
            portions: const [SavedFoodPortion(label: 'Stück', grams: 60)],
          ),
        ),
      );
      await _openSaved(tester);
      await _tapRow(tester, 'saved-food-Ei');
      await tester.enterText(
        find.byKey(const ValueKey('piece-count-field')),
        '2',
      );
      await tester.pumpAndSettle();

      final node = tester.getSemantics(
        find.byKey(const ValueKey('nutrition-amount-bookmark')),
      );
      node.owner!.performAction(
        node.id,
        SemanticsAction.customAction,
        CustomSemanticsAction.getIdentifier(
          const CustomSemanticsAction(label: 'Bearbeiten'),
        ),
      );
      await tester.pumpAndSettle();
      await _scrollTo(tester, find.text('Bezeichnung'));
      await tester.drag(find.text('Bezeichnung'), const Offset(-500, 0));
      await tester.pumpAndSettle();
      expect(find.text('Bezeichnung'), findsNothing);
      await tester.tap(find.text('Sichern'));
      await tester.pumpAndSettle();

      expect(vm.savedFoods.single.value.portions, isEmpty);
      expect(find.byKey(const ValueKey('piece-count-field')), findsNothing);
      expect(find.text('120'), findsOne);
      await tester.tap(find.byKey(const ValueKey('nutrition-amount-add')));
      await tester.pumpAndSettle();
      expect(vm.snapshot!.day.entries.single.amountGrams, 120);
      handle.dispose();
    });

    testWidgets('a late barcode hit starts the amount step fresh, and '
        '„Zurück“ leads to the page of the previous pick', (tester) async {
      final online = _PendingOnline();
      await _pump(
        tester,
        seed: _seedThree,
        online: online,
        capture: _Capture()..barcode = '4000000000031',
      );
      // Solange die Abfrage läuft, dreht eine Ladeanzeige; pumpAndSettle
      // käme nie zur Ruhe.
      Future<void> settle() async {
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      Future<void> tap(String key) async {
        await tester.tap(find.byKey(ValueKey(key)));
        await settle();
      }

      await _openSheet(tester);
      await _scrollTo(
        tester,
        find.byKey(const ValueKey('nutrition-mode-barcode')),
      );
      await tap('nutrition-mode-barcode');
      // Die Abfrage läuft noch; der Nutzer wählt inzwischen ein gespeichertes.
      await tap('nutrition-entry-options');
      await tap('nutrition-mode-saved');
      await tap('saved-food-Ayran');
      await tester.enterText(
        find.byKey(const ValueKey('nutrition-entry-amount')),
        '250',
      );
      await settle();

      online.result.complete(
        const NutritionFood(
          name: 'Hafermilch',
          brand: null,
          per100Grams: NutritionTotals(kilocalories: 46),
          source: NutritionSource(
            provider: 'Open Food Facts',
            basisGrams: 100,
            barcode: '4000000000031',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('nutrition-amount-food')))
            .data,
        'Hafermilch',
      );
      expect(
        tester
            .widget<EditableText>(
              find.descendant(
                of: find.byKey(const ValueKey('nutrition-entry-amount')),
                matching: find.byType(EditableText),
              ),
            )
            .controller
            .text,
        '100',
      );
      await tester.tap(find.byKey(const ValueKey('nutrition-entry-options')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('saved-food-Ayran')), findsOne);
      expect(find.byKey(const ValueKey('nutrition-amount-food')), findsNothing);
    });

    testWidgets('after „Bearbeiten“ „Zurück“ still leads to the list, and a '
        'scanned barcode stays on the entry', (tester) async {
      final handle = tester.ensureSemantics();
      const second = '4000000000024';
      final capture = _Capture()..barcode = second;
      final vm = await _pump(
        tester,
        capture: capture,
        seed: (repository) =>
            repository.savedFoods.save(_skyr(barcodes: [_skyrBarcode, second])),
      );
      Future<void> edit() async {
        final node = tester.getSemantics(
          find.byKey(const ValueKey('nutrition-amount-bookmark')),
        );
        node.owner!.performAction(
          node.id,
          SemanticsAction.customAction,
          CustomSemanticsAction.getIdentifier(
            const CustomSemanticsAction(label: 'Bearbeiten'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('saved-food-kcal')),
          '70',
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Sichern'));
        await tester.pumpAndSettle();
      }

      await _openSaved(tester);
      await _tapRow(tester, 'saved-food-Skyr natur');
      await edit();
      await tester.tap(find.byKey(const ValueKey('nutrition-entry-options')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('saved-food-Skyr natur')), findsOne);
      expect(find.byKey(const ValueKey('nutrition-amount-food')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('nutrition-entry-options')));
      await tester.pumpAndSettle();
      await _tapRow(tester, 'nutrition-mode-barcode');
      await edit();
      await tester.tap(find.byKey(const ValueKey('nutrition-amount-add')));
      await tester.pumpAndSettle();
      final entry = vm.snapshot!.day.entries.single;
      expect(entry.per100Grams.kilocalories, 70);
      expect(entry.source?.barcode, second);
      handle.dispose();
    });

    testWidgets('„Rückgängig“ after removing the bookmark names a rejection '
        'and stays available', (tester) async {
      final vm = await _pump(tester, localFoods: _Catalog());
      await _searchFor(tester, 'Apfel');
      await tester.tap(find.text('Apfel, roh'));
      await tester.pumpAndSettle();
      final bookmark = find.byKey(const ValueKey('nutrition-amount-bookmark'));
      await tester.tap(bookmark);
      await tester.pumpAndSettle();
      await tester.tap(bookmark);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final undo = find.text('Rückgängig');
      expect(undo, findsOneWidget);

      // Ein anderer Vorgang speichert noch.
      vm.isSaving = true;
      await tester.tap(undo);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(vm.savedFoods, isEmpty);
      expect(undo.hitTestable(), findsOneWidget);
      expect(find.text(NutritionViewModel.rejectedMessage), findsOneWidget);
    });
  });

  group('Barcode', () {
    for (final online in [false, true]) {
      testWidgets('a saved barcode opens the amount step without the network '
          '(online: $online)', (tester) async {
        final network = _FailingOnline();
        final capture = _Capture()..barcode = _skyrBarcode;
        await _pump(
          tester,
          online: online ? network : null,
          capture: capture,
          seed: (repository) =>
              repository.savedFoods.save(_skyr(barcodes: [_skyrBarcode])),
        );
        await _openSheet(tester);

        await _tapRow(tester, 'nutrition-mode-barcode');

        expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('nutrition-amount-food')))
              .data,
          'Skyr natur',
        );
        expect(network.calls, 0);
      });
    }

    testWidgets('a connection lost during the session counts as offline', (
      tester,
    ) async {
      final capture = _Capture()..barcode = _newBarcode;
      await _pump(tester, online: _NoConnectionOnline(), capture: capture);
      await _openSheet(tester);
      await _tapRow(tester, 'nutrition-mode-barcode');

      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey('nutrition-barcode-missed')),
            )
            .data,
        'Offline nicht gefunden',
      );
      expect(find.byKey(const ValueKey('nutrition-barcode-create')), findsOne);
      expect(find.byKey(const ValueKey('nutrition-barcode-retry')), findsOne);
    });

    testWidgets('offline not found: create with the barcode, log it, and '
        'the next scan finds it', (tester) async {
      final capture = _Capture()..barcode = _newBarcode;
      final vm = await _pump(tester, capture: capture);
      await _openSheet(tester);
      await _tapRow(tester, 'nutrition-mode-barcode');

      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey('nutrition-barcode-missed')),
            )
            .data,
        'Offline nicht gefunden',
      );
      expect(find.text('Barcode $_newBarcode'), findsOneWidget);
      expect(find.byKey(const ValueKey('nutrition-barcode-retry')), findsOne);
      expect(find.byKey(const ValueKey('nutrition-barcode-manual')), findsOne);

      await tester.tap(find.byKey(const ValueKey('nutrition-barcode-create')));
      await tester.pumpAndSettle();
      expect(find.text('Eigenes Lebensmittel'), findsWidgets);
      expect(_fieldText(tester, 'saved-food-barcode-0'), _newBarcode);

      await tester.enterText(
        find.byKey(const ValueKey('saved-food-name')),
        'Hafer-Riegel',
      );
      await tester.enterText(
        find.byKey(const ValueKey('saved-food-kcal')),
        '400',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sichern'));
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('nutrition-amount-food')))
            .data,
        'Hafer-Riegel',
      );
      await tester.tap(find.byKey(const ValueKey('nutrition-amount-add')));
      await tester.pumpAndSettle();

      final entry = vm.snapshot!.day.entries.single;
      expect(entry.productName, 'Hafer-Riegel');
      expect(entry.source?.provider, 'Eigenes Lebensmittel');
      expect(entry.source?.barcode, _newBarcode);

      await _openSheet(tester);
      await _tapRow(tester, 'nutrition-mode-barcode');
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('nutrition-amount-food')))
            .data,
        'Hafer-Riegel',
      );
    });
  });

  group('Formular', () {
    testWidgets('„Sichern“ stays off until valid; a field shows its error '
        'after leaving it', (tester) async {
      final vm = await _pump(tester);
      await _openLibraryForm(tester);

      expect(_saveButton(tester).onPressed, isNull);
      await tester.enterText(
        find.byKey(const ValueKey('saved-food-kcal')),
        '1200',
      );
      await tester.pumpAndSettle();
      expect(find.text('Höchstens 950 kcal je 100 g.'), findsNothing);

      // Fokus wechseln: Jetzt gilt das Feld als berührt.
      await tester.tap(find.byKey(const ValueKey('saved-food-name')));
      await tester.pumpAndSettle();
      expect(find.text('Höchstens 950 kcal je 100 g.'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('saved-food-name')),
        'Müsli',
      );
      await tester.enterText(
        find.byKey(const ValueKey('saved-food-kcal')),
        '380',
      );
      await tester.pumpAndSettle();
      expect(_saveButton(tester).onPressed, isNotNull);

      await tester.tap(find.text('Sichern'));
      await tester.pumpAndSettle();
      expect(vm.savedFoods.single.value.name, 'Müsli');
      expect(vm.savedFoods.single.value.origin, SavedFoodOrigin.own);
    });

    testWidgets('„Barcode scannen“ fills the barcode, also offline, and '
        'does not add it twice', (tester) async {
      final capture = _Capture()..barcode = _newBarcode;
      await _pump(tester, capture: capture);
      await _openLibraryForm(tester);

      await _tapRow(tester, 'saved-food-barcode-scan');
      expect(_fieldText(tester, 'saved-food-barcode-0'), _newBarcode);

      await _tapRow(tester, 'saved-food-barcode-scan');
      expect(find.byKey(const ValueKey('saved-food-barcode-1')), findsNothing);

      capture.barcode = _skyrBarcode;
      await _tapRow(tester, 'saved-food-barcode-scan');
      expect(_fieldText(tester, 'saved-food-barcode-1'), _skyrBarcode);
    });

    testWidgets('a failed „Barcode scannen“ shows its reason in the form and '
        'not in the sheet after „Abbrechen“', (tester) async {
      final capture = _Capture()..barcode = _newBarcode;
      await _pump(tester, capture: capture);
      await _openSheet(tester);
      await _tapRow(tester, 'nutrition-mode-barcode');
      await tester.tap(find.byKey(const ValueKey('nutrition-barcode-create')));
      await tester.pumpAndSettle();

      capture.failure = PlatformException(code: 'camera_permission_denied');
      await _tapRow(tester, 'saved-food-barcode-scan');
      final reason = find.textContaining('Gainer darf die Kamera nicht nutzen');
      expect(reason, findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('saved-food-cancel')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey('nutrition-barcode-missed')),
            )
            .data,
        'Offline nicht gefunden',
      );
      expect(reason, findsNothing);
      expect(find.byType(GainerErrorText), findsNothing);
    });

    testWidgets('a taken barcode names the other food and shows it', (
      tester,
    ) async {
      final vm = await _pump(
        tester,
        seed: (repository) =>
            repository.savedFoods.save(_skyr(barcodes: [_skyrBarcode])),
      );
      await _openLibraryForm(tester);
      await tester.enterText(
        find.byKey(const ValueKey('saved-food-name')),
        'Skyr Vanille',
      );
      await tester.enterText(
        find.byKey(const ValueKey('saved-food-kcal')),
        '80',
      );
      await tester.tap(find.byKey(const ValueKey('saved-food-barcode-add')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('saved-food-barcode-0')),
        _skyrBarcode,
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Sichern'));
      await tester.pumpAndSettle();

      expect(
        find.text('Dieser Barcode gehört schon zu „Skyr natur“'),
        findsOneWidget,
      );
      expect(vm.savedFoods, hasLength(1));
      await tester.tap(find.byKey(const ValueKey('saved-food-barcode-show')));
      await tester.pumpAndSettle();
      expect(find.text('Lebensmittel bearbeiten'), findsOneWidget);
      expect(_fieldText(tester, 'saved-food-name'), 'Skyr natur');
    });

    testWidgets('cancel asks only after a change', (tester) async {
      await _pump(tester);
      await _openLibraryForm(tester);

      await tester.tap(find.byKey(const ValueKey('saved-food-cancel')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('saved-food-name')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('library-food-new')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('saved-food-name')),
        'Quark',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('saved-food-cancel')));
      await tester.pumpAndSettle();
      expect(find.text('Verwerfen'), findsOneWidget);
      await tester.tap(find.text('Verwerfen'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('saved-food-name')), findsNothing);
    });

    testWidgets('category sheet, portions and the decimal keyboard', (
      tester,
    ) async {
      final vm = await _pump(tester);
      await _openLibraryForm(tester);
      final kcal = tester.widget<EditableText>(
        find.descendant(
          of: find.byKey(const ValueKey('saved-food-kcal')),
          matching: find.byType(EditableText),
        ),
      );
      expect(
        kcal.keyboardType,
        const TextInputType.numberWithOptions(decimal: true),
      );

      await tester.enterText(
        find.byKey(const ValueKey('saved-food-name')),
        'Cola',
      );
      await tester.enterText(
        find.byKey(const ValueKey('saved-food-kcal')),
        '42',
      );
      await tester.tap(find.byKey(const ValueKey('saved-food-category')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Getränke'));
      await tester.pumpAndSettle();
      await _scrollTo(
        tester,
        find.byKey(const ValueKey('saved-food-portion-add')),
      );
      await tester.tap(find.byKey(const ValueKey('saved-food-portion-add')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('saved-food-portion-0-label')),
        'Flasche',
      );
      await tester.enterText(
        find.byKey(const ValueKey('saved-food-portion-0-grams')),
        '500',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sichern'));
      await tester.pumpAndSettle();

      final saved = vm.savedFoods.single.value;
      expect(saved.category, SavedFoodCategory.drinks);
      expect(saved.portions, const [
        SavedFoodPortion(label: 'Flasche', grams: 500),
      ]);
    });

    testWidgets('a catalog food names its source above the fields', (
      tester,
    ) async {
      await _pump(
        tester,
        seed: (repository) => repository.savedFoods.save(_apple),
      );
      await _openLibrary(tester);
      await tester.tap(find.byKey(const ValueKey('library-food-saved')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('saved-food-Apfel')));
      await tester.pumpAndSettle();

      final source = find.byKey(const ValueKey('saved-food-source'));
      expect(
        tester.widget<Text>(source).data,
        'Quelle: Bundeslebensmittelschlüssel (BLS 4.0)',
      );
      expect(
        tester.getTopLeft(source).dy,
        lessThan(
          tester.getTopLeft(find.byKey(const ValueKey('saved-food-name'))).dy,
        ),
      );
      await tester.enterText(
        find.byKey(const ValueKey('saved-food-kcal')),
        '55',
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(source).data,
        'Quelle: Bundeslebensmittelschlüssel (BLS 4.0) (von dir geändert)',
      );
    });

    testWidgets('a changed BLS food names its source with „von dir geändert“ '
        'after the name in the amount step', (tester) async {
      await _pump(
        tester,
        seed: (repository) =>
            repository.savedFoods.save(_apple.withValuesEditedByUser(true)),
      );
      await _openSaved(tester);
      await _tapRow(tester, 'saved-food-Apfel');

      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('nutrition-amount-source')))
            .data,
        'Gespeichert · Bundeslebensmittelschlüssel (BLS 4.0) (von dir geändert)',
      );
    });

    testWidgets('offline the label scan is off and says why', (tester) async {
      await _pump(tester);
      await _openLibraryForm(tester);

      final scan = tester.widget<GainerListRow>(
        find.byKey(const ValueKey('saved-food-label-scan')),
      );
      expect(scan.onTap, isNull);
      expect(find.text('Etikett scannen braucht eine Verbindung.'), findsOne);
    });

    testWidgets('the label scan fills the values per 100 g', (tester) async {
      await _pump(tester, online: _LabelOnline(), capture: _Capture());
      await _openLibraryForm(tester);

      await tester.tap(find.byKey(const ValueKey('saved-food-label-scan')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fotomediathek'));
      await tester.pumpAndSettle();

      expect(_fieldText(tester, 'saved-food-kcal'), '400');
      expect(_fieldText(tester, 'saved-food-protein'), '12,5');
    });
  });

  group('Bibliothek', () {
    testWidgets('„Lebensmittel“ comes first with counts; the list edits on '
        'tap', (tester) async {
      final vm = await _pump(tester, seed: _seedThree);
      await _openLibrary(tester);

      expect(find.text('Bibliothek'), findsWidgets);
      final saved = find.byKey(const ValueKey('library-food-saved'));
      expect(find.descendant(of: saved, matching: find.text('3')), findsOne);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('library-food-archived')),
          matching: find.text('0'),
        ),
        findsOne,
      );
      expect(
        tester.getTopLeft(saved).dy,
        lessThan(tester.getTopLeft(find.text('Gerichte')).dy),
      );

      await tester.tap(saved);
      await tester.pumpAndSettle();
      // Ohne Mahlzeit kein „+“ je Zeile.
      expect(
        find.byKey(const ValueKey('saved-food-add-Skyr natur')),
        findsNothing,
      );
      await tester.tap(find.byKey(const ValueKey('saved-food-Skyr natur')));
      await tester.pumpAndSettle();
      expect(find.text('Lebensmittel bearbeiten'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('saved-food-name')),
        'Skyr Natur 0,2 %',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sichern'));
      await tester.pumpAndSettle();

      expect(
        vm.savedFoods.map((food) => food.value.name),
        contains('Skyr Natur 0,2 %'),
      );
      expect(
        find.byKey(const ValueKey('saved-food-Skyr Natur 0,2 %')),
        findsOne,
      );
    });

    testWidgets('archived foods come back by swiping; a taken barcode keeps '
        'them archived', (tester) async {
      final vm = await _pump(
        tester,
        seed: (repository) async {
          final old = await repository.savedFoods.save(
            SavedFood(
              name: 'Skyr alt',
              per100Grams: const NutritionTotals(kilocalories: 60),
              barcodes: [_skyrBarcode],
            ),
          );
          await repository.savedFoods.archive(old);
          await repository.savedFoods.save(_skyr(barcodes: [_skyrBarcode]));
          final salt = await repository.savedFoods.save(_salt);
          await repository.savedFoods.archive(salt);
        },
      );
      await _openLibrary(tester);
      await tester.tap(find.byKey(const ValueKey('library-food-archived')));
      await tester.pumpAndSettle();

      await tester.drag(
        find.byKey(const ValueKey('archived-food-Brühe')),
        const Offset(-500, 0),
      );
      // Wegwisch-Animation, dann Wiederherstellen und Bestätigung.
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(find.text('„Brühe“ wiederhergestellt'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('archived-food-Brühe')), findsNothing);
      expect(vm.savedFoods.map((food) => food.value.name), contains('Brühe'));

      await tester.drag(
        find.byKey(const ValueKey('archived-food-Skyr alt')),
        const Offset(-500, 0),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Dieser Barcode gehört schon zu „Skyr natur“'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('archived-food-Skyr alt')), findsOne);

      // Tipp öffnet das Kontext-Sheet mit „Wiederherstellen“.
      await tester.tap(find.byKey(const ValueKey('archived-food-Skyr alt')));
      await tester.pumpAndSettle();
      expect(find.text('Wiederherstellen'), findsOneWidget);
    });

    testWidgets('a dish component can come from the saved foods', (
      tester,
    ) async {
      final vm = await _pump(tester, seed: _seedThree);
      await _openLibrary(tester);
      await _scrollTo(tester, find.text('Neues Gericht anlegen'));
      await tester.tap(find.text('Neues Gericht anlegen'));
      await tester.pumpAndSettle();
      await _scrollTo(tester, find.byKey(const ValueKey('meal-component-add')));
      await tester.tap(find.byKey(const ValueKey('meal-component-add')));
      await tester.pumpAndSettle();

      await _tapRow(tester, 'nutrition-mode-saved');
      // Für Gerichte ohne Mahlzeit kein „+“.
      expect(
        find.byKey(const ValueKey('saved-food-add-Skyr natur')),
        findsNothing,
      );
      await tester.tap(find.byKey(const ValueKey('saved-food-Skyr natur')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('nutrition-amount-add')));
      await tester.pumpAndSettle();

      expect(find.text('Skyr natur'), findsOneWidget);
      expect(find.byKey(const ValueKey('nutrition-entry-close')), findsNothing);

      // Der Bestandteil ist eine Kopie: Spätere Änderungen am gespeicherten
      // Lebensmittel lassen das Gericht unverändert.
      await tester.enterText(
        find.byKey(const ValueKey('nutrition-recipe-name')),
        'Snackteller',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sichern'));
      await tester.pumpAndSettle();
      final skyr = vm.savedFoods.singleWhere(
        (food) => food.value.name == 'Skyr natur',
      );
      await vm.saveSavedFood(
        SavedFood(
          name: 'Skyr Vanille',
          category: SavedFoodCategory.dairyEggs,
          per100Grams: const NutritionTotals(kilocalories: 90),
        ),
        id: skyr.id,
      );
      final component = vm.snapshot!.meals.single.value.components.single;
      expect(component.name, 'Skyr natur');
      expect(component.per100Grams.kilocalories, 63);
    });
  });

  group('Große Schrift', () {
    for (final scale in [1.3, 1.5, 2.0]) {
      testWidgets('list and amount step at 320 pt and $scale', (tester) async {
        await _pump(
          tester,
          seed: _seedThree,
          scale: scale,
          size: const Size(320, 568),
        );
        await _tapRow(tester, 'meal-add-snacks');
        await _tapRow(tester, 'nutrition-mode-saved');

        final add = find.byKey(const ValueKey('saved-food-add-Skyr natur'));
        await _scrollTo(tester, add);
        expect(tester.getSize(add).width, greaterThanOrEqualTo(44));
        expect(tester.getSize(add).height, greaterThanOrEqualTo(44));
        expect(tester.takeException(), isNull);

        await _tapRow(tester, 'saved-food-Skyr natur');
        final bookmark = find.byKey(
          const ValueKey('nutrition-amount-bookmark'),
        );
        expect(tester.getSize(bookmark).height, greaterThanOrEqualTo(44));
        expect(tester.takeException(), isNull);

        await tester.tap(bookmark);
        await tester.pumpAndSettle();
        await tester.tap(bookmark);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });

      testWidgets('the form at 320 pt and $scale', (tester) async {
        await _pump(tester, scale: scale, size: const Size(320, 568));
        await _openLibraryForm(tester);
        await tester.enterText(
          find.byKey(const ValueKey('saved-food-kcal')),
          '1200',
        );
        await tester.tap(find.byKey(const ValueKey('saved-food-name')));
        await tester.pumpAndSettle();
        expect(find.text('Höchstens 950 kcal je 100 g.'), findsOneWidget);
        await _scrollTo(
          tester,
          find.byKey(const ValueKey('saved-food-barcode-add')),
        );
        expect(tester.takeException(), isNull);
      });
    }
  });
}

/// Die Listen bauen nur sichtbare Zeilen: erst in der vordersten
/// senkrechten Liste zur Zeile scrollen und sie mittig ausrichten.
Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    100,
    scrollable: find
        .byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.down,
        )
        .last,
  );
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pumpAndSettle();
  expect(finder, findsOneWidget);
}

Future<void> _tapRow(WidgetTester tester, String key) async {
  final row = find.byKey(ValueKey(key));
  await _scrollTo(tester, row);
  await tester.tap(row);
  await tester.pumpAndSettle();
}

Future<void> _openSheet(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
  await tester.pumpAndSettle();
}

Future<void> _openSaved(WidgetTester tester) async {
  await _openSheet(tester);
  await _tapRow(tester, 'nutrition-mode-saved');
}

Future<void> _searchFor(WidgetTester tester, String query) async {
  await _openSheet(tester);
  await tester.tap(find.byKey(const ValueKey('nutrition-mode-search')));
  await tester.pumpAndSettle();
  await tester.enterText(
    find.byKey(const ValueKey('nutrition-entry-search')),
    query,
  );
  await tester.pump(const Duration(milliseconds: 200));
  await tester.pumpAndSettle();
}

Future<void> _openLibrary(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('nutrition-more-menu')));
  await tester.pumpAndSettle();
  final action = find.text('Bibliothek');
  await _scrollTo(tester, action);
  await tester.tap(action);
  await tester.pumpAndSettle();
}

Future<void> _openLibraryForm(WidgetTester tester) async {
  await _openLibrary(tester);
  await tester.tap(find.byKey(const ValueKey('library-food-new')));
  await tester.pumpAndSettle();
}

GainerPillButton _saveButton(WidgetTester tester) =>
    tester.widget<GainerPillButton>(
      find.ancestor(
        of: find.text('Sichern'),
        matching: find.byType(GainerPillButton),
      ),
    );

String _fieldText(WidgetTester tester, String key) => tester
    .widget<EditableText>(
      find.descendant(
        of: find.byKey(ValueKey(key)),
        matching: find.byType(EditableText),
      ),
    )
    .controller
    .text;

Future<NutritionViewModel> _pump(
  WidgetTester tester, {
  Future<void> Function(NutritionRepository repository)? seed,
  NutritionOnlineProvider? online,
  CapturePlatform? capture,
  LocalFoodCatalog? localFoods,
  double scale = 1,
  Size size = const Size(390, 1400),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final database = LocalDatabase(NativeDatabase.memory());
  addTearDown(database.close);
  var nextId = 700;
  final repository = NutritionRepository(
    store: LocalSyncStore(database: database, accountId: _accountId),
    online: online,
    capture: capture,
    localFoods: localFoods,
    ids: () =>
        '00000000-0000-4000-8000-${(nextId++).toString().padLeft(12, '0')}',
    clock: () => DateTime.utc(2026, 10, 12, 10),
  );
  await seed?.call(repository);
  final viewModel = NutritionViewModel(
    repository: repository,
    localDate: _today,
  );
  addTearDown(viewModel.dispose);
  await tester.pumpWidget(
    CupertinoApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: NutritionScreen(viewModel: viewModel),
    ),
  );
  await viewModel.load();
  await tester.pumpAndSettle();
  return viewModel;
}

class _Catalog implements LocalFoodCatalog {
  _Catalog({this.kcal = 52});

  final double kcal;

  @override
  String get provider => 'BLS 4.0';

  @override
  Future<FoodSearchResult> search(String query) async => FoodSearchResult([
    LocalFood(
      code: 'F110100',
      name: 'Apfel, roh',
      per100Grams: NutritionTotals(kilocalories: kcal),
    ),
    const LocalFood(
      code: 'F110200',
      name: 'Apfelmus',
      per100Grams: NutritionTotals(kilocalories: 70),
    ),
  ]);
}

class _Capture implements CapturePlatform {
  String? barcode;

  /// Gesetzt: der nächste Barcode-Scan scheitert damit.
  PlatformException? failure;

  @override
  Future<String?> scanBarcode() async {
    if (failure case final error?) throw error;
    return barcode;
  }

  @override
  Future<CapturedImage?> capturePhoto() => chooseImage();

  @override
  Future<CapturedImage?> chooseImage() async => CapturedImage(
    bytes: Uint8List.fromList([1, 2, 3]),
    mimeType: 'image/jpeg',
  );
}

/// Jeder Aufruf ins Netz ist ein Fehler.
class _FailingOnline implements NutritionOnlineProvider {
  int calls = 0;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    calls++;
    throw StateError('Kein Netzaufruf erwartet: ${invocation.memberName}');
  }
}

/// Online gestartet, aber die Verbindung ist weg: jeder Barcode-Abruf
/// scheitert mit `network_error`.
class _NoConnectionOnline implements NutritionOnlineProvider {
  @override
  Future<NutritionFood?> lookupBarcode(String barcode) async =>
      throw const NutritionOnlineException(
        'Barcode-Abfrage',
        null,
        'network_error',
        'Keine Verbindung.',
      );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

/// Hält den Barcode-Abruf offen, bis der Test [result] abschließt.
class _PendingOnline implements NutritionOnlineProvider {
  final result = Completer<NutritionFood?>();

  @override
  Future<NutritionFood?> lookupBarcode(String barcode) => result.future;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

class _LabelOnline implements NutritionOnlineProvider {
  @override
  Future<NutritionLabelScanDraft> scanLabel({
    required Uint8List image,
    required String mimeType,
  }) async => NutritionLabelScanDraft(
    basis: 'Per100Grams',
    servingMassGrams: null,
    kilocalories: _read(400),
    proteinGrams: _read(12.5),
    carbohydrateGrams: _missing,
    fatGrams: _missing,
    canConfirm: true,
    provider: 'OpenAI',
    providerModelVersion: 'model',
    parserVersion: 'nutrition-label-v1',
    scannedAtUtc: DateTime.utc(2026, 10, 12, 10),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

NutritionLabelFieldDraft _read(double value) => NutritionLabelFieldDraft(
  originalValue: value,
  per100Grams: value,
  status: 'Read',
  evidence: '$value',
);

const _missing = NutritionLabelFieldDraft(
  originalValue: null,
  per100Grams: null,
  status: 'Missing',
  evidence: null,
);
