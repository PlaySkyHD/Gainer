// Mahlzeitkopf mit „+“ (R5 E #1, E #6): Jede Mahlzeit trägt ihren Namen als
// Sans-Titel, rechts die Kalorien und eine tonale Werkzeugtaste „+“. Die
// Zeile „Hinzufügen“ am Ende der Mahlzeit entfällt; Speisen stehen als
// Inhaltszeilen in 600.
import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_screen.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_view_model.dart';

const _accountId = '00000000-0000-4000-8000-000000000041';
const _today = '2026-10-12';
const _yesterday = '2026-10-11';
const _bls = NutritionSource(provider: 'BLS 4.0', basisGrams: 100);
const _severalLabel = 'Mehrere hinzufügen';

var _nextId = 100;

NutritionEntry _entry(
  String name,
  NutritionMeal meal, {
  required double grams,
  required double kcalPer100,
}) => NutritionEntry(
  entryId: '00000000-0000-4000-8000-${(_nextId++).toString().padLeft(12, '0')}',
  meal: meal,
  position: 0,
  productName: name,
  brand: null,
  amountGrams: grams,
  per100Grams: NutritionTotals(
    kilocalories: kcalPer100,
    proteinGrams: 10,
    carbohydrateGrams: 20,
    fatGrams: 5,
  ),
  source: _bls,
);

void main() {
  testWidgets('Kopf jeder Mahlzeit: Titel als Überschrift, kcal und „+“', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester);

    final header = find.ancestor(
      of: find.byKey(const ValueKey('meal-add-breakfast')),
      matching: find.byType(GainerSectionHeader),
    );
    expect(header, findsOneWidget);
    expect(
      find.descendant(of: header, matching: find.text('Frühstück')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: header, matching: find.text('152 kcal')),
      findsOneWidget,
    );
    // Nur der Titel ist Überschrift; Kalorien und Taste sind eigene
    // Elemente und keine Überschrift.
    expect(
      tester.getSemantics(find.text('Frühstück')),
      isSemantics(label: 'Frühstück', isHeader: true),
    );
    expect(
      tester.getSemantics(
        find.descendant(of: header, matching: find.text('152 kcal')),
      ),
      isSemantics(label: '152 kcal', isHeader: false),
    );
    expect(
      tester.getSemantics(find.text('Frühstück')),
      isNot(isSemantics(isButton: true)),
    );

    for (final (meal, label) in [
      (NutritionMeal.breakfast, 'Zum Frühstück hinzufügen'),
      (NutritionMeal.lunch, 'Zum Mittagessen hinzufügen'),
      (NutritionMeal.dinner, 'Zum Abendessen hinzufügen'),
      (NutritionMeal.snacks, 'Zu den Snacks hinzufügen'),
    ]) {
      final add = find.byKey(ValueKey('meal-add-${meal.name}'));
      await tester.scrollUntilVisible(
        add,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      // Tonale Werkzeugtaste 44 × 44, keine Signalfläche.
      final size = tester.getSize(add);
      expect(size.width, greaterThanOrEqualTo(44), reason: label);
      expect(size.height, greaterThanOrEqualTo(44), reason: label);
      expect(
        find.ancestor(of: add, matching: find.byType(GainerSignalSurface)),
        findsNothing,
        reason: label,
      );
      expect(
        tester.getSemantics(add),
        isSemantics(
          isButton: true,
          hasTapAction: true,
          label: label,
          customActions: [const CustomSemanticsAction(label: _severalLabel)],
        ),
        reason: label,
      );
    }
    handle.dispose();
  });

  testWidgets('die Zeile „Hinzufügen“ am Ende der Mahlzeit entfällt', (
    tester,
  ) async {
    await _pump(tester);
    final list = find.byType(Scrollable).first;
    for (final meal in NutritionMeal.values) {
      await tester.scrollUntilVisible(
        find.byKey(ValueKey('meal-add-${meal.name}')),
        200,
        scrollable: list,
      );
      await tester.pumpAndSettle();
      expect(find.text('Hinzufügen'), findsNothing, reason: meal.name);
      expect(
        find.textContaining('Hinzufügen'),
        findsNothing,
        reason: meal.name,
      );
    }
  });

  testWidgets('„+“ der Snacks öffnet das Sheet mit den Snacks vorgewählt', (
    tester,
  ) async {
    // Um 10 Uhr wählte die Tageszeit das Frühstück; das „+“ der Mahlzeit
    // gewinnt.
    final viewModel = await _pump(tester);
    final add = find.byKey(const ValueKey('meal-add-snacks'));
    await tester.scrollUntilVisible(
      add,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await tester.tap(add);
    await tester.pumpAndSettle();

    expect(viewModel.selectedMeal, NutritionMeal.snacks);
    expect(find.byKey(const ValueKey('nutrition-entry-close')), findsOneWidget);
  });

  testWidgets('langes Drücken auf „+“ bietet „Mehrere hinzufügen“ an', (
    tester,
  ) async {
    final viewModel = await _pump(tester);
    final add = find.byKey(const ValueKey('meal-add-lunch'));
    await tester.scrollUntilVisible(
      add,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await tester.longPress(add);
    await tester.pumpAndSettle();
    await tester.tap(find.text(_severalLabel).last);
    await tester.pumpAndSettle();

    expect(viewModel.selectedMeal, NutritionMeal.lunch);
    // Im Modus „Mehrere hinzufügen“ steht „Fertig“ im Kopf.
    expect(find.byKey(const ValueKey('nutrition-entry-done')), findsOneWidget);
  });

  testWidgets('leere Mahlzeit mit Vorschlag zeigt weiter „Wie gestern“', (
    tester,
  ) async {
    await _pump(tester);
    final copy = find.byKey(const ValueKey('meal-copy-dinner'));
    await tester.scrollUntilVisible(
      copy,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('Wie gestern'), findsOneWidget);
    expect(find.byKey(const ValueKey('nutrition-copy-meal')), findsOneWidget);
    expect(find.byKey(const ValueKey('meal-add-dinner')), findsOneWidget);
  });

  testWidgets('Speisen stehen als Inhaltszeilen in 600', (tester) async {
    await _pump(tester);

    final name = tester.widget<Text>(find.text('Haferflocken'));
    expect(name.style?.fontWeight, FontWeight.w600);
  });
}

/// Tag mit Zielen, Haferflocken zum Frühstück und Lachsfilet gestern zum
/// Abendessen (Vorschlag „Wie gestern“ im leeren Abendessen).
Future<NutritionViewModel> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final database = LocalDatabase(NativeDatabase.memory());
  addTearDown(database.close);
  var nextId = 500;
  final repository = NutritionRepository(
    store: LocalSyncStore(database: database, accountId: _accountId),
    ids: () =>
        '00000000-0000-4000-8000-${(nextId++).toString().padLeft(12, '0')}',
    clock: () => DateTime.utc(2026, 10, 12, 10),
  );
  const target = NutritionDayTarget(
    inputMode: NutritionTargetInputMode.grams,
    kilocalories: 2400,
    proteinGrams: 165,
    carbohydrateGrams: 260,
    fatGrams: 75,
  );
  await repository.saveTargets(
    training: target,
    restDay: target,
    saltGrams: null,
    fiberGrams: null,
  );
  await repository.saveEntry(
    _yesterday,
    _entry('Lachsfilet', NutritionMeal.dinner, grams: 180, kcalPer100: 202),
  );
  await repository.saveEntry(
    _today,
    _entry('Haferflocken', NutritionMeal.breakfast, grams: 40, kcalPer100: 380),
  );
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
  return viewModel;
}
