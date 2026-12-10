import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_screen.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_view_model.dart';

const _accountId = '00000000-0000-4000-8000-000000000829';
const _missingBarcode = '4000000000017';

/// Gespeicherte Lebensmittel in drei Kategorien, eines aus dem BLS, eines
/// mit Marke und Portion.
Future<void> _seed(NutritionRepository repository) async {
  await repository.savedFoods.save(
    SavedFood(
      name: 'Skyr natur',
      brand: 'Arla',
      category: SavedFoodCategory.dairyEggs,
      per100Grams: const NutritionTotals(kilocalories: 63, proteinGrams: 11),
      portions: const [SavedFoodPortion(label: 'Becher', grams: 150)],
    ),
  );
  await repository.savedFoods.save(
    SavedFood(
      name: 'Apfel, roh',
      category: SavedFoodCategory.fruitVegetables,
      per100Grams: const NutritionTotals(kilocalories: 52),
      source: const SavedFoodSource(
        origin: SavedFoodOrigin.bls,
        provider: 'BLS 4.0',
        code: 'F110100',
      ),
    ),
  );
  await repository.savedFoods.save(
    SavedFood(
      name: 'Proteinriegel',
      category: SavedFoodCategory.snacksSweets,
      per100Grams: const NutritionTotals(kilocalories: 360, proteinGrams: 30),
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

  for (final variant in const [
    (name: 'light', brightness: Brightness.light),
    (name: 'dark', brightness: Brightness.dark),
  ]) {
    testWidgets('saved foods list ${variant.name}', (tester) async {
      await _pump(tester, variant.brightness, seed: _seed);
      await tester.tap(find.byKey(const ValueKey('meal-add-snacks')));
      await tester.pumpAndSettle();
      await _tapRow(tester, 'nutrition-mode-saved');

      await expectLater(
        find.byType(CupertinoApp),
        matchesGoldenFile('goldens/nutrition_saved_list_${variant.name}.png'),
      );
    }, tags: ['golden']);
  }

  testWidgets('saved foods empty light', (tester) async {
    await _pump(tester, Brightness.light);
    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();
    await _tapRow(tester, 'nutrition-mode-saved');

    await expectLater(
      find.byType(CupertinoApp),
      matchesGoldenFile('goldens/nutrition_saved_empty_light.png'),
    );
  }, tags: ['golden']);

  testWidgets('amount step with bookmark light', (tester) async {
    await _pump(tester, Brightness.light, seed: _seed);
    await tester.tap(find.byKey(const ValueKey('meal-add-snacks')));
    await tester.pumpAndSettle();
    await _tapRow(tester, 'nutrition-mode-saved');
    await _tapRow(tester, 'saved-food-Skyr natur');

    await expectLater(
      find.byType(CupertinoApp),
      matchesGoldenFile('goldens/nutrition_saved_amount_light.png'),
    );
  }, tags: ['golden']);

  testWidgets('barcode offline not found light', (tester) async {
    await _pump(tester, Brightness.light, capture: _Capture(_missingBarcode));
    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();
    await _tapRow(tester, 'nutrition-mode-barcode');

    await expectLater(
      find.byType(CupertinoApp),
      matchesGoldenFile('goldens/nutrition_saved_barcode_missed_light.png'),
    );
  }, tags: ['golden']);

  testWidgets('own food form with error light', (tester) async {
    await _pump(tester, Brightness.light);
    await _openLibrary(tester);
    await tester.tap(find.byKey(const ValueKey('library-food-new')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('saved-food-name')),
      'Haferriegel',
    );
    await tester.enterText(
      find.byKey(const ValueKey('saved-food-kcal')),
      '1200',
    );
    await tester.tap(find.byKey(const ValueKey('saved-food-brand')));
    await tester.pumpAndSettle();
    tester.testTextInput.hide();
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(CupertinoApp),
      matchesGoldenFile('goldens/nutrition_saved_form_error_light.png'),
    );
  }, tags: ['golden']);

  testWidgets('library light', (tester) async {
    await _pump(tester, Brightness.light, seed: _seed);
    await _openLibrary(tester);

    await expectLater(
      find.byType(CupertinoApp),
      matchesGoldenFile('goldens/nutrition_library_light.png'),
    );
  }, tags: ['golden']);
}

/// Erst zur Zeile scrollen, sie mittig ausrichten, dann tippen.
Future<void> _tapRow(WidgetTester tester, String key) async {
  final row = find.byKey(ValueKey(key));
  await tester.scrollUntilVisible(
    row,
    100,
    scrollable: find
        .byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.down,
        )
        .last,
  );
  await Scrollable.ensureVisible(tester.element(row), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(row);
  await tester.pumpAndSettle();
}

Future<void> _openLibrary(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('nutrition-more-menu')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Bibliothek'));
  await tester.pumpAndSettle();
}

Future<void> _pump(
  WidgetTester tester,
  Brightness brightness, {
  Future<void> Function(NutritionRepository repository)? seed,
  CapturePlatform? capture,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final database = LocalDatabase(NativeDatabase.memory());
  addTearDown(database.close);
  var nextId = 900;
  final repository = NutritionRepository(
    store: LocalSyncStore(database: database, accountId: _accountId),
    capture: capture,
    ids: () =>
        '00000000-0000-4000-8000-${(nextId++).toString().padLeft(12, '0')}',
    // Feste Uhr mittags, damit Datumsbeschriftungen stabil bleiben.
    clock: () => DateTime.utc(2026, 10, 12, 10),
  );
  await seed?.call(repository);
  final viewModel = NutritionViewModel(
    repository: repository,
    localDate: '2026-10-12',
  );
  addTearDown(viewModel.dispose);
  await tester.pumpWidget(
    CupertinoApp(
      debugShowCheckedModeBanner: false,
      theme: GainerTheme.forBrightness(brightness),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(platformBrightness: brightness),
        child: GainerDesign(child: child!),
      ),
      home: NutritionScreen(viewModel: viewModel),
    ),
  );
  await viewModel.load();
  await tester.pumpAndSettle();
}

class _Capture implements CapturePlatform {
  _Capture(this.barcode);

  final String barcode;

  @override
  Future<String?> scanBarcode() async => barcode;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}
