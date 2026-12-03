import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_screen.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_view_model.dart';

const _accountId = '00000000-0000-4000-8000-000000000007';

/// Montag; gestern ist Sonntag, der 11.
const _today = '2026-10-12';
const _yesterday = '2026-10-11';
const _bls = NutritionSource(provider: 'BLS 4.0', basisGrams: 100);

/// Schnelles Erfassen im Alltag: „Wie gestern“, gewohnte Mengen, Mahlzeit nach
/// Tageszeit, markierte Menge, Protein im Mengenschritt und Rest der Makros.
void main() {
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  group('Wie gestern', () {
    testWidgets('an empty meal today offers yesterday with items and kcal; '
        '„Übernehmen“ copies amounts and keeps a manual entry manual', (
      tester,
    ) async {
      final vm = await _pump(
        tester,
        seed: (repository) async {
          await repository.saveEntry(
            _yesterday,
            _entry(
              'Haferflocken mit Joghurt',
              NutritionMeal.breakfast,
              grams: 300,
              kcal: 152,
              source: null,
            ),
          );
          await repository.saveEntry(
            _yesterday,
            _entry(
              'Hühnerei',
              NutritionMeal.breakfast,
              grams: 120,
              kcal: 140,
              pieces: 2,
              pieceGrams: 60,
            ),
          );
          await repository.saveEntry(
            _yesterday,
            _entry('Reis', NutritionMeal.lunch, grams: 200, kcal: 130),
          );
          await repository.saveEntry(
            _today,
            _entry('Nudeln', NutritionMeal.lunch, grams: 200, kcal: 150),
          );
        },
      );

      final row = find.byKey(const ValueKey('meal-copy-breakfast'));
      expect(row, findsOneWidget);
      expect(
        find.descendant(of: row, matching: find.text('Wie gestern')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: row,
          matching: find.text('Haferflocken mit Joghurt, Hühnerei'),
        ),
        findsOneWidget,
      );
      // 456 + 168 kcal, dieselbe Summe wie im Kopf der Mahlzeit.
      expect(
        find.descendant(of: row, matching: find.textContaining('624 kcal')),
        findsOneWidget,
      );
      // Mittag hat heute schon Einträge, Abend und Snacks keinen Vortag.
      expect(find.byKey(const ValueKey('meal-copy-lunch')), findsNothing);
      expect(find.byKey(const ValueKey('meal-copy-dinner')), findsNothing);
      expect(find.byKey(const ValueKey('meal-copy-snacks')), findsNothing);

      // Die Zeile selbst trägt nichts ein, nur die Pille.
      await tester.tap(find.text('Wie gestern'));
      await tester.pumpAndSettle();
      expect(vm.snapshot!.day.entries, hasLength(1));

      await tester.tap(find.byKey(const ValueKey('nutrition-copy-meal')));
      await tester.pumpAndSettle();

      final breakfast = [
        for (final entry in vm.snapshot!.day.entries)
          if (entry.meal == NutritionMeal.breakfast) entry,
      ]..sort((a, b) => a.position.compareTo(b.position));
      expect(breakfast.map((e) => e.productName), [
        'Haferflocken mit Joghurt',
        'Hühnerei',
      ]);
      expect(breakfast.first.source, isNull);
      expect(breakfast.first.amountGrams, 300);
      expect(breakfast.last.pieceCount, 2);
      expect(breakfast.last.source?.provider, 'BLS 4.0');
      expect(vm.statusMessage, 'Frühstück wie gestern übernommen.');
      expect(row, findsNothing);
    });

    testWidgets('a source meal emptied meanwhile is not reported as copied; '
        'the stale row goes away', (tester) async {
      final porridge = _entry(
        'Haferflocken',
        NutritionMeal.breakfast,
        grams: 80,
        kcal: 370,
      );
      late NutritionRepository repo;
      final vm = await _pump(
        tester,
        seed: (repository) async {
          repo = repository;
          await repository.saveEntry(_yesterday, porridge);
        },
      );
      final row = find.byKey(const ValueKey('meal-copy-breakfast'));
      expect(row, findsOneWidget);

      // Gestern wird anderswo geleert, die Zeile steht noch.
      await repo.removeEntry(_yesterday, porridge.entryId);
      await tester.tap(find.byKey(const ValueKey('nutrition-copy-meal')));
      await tester.pumpAndSettle();

      expect(vm.snapshot!.day.entries, isEmpty);
      expect(vm.statusMessage, isNot('Frühstück wie gestern übernommen.'));
      expect(vm.statusKind, isNot(NutritionStatusKind.success));
      expect(find.text('Frühstück wie gestern übernommen.'), findsNothing);
      expect(row, findsNothing);
      expect(
        find.text('Gestern steht unter Frühstück nichts mehr.'),
        findsOneWidget,
      );
    });

    testWidgets('an older day is named by its weekday', (tester) async {
      await _pump(
        tester,
        seed: (repository) => repository.saveEntry(
          '2026-10-09',
          _entry('Lachsfilet', NutritionMeal.dinner, grams: 180, kcal: 202),
        ),
      );

      expect(find.text('Wie am Freitag'), findsOneWidget);
    });

    testWidgets('the row is hidden next to a day template suggestion and '
        'absent on past days', (tester) async {
      final vm = await _pump(
        tester,
        seed: (repository) async {
          await repository.saveEntry(
            '2026-10-10',
            _entry('Skyr', NutritionMeal.snacks, grams: 250, kcal: 63),
          );
          await repository.saveEntry(
            _yesterday,
            _entry('Skyr', NutritionMeal.snacks, grams: 250, kcal: 63),
          );
          await repository.saveDayAsTemplate(
            _yesterday,
            name: 'Ruhetag',
            dayKind: NutritionDayKind.rest,
          );
        },
      );

      expect(
        find.byKey(const ValueKey('nutrition-template-suggestion')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('meal-copy-snacks')), findsNothing);

      await vm.selectDate(_yesterday);
      await tester.pumpAndSettle();
      await vm.selectDate('2026-10-11');
      await tester.pumpAndSettle();
      expect(vm.snapshot!.previousMeals, isEmpty);
      expect(find.text('Wie gestern'), findsNothing);
    });

    for (final scale in [1.4, 2.0]) {
      testWidgets('text size $scale keeps the row readable without '
          'overflow', (tester) async {
        await _pump(
          tester,
          scale: scale,
          size: const Size(390, 844),
          seed: (repository) => repository.saveEntry(
            _yesterday,
            _entry(
              'Haferflocken mit Joghurt und Beeren',
              NutritionMeal.dinner,
              grams: 300,
              kcal: 152,
            ),
          ),
        );

        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('nutrition-copy-meal')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final row = find.byKey(const ValueKey('meal-copy-dinner'));
        expect(row, findsOneWidget);
        expect(
          find.descendant(of: row, matching: find.textContaining('456 kcal')),
          findsOneWidget,
        );
      });
    }
  });

  group('Zuletzt verwendet with the usual amount', () {
    Future<void> seedHistory(NutritionRepository repository) async {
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

    testWidgets('the snacks sheet lists snacks first with amount and kcal; a '
        'tap opens the amount step at that amount', (tester) async {
      final vm = await _pump(tester, seed: seedHistory);

      await tester.tap(find.byKey(const ValueKey('meal-add-snacks')));
      await tester.pumpAndSettle();

      final skyr = find.byKey(const ValueKey('nutrition-recent-Skyr natur'));
      final pasta = find.byKey(const ValueKey('nutrition-recent-Nudeln'));
      expect(tester.getTopLeft(skyr).dy, lessThan(tester.getTopLeft(pasta).dy));
      expect(find.text('250 g · 158 kcal'), findsOneWidget);

      await tester.tap(skyr);
      await tester.pumpAndSettle();
      expect(_amountField(tester).text, '250');
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('nutrition-amount-kcal')),
          matching: find.text('158'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('nutrition-amount-protein')),
          matching: find.text('27,5'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('nutrition-amount-add')));
      await tester.pumpAndSettle();
      final added = vm.snapshot!.day.entries.firstWhere(
        (entry) => entry.productName == 'Skyr natur',
      );
      expect(added.meal, NutritionMeal.snacks);
      expect(added.amountGrams, 250);
      expect(added.source?.provider, 'BLS 4.0');
    });

    testWidgets('a manual food is listed and added again as manual', (
      tester,
    ) async {
      final vm = await _pump(tester, seed: seedHistory);

      await tester.tap(find.byKey(const ValueKey('meal-add-breakfast')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('nutrition-recent-Haferflocken mit Joghurt')),
      );
      await tester.pumpAndSettle();

      expect(_amountField(tester).text, '80');
      expect(
        find.byKey(const ValueKey('nutrition-amount-source')),
        findsNothing,
      );
      // Ohne Proteinwert keine Proteinzeile.
      expect(
        find.byKey(const ValueKey('nutrition-amount-protein')),
        findsNothing,
      );
      await tester.tap(find.byKey(const ValueKey('nutrition-amount-add')));
      await tester.pumpAndSettle();

      final added = vm.snapshot!.day.entries.firstWhere(
        (entry) => entry.productName == 'Haferflocken mit Joghurt',
      );
      expect(added.meal, NutritionMeal.breakfast);
      expect(added.source, isNull);
      expect(added.amountGrams, 80);
    });

    testWidgets('a tap on the amount selects it, a second tap places the '
        'cursor', (tester) async {
      await _pump(tester, seed: seedHistory);
      await tester.tap(find.byKey(const ValueKey('meal-add-snacks')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('nutrition-recent-Skyr natur')),
      );
      await tester.pumpAndSettle();

      final field = find.byKey(const ValueKey('nutrition-entry-amount'));
      await tester.tap(field);
      await tester.pump();
      await tester.pump();
      final selected = _amountField(tester).selection;
      expect(selected.start, 0);
      expect(selected.end, 3);

      // Nach der Doppeltipp-Zeit, sonst markiert der zweite Tipp ein Wort.
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(field);
      await tester.pump();
      expect(_amountField(tester).selection.isCollapsed, isTrue);
    });
  });

  group('meal by time of day', () {
    test('windows', () {
      NutritionMeal at(int hour, int minute) =>
          mealForTime(DateTime.utc(2026, 10, 12, hour, minute));
      expect(at(7, 0), NutritionMeal.breakfast);
      expect(at(10, 29), NutritionMeal.breakfast);
      expect(at(10, 30), NutritionMeal.lunch);
      expect(at(14, 29), NutritionMeal.lunch);
      expect(at(14, 30), NutritionMeal.snacks);
      expect(at(17, 0), NutritionMeal.dinner);
      expect(at(21, 59), NutritionMeal.dinner);
      expect(at(22, 0), NutritionMeal.snacks);
      expect(at(1, 0), NutritionMeal.breakfast);
    });

    testWidgets('„+“ at 19:30 opens on Abend; a meal chosen minutes ago '
        'stays, an older choice does not', (tester) async {
      var now = DateTime.utc(2026, 10, 12, 19, 30);
      final vm = await _pump(tester, clock: () => now);
      expect(vm.selectedMeal, NutritionMeal.breakfast);

      Future<void> openAndClose(Future<void> Function()? inside) async {
        await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
        await tester.pumpAndSettle();
        await inside?.call();
        await tester.tap(find.byKey(const ValueKey('nutrition-entry-close')));
        await tester.pumpAndSettle();
      }

      await openAndClose(null);
      expect(vm.selectedMeal, NutritionMeal.dinner);

      // Bewusst Frühstück gewählt (spätes Frühstück) …
      await openAndClose(() async {
        await tester.tap(find.text('Frühstück').last);
        await tester.pumpAndSettle();
      });
      expect(vm.selectedMeal, NutritionMeal.breakfast);

      // … bleibt fünf Minuten später stehen …
      now = DateTime.utc(2026, 10, 12, 19, 35);
      await openAndClose(null);
      expect(vm.selectedMeal, NutritionMeal.breakfast);

      // … und gilt nach 45 Minuten nicht mehr.
      now = DateTime.utc(2026, 10, 12, 20, 20);
      await openAndClose(null);
      expect(vm.selectedMeal, NutritionMeal.dinner);
    });

    testWidgets('on a past day „+“ keeps the last selection', (tester) async {
      final vm = await _pump(
        tester,
        clock: () => DateTime.utc(2026, 10, 12, 19, 30),
        date: _yesterday,
      );

      await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
      await tester.pumpAndSettle();
      expect(vm.selectedMeal, NutritionMeal.breakfast);
    });
  });

  group('remaining macros on the day card', () {
    Future<void> seedTargets(NutritionRepository repository) =>
        repository.saveTargets(
          training: _target,
          restDay: _target,
          saltGrams: null,
          fiberGrams: null,
        );

    testWidgets('shows „noch“ and „über Ziel“ from whole grams', (
      tester,
    ) async {
      await _pump(
        tester,
        seed: (repository) async {
          await seedTargets(repository);
          // 105 g Protein, 30 g Kohlenhydrate, 90 g Fett.
          await repository.saveEntry(
            _today,
            _entry(
              'Quark',
              NutritionMeal.lunch,
              grams: 100,
              kcal: 900,
              protein: 105,
              carbs: 30,
              fat: 90,
            ),
          );
        },
      );

      expect(find.text('noch 60 g'), findsOneWidget);
      expect(find.text('noch 230 g'), findsOneWidget);
      expect(find.text('10 g über Ziel'), findsOneWidget);
    });

    testWidgets('an entry without protein shows no protein remainder', (
      tester,
    ) async {
      await _pump(
        tester,
        seed: (repository) async {
          await seedTargets(repository);
          await repository.saveEntry(
            _today,
            _entry(
              'Quark',
              NutritionMeal.lunch,
              grams: 100,
              kcal: 300,
              protein: 105,
              carbs: 30,
              fat: 15,
            ),
          );
          await repository.saveEntry(
            _today,
            _entry(
              'Kuchen',
              NutritionMeal.snacks,
              grams: 100,
              kcal: 300,
              carbs: 30,
              fat: 15,
            ),
          );
        },
      );

      expect(find.text('105 / 165 g'), findsOneWidget);
      expect(find.textContaining('noch 60'), findsNothing);
      expect(find.text('noch 200 g'), findsOneWidget);
    });

    testWidgets('large text shows the remainder in the stacked macros', (
      tester,
    ) async {
      await _pump(
        tester,
        scale: 2,
        size: const Size(390, 844),
        seed: (repository) async {
          await seedTargets(repository);
          await repository.saveEntry(
            _today,
            _entry(
              'Quark',
              NutritionMeal.lunch,
              grams: 100,
              kcal: 300,
              protein: 105,
              carbs: 30,
              fat: 10,
            ),
          );
        },
      );

      // Ab Textgröße 1,15 stehen die Makros als Zeilen (Spec 4.4).
      final caption = find.text('noch 60 g');
      await tester.scrollUntilVisible(
        caption,
        100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
      expect(find.text('noch 60 g'), findsOneWidget);
    });
  });
}

const _target = NutritionDayTarget(
  inputMode: NutritionTargetInputMode.grams,
  kilocalories: 2400,
  proteinGrams: 165,
  carbohydrateGrams: 260,
  fatGrams: 80,
);

var _nextId = 100;

NutritionEntry _entry(
  String name,
  NutritionMeal meal, {
  required double grams,
  required double kcal,
  double? protein,
  double? carbs,
  double? fat,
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
  per100Grams: NutritionTotals(
    kilocalories: kcal,
    proteinGrams: protein,
    carbohydrateGrams: carbs,
    fatGrams: fat,
  ),
  source: source,
  pieceGrams: pieceGrams,
  pieceCount: pieces,
);

TextEditingController _amountField(WidgetTester tester) => tester
    .widget<EditableText>(
      find.descendant(
        of: find.byKey(const ValueKey('nutrition-entry-amount')),
        matching: find.byType(EditableText),
      ),
    )
    .controller;

Future<NutritionViewModel> _pump(
  WidgetTester tester, {
  Future<void> Function(NutritionRepository repository)? seed,
  DateTime Function()? clock,
  String date = _today,
  double scale = 1,
  Size size = const Size(390, 2400),
}) async {
  tester.view.physicalSize = size;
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
    clock: clock ?? () => DateTime.utc(2026, 10, 12, 10),
  );
  await seed?.call(repository);
  final viewModel = NutritionViewModel(repository: repository, localDate: date);
  addTearDown(viewModel.dispose);
  await tester.pumpWidget(
    CupertinoApp(
      home: MediaQuery.withClampedTextScaling(
        minScaleFactor: scale,
        maxScaleFactor: scale,
        child: NutritionScreen(viewModel: viewModel),
      ),
    ),
  );
  await viewModel.load();
  await tester.pumpAndSettle();
  return viewModel;
}
