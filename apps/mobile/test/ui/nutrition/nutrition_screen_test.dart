import 'dart:async';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/nutrition/api_nutrition_online_provider.dart';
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

import '../core/kennung_finder.dart';

const accountId = '00000000-0000-4000-8000-000000000004';

void main() {
  test(
    'failed day selection keeps the previous matching snapshot and can retry',
    () async {
      final database = LocalDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = _ControlledNutritionRepository(
        store: LocalSyncStore(database: database, accountId: accountId),
      );
      final viewModel = NutritionViewModel(
        repository: repository,
        localDate: '2026-10-12',
      );
      await viewModel.load();
      final oldSnapshot = viewModel.snapshot;
      final pending = Completer<NutritionSnapshot>();
      repository.pendingReads['2026-10-13'] = pending;

      final selecting = viewModel.selectDate('2026-10-13');
      pending.completeError(StateError('temporary read failure'));
      await selecting;

      expect(viewModel.snapshot, same(oldSnapshot));
      expect(viewModel.localDate, '2026-10-12');
      expect(viewModel.snapshot!.day.localDate, viewModel.localDate);
      expect(viewModel.errorOperation, NutritionErrorOperation.day);
      expect(viewModel.errorMessage, contains('temporary read failure'));

      repository.pendingReads.remove('2026-10-13');
      await viewModel.load();
      expect(viewModel.localDate, '2026-10-13');
      expect(viewModel.snapshot!.day.localDate, '2026-10-13');
      expect(viewModel.errorMessage, isNull);
      viewModel.dispose();
    },
  );

  test('overlapping day reads only publish the latest selected date', () async {
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = _ControlledNutritionRepository(
      store: LocalSyncStore(database: database, accountId: accountId),
    );
    final viewModel = NutritionViewModel(
      repository: repository,
      localDate: '2026-10-12',
    );
    await viewModel.load();
    final earlier = Completer<NutritionSnapshot>();
    final latest = Completer<NutritionSnapshot>();
    repository.pendingReads['2026-10-13'] = earlier;
    repository.pendingReads['2026-10-14'] = latest;

    final firstSelection = viewModel.selectDate('2026-10-13');
    final secondSelection = viewModel.selectDate('2026-10-14');
    latest.complete(_snapshotFor('2026-10-14'));
    await secondSelection;
    earlier.complete(_snapshotFor('2026-10-13'));
    await firstSelection;

    expect(viewModel.localDate, '2026-10-14');
    expect(viewModel.snapshot!.day.localDate, '2026-10-14');
    expect(viewModel.isLoading, isFalse);
    viewModel.dispose();
  });

  testWidgets('failed diary removal remains visible on the day overview', (
    tester,
  ) async {
    _usePhoneViewport(tester);
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = _ControlledNutritionRepository(
      store: LocalSyncStore(database: database, accountId: accountId),
    )..failRemoval = true;
    const entryId = '00000000-0000-4000-8000-000000000099';
    await repository.saveEntry(
      '2026-10-12',
      NutritionEntry(
        entryId: entryId,
        meal: NutritionMeal.breakfast,
        position: 0,
        productName: 'Joghurt',
        brand: null,
        amountGrams: 100,
        per100Grams: const NutritionTotals(kilocalories: 60),
        source: null,
      ),
    );
    final viewModel = NutritionViewModel(
      repository: repository,
      localDate: '2026-10-12',
    );
    await tester.pumpWidget(
      CupertinoApp(home: NutritionScreen(viewModel: viewModel)),
    );
    await tester.pumpAndSettle();
    await tester.drag(
      find.byKey(ValueKey('nutrition-entry-$entryId')),
      const Offset(-500, 0),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Löschen').last);
    await tester.pumpAndSettle();

    expect(viewModel.errorOperation, NutritionErrorOperation.diary);
    expect(
      find.text(viewModel.errorMessage!),
      findsOneWidget,
      reason:
          '${viewModel.errorMessage} / ${tester.widgetList<Text>(find.byType(Text)).map((text) => text.data).whereType<String>().join(' | ')}',
    );
    expect(viewModel.snapshot!.day.entries.single.entryId, entryId);
    viewModel.dispose();
  });

  testWidgets(
    'failed entry save stays in editor and remains visible after cancel',
    (tester) async {
      _usePhoneViewport(tester);
      final database = LocalDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = _ControlledNutritionRepository(
        store: LocalSyncStore(database: database, accountId: accountId),
      );
      const entryId = '00000000-0000-4000-8000-000000000098';
      await repository.saveEntry(
        '2026-10-12',
        NutritionEntry(
          entryId: entryId,
          meal: NutritionMeal.breakfast,
          position: 0,
          productName: 'Joghurt',
          brand: null,
          amountGrams: 100,
          per100Grams: const NutritionTotals(kilocalories: 60),
          source: null,
        ),
      );
      repository.failSave = true;
      final viewModel = NutritionViewModel(
        repository: repository,
        localDate: '2026-10-12',
      );
      await tester.pumpWidget(
        CupertinoApp(home: NutritionScreen(viewModel: viewModel)),
      );
      await tester.pumpAndSettle();
      final row = find.byKey(ValueKey('nutrition-entry-$entryId'));
      await tester.ensureVisible(row);
      await tester.tap(row);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sichern'));
      await tester.pumpAndSettle();

      expect(find.text('Eintrag bearbeiten'), findsOneWidget);
      expect(
        find.text(viewModel.errorMessage!),
        findsOneWidget,
        reason:
            '${viewModel.errorMessage} / ${tester.widgetList<Text>(find.byType(Text)).map((text) => text.data).whereType<String>().join(' | ')}',
      );
      expect(viewModel.snapshot!.day.entries.single.productName, 'Joghurt');
      expect(viewModel.errorOperation, NutritionErrorOperation.diary);
      await tester.tap(find.byKey(const ValueKey('nutrition-edit-close')));
      await tester.pumpAndSettle();
      expect(viewModel.errorMessage, isNotNull);
      expect(viewModel.errorOperation, NutritionErrorOperation.diary);
      expect(
        find.text(viewModel.errorMessage!),
        findsOneWidget,
        reason:
            '${viewModel.errorMessage} / ${tester.widgetList<Text>(find.byType(Text)).map((text) => text.data).whereType<String>().join(' | ')}',
      );
      viewModel.dispose();
    },
  );

  testWidgets('manual diary entry is persisted as one local sync mutation', (
    tester,
  ) async {
    _usePhoneViewport(tester);
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final store = LocalSyncStore(database: database, accountId: accountId);
    final repository = NutritionRepository(
      store: store,
      ids: () => '00000000-0000-4000-8000-000000000005',
      clock: () => DateTime.utc(2026, 10, 12, 10),
    );
    final viewModel = NutritionViewModel(
      repository: repository,
      localDate: '2026-10-12',
    );
    await tester.pumpWidget(
      CupertinoApp(home: NutritionScreen(viewModel: viewModel)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mittag'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('nutrition-mode-manual'), skipOffstage: false),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nutrition-mode-manual')));
    await tester.pumpAndSettle();
    final name = find.byKey(const ValueKey('nutrition-entry-name'));
    final amount = find.byKey(const ValueKey('nutrition-entry-amount'));
    final kcal = find.byKey(const ValueKey('nutrition-entry-kcal'));
    await tester.ensureVisible(name);
    await tester.enterText(name, 'Haferflocken');
    await tester.ensureVisible(amount);
    await tester.enterText(amount, '60');
    await tester.ensureVisible(kcal);
    await tester.enterText(kcal, '370');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    // Bis ganz nach unten scrollen; das Formular ist mit Salz länger.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('nutrition-entry-save')).hitTestable(),
      240,
      scrollable: _sheetScrollable(),
    );
    await tester.tap(find.byKey(const ValueKey('nutrition-entry-save')));
    await tester.pumpAndSettle();

    expect(viewModel.snapshot!.day.entries.single.productName, 'Haferflocken');
    expect(viewModel.snapshot!.day.entries.single.meal.name, 'lunch');
    expect(
      await store.readOutbox(aggregateType: 'nutrition-day'),
      hasLength(1),
    );
    expect(viewModel.statusMessage, '„Haferflocken“ hinzugefügt.');
  });

  for (final multiple in [false, true]) {
    testWidgets('manual entry clears every nutrient field after saving '
        '(${multiple ? 'several' : 'single'})', (tester) async {
      final harness = await _pumpDiary(tester, []);
      Finder field(String label) => find.descendant(
        of: find.ancestor(
          of: find.text(label),
          matching: find.byType(GainerTextFieldRow),
        ),
        matching: find.byType(CupertinoTextField),
      );
      Future<void> openManual() async {
        if (multiple) {
          await tester.longPress(find.byKey(const ValueKey('meal-add-lunch')));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Mehrere hinzufügen'));
        } else {
          await tester.tap(find.byKey(const ValueKey('meal-add-lunch')));
        }
        await tester.pumpAndSettle();
      }

      Future<void> reach(Finder finder) => tester.scrollUntilVisible(
        finder.hitTestable(),
        120,
        scrollable: _sheetScrollable(),
      );

      Future<void> expectBlankForm() async {
        for (final label in [
          'Kalorien',
          'Protein',
          'Kohlenhydrate',
          'Ballaststoffe',
          'Fett',
          'Salz',
          'Koffein',
        ]) {
          await reach(field(label));
          expect(
            tester.widget<CupertinoTextField>(field(label)).controller!.text,
            isEmpty,
            reason: label,
          );
        }
      }

      await openManual();
      await tester.tap(find.byKey(const ValueKey('nutrition-mode-manual')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('nutrition-entry-name')),
        'Haferflocken',
      );
      for (final (label, value) in [
        ('Kalorien', '370'),
        ('Protein', '13'),
        ('Kohlenhydrate', '60'),
        ('Ballaststoffe', '10'),
        ('Fett', '7'),
        ('Salz', '1'),
        ('Koffein', '80'),
      ]) {
        await reach(field(label));
        await tester.enterText(field(label), value);
      }
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      await reach(find.byKey(const ValueKey('nutrition-entry-save')));
      await tester.tap(find.byKey(const ValueKey('nutrition-entry-save')));
      await tester.pumpAndSettle();
      expect(harness.viewModel.snapshot!.day.entries, hasLength(1));
      expect(
        harness
            .viewModel
            .snapshot!
            .day
            .entries
            .single
            .per100Grams
            .caffeineMilligrams,
        80,
      );

      if (multiple) {
        // Das Sheet bleibt offen, ohne Schließen sind die Felder schon leer.
        // „Fertig“ steht auf der Liste; hier hat das Formular seine eigene
        // Hauptaktion.
        expect(
          find.byKey(const ValueKey('nutrition-entry-save')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('nutrition-entry-done')),
          findsNothing,
        );
      } else {
        await openManual();
        await tester.tap(find.byKey(const ValueKey('nutrition-mode-manual')));
        await tester.pumpAndSettle();
      }
      await expectBlankForm();
    });
  }

  testWidgets('nutrition overview keeps forms behind contextual routes', (
    tester,
  ) async {
    _usePhoneViewport(tester);
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final store = LocalSyncStore(database: database, accountId: accountId);
    final repository = NutritionRepository(
      store: store,
      clock: () => DateTime.utc(2026, 10, 12, 10),
    );
    final viewModel = NutritionViewModel(
      repository: repository,
      localDate: '2026-10-12',
    );
    await tester.pumpWidget(
      CupertinoApp(home: NutritionScreen(viewModel: viewModel)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Heute'), findsOneWidget);
    expect(find.text('Montag, 12. Oktober'), findsNothing);
    expect(find.byKey(const ValueKey('nutrition-add-food')), findsOneWidget);
    expect(find.text('Gerichte und Vorlagen verwalten'), findsNothing);
    expect(find.text('Noch nichts eingetragen'), findsNothing);
    // „+“ je Mahlzeit im Kopf (R5 E #6); die Zeile „Hinzufügen“ entfällt.
    expect(find.textContaining('Hinzufügen'), findsNothing);
    for (final meal in NutritionMeal.values) {
      expect(find.byKey(ValueKey('meal-add-${meal.name}')), findsOneWidget);
    }
    expect(find.byType(CupertinoTextField), findsNothing);
    expect(find.byKey(const ValueKey('meal-add-breakfast')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('meal-add-breakfast')));
    await tester.pumpAndSettle();
    expect(viewModel.selectedMeal, NutritionMeal.breakfast);
    // Die Startseite hat keine Formularfelder; das Suchfeld öffnet nur die
    // Suche.
    expect(find.byKey(const ValueKey('nutrition-entry-name')), findsNothing);
    expect(find.byKey(const ValueKey('nutrition-entry-search')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('nutrition-mode-manual')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('nutrition-entry-name')), findsOneWidget);
    expect(find.byKey(const ValueKey('nutrition-entry-kcal')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('nutrition-entry-options')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nutrition-entry-close')));
    await tester.pumpAndSettle();
    expect(viewModel.snapshot!.day.entries, isEmpty);
    expect(await store.readOutbox(aggregateType: 'nutrition-day'), isEmpty);
    expect(find.byKey(const ValueKey('nutrition-entry-name')), findsNothing);
  });

  testWidgets('opening the diary is local and action errors stay contextual', (
    tester,
  ) async {
    _usePhoneViewport(tester);
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final store = LocalSyncStore(database: database, accountId: accountId);
    final online = _FailingNutritionOnlineProvider();
    final repository = NutritionRepository(
      store: store,
      online: online,
      clock: () => DateTime.utc(2026, 10, 12, 10),
    );
    final viewModel = NutritionViewModel(
      repository: repository,
      localDate: '2026-10-12',
    );
    await tester.pumpWidget(
      CupertinoApp(home: NutritionScreen(viewModel: viewModel)),
    );
    await tester.pumpAndSettle();

    expect(online.searchCalls, 0);
    expect(viewModel.snapshot!.day.localDate, '2026-10-12');

    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nutrition-mode-search')));
    await tester.pumpAndSettle();
    final search = find.byKey(const ValueKey('nutrition-entry-search'));
    await tester.scrollUntilVisible(
      search,
      220,
      scrollable: _sheetScrollable(),
    );
    await tester.enterText(search, 'Haferdrink');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(online.searchCalls, 1);
    expect(
      find.textContaining('Fehlerkennung: nutrition_import_not_supported'),
      findsOneWidget,
    );
    expect(viewModel.errorOperation, NutritionErrorOperation.search);

    await tester.tap(find.byKey(const ValueKey('nutrition-entry-options')));
    await tester.pumpAndSettle();
    expect(find.textContaining('nutrition_import_not_supported'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('nutrition-entry-close')));
    await tester.pumpAndSettle();
    expect(viewModel.snapshot!.day.localDate, '2026-10-12');
    expect(find.textContaining('nutrition_import_not_supported'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();
    expect(find.textContaining('nutrition_import_not_supported'), findsNothing);
    expect(viewModel.snapshot!.day.localDate, '2026-10-12');
  });

  testWidgets('the add sheet puts search first, then quick actions', (
    tester,
  ) async {
    await _pumpDiary(tester, []);
    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();

    Offset at(String mode) =>
        tester.getTopLeft(find.byKey(ValueKey('nutrition-mode-$mode')));
    expect(at('search').dy, lessThan(at('barcode').dy));
    // Barcode, Schätzen, Etikett und Manuell als gleich breite Kacheln in
    // einer Reihe.
    final tiles = ['barcode', 'estimate', 'label', 'manual'];
    for (var i = 1; i < tiles.length; i++) {
      expect(at(tiles[i]).dy, at(tiles[0]).dy);
      expect(at(tiles[i]).dx, greaterThan(at(tiles[i - 1]).dx));
      expect(
        tester.getSize(find.byKey(ValueKey('nutrition-mode-${tiles[i]}'))),
        tester.getSize(find.byKey(const ValueKey('nutrition-mode-barcode'))),
      );
    }
    expect(at('manual').dy, lessThan(at('meals').dy));
    expect(at('meals').dy, lessThan(at('salt').dy));
    // Ohne zuletzt verwendete Lebensmittel gibt es keinen leeren Abschnitt.
    expect(findKennung('Zuletzt verwendet'), findsNothing);
  });

  group('BLS search', () {
    final catalog = BlsFoodCatalog.fromIndex(
      FoodSearchIndex(const [
        LocalFood(
          code: 'C133000',
          name: 'Hafer Flocken',
          per100Grams: NutritionTotals(
            kilocalories: 348,
            proteinGrams: 13.22,
            carbohydrateGrams: 53.3,
            fatGrams: 6.65,
            fiberGrams: 10.98,
            saltGrams: 0,
          ),
        ),
        LocalFood(
          code: 'F503100',
          name: 'Banane roh',
          per100Grams: NutritionTotals(kilocalories: 79, fiberGrams: 2),
        ),
      ]),
    );

    Future<void> openSearch(WidgetTester tester, String query) async {
      await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('nutrition-mode-search')));
      await tester.pumpAndSettle();
      final search = find.byKey(const ValueKey('nutrition-entry-search'));
      await tester.enterText(search, query);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
    }

    Finder sheetSearch() =>
        find.byKey(const ValueKey('nutrition-entry-search'));

    testWidgets(
      'offline: BLS foods appear while typing, adding closes the sheet',
      (tester) async {
        final harness = await _pumpDiary(tester, [], localFoods: catalog);
        await openSearch(tester, 'Haferflocken');

        expect(
          find.byType(GainerSegmentedControl<NutritionMeal>),
          findsNothing,
        );
        // Verständlich statt Fachjargon; die Quelle steht im Mengenschritt.
        expect(find.text('348 kcal je 100 g'), findsOneWidget);
        expect(find.textContaining('BLS'), findsNothing);
        expect(find.text('Banane roh'), findsNothing);
        expect(
          find.byKey(const ValueKey('nutrition-search-online')),
          findsNothing,
        );

        await tester.tap(find.text('Marken'));
        await tester.pumpAndSettle();
        expect(find.text('Markensuche braucht Internet.'), findsOneWidget);
        expect(find.text('Hafer Flocken'), findsNothing);
        await tester.tap(find.text('Alle'));
        await tester.pumpAndSettle();

        // Erst das Lebensmittel, dann die Menge.
        await tester.tap(find.text('Hafer Flocken'));
        await tester.pumpAndSettle();
        expect(
          find.text('Quelle: Bundeslebensmittelschlüssel (BLS 4.0)'),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('nutrition-amount-unit')),
          findsNothing,
          reason: 'Ohne Stückgewicht nur Gramm.',
        );
        await tester.enterText(
          find.byKey(const ValueKey('nutrition-entry-amount')),
          '50',
        );
        await tester.pump();
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('nutrition-amount-kcal')),
            matching: find.text('174'),
          ),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('nutrition-amount-add')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('nutrition-amount-add')),
          findsNothing,
          reason: 'Das Sheet ist geschlossen.',
        );
        final entry = harness.viewModel.snapshot!.day.entries.single;
        expect(entry.productName, 'Hafer Flocken');
        expect(entry.source!.provider, 'BLS 4.0');
        expect(entry.source!.barcode, isNull);
        expect(entry.totals.kilocalories, 174);
        expect(entry.totals.fiberGrams, closeTo(5.49, 0.001));
        expect(
          harness.viewModel.snapshot!.recentFoods.map((food) => food.name),
          contains('Hafer Flocken'),
        );

        // Das nächste Öffnen beginnt leer: Startseite mit Tabs, leere Suche.
        await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
        await tester.pumpAndSettle();
        expect(
          find.byType(GainerSegmentedControl<NutritionMeal>),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('nutrition-mode-search')));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<CupertinoSearchTextField>(
                find.descendant(
                  of: sheetSearch(),
                  matching: find.byType(CupertinoSearchTextField),
                ),
              )
              .controller!
              .text,
          isEmpty,
        );
        // Keine alten Treffer; „Hafer Flocken“ steht nur noch unter
        // „Zuletzt verwendet“.
        expect(
          find.byKey(const ValueKey('nutrition-search-source')),
          findsNothing,
        );
        expect(findKennung('Zuletzt verwendet'), findsOneWidget);
        expect(harness.viewModel.localResults, isEmpty);
      },
    );

    testWidgets('long press adds several foods while the sheet stays open', (
      tester,
    ) async {
      final harness = await _pumpDiary(tester, [], localFoods: catalog);

      await tester.longPress(find.byKey(const ValueKey('meal-add-lunch')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mehrere hinzufügen'));
      await tester.pumpAndSettle();
      expect(find.text('Mehrere hinzufügen'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('nutrition-entry-done')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('nutrition-mode-search')));
      await tester.pumpAndSettle();
      for (final (query, name) in [
        ('Haferflocken', 'Hafer Flocken'),
        ('Banane', 'Banane roh'),
      ]) {
        await tester.enterText(sheetSearch(), query);
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();
        await tester.tap(find.text(name));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('nutrition-amount-add')));
        await tester.pumpAndSettle();
        // Offen und bereit für das nächste: Suche leer, Hinweis sichtbar.
        expect(sheetSearch(), findsOneWidget);
        expect(find.text('„$name“ hinzugefügt.'), findsWidgets);
        expect(harness.viewModel.localResults, isEmpty);
      }

      final entries = harness.viewModel.snapshot!.day.entries;
      expect(entries.map((entry) => entry.productName), [
        'Hafer Flocken',
        'Banane roh',
      ]);
      expect(
        entries.every((entry) => entry.meal == NutritionMeal.lunch),
        isTrue,
      );

      await tester.tap(find.byKey(const ValueKey('nutrition-entry-done')));
      await tester.pumpAndSettle();
      expect(sheetSearch(), findsNothing);
    });

    testWidgets('online: products join the same list and can be filtered', (
      tester,
    ) async {
      final online = _SearchOnline();
      await _pumpDiary(tester, [], localFoods: catalog, online: online);
      await openSearch(tester, 'Banane');

      expect(find.text('Banane roh'), findsOneWidget);
      expect(online.searchCalls, 0);
      final searchOnline = find.byKey(
        const ValueKey('nutrition-search-online'),
      );
      expect(searchOnline, findsOneWidget);

      await tester.ensureVisible(searchOnline);
      await tester.tap(searchOnline);
      await tester.pumpAndSettle();
      expect(online.searchCalls, 1);
      expect(searchOnline, findsNothing);
      expect(find.text('Banane roh'), findsOneWidget);
      expect(find.text('Testmarke · 90 kcal je 100 g'), findsOneWidget);

      await tester.tap(find.text('Lebensmittel'));
      await tester.pumpAndSettle();
      expect(find.text('Bio Bananen'), findsNothing);
      expect(find.text('Banane roh'), findsOneWidget);
      await tester.tap(find.text('Marken'));
      await tester.pumpAndSettle();
      expect(
        online.searchCalls,
        1,
        reason: 'Schon gesucht, keine neue Anfrage.',
      );
      expect(find.text('Bio Bananen'), findsOneWidget);
      expect(find.text('Banane roh'), findsNothing);

      // Neue Eingabe: alte Produkte entfallen, die Schaltfläche kommt wieder.
      await tester.tap(find.text('Alle'));
      await tester.enterText(sheetSearch(), 'Hafer');
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(find.text('Bio Bananen'), findsNothing);
      expect(find.text('Hafer Flocken'), findsOneWidget);
      expect(searchOnline, findsOneWidget);

      // Der Filter „Marken“ startet die Suche für die neue Eingabe.
      await tester.tap(find.text('Marken'));
      await tester.pumpAndSettle();
      expect(online.searchCalls, 2);
    });
  });

  testWidgets('day navigation and edit preserve food source provenance', (
    tester,
  ) async {
    _usePhoneViewport(tester);
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final store = LocalSyncStore(database: database, accountId: accountId);
    var nextId = 15;
    final repository = NutritionRepository(
      store: store,
      ids: () =>
          '00000000-0000-4000-8000-${(nextId++).toString().padLeft(12, '0')}',
      clock: () => DateTime.utc(2026, 10, 12, 10),
    );
    final source = NutritionSource(
      provider: 'Open Food Facts',
      barcode: '1234567890123',
      retrievedAtUtc: DateTime.utc(2026, 10, 1),
      basisGrams: 100,
    );
    await repository.saveEntry(
      '2026-10-12',
      NutritionEntry(
        entryId: '00000000-0000-4000-8000-000000000016',
        meal: NutritionMeal.breakfast,
        position: 0,
        productName: 'Joghurt',
        brand: 'Marke',
        amountGrams: 100,
        per100Grams: const NutritionTotals(kilocalories: 60),
        source: source,
      ),
    );
    final viewModel = NutritionViewModel(
      repository: repository,
      localDate: '2026-10-12',
    );
    await tester.pumpWidget(
      CupertinoApp(home: NutritionScreen(viewModel: viewModel)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(CupertinoIcons.chevron_left).first);
    await tester.pumpAndSettle();
    expect(viewModel.localDate, '2026-10-11');
    expect(viewModel.snapshot!.day.localDate, '2026-10-11');
    await tester.tap(find.byIcon(CupertinoIcons.chevron_right).first);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(
        const ValueKey('nutrition-entry-00000000-0000-4000-8000-000000000016'),
      ),
      250,
      scrollable: _verticalScrollable(),
    );
    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, -320),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(
        const ValueKey('nutrition-entry-00000000-0000-4000-8000-000000000016'),
      ),
    );
    await tester.pumpAndSettle();
    final amountField = find.byKey(const ValueKey('nutrition-edit-amount'));
    expect(find.byType(CupertinoAlertDialog), findsNothing);
    await tester.enterText(amountField, '175');
    expect(
      tester.widget<CupertinoTextField>(amountField).controller!.text,
      '175',
    );
    await tester.ensureVisible(find.text('Sichern'));
    await tester.tap(find.text('Sichern'));
    await tester.pumpAndSettle();

    expect(viewModel.errorMessage, isNull, reason: viewModel.errorMessage);
    final edited = viewModel.snapshot!.day.entries.single;
    expect(edited.amountGrams, 175);
    expect(edited.source?.barcode, '1234567890123');
    expect(edited.source?.provider, 'Open Food Facts');
  });

  testWidgets(
    'manual recipe scales into immutable diary snapshots and archives',
    (tester) async {
      _usePhoneViewport(tester);
      final database = LocalDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final store = LocalSyncStore(database: database, accountId: accountId);
      var nextId = 25;
      final repository = NutritionRepository(
        store: store,
        ids: () =>
            '00000000-0000-4000-8000-${(nextId++).toString().padLeft(12, '0')}',
        clock: () => DateTime.utc(2026, 10, 12, 10),
      );
      final viewModel = NutritionViewModel(
        repository: repository,
        localDate: '2026-10-12',
      );
      await tester.pumpWidget(
        CupertinoApp(home: NutritionScreen(viewModel: viewModel)),
      );
      await tester.pumpAndSettle();

      await _openPlanning(tester);

      await tester.scrollUntilVisible(
        find.text('Neues Gericht anlegen'),
        260,
        scrollable: _verticalScrollable(),
      );
      await tester.ensureVisible(find.text('Neues Gericht anlegen'));
      await tester.tap(find.text('Neues Gericht anlegen'));
      await tester.pumpAndSettle();
      expect(find.byType(CupertinoAlertDialog), findsNothing);
      await tester.enterText(find.byType(CupertinoTextField).at(0), 'Porridge');
      await _addManualComponent(
        tester,
        name: 'Hafer',
        brand: 'Bio',
        amount: '50',
        kcal: '380',
      );
      await _addManualComponent(
        tester,
        name: 'Milch',
        amount: '25',
        kcal: '60',
      );
      expect(find.text('Hafer'), findsOneWidget);
      expect(find.text('Milch'), findsOneWidget);
      await tester.tap(find.text('Sichern'));
      await tester.pumpAndSettle();
      expect(viewModel.snapshot!.meals.single.value.components, hasLength(2));
      expect(
        viewModel.snapshot!.meals.single.value.components.first.brand,
        'Bio',
      );

      await tester.longPress(find.text('Porridge'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Übernehmen'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(CupertinoTextField).last, '2');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Übernehmen').last);
      await tester.pumpAndSettle();
      expect(
        viewModel.snapshot!.day.entries
            .map((entry) => entry.amountGrams)
            .toList(),
        [100, 50],
      );

      await tester.longPress(find.text('Porridge'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Archivieren'));
      await tester.pumpAndSettle();
      // Archivieren fragt nach, weil es sich nicht rückgängig machen lässt.
      expect(find.text('„Porridge“ archivieren?'), findsOneWidget);
      expect(viewModel.snapshot!.meals.single.value.status, 'Active');
      await tester.tap(find.text('Archivieren').last);
      await tester.pumpAndSettle();
      expect(viewModel.snapshot!.meals.single.value.status, 'Archived');
      // Archivierte Gerichte bieten nichts mehr an und verschwinden.
      expect(find.text('Porridge'), findsNothing);
      expect(
        viewModel.snapshot!.day.entries
            .map((entry) => entry.amountGrams)
            .toList(),
        [100, 50],
      );
    },
  );

  testWidgets('own salt is added to a meal as a zero-calorie entry', (
    tester,
  ) async {
    final harness = await _pumpDiary(tester, []);

    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mittag'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('nutrition-mode-salt'), skipOffstage: false),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nutrition-mode-salt')));
    await tester.pumpAndSettle();
    final add = find.byKey(const ValueKey('nutrition-salt-add'));
    expect(tester.widget<GainerPillButton>(add).onPressed, isNull);

    await tester.tap(find.text('Teelöffel'));
    await tester.pump();
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pumpAndSettle();

    final entry = harness.viewModel.snapshot!.day.entries.single;
    expect(entry.productName, 'Salz');
    expect(entry.meal, NutritionMeal.lunch);
    expect(entry.totals.kilocalories, 0);
    expect(entry.totals.saltGrams, 6);
    expect(harness.viewModel.snapshot!.day.totals.saltGrams, 6);
    // Nach dem Speichern schließt das Sheet.
    expect(find.byKey(const ValueKey('nutrition-salt-amount')), findsNothing);
  });

  testWidgets('estimate shows inherent salt and offers own salt', (
    tester,
  ) async {
    NutritionEstimateComponent component(
      String name,
      double grams,
      double kcal,
      double? salt,
    ) => NutritionEstimateComponent(
      name: name,
      amountGrams: grams,
      totals: NutritionTotals(kilocalories: kcal, saltGrams: salt),
      confidence: 'medium',
      dataGaps: const [],
    );
    final harness = await _pumpDiary(
      tester,
      [],
      online: _EstimateOnline([
        component('Pizza Margherita', 350, 890, 3.5),
        NutritionEstimateComponent(
          name: 'Reis',
          amountGrams: 200,
          totals: const NutritionTotals(kilocalories: 260),
          confidence: 'medium',
          dataGaps: const [],
          sourceUrl: 'https://www.fddb.info/db/de/lebensmittel/reis/index.html',
        ),
      ]),
    );

    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nutrition-mode-estimate')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('nutrition-estimate-text')),
      'Pizza und Reis',
    );
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nutrition-estimate-run')));
    await tester.pumpAndSettle();

    expect(
      find.text('350 g · 890 kcal · ~3,5 g Salz · mittel'),
      findsOneWidget,
    );
    expect(find.text('200 g · 260 kcal · mittel · fddb.info'), findsOneWidget);
    final addSalt = find.byKey(const ValueKey('nutrition-estimate-add-salt'));
    expect(addSalt, findsOneWidget);
    await tester.tap(find.text('Pizza Margherita'));
    await tester.pumpAndSettle();
    expect(harness.viewModel.snapshot!.day.totals.saltGrams, 3.5);
    // Die übrigen Bestandteile und der Salz-Hinweis bleiben stehen.
    expect(find.text('200 g · 260 kcal · mittel · fddb.info'), findsOneWidget);
    expect(harness.viewModel.mealEstimateDraft!.components.single.name, 'Reis');

    await tester.ensureVisible(addSalt);
    await tester.tap(addSalt);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('nutrition-salt-add')), findsOneWidget);
  });

  testWidgets('a stated salt amount is confirmed as zero-calorie salt', (
    tester,
  ) async {
    final harness = await _pumpDiary(
      tester,
      [],
      online: _EstimateOnline(const [
        NutritionEstimateComponent(
          name: 'Salz',
          amountGrams: 6,
          totals: NutritionTotals(kilocalories: 0, saltGrams: 6),
          confidence: 'high',
          dataGaps: [],
        ),
      ]),
    );
    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nutrition-mode-estimate')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('nutrition-estimate-text')),
      'Ein Teelöffel Salz',
    );
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nutrition-estimate-run')));
    await tester.pumpAndSettle();

    expect(find.text('6 g · 0 kcal · sicher'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('nutrition-estimate-add-salt')),
      findsNothing,
    );
    await tester.tap(find.text('6 g · 0 kcal · sicher'));
    await tester.pumpAndSettle();
    final entry = harness.viewModel.snapshot!.day.entries.single;
    expect(entry.totals.kilocalories, 0);
    expect(entry.totals.saltGrams, 6);
  });

  testWidgets('manual entry in pieces computes the grams and shows pieces', (
    tester,
  ) async {
    final harness = await _pumpDiary(tester, []);
    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nutrition-mode-manual')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('nutrition-entry-name')),
      'Ei, gekocht',
    );
    await tester.enterText(
      find.byKey(const ValueKey('nutrition-entry-kcal')),
      '155',
    );
    // Stück erst auf Wunsch; Einschalten beginnt mit 1 Stück.
    expect(find.byKey(const ValueKey('nutrition-piece-grams')), findsNothing);
    final toggle = find.byKey(const ValueKey('nutrition-piece-toggle'));
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    final pieceGrams = find.byKey(const ValueKey('nutrition-piece-grams'));
    await tester.ensureVisible(pieceGrams);
    await tester.enterText(pieceGrams, '50');
    // Mit dem Gewicht erscheint die Anzahl, beginnend bei 1.
    await tester.pump();
    final plus = find.descendant(
      of: find.byKey(const ValueKey('nutrition-piece-count')),
      matching: find.byKey(const ValueKey('piece-plus')),
    );
    await tester.ensureVisible(plus);
    for (var i = 0; i < 3; i++) {
      await tester.tap(plus);
      await tester.pump();
    }
    // Die Menge ist das Ergebnis, kein Feld mehr.
    expect(find.byKey(const ValueKey('nutrition-entry-amount')), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('nutrition-piece-result')),
        matching: find.text('= 200 g'),
      ),
      findsOneWidget,
    );
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('nutrition-entry-save')).hitTestable(),
      240,
      scrollable: _sheetScrollable(),
    );
    await tester.tap(find.byKey(const ValueKey('nutrition-entry-save')));
    await tester.pumpAndSettle();

    final entry = harness.viewModel.snapshot!.day.entries.single;
    expect(entry.amountGrams, 200);
    expect(entry.pieceGrams, 50);
    expect(entry.pieceCount, 4);
    expect(entry.totals.kilocalories, 310);
    // Name, darunter Uhrzeit und Menge, rechts die Kalorien.
    expect(
      find.text('${entry.localTime!.format()} · 4 Stück · 200 g'),
      findsOneWidget,
    );
    expect(find.text('310 kcal'), findsWidgets);
  });

  testWidgets('recent food with a piece weight is added by count', (
    tester,
  ) async {
    final harness = await _pumpDiary(tester, []);
    await harness.viewModel.addFood(
      NutritionFood(
        name: 'Ei, Größe M',
        brand: null,
        per100Grams: const NutritionTotals(kilocalories: 155),
        source: const NutritionSource(
          provider: 'Open Food Facts',
          basisGrams: 100,
        ),
        pieceGrams: 50,
      ),
      amountGrams: 50,
      pieceCount: 1,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();
    // Zuletzt verwendet steht auf der Startseite mit der gewohnten Menge;
    // war sie in Stück, beginnt der Mengenschritt in Stück.
    expect(findKennung('Zuletzt verwendet'), findsOneWidget);
    expect(find.text('1 Stück · 78 kcal'), findsOneWidget);
    // Der Eintrag steht auch im Tagebuch unter dem Sheet.
    await tester.tap(find.text('Ei, Größe M').last);
    await tester.pumpAndSettle();
    expect(find.text('Quelle: Open Food Facts'), findsOneWidget);
    final plus = find.descendant(
      of: find.byKey(const ValueKey('nutrition-entry-pieces')),
      matching: find.byKey(const ValueKey('piece-plus')),
    );
    await tester.tap(plus);
    await tester.pump();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('nutrition-amount-kcal')),
        matching: find.text('155'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('nutrition-amount-add')));
    await tester.pumpAndSettle();

    final added = harness.viewModel.snapshot!.day.entries.last;
    expect(added.pieceCount, 2);
    expect(added.amountGrams, 100);
  });

  testWidgets('swiping an entry left deletes only after confirmation', (
    tester,
  ) async {
    final harness = await _pumpDiary(tester, ['Joghurt']);
    final key = ValueKey('nutrition-entry-${harness.entryIds.single}');

    await tester.drag(find.byKey(key), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('Eintrag löschen?'), findsOneWidget);
    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();
    expect(harness.viewModel.snapshot!.day.entries, hasLength(1));
    expect(find.byKey(key), findsOneWidget);

    await tester.drag(find.byKey(key), const Offset(-500, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Löschen').last);
    await tester.pumpAndSettle();
    expect(harness.viewModel.snapshot!.day.entries, isEmpty);
    expect(find.byKey(key), findsNothing);
    expect(find.text('Noch nichts eingetragen'), findsNothing);
  });

  testWidgets('long press opens the entry sheet with a destructive remove', (
    tester,
  ) async {
    final harness = await _pumpDiary(tester, ['Joghurt', 'Haferflocken']);
    final key = ValueKey('nutrition-entry-${harness.entryIds.first}');

    await tester.longPress(find.byKey(key));
    await tester.pumpAndSettle();
    expect(find.text('Verschieben'), findsOneWidget);
    expect(find.text('Entfernen'), findsOneWidget);

    await tester.tap(find.text('Entfernen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Löschen').last);
    await tester.pumpAndSettle();
    expect(harness.viewModel.snapshot!.day.entries.map((e) => e.productName), [
      'Haferflocken',
    ]);
  });

  testWidgets('moving an entry in the reorder sheet persists the new order', (
    tester,
  ) async {
    final harness = await _pumpDiary(tester, ['Joghurt', 'Haferflocken']);

    await tester.longPress(
      find.byKey(ValueKey('nutrition-entry-${harness.entryIds.first}')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Verschieben'));
    await tester.pumpAndSettle();
    expect(find.text('Einträge anordnen'), findsOneWidget);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(ReorderableDragStartListener).first),
    );
    await tester.pump();
    for (var step = 0; step < 6; step++) {
      await gesture.moveBy(const Offset(0, 30));
      await tester.pump();
    }
    await gesture.up();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fertig'));
    await tester.pumpAndSettle();

    final ordered = [...harness.viewModel.snapshot!.day.entries]
      ..sort((a, b) => a.position.compareTo(b.position));
    expect(ordered.map((e) => e.productName), ['Haferflocken', 'Joghurt']);
  });

  testWidgets('date pill shows relative labels and opens the date picker', (
    tester,
  ) async {
    final harness = await _pumpDiary(tester, []);

    expect(find.text('Heute'), findsOneWidget);
    expect(find.text('Tagesübersicht'), findsNothing);
    await tester.tap(find.byIcon(CupertinoIcons.chevron_left).first);
    await tester.pumpAndSettle();
    expect(find.text('Gestern'), findsOneWidget);
    await tester.tap(find.byIcon(CupertinoIcons.chevron_left).first);
    await tester.pumpAndSettle();
    expect(find.text('Sa. 10. Okt.'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('nutrition-date-pill')));
    await tester.pumpAndSettle();
    expect(find.text('Tag auswählen'), findsOneWidget);
    // Schließen ohne Wahl behält den Tag.
    await tester.tap(find.bySemanticsLabel('Schließen').last);
    await tester.pumpAndSettle();
    expect(harness.viewModel.localDate, '2026-10-10');
  });

  testWidgets(
    'a day chosen in the calendar survives the reload when the tab appears',
    (tester) async {
      final harness = await _pumpDiary(tester, ['Joghurt']);
      await harness.viewModel.repository.saveEntry(
        '2026-10-10',
        NutritionEntry(
          entryId: '00000000-0000-4000-8000-000000000990',
          meal: NutritionMeal.lunch,
          position: 0,
          productName: 'Quark',
          brand: null,
          amountGrams: 250,
          per100Grams: const NutritionTotals(kilocalories: 70),
          source: null,
        ),
      );

      // Wie aus dem Kalender: Tag wählen, dann sofort Tab-Wechsel mit Neuladen.
      unawaited(harness.viewModel.selectDate('2026-10-10'));
      unawaited(harness.viewModel.load());
      await tester.pumpAndSettle();

      expect(harness.viewModel.localDate, '2026-10-10');
      expect(find.text('Sa. 10. Okt.'), findsOneWidget);
      expect(find.text('Quark'), findsOneWidget);
      expect(find.text('Joghurt'), findsNothing);
    },
  );

  group('a new day', () {
    Future<void> resume(WidgetTester tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
    }

    testWidgets('moves the diary from yesterday to today on return', (
      tester,
    ) async {
      var now = DateTime.utc(2026, 10, 12, 23, 50);
      final harness = await _pumpDiary(tester, ['Joghurt'], clock: () => now);
      expect(harness.viewModel.localDate, '2026-10-12');

      now = DateTime.utc(2026, 10, 13, 7);
      await resume(tester);

      expect(harness.viewModel.localDate, '2026-10-13');
      expect(
        find.byKey(ValueKey('nutrition-entry-${harness.entryIds.single}')),
        findsNothing,
      );
      // Gestern taucht nur noch als Vorschlag „Wie gestern“ auf.
      expect(find.text('Wie gestern'), findsOneWidget);
      expect(find.text('Heute'), findsOneWidget);
    });

    testWidgets('keeps a deliberately chosen day', (tester) async {
      var now = DateTime.utc(2026, 10, 12, 23, 50);
      final harness = await _pumpDiary(tester, [], clock: () => now);
      await harness.viewModel.selectDate('2026-10-10');
      await tester.pumpAndSettle();

      now = DateTime.utc(2026, 10, 13, 7);
      await resume(tester);

      expect(harness.viewModel.localDate, '2026-10-10');
    });

    Future<void> background(WidgetTester tester, void Function() away) async {
      for (final state in const [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      away();
      for (final state in const [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();
    }

    testWidgets('returns to today after a long pause from a chosen day', (
      tester,
    ) async {
      var now = DateTime.utc(2026, 10, 12, 22);
      final harness = await _pumpDiary(tester, [], clock: () => now);
      await harness.viewModel.selectDate('2026-10-11');
      await tester.pumpAndSettle();

      await background(tester, () => now = DateTime.utc(2026, 10, 13, 7));

      expect(harness.viewModel.localDate, '2026-10-13');
    });

    testWidgets('a short pause keeps a chosen day', (tester) async {
      var now = DateTime.utc(2026, 10, 12, 10);
      final harness = await _pumpDiary(tester, [], clock: () => now);
      await harness.viewModel.selectDate('2026-10-11');
      await tester.pumpAndSettle();

      await background(
        tester,
        () => now = now.add(const Duration(minutes: 10)),
      );

      expect(harness.viewModel.localDate, '2026-10-11');
    });
  });

  testWidgets('day card without targets shows actuals and a targets action', (
    tester,
  ) async {
    await _pumpDiary(tester, ['Joghurt']);

    expect(find.text('Tagesziele festlegen'), findsOneWidget);
    expect(find.textContaining('trotzdem angezeigt'), findsNothing);
    expect(find.text('Protein'), findsOneWidget);
    // Protein, Kohlenhydrate und Fett ohne Angabe, Ballaststoffe und Salz in
    // der Nebenzeile; ein leerer Balken sähe wie 0 aus.
    expect(find.text('nicht erfasst'), findsNWidgets(3));
    expect(
      find.text('Ballaststoffe nicht erfasst · Salz nicht erfasst'),
      findsOneWidget,
    );
    // Ohne Ziel gibt es keinen Ring.
    expect(find.byKey(const ValueKey('nutrition-kcal-ring')), findsNothing);
    // Ohne Ziel nur die gegessene Menge (Spec 6.1).
    expect(find.text('gegessen'), findsOneWidget);
  });

  testWidgets('day card with targets shows progress and remaining kcal', (
    tester,
  ) async {
    final harness = await _pumpDiary(
      tester,
      ['Joghurt'],
      schedule: NutritionTargetSchedule(
        versions: [
          _targetPhase(
            id: '00000000-0000-4000-8000-000000000046',
            name: 'Aktuelles Ziel',
            from: '2026-10-01',
          ),
        ],
      ),
    );

    // Ring: übrig in der Mitte, gegessen und Ziel daneben.
    expect(find.text('1.940'), findsOneWidget);
    expect(find.text('kcal übrig'), findsOneWidget);
    expect(find.text('60'), findsOneWidget);
    expect(find.text('2.000'), findsOneWidget);
    expect(find.text('Tagesziele festlegen'), findsNothing);
    expect(harness.viewModel.snapshot!.targetSchedule, isNotNull);
  });

  testWidgets('add sheet offers the meal segment and capture paths', (
    tester,
  ) async {
    final harness = await _pumpDiary(tester, []);

    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();
    final segment = find.byType(GainerSegmentedControl<NutritionMeal>);
    for (final label in ['Frühstück', 'Mittag', 'Abend', 'Snacks']) {
      expect(
        find.descendant(of: segment, matching: find.text(label)),
        findsOneWidget,
      );
    }
    expect(find.text('Abbrechen'), findsNothing);
    expect(find.byKey(const ValueKey('nutrition-mode-search')), findsOneWidget);
    expect(find.text('Gespeicherte Gerichte'), findsOneWidget);
    expect(find.byKey(const ValueKey('nutrition-mode-manual')), findsOneWidget);

    await tester.tap(find.text('Abend'));
    await tester.pumpAndSettle();
    expect(harness.viewModel.selectedMeal, NutritionMeal.dinner);
    await tester.tap(find.byKey(const ValueKey('nutrition-entry-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('nutrition-mode-search')), findsNothing);
  });

  testWidgets('closing the recipe editor keeps controllers alive until the '
      'route is gone', (tester) async {
    await _pumpDiary(tester, []);

    await _openPlanning(tester);
    await tester.tap(find.text('Neues Gericht anlegen'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(CupertinoTextField).at(0), 'Bowl');
    await tester.tap(find.byKey(const ValueKey('nutrition-recipe-close')));
    await _rebuildWhileClosing(tester);
    expect(find.text('Neues Gericht'), findsNothing);
  });

  testWidgets('saving an entry edit keeps controllers alive while the route '
      'animates out and rebuilds', (tester) async {
    await _pumpDiary(tester, ['Joghurt']);
    final row = find.byWidgetPredicate(
      (widget) =>
          widget.key is ValueKey<String> &&
          (widget.key! as ValueKey<String>).value.startsWith(
            'nutrition-entry-',
          ),
    );
    await tester.ensureVisible(row.first);
    await tester.tap(row.first);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('nutrition-edit-amount')),
      '175',
    );
    await tester.ensureVisible(find.text('Sichern'));
    await tester.tap(find.text('Sichern'));
    await _rebuildWhileClosing(tester);
    expect(find.text('Eintrag bearbeiten'), findsNothing);
  });

  testWidgets(
    'meal component is added through the shared dialog without touching a day',
    (tester) async {
      final harness = await _pumpDiary(tester, []);

      await _openPlanning(tester);
      await tester.tap(find.text('Neues Gericht anlegen'));
      await tester.pumpAndSettle();
      expect(find.text('Neues Gericht'), findsOneWidget);
      expect(find.text('Abbrechen'), findsNothing);
      await tester.enterText(find.byType(CupertinoTextField).at(0), 'Bowl');
      expect(
        tester
            .widget<GainerPillButton>(find.byType(GainerPillButton))
            .onPressed,
        isNull,
      );

      await tester.tap(find.byKey(const ValueKey('meal-component-add')));
      await tester.pumpAndSettle();
      expect(find.text('Bestandteil hinzufügen'), findsWidgets);
      expect(find.text('Mittag'), findsNothing);
      expect(find.text('Gespeicherte Gerichte'), findsNothing);
      expect(
        find.byKey(const ValueKey('nutrition-mode-estimate')),
        findsNothing,
      );
      await tester.tap(find.byKey(const ValueKey('nutrition-mode-manual')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('nutrition-entry-name')),
        'Reis',
      );
      await tester.enterText(
        find.byKey(const ValueKey('nutrition-entry-amount')),
        '200',
      );
      await tester.enterText(
        find.byKey(const ValueKey('nutrition-entry-kcal')),
        '130',
      );
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Übernehmen'));
      await tester.pumpAndSettle();

      expect(find.text('Reis'), findsOneWidget);
      expect(find.text('200 g'), findsOneWidget);
      expect(find.text('260 kcal'), findsWidgets);
      expect(harness.viewModel.snapshot!.day.entries, isEmpty);
      expect(
        await harness.store.readOutbox(aggregateType: 'nutrition-day'),
        isEmpty,
      );

      await tester.tap(find.text('Sichern'));
      await tester.pumpAndSettle();
      final meal = harness.viewModel.snapshot!.meals.single.value;
      expect(meal.name, 'Bowl');
      expect(meal.components.single.name, 'Reis');
      expect(harness.viewModel.snapshot!.day.entries, isEmpty);
      expect(
        await harness.store.readOutbox(aggregateType: 'nutrition-day'),
        isEmpty,
      );
    },
  );

  testWidgets('cancelling or failing the component dialog keeps the draft', (
    tester,
  ) async {
    final harness = await _pumpDiary(tester, []);

    await _openPlanning(tester);
    await tester.tap(find.text('Neues Gericht anlegen'));
    await tester.pumpAndSettle();
    await _addManualComponent(tester, name: 'Hafer', amount: '50', kcal: '380');

    // Abbrechen über das X lässt die Liste unverändert.
    await tester.tap(find.byKey(const ValueKey('meal-component-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nutrition-entry-close')));
    await tester.pumpAndSettle();
    expect(find.text('Hafer'), findsOneWidget);

    // Ungültige Werte lassen den Dialog offen und den Entwurf unverändert.
    await tester.tap(find.byKey(const ValueKey('meal-component-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nutrition-mode-manual')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('nutrition-entry-name')),
      'Fehler',
    );
    await tester.enterText(
      find.byKey(const ValueKey('nutrition-entry-kcal')),
      '-5',
    );
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Übernehmen'));
    await tester.pumpAndSettle();
    // 0 kcal ist erlaubt (z. B. Salz), negative Werte nicht.
    expect(
      find.text('Die Kalorien dürfen nicht negativ sein.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('nutrition-entry-options')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nutrition-entry-close')));
    await tester.pumpAndSettle();
    expect(find.text('Fehler'), findsNothing);
    expect(find.text('Hafer'), findsOneWidget);
    expect(harness.viewModel.snapshot!.day.entries, isEmpty);
  });

  testWidgets('meal components can be edited, moved and removed by swipe', (
    tester,
  ) async {
    final harness = await _pumpDiary(tester, []);

    await _openPlanning(tester);
    await tester.tap(find.text('Neues Gericht anlegen'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(CupertinoTextField).at(0), 'Bowl');
    await _addManualComponent(tester, name: 'Reis', amount: '200', kcal: '130');
    await _addManualComponent(tester, name: 'Huhn', amount: '150', kcal: '165');

    // Antippen bearbeitet die Menge.
    await tester.tap(find.text('Reis'));
    await tester.pumpAndSettle();
    expect(find.text('Bestandteil bearbeiten'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('meal-component-amount')),
      '100',
    );
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sichern').last);
    await tester.pumpAndSettle();
    expect(find.text('100 g'), findsOneWidget);
    expect(find.text('130 kcal'), findsWidgets);

    // Langes Drücken: Verschieben.
    await tester.longPress(find.text('Reis'));
    await tester.pumpAndSettle();
    expect(find.text('Verschieben'), findsOneWidget);
    await tester.tap(find.text('Verschieben'));
    await tester.pumpAndSettle();
    expect(find.text('Bestandteile anordnen'), findsOneWidget);
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(ReorderableDragStartListener).first),
    );
    await tester.pump();
    for (var step = 0; step < 6; step++) {
      await gesture.moveBy(const Offset(0, 30));
      await tester.pump();
    }
    await gesture.up();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fertig'));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Huhn')).dy,
      lessThan(tester.getTopLeft(find.text('Reis')).dy),
    );

    // Wischen entfernt nach Bestätigung.
    final row = find.byWidgetPredicate(
      (widget) =>
          widget is Dismissible &&
          widget.key.toString().contains('meal-component-swipe'),
    );
    await tester.drag(row.first, const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('Bestandteil entfernen?'), findsOneWidget);
    await tester.tap(find.text('Entfernen').last);
    await tester.pumpAndSettle();
    expect(find.text('Huhn'), findsNothing);
    expect(find.text('Reis'), findsOneWidget);
    expect(harness.viewModel.snapshot!.day.entries, isEmpty);
  });
  testWidgets('label review shows converted values per 100 g in German', (
    tester,
  ) async {
    await _pumpDiary(
      tester,
      [],
      inTab: true,
      capture: _FakeCapture(),
      online: _LabelOnline(
        NutritionLabelScanDraft(
          basis: 'PerServing',
          servingMassGrams: 30,
          kilocalories: const NutritionLabelFieldDraft(
            originalValue: 120,
            per100Grams: 400,
            status: 'Converted',
            evidence: '120 kcal',
          ),
          proteinGrams: const NutritionLabelFieldDraft(
            originalValue: 3.75,
            per100Grams: 12.5,
            status: 'Converted',
            evidence: null,
          ),
          carbohydrateGrams: const NutritionLabelFieldDraft(
            originalValue: null,
            per100Grams: null,
            status: 'Missing',
            evidence: null,
          ),
          fatGrams: const NutritionLabelFieldDraft(
            originalValue: 400,
            per100Grams: null,
            status: 'Implausible',
            evidence: null,
          ),
          saltGrams: const NutritionLabelFieldDraft(
            originalValue: 0.36,
            per100Grams: 1.2,
            status: 'Converted',
            evidence: 'Salz 0,36 g',
          ),
          fiberGrams: const NutritionLabelFieldDraft(
            originalValue: 1.8,
            per100Grams: 6,
            status: 'Converted',
            evidence: 'Ballaststoffe 1,8 g',
          ),
          canConfirm: true,
          provider: 'OpenAI',
          providerModelVersion: 'model',
          parserVersion: 'nutrition-label-v1',
          scannedAtUtc: DateTime.utc(2026, 10, 12, 10),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('nutrition-mode-label')),
    );
    await tester.tap(find.byKey(const ValueKey('nutrition-mode-label')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Etikett fotografieren'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fotomediathek'));
    await tester.pumpAndSettle();

    expect(find.text('pro Portion'), findsOneWidget);
    expect(find.text('400 kcal'), findsOneWidget);
    expect(find.text('12,5 g'), findsOneWidget);
    expect(find.text('1,2 g'), findsOneWidget);
    expect(find.text('6 g'), findsOneWidget);
    expect(find.text('nicht erkannt'), findsOneWidget);
    expect(find.text('unplausibel'), findsOneWidget);
    expect(find.textContaining('30 g pro Portion'), findsOneWidget);
    // Die Prüfseite liegt über dem Hinzufügen-Sheet und ist bedienbar.
    expect(
      find.byKey(const ValueKey('nutrition-label-close')).hitTestable(),
      findsOneWidget,
    );
  });

  testWidgets('dictation writes into the meal description and stops', (
    tester,
  ) async {
    final dictation = _FakeDictation();
    await _pumpDiary(
      tester,
      [],
      dictation: dictation,
      online: _EstimateOnline(const []),
    );

    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nutrition-mode-estimate')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nutrition-dictation')));
    await tester.pump();
    expect(find.byIcon(CupertinoIcons.stop_fill), findsOneWidget);
    expect(find.textContaining('Ich höre zu.'), findsOneWidget);

    dictation.transcript = 'Zwei Eier und ein Toast';
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Zwei Eier und ein Toast'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('nutrition-dictation')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(dictation.stopped, isTrue);
    expect(find.byIcon(CupertinoIcons.mic_fill), findsOneWidget);
    expect(find.text('Zwei Eier und ein Toast'), findsOneWidget);
  });

  testWidgets('closing the sheet clears the description and stops dictation', (
    tester,
  ) async {
    final dictation = _FakeDictation();
    await _pumpDiary(
      tester,
      [],
      dictation: dictation,
      online: _EstimateOnline(const []),
    );

    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nutrition-mode-estimate')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('nutrition-estimate-text')),
      'Pizza',
    );
    await tester.tap(find.byKey(const ValueKey('nutrition-dictation')));
    await tester.pump();
    expect(dictation.status, DictationStatus.listening);

    Navigator.of(
      tester.element(find.byKey(const ValueKey('nutrition-estimate-text'))),
    ).pop();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(dictation.status, DictationStatus.idle);

    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nutrition-mode-estimate')));
    await tester.pumpAndSettle();
    expect(find.text('Pizza'), findsNothing);
  });

  testWidgets('dictation is hidden without a platform', (tester) async {
    await _pumpDiary(tester, []);
    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nutrition-mode-estimate')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('nutrition-dictation')), findsNothing);
  });
}

class _FakeCapture implements CapturePlatform {
  @override
  Future<CapturedImage?> capturePhoto() => chooseImage();

  @override
  Future<CapturedImage?> chooseImage() async => CapturedImage(
    bytes: Uint8List.fromList([1, 2, 3]),
    mimeType: 'image/jpeg',
  );

  @override
  Future<String?> scanBarcode() async => null;
}

class _SearchOnline implements NutritionOnlineProvider {
  int searchCalls = 0;

  @override
  Future<List<NutritionFood>> searchFoods(String query) async {
    searchCalls++;
    return [
      NutritionFood(
        name: 'Bio Bananen',
        brand: 'Testmarke',
        per100Grams: const NutritionTotals(kilocalories: 90),
        source: NutritionSource(
          provider: 'Open Food Facts',
          barcode: '4001234567890',
          retrievedAtUtc: DateTime.utc(2026, 10, 12, 10),
          basisGrams: 100,
        ),
      ),
    ];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

class _EstimateOnline implements NutritionOnlineProvider {
  _EstimateOnline(this.components);

  final List<NutritionEstimateComponent> components;

  @override
  Future<MealEstimateDraft> estimateMeal(String description) async =>
      MealEstimateDraft(
        components: components,
        provider: 'OpenAI',
        schemaVersion: 'meal-estimate-v2',
        estimatedAtUtc: DateTime.utc(2026, 10, 12, 10),
      );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

class _LabelOnline implements NutritionOnlineProvider {
  _LabelOnline(this.draft);

  final NutritionLabelScanDraft draft;

  @override
  Future<NutritionLabelScanDraft> scanLabel({
    required Uint8List image,
    required String mimeType,
  }) async => draft;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

class _FakeDictation implements DictationPlatform {
  String transcript = '';
  bool stopped = false;
  DictationStatus status = DictationStatus.idle;

  @override
  Future<DictationState> startDictation({required String localeId}) async {
    status = DictationStatus.listening;
    return _state;
  }

  @override
  Future<DictationState> readDictation() async => _state;

  @override
  Future<void> stopDictation() async {
    stopped = true;
    status = DictationStatus.finished;
  }

  @override
  Future<void> cancelDictation() async => status = DictationStatus.idle;

  DictationState get _state =>
      DictationState(status: status, transcript: transcript);
}

class _DiaryHarness {
  const _DiaryHarness({
    required this.viewModel,
    required this.entryIds,
    required this.store,
  });

  final NutritionViewModel viewModel;
  final List<String> entryIds;
  final LocalSyncStore store;
}

/// Zeigt das Tagebuch des 12. Oktober mit einem Breakfast-Eintrag je Name.
Future<_DiaryHarness> _pumpDiary(
  WidgetTester tester,
  List<String> names, {
  NutritionTargetSchedule? schedule,
  CapturePlatform? capture,
  NutritionOnlineProvider? online,
  DictationPlatform? dictation,
  LocalFoodCatalog? localFoods,
  DateTime Function()? clock,
  bool inTab = false,
}) async {
  _usePhoneViewport(tester);
  final database = LocalDatabase(NativeDatabase.memory());
  addTearDown(database.close);
  final store = LocalSyncStore(database: database, accountId: accountId);
  var nextId = 300;
  final repository = NutritionRepository(
    store: store,
    ids: () =>
        '00000000-0000-4000-8000-${(nextId++).toString().padLeft(12, '0')}',
    clock: clock ?? () => DateTime.utc(2026, 10, 12, 10),
    capture: capture,
    online: online,
    localFoods: localFoods,
  );
  if (schedule != null) await repository.saveTargetSchedule(schedule);
  final entryIds = <String>[];
  for (var index = 0; index < names.length; index++) {
    final entryId =
        '00000000-0000-4000-8000-${(200 + index).toString().padLeft(12, '0')}';
    entryIds.add(entryId);
    await repository.saveEntry(
      '2026-10-12',
      NutritionEntry(
        entryId: entryId,
        meal: NutritionMeal.breakfast,
        position: index,
        productName: names[index],
        brand: null,
        amountGrams: 100,
        per100Grams: const NutritionTotals(kilocalories: 60),
        source: null,
      ),
    );
  }
  final viewModel = NutritionViewModel(
    repository: repository,
    localDate: '2026-10-12',
    dictation: dictation,
  );
  await tester.pumpWidget(
    CupertinoApp(
      // Wie in der App: eigener Navigator je Tab, Sheets auf dem Root-Navigator.
      home: inTab
          ? CupertinoTabView(
              builder: (_) => NutritionScreen(viewModel: viewModel),
            )
          : NutritionScreen(viewModel: viewModel),
    ),
  );
  await tester.pumpAndSettle();
  return _DiaryHarness(viewModel: viewModel, entryIds: entryIds, store: store);
}

NutritionTargetVersion _targetPhase({
  required String id,
  required String name,
  required String from,
  String? until,
}) => NutritionTargetVersion(
  targetVersionId: id,
  name: name,
  category: NutritionTargetCategory.custom,
  effectiveFrom: from,
  effectiveUntil: until,
  inputMode: NutritionTargetInputMode.grams,
  kilocalories: 2000,
  proteinGrams: 125,
  carbohydrateGrams: 250,
  fatGrams: 55,
  proteinPercent: null,
  carbohydratePercent: null,
  fatPercent: null,
);

void _usePhoneViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetViewInsets);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// Läuft die Ausblend-Animation einer Route in Schritten ab und löst dabei
/// Rebuilds und Eingaben (Größenwechsel, Autofill/IME) aus, solange die Felder
/// noch im Baum liegen. Ein zu früh entsorgter Controller wirft dabei „used
/// after being disposed“.
Future<void> _rebuildWhileClosing(WidgetTester tester) async {
  for (var step = 0; step < 5; step++) {
    await tester.pump(const Duration(milliseconds: 40));
    // Die Tastatur fährt ein: Der Inset ändert sich bei jedem Schritt und
    // baut die schließende Route neu auf.
    tester.view.viewInsets = FakeViewPadding(bottom: 300.0 - step * 60);
    if (step == 1) {
      // Ein spätes Tastatur-Ereignis (z. B. Autokorrektur) schreibt noch in
      // das ausblendende Feld.
      tester
          .state<EditableTextState>(find.byType(EditableText).first)
          .userUpdateTextEditingValue(
            const TextEditingValue(text: 'x'),
            SelectionChangedCause.keyboard,
          );
    }
  }
  expect(tester.takeException(), isNull);
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

NutritionSnapshot _snapshotFor(String date) => NutritionSnapshot(
  day: NutritionDay(localDate: date, entries: const []),
  meals: const [],
  targetSchedule: null,
  recentFoods: const [],
);

class _ControlledNutritionRepository extends NutritionRepository {
  _ControlledNutritionRepository({required super.store});

  final Map<String, Completer<NutritionSnapshot>> pendingReads = {};
  bool failRemoval = false;
  bool failSave = false;

  @override
  Future<NutritionSnapshot> read(String localDate) {
    final pending = pendingReads[localDate];
    return pending?.future ?? super.read(localDate);
  }

  @override
  Future<void> removeEntry(String localDate, String entryId) {
    if (failRemoval) throw StateError('remove failed');
    return super.removeEntry(localDate, entryId);
  }

  @override
  Future<void> saveEntry(String localDate, NutritionEntry entry) {
    if (failSave) throw StateError('save failed');
    return super.saveEntry(localDate, entry);
  }
}

class _FailingNutritionOnlineProvider implements NutritionOnlineProvider {
  int searchCalls = 0;

  @override
  Future<List<NutritionFood>> searchFoods(String query) async {
    searchCalls++;
    throw const NutritionOnlineException(
      'Suche',
      422,
      'nutrition_import_not_supported',
      'Der Dienst hat die Anfrage abgelehnt. Prüfe die Eingabe oder verwende '
          'die manuelle Eingabe.',
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _openPlanning(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('nutrition-more-menu')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Gerichte und Vorlagen verwalten'));
  await tester.pumpAndSettle();
}

/// Scrollbare Liste im obersten Sheet.
Finder _sheetScrollable() => find.descendant(
  of: find.byType(GainerSheetFrame),
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is Scrollable && widget.axisDirection == AxisDirection.down,
  ),
);

Finder _verticalScrollable() => find.byWidgetPredicate(
  (widget) =>
      widget is Scrollable && widget.axisDirection == AxisDirection.down,
);

/// Fügt im Gerichtseditor über den gemeinsamen Dialog („Manuell erfassen“)
/// einen Bestandteil hinzu.
Future<void> _addManualComponent(
  WidgetTester tester, {
  required String name,
  String? brand,
  required String amount,
  required String kcal,
}) async {
  await tester.tap(find.byKey(const ValueKey('meal-component-add')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('nutrition-mode-manual')));
  await tester.pumpAndSettle();
  await tester.enterText(
    find.byKey(const ValueKey('nutrition-entry-name')),
    name,
  );
  if (brand != null) {
    await tester.enterText(
      find.byKey(const ValueKey('nutrition-entry-brand')),
      brand,
    );
  }
  await tester.enterText(
    find.byKey(const ValueKey('nutrition-entry-amount')),
    amount,
  );
  await tester.enterText(
    find.byKey(const ValueKey('nutrition-entry-kcal')),
    kcal,
  );
  tester.testTextInput.hide();
  await tester.pumpAndSettle();
  await tester.tap(find.text('Übernehmen'));
  await tester.pumpAndSettle();
}
