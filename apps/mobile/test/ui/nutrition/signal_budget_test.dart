// Signal-Zählung für Essen (Spec 1, Grundsatz 1; 9.4, 9.5; 12.1, Punkt 4;
// R5 E „Signalbudget nach R5“, H.1 Punkt 4).
//
// - Essen-Tag: „+“ in der Leiste (Signaltaste) und Kalorienbogen, also zwei
//   Gruppen, kein Glow, in Graphit und Mitternacht dunkel. Die „+“ der
//   Mahlzeitköpfe sind tonal. Über dem Ziel trägt der Bogen Warnfarbe statt
//   Signal.
// - Hinzufügen-Sheet: Startseite ohne Signal, im Modus „Mehrere“ nur
//   „Fertig“, im Mengenschritt nur „Zum … hinzufügen“.
//
// Ein Sheet verdeckt den Tag darunter nicht (`Offstage`), deshalb zählen die
// Sheet-Tests nur Flächen im Sheet.
import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_screen.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_view_model.dart';

import '../core/signal_budget.dart';

const _accountId = '00000000-0000-4000-8000-000000000031';
const _today = '2026-10-12';
const _yesterday = '2026-10-11';
const _bls = NutritionSource(provider: 'BLS 4.0', basisGrams: 100);

const _target = NutritionDayTarget(
  inputMode: NutritionTargetInputMode.grams,
  kilocalories: 2400,
  proteinGrams: 165,
  carbohydrateGrams: 260,
  fatGrams: 75,
);

var _nextId = 100;

NutritionEntry _entry(
  String name,
  NutritionMeal meal, {
  required double grams,
  required double kcal,
}) => NutritionEntry(
  entryId: '00000000-0000-4000-8000-${(_nextId++).toString().padLeft(12, '0')}',
  meal: meal,
  position: 0,
  productName: name,
  brand: null,
  amountGrams: grams,
  per100Grams: NutritionTotals(
    kilocalories: kcal,
    proteinGrams: 10,
    carbohydrateGrams: 20,
    fatGrams: 5,
  ),
  source: _bls,
);

void main() {
  for (final (label, world, brightness) in [
    ('Graphit', GainerColorWorlds.signal, Brightness.light),
    ('Mitternacht dunkel', GainerColorWorlds.mitternacht, Brightness.dark),
  ]) {
    testWidgets('$label: Essen-Tag mit „+“ und Kalorienbogen, kein Glow', (
      tester,
    ) async {
      await _pump(tester, kcalToday: 152, world: world, brightness: brightness);

      final budget = countSignalSurfaces(tester);
      expect(budget.keys, 1, reason: '„+“ in der Leiste: $budget');
      expect(budget.progress, 1, reason: 'Kalorienbogen: $budget');
      expect(budget.groups, 2, reason: '$budget');
      expect(countGlows(tester), 0);
      expectSignalBudget(tester);

      // Weiter unten: Die „+“ der Mahlzeiten sind tonal, kein Glow.
      final snacks = find.byKey(const ValueKey('meal-add-snacks'));
      await tester.scrollUntilVisible(
        snacks,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(countSignalSurfaces(tester).keys, lessThanOrEqualTo(1));
      expect(countGlows(tester), 0);
      expectSignalBudget(tester);
    });
  }

  testWidgets('Essen-Tag über dem Ziel: nur noch „+“ in Signal', (
    tester,
  ) async {
    await _pump(tester, kcalToday: 2600, grams: 250);

    final budget = countSignalSurfaces(tester);
    expect(budget.keys, 1, reason: '$budget');
    expect(budget.progress, 0, reason: 'Über dem Ziel Warnfarbe: $budget');
  });

  testWidgets('Hinzufügen-Sheet: Startseite ohne Signal', (tester) async {
    await _pump(tester, kcalToday: 152);
    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();

    expect(_sheetSurfaces(tester), isEmpty);
  });

  testWidgets('Hinzufügen-Sheet „Mehrere“: nur „Fertig“ in Signal', (
    tester,
  ) async {
    await _pump(tester, kcalToday: 152);
    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();
    final several = find.byKey(const ValueKey('nutrition-add-several'));
    await tester.scrollUntilVisible(
      several,
      200,
      scrollable: _verticalScrollable().last,
    );
    await Scrollable.ensureVisible(tester.element(several), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(several);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('nutrition-entry-done')),
      -200,
      scrollable: _verticalScrollable().last,
    );

    expect(_sheetSurfaces(tester), [GainerSignalKind.key]);
  });

  testWidgets('Mengenschritt: nur „Zum … hinzufügen“ in Signal', (
    tester,
  ) async {
    await _pump(tester, kcalToday: 152);
    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();
    // Zuletzt verwendet (von gestern): ein Tipp auf den Namen öffnet den
    // Mengenschritt.
    final sheet = find.byType(GainerSheetFrame).last;
    await tester.tap(
      find.descendant(of: sheet, matching: find.text('Lachsfilet')).first,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('nutrition-amount-add')), findsOneWidget);

    expect(_sheetSurfaces(tester), [GainerSignalKind.key]);
  });
}

/// Arten der sichtbaren Signalflächen im obersten Sheet.
List<GainerSignalKind> _sheetSurfaces(WidgetTester tester) {
  final view = tester.view;
  final screen = Offset.zero & (view.physicalSize / view.devicePixelRatio);
  final sheet = find.byType(GainerSheetFrame).last;
  return [
    for (final element
        in find
            .descendant(of: sheet, matching: find.byType(GainerSignalSurface))
            .evaluate())
      if (element.renderObject case final RenderBox box
          when box.hasSize &&
              !(box.localToGlobal(Offset.zero) & box.size)
                  .intersect(screen)
                  .isEmpty)
        (element.widget as GainerSignalSurface).kind,
  ];
}

Finder _verticalScrollable() => find.byWidgetPredicate(
  (widget) =>
      widget is Scrollable && widget.axisDirection == AxisDirection.down,
);

/// Tag mit Zielen, einem Eintrag von heute und Lachsfilet von gestern
/// (für „Zuletzt verwendet“).
Future<void> _pump(
  WidgetTester tester, {
  required double kcalToday,
  double grams = 100,
  GainerColorWorld world = GainerColorWorlds.standard,
  Brightness brightness = Brightness.light,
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
    ids: () =>
        '00000000-0000-4000-8000-${(nextId++).toString().padLeft(12, '0')}',
    clock: () => DateTime.utc(2026, 10, 12, 10),
  );
  await repository.saveTargets(
    training: _target,
    restDay: _target,
    saltGrams: null,
    fiberGrams: null,
  );
  await repository.saveEntry(
    _yesterday,
    _entry('Lachsfilet', NutritionMeal.dinner, grams: 180, kcal: 202),
  );
  await repository.saveEntry(
    _today,
    _entry(
      'Haferflocken',
      NutritionMeal.breakfast,
      grams: grams,
      kcal: kcalToday * 100 / grams,
    ),
  );
  final viewModel = NutritionViewModel(
    repository: repository,
    localDate: _today,
  );
  addTearDown(viewModel.dispose);
  await tester.pumpWidget(
    CupertinoApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(platformBrightness: brightness),
        child: GainerDesign(colorWorld: world, child: child!),
      ),
      home: NutritionScreen(viewModel: viewModel),
    ),
  );
  await viewModel.load();
  await tester.pumpAndSettle();
}
