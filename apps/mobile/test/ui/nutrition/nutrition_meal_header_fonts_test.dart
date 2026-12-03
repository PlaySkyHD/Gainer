// Mahlzeitkopf mit „+“ in echten Schriften (Geist): Auf 320 pt bricht der
// Name einer Mahlzeit bis Textgröße 2,0 nie mitten im Wort, und nichts läuft
// über (R5 E #6, H.1 Punkt 2). Keine Goldens in dieser Datei: Nach
// `loadGainerFonts` bleiben die echten Schriften für die ganze Datei aktiv.
import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_screen.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_view_model.dart';

import '../core/real_fonts.dart';

const _accountId = '00000000-0000-4000-8000-000000000045';
const _today = '2026-10-12';
const _names = {
  NutritionMeal.breakfast: 'Frühstück',
  NutritionMeal.lunch: 'Mittagessen',
  NutritionMeal.dinner: 'Abendessen',
  NutritionMeal.snacks: 'Snacks',
};

void main() {
  setUpAll(loadGainerFonts);

  // 1,29 liegt knapp unter der Schwelle des Kalorienbogens (1,3).
  for (final scale in [1.0, 1.29, 1.5, 2.0]) {
    testWidgets('320 pt, Textgröße $scale: Name in einer Zeile, „+“ rechts', (
      tester,
    ) async {
      await _pump(tester, scale);

      for (final meal in NutritionMeal.values) {
        final add = find.byKey(ValueKey('meal-add-${meal.name}'));
        await tester.scrollUntilVisible(
          add,
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        final title = _names[meal]!;
        final titleRect = tester.getRect(find.text(title));
        // `headline`: 22 pt Zeilenhöhe bei Textgröße 1.
        expect(
          titleRect.height,
          lessThan(22 * scale * 1.5),
          reason: '$title bricht bei $scale um',
        );
        final key = tester.getRect(add);
        // Die Taste steht rechts vom Namen oder in der Zeile darunter.
        expect(
          key.left > titleRect.right || key.top >= titleRect.bottom,
          isTrue,
          reason: title,
        );
        expect(key.width, greaterThanOrEqualTo(44), reason: title);
        expect(key.right, lessThanOrEqualTo(320 - 16 + 0.5), reason: title);
      }
      expect(tester.takeException(), isNull);
    });
  }
}

/// Tag mit vierstelligen Kalorien im Mittagessen („1.234 kcal“) und je einem
/// Eintrag in den übrigen Mahlzeiten.
Future<void> _pump(WidgetTester tester, double scale) async {
  tester.view.physicalSize = const Size(320, 700);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final database = LocalDatabase(NativeDatabase.memory());
  addTearDown(database.close);
  var nextId = 500;
  String id() =>
      '00000000-0000-4000-8000-${(nextId++).toString().padLeft(12, '0')}';
  final repository = NutritionRepository(
    store: LocalSyncStore(database: database, accountId: _accountId),
    ids: id,
    clock: () => DateTime.utc(2026, 10, 12, 10),
  );
  for (final (meal, kcal) in [
    (NutritionMeal.breakfast, 380.0),
    (NutritionMeal.lunch, 1234.0),
    (NutritionMeal.dinner, 864.0),
    (NutritionMeal.snacks, 269.0),
  ]) {
    await repository.saveEntry(
      _today,
      NutritionEntry(
        entryId: id(),
        meal: meal,
        position: 0,
        productName: 'Hähnchenbrust mit Reis',
        brand: null,
        amountGrams: 100,
        per100Grams: NutritionTotals(kilocalories: kcal),
        source: null,
      ),
    );
  }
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
        child: GainerDesign(child: child!),
      ),
      home: NutritionScreen(viewModel: viewModel),
    ),
  );
  await viewModel.load();
  await tester.pumpAndSettle();
}
