import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_screen.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_view_model.dart';

import '../core/real_fonts.dart';

const _accountId = '00000000-0000-4000-8000-000000000010';
const _today = '2026-10-12';

/// Gespeicherte Gerichte mit sichtbarem „+“ (Council R3/R4, Sol): „+“ fügt
/// das Gericht in Standardportion zur gewählten Mahlzeit hinzu, mit
/// Bestätigung und „Rückgängig“; ein Tipp auf die Zeile öffnet die Portion,
/// „Bearbeiten“ liegt nachrangig im Kontext-Sheet.
void main() {
  setUpAll(loadGainerFonts);

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  final plus = find.byKey(const ValueKey('reusable-meal-add-Overnight Oats'));
  final row = find.byKey(const ValueKey('reusable-meal-Overnight Oats'));

  testWidgets('„+“ fügt das Gericht in Standardportion hinzu, schließt das '
      'Sheet und bietet Rückgängig an', (tester) async {
    final vm = await _pump(tester);
    await _openSavedMeals(tester, 'meal-add-breakfast');

    expect(plus, findsOneWidget);
    final size = tester.getSize(plus);
    expect(size.width, greaterThanOrEqualTo(44));
    expect(size.height, greaterThanOrEqualTo(44));
    expect(
      find.byKey(const ValueKey('reusable-meal-edit-Overnight Oats')),
      findsNothing,
      reason: 'Bearbeiten ist nachrangig, kein Knopf neben „+“.',
    );

    await tester.tap(plus);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final breakfast = [
      for (final entry in vm.snapshot!.day.entries)
        if (entry.meal == NutritionMeal.breakfast) entry,
    ];
    expect(breakfast.map((entry) => entry.productName), [
      'Haferflocken',
      'Haferflocken',
      'Milch',
    ]);
    expect(breakfast.last.amountGrams, 200, reason: 'Standardportion 1×.');
    expect(
      vm.statusMessage,
      'Overnight Oats · 1 Portion zum Frühstück hinzugefügt.',
    );
    expect(find.byKey(const ValueKey('nutrition-entry-close')), findsNothing);
    final undo = find.byKey(gainerConfirmationActionKey);
    expect(undo, findsOneWidget);

    await tester.tap(undo);
    await tester.pumpAndSettle();
    expect(
      [
        for (final entry in vm.snapshot!.day.entries)
          if (entry.meal == NutritionMeal.breakfast) entry.entryId,
      ],
      [breakfast.first.entryId],
      reason:
          'Nur die Bestandteile des Gerichts gehen; der frühere Eintrag '
          'bleibt.',
    );
    expect(vm.statusMessage, '2 Einträge entfernt.');
  });

  testWidgets('„+“ folgt der gewählten Mahlzeit; VoiceOver nennt Gericht, '
      'Portion und Mahlzeit', (tester) async {
    final handle = tester.ensureSemantics();
    final vm = await _pump(tester);
    await _openSavedMeals(tester, 'meal-add-snacks');

    expect(
      tester.getSemantics(plus),
      isSemantics(
        label: 'Overnight Oats, 1 Portion, zu den Snacks hinzufügen',
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );
    await tester.tap(plus);
    await tester.pumpAndSettle();
    expect(
      [
        for (final entry in vm.snapshot!.day.entries)
          if (entry.meal == NutritionMeal.snacks) entry.productName,
      ],
      ['Haferflocken', 'Milch'],
    );
    handle.dispose();
  });

  testWidgets('ein Tipp auf die Zeile öffnet weiter die Portion', (
    tester,
  ) async {
    final vm = await _pump(tester);
    await _openSavedMeals(tester, 'meal-add-breakfast');

    await tester.tap(find.text('Overnight Oats'));
    await tester.pumpAndSettle();
    expect(find.text('Overnight Oats übernehmen'), findsOneWidget);
    expect(vm.snapshot!.day.entries, hasLength(1));
  });

  testWidgets('langes Drücken bietet „Bearbeiten“; der Tag bleibt '
      'unverändert', (tester) async {
    final vm = await _pump(tester);
    await _openSavedMeals(tester, 'meal-add-breakfast');

    await tester.longPress(row);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bearbeiten'));
    await tester.pumpAndSettle();
    expect(find.text('Gericht bearbeiten'), findsOneWidget);
    expect(vm.snapshot!.day.entries, hasLength(1));
  });

  testWidgets('VoiceOver erreicht das Kontext-Sheet als Aktion der Zeile', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester);
    await _openSavedMeals(tester, 'meal-add-breakfast');
    final node = tester.getSemantics(
      find.descendant(of: row, matching: find.byType(GainerPressable)).first,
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
    handle.dispose();
  });

  for (final scale in [1.29, 1.5, 2.0]) {
    testWidgets('320 pt bei Textgröße $scale: nichts läuft über, „+“ bleibt '
        '44 pt', (tester) async {
      await _pump(tester, scale: scale, size: const Size(320, 640));
      // „+“ der Werkzeugleiste: um 10 Uhr das Frühstück.
      await _openSavedMeals(tester, 'nutrition-add-food');
      expect(tester.takeException(), isNull);
      final size = tester.getSize(plus);
      expect(size.width, greaterThanOrEqualTo(44));
      expect(size.height, greaterThanOrEqualTo(44));
      expect(tester.getRect(plus).right, lessThanOrEqualTo(320));
    });
  }
}

/// Öffnet das Hinzufügen-Sheet über die Taste [mealKey] („+“ im Kopf einer
/// Mahlzeit oder der Werkzeugleiste) und darin „Gespeicherte Gerichte“.
Future<void> _openSavedMeals(WidgetTester tester, String mealKey) async {
  final add = find.byKey(ValueKey(mealKey));
  await tester.ensureVisible(add);
  await tester.pumpAndSettle();
  await tester.tap(add);
  await tester.pumpAndSettle();
  final meals = find.byKey(const ValueKey('nutrition-mode-meals'));
  await tester.scrollUntilVisible(
    meals,
    100,
    scrollable: find
        .byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.down,
        )
        .last,
  );
  await tester.pumpAndSettle();
  await tester.tap(meals);
  await tester.pumpAndSettle();
}

Future<NutritionViewModel> _pump(
  WidgetTester tester, {
  double scale = 1,
  Size size = const Size(390, 2400),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final database = LocalDatabase(NativeDatabase.memory());
  addTearDown(database.close);
  var nextId = 900;
  String id() =>
      '00000000-0000-4000-8000-${(nextId++).toString().padLeft(12, '0')}';
  final repository = NutritionRepository(
    store: LocalSyncStore(database: database, accountId: _accountId),
    ids: id,
    clock: () => DateTime.utc(2026, 10, 12, 10),
  );
  // Schon im Frühstück: dieselben Haferflocken wie im Gericht.
  await repository.saveEntry(
    _today,
    NutritionEntry(
      entryId: id(),
      meal: NutritionMeal.breakfast,
      position: 0,
      productName: 'Haferflocken',
      brand: null,
      amountGrams: 60,
      per100Grams: const NutritionTotals(kilocalories: 370),
      source: null,
    ),
  );
  await repository.saveReusableMeal(
    ReusableMeal(
      name: 'Overnight Oats',
      description: null,
      preparationNotes: null,
      standardPortion: 1,
      components: [
        ReusableMealComponent(
          componentId: id(),
          position: 0,
          name: 'Haferflocken',
          brand: null,
          amountGrams: 60,
          per100Grams: const NutritionTotals(kilocalories: 370),
          source: null,
        ),
        ReusableMealComponent(
          componentId: id(),
          position: 1,
          name: 'Milch',
          brand: null,
          amountGrams: 200,
          per100Grams: const NutritionTotals(kilocalories: 64),
          source: null,
        ),
      ],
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
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: GainerDesign(child: child!),
      ),
      home: NutritionScreen(viewModel: viewModel),
    ),
  );
  await viewModel.load();
  await tester.pumpAndSettle();
  return viewModel;
}
