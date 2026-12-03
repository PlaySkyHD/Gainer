// Hierarchie im Hinzufügen-Sheet und in „Gerichte und Vorlagen“ (R5 E #1,
// E #6): Abschnittsköpfe sind Sans-Titel, Speisen, Gerichte und Vorlagen
// stehen als Inhaltszeilen in 600, Zeilenaktionen und Verweise in 500.
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/nutrition/bls_food_catalog.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_screen.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_view_model.dart';

const _accountId = '00000000-0000-4000-8000-000000000043';
const _today = '2026-10-12';
const _yesterday = '2026-10-11';
const _bls = NutritionSource(provider: 'BLS 4.0', basisGrams: 100);
const _recentNames = [
  'Lachsfilet',
  'Banane',
  'Skyr natur',
  'Brokkoli',
  'Reis',
  'Apfel',
];

var _nextId = 100;

String _id(int value) =>
    '00000000-0000-4000-8000-${value.toString().padLeft(12, '0')}';

NutritionEntry _entry(String name, NutritionMeal meal) => NutritionEntry(
  entryId: _id(_nextId++),
  meal: meal,
  position: 0,
  productName: name,
  brand: null,
  amountGrams: 100,
  per100Grams: const NutritionTotals(
    kilocalories: 120,
    proteinGrams: 10,
    carbohydrateGrams: 20,
    fatGrams: 5,
  ),
  source: _bls,
);

FontWeight? _weightOf(WidgetTester tester, Finder text) =>
    tester.widget<Text>(text).style?.fontWeight;

Finder _verticalScrollable() => find.byWidgetPredicate(
  (widget) =>
      widget is Scrollable && widget.axisDirection == AxisDirection.down,
);

/// Erste Zeile von „Zuletzt verwendet“.
Finder _firstRecentRow() => find
    .byWidgetPredicate(
      (widget) =>
          widget is GainerListRow &&
          widget.key is ValueKey<String> &&
          (widget.key! as ValueKey<String>).value.startsWith(
            'nutrition-recent-',
          ),
    )
    .first;

void main() {
  testWidgets('Startseite: „Zuletzt verwendet“ als Titel, Speisen in 600, '
      '„Alle anzeigen“ in 500', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester);
    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();

    final title = find.text('Zuletzt verwendet');
    expect(
      find.ancestor(of: title, matching: find.byType(GainerSectionTitle)),
      findsOneWidget,
    );
    expect(
      tester.getSemantics(title),
      isSemantics(label: 'Zuletzt verwendet', isHeader: true),
    );
    final recent = tester.widget<GainerListRow>(_firstRecentRow());
    expect(
      _weightOf(
        tester,
        find.descendant(
          of: _firstRecentRow(),
          matching: find.text(recent.title),
        ),
      ),
      FontWeight.w600,
    );
    final showAll = find.byKey(const ValueKey('nutrition-mode-recent'));
    expect(tester.widget<GainerTextAction>(showAll).chevron, isTrue);
    expect(
      _weightOf(
        tester,
        find.descendant(of: showAll, matching: find.text('Alle anzeigen')),
      ),
      FontWeight.w500,
    );
    handle.dispose();
  });

  testWidgets('Gespeicherte Gerichte: Gerichte in 600, „Neues Gericht '
      'anlegen“ in 500', (tester) async {
    await _pump(tester);
    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();
    final meals = find.byKey(const ValueKey('nutrition-mode-meals'));
    await tester.scrollUntilVisible(
      meals,
      200,
      scrollable: _verticalScrollable().last,
    );
    await tester.pumpAndSettle();
    await tester.tap(meals);
    await tester.pumpAndSettle();

    expect(
      _weightOf(tester, find.text('Overnight Oats').last),
      FontWeight.w600,
    );
    expect(
      _weightOf(tester, find.text('Neues Gericht anlegen').last),
      FontWeight.w500,
    );
  });

  testWidgets('Suche: Treffer in 600', (tester) async {
    await _pump(
      tester,
      localFoods: BlsFoodCatalog.fromIndex(
        parseBlsCatalog(File(BlsFoodCatalog.asset).readAsStringSync()),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nutrition-mode-search')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('nutrition-entry-search')),
      'Haferflocken',
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    // Nur Treffer im Sheet, nicht die Tagebuchzeile darunter.
    final rows = find.descendant(
      of: find.byType(GainerSheetFrame).last,
      matching: find.byType(GainerListRow),
    );
    expect(rows, findsWidgets);
    final first = tester.widget<GainerListRow>(rows.first);
    expect(
      _weightOf(
        tester,
        find.descendant(of: rows.first, matching: find.text(first.title)),
      ),
      FontWeight.w600,
    );
  });

  testWidgets('Gerichte und Vorlagen: Inhalte in 600, Aktionen in 500', (
    tester,
  ) async {
    await _pump(tester, withTemplate: true);
    await tester.tap(find.byKey(const ValueKey('nutrition-more-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gerichte und Vorlagen verwalten'));
    await tester.pumpAndSettle();

    expect(
      _weightOf(tester, find.text('Overnight Oats').last),
      FontWeight.w600,
    );
    expect(_weightOf(tester, find.text('Trainingstag').last), FontWeight.w600);
    expect(
      _weightOf(tester, find.text('Neues Gericht anlegen').last),
      FontWeight.w500,
    );
    expect(
      _weightOf(tester, find.text('Heute als Vorlage speichern').last),
      FontWeight.w500,
    );
  });
}

/// Sechs Lebensmittel von gestern („Alle anzeigen“ ab dem sechsten), ein
/// Eintrag heute, das Gericht „Overnight Oats“ und auf Wunsch eine
/// Tagesvorlage.
Future<void> _pump(
  WidgetTester tester, {
  LocalFoodCatalog? localFoods,
  bool withTemplate = false,
}) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final database = LocalDatabase(NativeDatabase.memory());
  addTearDown(database.close);
  var nextId = 500;
  final repository = NutritionRepository(
    store: LocalSyncStore(database: database, accountId: _accountId),
    ids: () => _id(nextId++),
    clock: () => DateTime.utc(2026, 10, 12, 10),
    localFoods: localFoods,
  );
  for (final name in _recentNames) {
    await repository.saveEntry(_yesterday, _entry(name, NutritionMeal.lunch));
  }
  await repository.saveEntry(
    _today,
    _entry('Haferflocken', NutritionMeal.breakfast),
  );
  await repository.saveReusableMeal(
    ReusableMeal(
      name: 'Overnight Oats',
      description: null,
      preparationNotes: null,
      standardPortion: 1,
      components: [
        ReusableMealComponent(
          componentId: _id(90),
          position: 0,
          name: 'Haferflocken',
          brand: null,
          amountGrams: 60,
          per100Grams: const NutritionTotals(kilocalories: 370),
          source: null,
        ),
      ],
    ),
  );
  if (withTemplate) {
    await repository.saveDayAsTemplate(
      _today,
      name: 'Trainingstag',
      dayKind: NutritionDayKind.training,
    );
  }
  final viewModel = NutritionViewModel(
    repository: repository,
    localDate: _today,
  );
  addTearDown(viewModel.dispose);
  await tester.pumpWidget(
    CupertinoApp(
      builder: (context, child) => GainerDesign(child: child!),
      home: NutritionScreen(viewModel: viewModel),
    ),
  );
  await viewModel.load();
  await tester.pumpAndSettle();
}
