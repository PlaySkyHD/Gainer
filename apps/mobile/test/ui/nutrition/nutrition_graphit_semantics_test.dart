// Semantik der Graphit-Teile im Essen (Spec 12.1, Punkt 3): Anzeigen lesen
// eine Zahl mit Einheit, Kennungen normale Schreibung, Tasten ihre Aktion.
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

import '../core/kennung_finder.dart';

const _accountId = '00000000-0000-4000-8000-000000000032';
const _today = '2026-10-12';
const _bls = NutritionSource(provider: 'BLS 4.0', basisGrams: 100);

void main() {
  testWidgets('„+“ im Kopf ist eine Taste „Lebensmittel hinzufügen“', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester);

    expect(
      tester.getSemantics(find.byKey(const ValueKey('nutrition-add-food'))),
      isSemantics(
        label: 'Lebensmittel hinzufügen',
        isButton: true,
        isEnabled: true,
        hasEnabledState: true,
        hasTapAction: true,
      ),
    );
    handle.dispose();
  });

  testWidgets('Mahlzeitköpfe sind Sans-Titel in normaler Schreibung (R5 D.3)', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester);

    final breakfast = findKennung('Frühstück');
    expect(breakfast, findsOneWidget);
    expect(find.text('FRÜHSTÜCK'), findsNothing);
    // VoiceOver liest die normale Schreibung, nie Versalien.
    expect(find.bySemanticsLabel(RegExp('Frühstück')), findsWidgets);
    expect(find.bySemanticsLabel(RegExp('FRÜHSTÜCK')), findsNothing);
    handle.dispose();
  });

  testWidgets('Mengenschritt: Kalorien und Protein als Anzeigen', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester);
    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();
    expect(findKennung('Zuletzt verwendet'), findsOneWidget);
    await tester.tap(find.text('Skyr natur').last);
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('Kalorien 158 Kilokalorien'), findsOneWidget);
    expect(find.bySemanticsLabel('Protein 27,5 Gramm'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('„+“ in „Zuletzt verwendet“ nennt Menge und Mahlzeit', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester);
    await tester.tap(find.byKey(const ValueKey('meal-add-snacks')));
    await tester.pumpAndSettle();

    expect(
      tester.getSemantics(
        find.byKey(const ValueKey('nutrition-recent-add-Skyr natur')),
      ),
      isSemantics(
        label: 'Skyr natur, 250 Gramm, zu den Snacks hinzufügen',
        isButton: true,
        isEnabled: true,
        hasEnabledState: true,
        hasTapAction: true,
      ),
    );
    handle.dispose();
  });
}

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(393, 1400);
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
  // Skyr gestern als Snack: steht heute unter „Zuletzt verwendet“.
  await repository.saveEntry(
    '2026-10-11',
    NutritionEntry(
      entryId: '00000000-0000-4000-8000-000000000101',
      meal: NutritionMeal.snacks,
      position: 0,
      productName: 'Skyr natur',
      brand: null,
      amountGrams: 250,
      per100Grams: const NutritionTotals(kilocalories: 63, proteinGrams: 11),
      source: _bls,
    ),
  );
  await repository.saveEntry(
    _today,
    NutritionEntry(
      entryId: '00000000-0000-4000-8000-000000000102',
      meal: NutritionMeal.breakfast,
      position: 0,
      productName: 'Haferflocken',
      brand: null,
      amountGrams: 80,
      per100Grams: const NutritionTotals(kilocalories: 370, proteinGrams: 13),
      source: _bls,
    ),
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
}
