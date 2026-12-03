import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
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

const _accountId = '00000000-0000-4000-8000-000000000008';
const _today = '2026-10-12';
const _yesterday = '2026-10-11';
const _bls = NutritionSource(provider: 'BLS 4.0', basisGrams: 100);

/// „Mahlzeit wie immer“ (J8): „+“ in „Zuletzt verwendet“ trägt die gewohnte
/// Menge ohne Mengenschritt ein; die Zuletzt-Liste steht auch bei großer
/// Schrift früh im Sheet.
void main() {
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  group('„+“ in „Zuletzt verwendet“', () {
    testWidgets('adds the usual amount to the meal without the amount step, '
        'closes the sheet and names the entry', (tester) async {
      final vm = await _pump(tester, seed: _seedHistory);
      await tester.tap(find.byKey(const ValueKey('meal-add-snacks')));
      await tester.pumpAndSettle();

      await tester.tap(_quickAdd('Skyr natur'));
      await tester.pump();
      // Kein Mengenschritt dazwischen.
      expect(find.byKey(const ValueKey('nutrition-amount-food')), findsNothing);
      await tester.pumpAndSettle();

      final added = vm.snapshot!.day.entries.singleWhere(
        (entry) => entry.productName == 'Skyr natur',
      );
      expect(added.meal, NutritionMeal.snacks);
      expect(added.amountGrams, 250);
      expect(added.pieceCount, isNull);
      expect(added.source?.provider, 'BLS 4.0');
      expect(vm.statusMessage, 'Skyr natur · 250 g zu den Snacks hinzugefügt.');
      expect(
        find.byKey(const ValueKey('nutrition-entry-close')),
        findsNothing,
        reason: 'Ohne „Mehrere hinzufügen“ schließt das Sheet.',
      );
    });

    testWidgets('keeps a piece amount and a manual food manual', (
      tester,
    ) async {
      final vm = await _pump(tester, seed: _seedHistory);
      await tester.tap(find.byKey(const ValueKey('meal-add-breakfast')));
      await tester.pumpAndSettle();
      await tester.tap(_quickAdd('Hühnerei'));
      await tester.pumpAndSettle();

      final egg = vm.snapshot!.day.entries.singleWhere(
        (entry) => entry.productName == 'Hühnerei',
      );
      expect(egg.meal, NutritionMeal.breakfast);
      expect(egg.pieceCount, 2);
      expect(egg.amountGrams, 120);
      expect(vm.statusMessage, 'Hühnerei · 2 Stück zum Frühstück hinzugefügt.');

      await tester.tap(find.byKey(const ValueKey('meal-add-breakfast')));
      await tester.pumpAndSettle();
      await tester.tap(_quickAdd('Haferflocken mit Joghurt'));
      await tester.pumpAndSettle();
      final oats = vm.snapshot!.day.entries.singleWhere(
        (entry) => entry.productName == 'Haferflocken mit Joghurt',
      );
      expect(oats.source, isNull);
      expect(oats.amountGrams, 80);
    });

    testWidgets('a tap on the row still opens the amount step', (tester) async {
      final vm = await _pump(tester, seed: _seedHistory);
      await tester.tap(find.byKey(const ValueKey('meal-add-snacks')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('nutrition-recent-Skyr natur')),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('nutrition-amount-food')),
        findsOneWidget,
      );
      expect(
        vm.snapshot!.day.entries.where((e) => e.productName == 'Skyr natur'),
        isEmpty,
      );
    });

    testWidgets('with „Mehrere hinzufügen“ the sheet stays open for the next '
        'one', (tester) async {
      final vm = await _pump(tester, seed: _seedHistory);
      await tester.tap(find.byKey(const ValueKey('meal-add-snacks')));
      await tester.pumpAndSettle();
      final several = find.byKey(const ValueKey('nutrition-add-several'));
      await tester.ensureVisible(several);
      await tester.pumpAndSettle();
      await tester.tap(several);
      await tester.pumpAndSettle();
      await tester.ensureVisible(_quickAdd('Skyr natur'));
      await tester.pumpAndSettle();

      await tester.tap(_quickAdd('Skyr natur'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('nutrition-entry-done')),
        findsOneWidget,
      );
      await tester.tap(_quickAdd('Nudeln'));
      await tester.pumpAndSettle();

      final snacks = [
        for (final entry in vm.snapshot!.day.entries)
          if (entry.meal == NutritionMeal.snacks) entry.productName,
      ];
      expect(snacks, ['Skyr natur', 'Nudeln']);
      expect(
        find.byKey(const ValueKey('nutrition-entry-done')),
        findsOneWidget,
      );
    });

    testWidgets('two fast taps add once and leave no error', (tester) async {
      final vm = await _pump(tester, seed: _seedHistory);
      await tester.tap(find.byKey(const ValueKey('meal-add-snacks')));
      await tester.pumpAndSettle();
      final several = find.byKey(const ValueKey('nutrition-add-several'));
      await tester.ensureVisible(several);
      await tester.pumpAndSettle();
      await tester.tap(several);
      await tester.pumpAndSettle();
      await tester.ensureVisible(_quickAdd('Skyr natur'));
      await tester.pumpAndSettle();

      await tester.tap(_quickAdd('Skyr natur'));
      await tester.tap(_quickAdd('Skyr natur'));
      await tester.pumpAndSettle();

      expect(
        vm.snapshot!.day.entries.where((e) => e.productName == 'Skyr natur'),
        hasLength(1),
      );
      expect(vm.errorMessage, isNull);
      expect(find.byType(GainerErrorText), findsNothing);
    });

    testWidgets('VoiceOver names food, amount and meal; the target is at '
        'least 44 pt', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, seed: _seedHistory);
      await tester.tap(find.byKey(const ValueKey('meal-add-breakfast')));
      await tester.pumpAndSettle();

      expect(
        find.bySemanticsLabel('Hühnerei, 2 Stück, zum Frühstück hinzufügen'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          'Haferflocken mit Joghurt, 80 Gramm, zum Frühstück hinzufügen',
        ),
        findsOneWidget,
      );
      final size = tester.getSize(_quickAdd('Hühnerei'));
      expect(size.width, greaterThanOrEqualTo(44));
      expect(size.height, greaterThanOrEqualTo(44));
      handle.dispose();
    });

    testWidgets('the full list under „Alle anzeigen“ offers „+“ too', (
      tester,
    ) async {
      final vm = await _pump(
        tester,
        seed: (repository) async {
          await _seedHistory(repository);
          for (final name in ['Apfel', 'Birne', 'Kiwi', 'Mango']) {
            await repository.saveEntry(
              _yesterday,
              _entry(name, NutritionMeal.snacks, grams: 150, kcal: 50),
            );
          }
        },
      );
      await tester.tap(find.byKey(const ValueKey('meal-add-snacks')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('nutrition-mode-recent')));
      await tester.pumpAndSettle();

      final pasta = _quickAdd('Nudeln');
      await tester.ensureVisible(pasta);
      await tester.pumpAndSettle();
      await tester.tap(pasta);
      await tester.pumpAndSettle();
      // Nudeln gab es heute schon zu Mittag; neu ist der Snack.
      expect(
        vm.snapshot!.day.entries
            .singleWhere(
              (e) =>
                  e.productName == 'Nudeln' && e.meal == NutritionMeal.snacks,
            )
            .amountGrams,
        200,
      );
    });
  });

  group('„Zuletzt verwendet“ early in the sheet', () {
    testWidgets('recent foods follow search and tiles; „Mehrere hinzufügen“ '
        'comes after the list', (tester) async {
      await _pump(tester, seed: _seedHistory);
      await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
      await tester.pumpAndSettle();

      double top(String key) => tester.getTopLeft(find.byKey(ValueKey(key))).dy;
      // 10 Uhr: Frühstück, dort zuerst die Haferflocken.
      final first = top('nutrition-recent-Haferflocken mit Joghurt');
      expect(top('nutrition-mode-manual'), lessThan(first));
      expect(first, lessThan(top('nutrition-mode-salt')));
      expect(
        top('nutrition-mode-salt'),
        lessThan(top('nutrition-add-several')),
      );
    });

    testWidgets('text size 2: the sheet scrolls through without overflow', (
      tester,
    ) async {
      await _pump(
        tester,
        seed: _seedHistory,
        scale: 2,
        size: const Size(390, 844),
      );
      await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
      await tester.pumpAndSettle();
      for (final key in [
        'nutrition-search-barcode',
        'nutrition-recent-add-Haferflocken mit Joghurt',
        'nutrition-recent-add-Hühnerei',
        'nutrition-mode-salt',
        'nutrition-add-several',
      ]) {
        await _scrollTo(tester, key);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('the search field has a barcode button; offline it is off', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, seed: _seedHistory);
      await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
      await tester.pumpAndSettle();

      final barcode = find.byKey(const ValueKey('nutrition-search-barcode'));
      expect(barcode, findsOneWidget);
      final field = tester.getRect(
        find.byKey(const ValueKey('nutrition-mode-search')),
      );
      final button = tester.getRect(barcode);
      expect(button.center.dy, closeTo(field.center.dy, 1));
      expect(button.right, lessThanOrEqualTo(field.right + 0.5));
      expect(button.height, greaterThanOrEqualTo(44));
      // Ohne Online-Anbindung wie die Kachel gesperrt.
      expect(
        tester.getSemantics(barcode),
        isSemantics(
          label: 'Barcode scannen',
          isButton: true,
          hasEnabledState: true,
          isEnabled: false,
        ),
      );
      // Die Kachel bleibt.
      final tile = find.byKey(const ValueKey('nutrition-mode-barcode'));
      expect(tile, findsOne);
      // Gesperrtes ist blasser als Hinweise (disabledText).
      final colors = GainerDesign.colorsOf(tester.element(barcode));
      Color iconColor(Finder of) => tester
          .widget<Icon>(find.descendant(of: of, matching: find.byType(Icon)))
          .color!;
      expect(iconColor(barcode), colors.disabledText);
      expect(iconColor(tile), colors.disabledText);
      expect(
        tester
            .widget<Text>(
              find.descendant(of: tile, matching: find.byType(Text)),
            )
            .style!
            .color,
        colors.disabledText,
      );
      handle.dispose();
    });
  });

  group('Stück im Formular', () {
    testWidgets('the computed amount is a result row, not a field, and has '
        'no formula footnote', (tester) async {
      await _pump(tester);
      await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('nutrition-mode-manual')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('nutrition-entry-amount')), findsOne);

      await tester.tap(find.byKey(const ValueKey('nutrition-piece-toggle')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('nutrition-piece-grams')),
        '60',
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('nutrition-entry-amount')),
        findsNothing,
      );
      final result = find.byKey(const ValueKey('nutrition-piece-result'));
      expect(
        find.descendant(of: result, matching: find.text('= 60 g')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: result, matching: find.byType(EditableText)),
        findsNothing,
      );
      expect(find.textContaining('Menge = Anzahl'), findsNothing);

      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('nutrition-piece-count')),
          matching: find.byKey(const ValueKey('piece-plus')),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: result, matching: find.text('= 120 g')),
        findsOneWidget,
      );

      // Ausschalten: wieder ein Feld mit der berechneten Menge.
      await tester.tap(find.byKey(const ValueKey('nutrition-piece-toggle')));
      await tester.pumpAndSettle();
      expect(result, findsNothing);
      expect(
        tester
            .widget<CupertinoTextField>(
              find.byKey(const ValueKey('nutrition-entry-amount')),
            )
            .controller!
            .text,
        '120',
      );
    });

    testWidgets('clearing the count to type a new one keeps the group open; '
        'typing grams still closes it', (tester) async {
      await _pump(tester);
      await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('nutrition-mode-manual')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('nutrition-piece-toggle')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('nutrition-piece-grams')),
        '60',
      );
      await tester.pumpAndSettle();
      final count = find.byKey(const ValueKey('piece-count-field'));
      expect(tester.widget<CupertinoTextField>(count).controller!.text, '1');

      // „1“ löschen, um „2“ zu tippen: Feld und Gruppe bleiben.
      await tester.enterText(count, '');
      await tester.pumpAndSettle();
      expect(count, findsOneWidget);
      expect(find.byKey(const ValueKey('nutrition-piece-grams')), findsOne);
      await tester.enterText(count, '2');
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('nutrition-piece-result')),
          matching: find.text('= 120 g'),
        ),
        findsOneWidget,
      );

      // Wer statt der Anzahl Gramm tippt, gibt die Menge nicht mehr in
      // Stück an.
      await tester.enterText(count, '');
      await tester.pumpAndSettle();
      final amount = find.byKey(const ValueKey('nutrition-entry-amount'));
      await tester.enterText(amount, '150');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('nutrition-piece-grams')), findsNothing);
      expect(count, findsNothing);
      expect(tester.widget<CupertinoTextField>(amount).controller!.text, '150');
    });
  });

  group('Fußnoten und Großschrift', () {
    testWidgets('salt has no calorie footnote', (tester) async {
      await _pump(tester);
      await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
      await tester.pumpAndSettle();
      final salt = find.byKey(const ValueKey('nutrition-mode-salt'));
      await tester.ensureVisible(salt);
      await tester.pumpAndSettle();
      await tester.tap(salt);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('nutrition-salt-0.5')), findsOneWidget);
      expect(find.textContaining('nicht zu den Kalorien'), findsNothing);
    });

    for (final scale in [1.3, 1.5, 2.0]) {
      // Die Mahlzeiten tragen „+“ im Kopf (R5 E #6); die Zeilenaktion mit
      // Aktionssymbol bleibt für die Bestandteile eines Gerichts.
      testWidgets('text size $scale keeps „+“ on the line of '
          '„Bestandteil hinzufügen“', (tester) async {
        await _pump(
          tester,
          seed: _seedHistory,
          scale: scale,
          size: const Size(320, 2400),
        );
        await tester.tap(find.byKey(const ValueKey('nutrition-more-menu')));
        await tester.pumpAndSettle();
        final planning = find.text('Gerichte und Vorlagen verwalten');
        await tester.ensureVisible(planning);
        await tester.pumpAndSettle();
        await tester.tap(planning);
        await tester.pumpAndSettle();
        final create = find.text('Neues Gericht anlegen');
        await tester.ensureVisible(create);
        await tester.pumpAndSettle();
        await tester.tap(create);
        await tester.pumpAndSettle();
        final add = find.byKey(const ValueKey('meal-component-add'));
        await tester.ensureVisible(add);
        await tester.pumpAndSettle();

        final icon = tester.getRect(
          find.descendant(of: add, matching: find.byIcon(CupertinoIcons.add)),
        );
        final label = tester.getRect(
          find.descendant(
            of: add,
            matching: find.textContaining('Bestandteil hinzufügen'),
          ),
        );
        // Symbol und Wort teilen sich die erste Zeile.
        expect(icon.top, greaterThanOrEqualTo(label.top - 0.5));
        expect(icon.bottom, lessThanOrEqualTo(label.bottom + 0.5));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('text size 2 shows the amount button without a lone „+“', (
      tester,
    ) async {
      await _pump(
        tester,
        seed: _seedHistory,
        scale: 2,
        size: const Size(390, 844),
      );
      await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
      await tester.pumpAndSettle();
      await _scrollTo(tester, 'nutrition-recent-Haferflocken mit Joghurt');
      await tester.tap(
        find.byKey(const ValueKey('nutrition-recent-Haferflocken mit Joghurt')),
      );
      await tester.pumpAndSettle();

      await _scrollTo(tester, 'nutrition-amount-add');
      final button = find.byKey(const ValueKey('nutrition-amount-add'));
      expect(
        find.descendant(of: button, matching: find.byType(Icon)),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('„Fertig“ bei „Mehrere hinzufügen“', () {
    testWidgets('is a filled capsule on the start page and gives way to the '
        'page action on tool pages', (tester) async {
      await _pump(tester);
      await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
      await tester.pumpAndSettle();
      final several = find.byKey(const ValueKey('nutrition-add-several'));
      await tester.ensureVisible(several);
      await tester.pumpAndSettle();
      await tester.tap(several);
      await tester.pumpAndSettle();

      final done = find.byKey(const ValueKey('nutrition-entry-done'));
      expect(
        tester.widget<GainerPillButton>(done).variant,
        GainerPillVariant.filled,
      );

      await tester.tap(find.byKey(const ValueKey('nutrition-mode-search')));
      await tester.pumpAndSettle();
      expect(done, findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('nutrition-entry-options')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('nutrition-mode-manual')));
      await tester.pumpAndSettle();
      // Die Seite hat ihre eigene gefüllte Hauptaktion.
      expect(done, findsNothing);
      expect(find.byKey(const ValueKey('nutrition-entry-save')), findsOne);
    });
  });
}

Finder _quickAdd(String name) =>
    find.byKey(ValueKey('nutrition-recent-add-$name'));

/// Lazy-Listen bauen nur sichtbare Zeilen: erst in der vordersten
/// senkrechten Liste (im Sheet) zur Zeile scrollen.
Future<void> _scrollTo(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key)).hitTestable();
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
  await tester.pumpAndSettle();
  expect(finder, findsOneWidget);
}

Future<void> _seedHistory(NutritionRepository repository) async {
  await repository.saveEntry(
    _yesterday,
    _entry(
      'Skyr natur',
      NutritionMeal.snacks,
      grams: 250,
      kcal: 63,
      protein: 11,
    ),
  );
  await repository.saveEntry(
    _yesterday,
    _entry(
      'Hühnerei',
      NutritionMeal.breakfast,
      grams: 120,
      kcal: 137,
      pieces: 2,
      pieceGrams: 60,
    ),
  );
  await repository.saveEntry(
    _yesterday,
    _entry(
      'Haferflocken mit Joghurt',
      NutritionMeal.breakfast,
      grams: 80,
      kcal: 152,
      source: null,
    ),
  );
  // Heute zuletzt verwendet, aber nie als Snack.
  await repository.saveEntry(
    _today,
    _entry('Nudeln', NutritionMeal.lunch, grams: 200, kcal: 150),
  );
}

var _nextId = 300;

NutritionEntry _entry(
  String name,
  NutritionMeal meal, {
  required double grams,
  required double kcal,
  double? protein,
  double? pieces,
  double? pieceGrams,
  NutritionSource? source = _bls,
}) => NutritionEntry(
  entryId: '00000000-0000-4000-8000-${(_nextId++).toString().padLeft(12, '0')}',
  meal: meal,
  position: 0,
  productName: name,
  brand: null,
  amountGrams: grams,
  per100Grams: NutritionTotals(kilocalories: kcal, proteinGrams: protein),
  source: source,
  pieceGrams: pieceGrams,
  pieceCount: pieces,
);

Future<NutritionViewModel> _pump(
  WidgetTester tester, {
  Future<void> Function(NutritionRepository repository)? seed,
  double scale = 1,
  Size size = const Size(390, 2400),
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
  // Über `builder`, damit auch Sheets über dem Screen die Schriftgröße
  // erben.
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
