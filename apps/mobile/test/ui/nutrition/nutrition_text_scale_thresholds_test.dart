import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_screen.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_view_model.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_water_card.dart';

import '../core/real_fonts.dart';

const _accountId = '00000000-0000-4000-8000-000000000005';
const _date = '2026-10-12';

/// Die Wasserkarte stapelt ab `> 1.5`: 1,3 und 1,5 liegen darunter bzw. genau
/// an der Schwelle, 1,6 darüber.
const _waterScales = [1.3, 1.5, 1.6, 2.0];

/// `_PieceCountRow` stapelt ab `> 1.2`.
const _entryScales = [1.1, 1.2, 1.3, 2.0];

/// Kacheln, Mahlzeit-Auswahl, Suchfilter und Abschnittstitel wechseln ab
/// `> 1.15`, Tagebuchzeilen ab `> 1.5`.
const _sheetScales = [1.1, 1.15, 1.2, 1.3, 1.5, 2.0];

/// Das Panel Tagesziel stellt die Makros ab 1,15 als Zeilen
/// (`GainerNutritionSummary.macroRowsFrom`) oder schon früher, wenn drei
/// Spalten nicht passen; Anzeigen kappen bei 1,3. Die Vorschlagskarte „Wie
/// gestern“ stapelt ab 1,5.
const _dayCardScales = [1.1, 1.15, 1.3, 1.4, 1.5, 2.0];

const _egg = NutritionFood(
  name: 'Ei, Größe M',
  brand: null,
  per100Grams: NutritionTotals(kilocalories: 155),
  source: NutritionSource(provider: 'Open Food Facts', basisGrams: 100),
  pieceGrams: 50,
);

void main() {
  // Anzeigen, Kennungen und Skalenbeschriftungen stehen in Geist Mono; die
  // Testschrift wäre breiter (Spec 4.5).
  setUpAll(loadGainerFonts);

  for (final scale in _waterScales) {
    testWidgets('water card at 320 pt and text scale $scale', (tester) async {
      _narrowView(tester);
      await tester.pumpWidget(
        _app(
          scale,
          SingleChildScrollView(
            child: NutritionWaterCard(
              amountMl: 1250,
              goalMl: 2500,
              onAdd: (_) {},
              onEdit: () {},
              error: 'Die Wassermenge konnte nicht gespeichert werden.',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      for (final key in [
        'nutrition-water-amount',
        'nutrition-water-add-200',
        'nutrition-water-add-300',
        'nutrition-water-add-500',
        'nutrition-water-error',
      ]) {
        final finder = find.byKey(ValueKey(key));
        await tester.scrollUntilVisible(
          finder,
          100,
          scrollable: _verticalScrollable().last,
        );
        expect(finder, findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }

  for (final scale in _entryScales) {
    testWidgets('piece count row at 320 pt and text scale $scale', (
      tester,
    ) async {
      final viewModel = await _openManualEntry(tester, scale);
      addTearDown(viewModel.dispose);
      // Stück ist im Formular erst auf Wunsch sichtbar.
      await _scrollTo(tester, 'nutrition-piece-toggle');
      await tester.tap(find.byKey(const ValueKey('nutrition-piece-toggle')));
      await tester.pumpAndSettle();
      await _scrollTo(tester, 'nutrition-piece-grams');
      await tester.enterText(
        find.byKey(const ValueKey('nutrition-piece-grams')),
        '60',
      );
      await tester.pumpAndSettle();

      for (final key in [
        'nutrition-piece-grams',
        'piece-minus',
        'piece-count-field',
        'piece-plus',
      ]) {
        await _scrollTo(tester, key);
      }
      // Die Einheit steht im Feld bei der Zahl, in jeder Schriftgröße.
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('piece-count-field')),
          matching: find.text('Stk'),
        ),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    });
  }
  for (final scale in _sheetScales) {
    testWidgets('add sheet and amount step at 320 pt and text scale $scale', (
      tester,
    ) async {
      final viewModel = await _pumpScreen(tester, scale);
      addTearDown(viewModel.dispose);
      await viewModel.addFood(_egg, amountGrams: 50, pieceCount: 1);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
      await tester.pumpAndSettle();

      for (final key in [
        'nutrition-mode-search',
        'nutrition-mode-barcode',
        'nutrition-mode-estimate',
        'nutrition-mode-label',
        'nutrition-mode-manual',
        'nutrition-mode-meals',
        'nutrition-mode-salt',
        'nutrition-add-several',
      ]) {
        await _scrollTo(tester, key);
      }
      expect(tester.takeException(), isNull);

      // Mengenschritt in Stück, dann in Gramm.
      // Die Zeile im Sheet, nicht der Eintrag im Tagebuch darunter.
      final sheet = _verticalScrollable().last;
      final egg = find.descendant(
        of: sheet,
        matching: find.text('Ei, Größe M'),
      );
      await tester.scrollUntilVisible(egg, -100, scrollable: sheet);
      await tester.ensureVisible(egg);
      await tester.pumpAndSettle();
      await tester.tap(egg);
      await tester.pumpAndSettle();
      for (final key in [
        'nutrition-amount-unit',
        'piece-minus',
        'piece-plus',
        'nutrition-amount-add',
      ]) {
        await _scrollTo(tester, key);
      }
      final unit = find.byKey(const ValueKey('nutrition-amount-unit'));
      await tester.scrollUntilVisible(
        unit,
        -100,
        scrollable: _verticalScrollable().last,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: unit, matching: find.text('Gramm')));
      await tester.pumpAndSettle();
      for (final key in [
        'amount-minus',
        'amount-plus',
        'nutrition-amount-add',
      ]) {
        await _scrollTo(tester, key);
      }
      expect(tester.takeException(), isNull);
    });
  }

  for (final scale in _dayCardScales) {
    testWidgets('day card at 320 pt and text scale $scale', (tester) async {
      final viewModel = await _pumpScreen(tester, scale, seed: _seedDay);
      addTearDown(viewModel.dispose);
      await viewModel.addFood(_egg, amountGrams: 50, pieceCount: 1);
      await tester.pumpAndSettle();
      // „+“ steht im Kopf über der Liste.
      expect(
        find.byKey(const ValueKey('nutrition-add-food')).hitTestable(),
        findsOneWidget,
      );
      for (final key in [
        'nutrition-day-kind-chip',
        'nutrition-kcal-centre',
        'nutrition-day-summary',
        'nutrition-averages-entry',
        'nutrition-entry-${viewModel.snapshot!.day.entries.single.entryId}',
        'meal-add-breakfast',
        // Vorschlag „Wie gestern“ in der leeren Mahlzeit.
        'meal-copy-dinner',
        'nutrition-copy-meal',
      ]) {
        final finder = find.byKey(ValueKey(key));
        await tester.scrollUntilVisible(
          finder,
          100,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(finder, findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }
}

/// Öffnet „Manuell erfassen“ im Sheet zum Hinzufügen eines Lebensmittels.
Future<NutritionViewModel> _openManualEntry(
  WidgetTester tester,
  double scale,
) async {
  final viewModel = await _pumpScreen(tester, scale);
  await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
  await tester.pumpAndSettle();
  final manual = find
      .byKey(const ValueKey('nutrition-mode-manual'))
      .hitTestable();
  await tester.scrollUntilVisible(
    manual,
    100,
    scrollable: _verticalScrollable().last,
  );
  await tester.tap(manual);
  await tester.pumpAndSettle();
  return viewModel;
}

/// Die Listen bauen nur sichtbare Zeilen: erst zur Zeile scrollen.
Future<void> _scrollTo(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key)).hitTestable();
  await tester.scrollUntilVisible(
    finder,
    100,
    scrollable: _verticalScrollable().last,
  );
  await tester.pumpAndSettle();
  expect(finder, findsOneWidget);
}

void _narrowView(WidgetTester tester) {
  tester.view.physicalSize = const Size(320, 568);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _app(double scale, Widget home) => CupertinoApp(
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: GainerDesign(child: child!),
  ),
  home: CupertinoPageScaffold(child: SafeArea(child: home)),
);

/// Ziele mit Ruhetag (Tagesart-Chip) und ein Abendessen von gestern für
/// „Wie gestern“.
Future<void> _seedDay(NutritionRepository repository) async {
  const target = NutritionDayTarget(
    inputMode: NutritionTargetInputMode.grams,
    kilocalories: 2400,
    proteinGrams: 165,
    carbohydrateGrams: 260,
    fatGrams: 75,
  );
  await repository.saveTargets(
    training: target,
    restDay: const NutritionDayTarget(
      inputMode: NutritionTargetInputMode.grams,
      kilocalories: 2150,
      proteinGrams: 165,
      carbohydrateGrams: 200,
      fatGrams: 75,
    ),
    saltGrams: null,
    fiberGrams: null,
  );
  await repository.saveEntry(
    '2026-10-11',
    NutritionEntry(
      entryId: '00000000-0000-4000-8000-000000000901',
      meal: NutritionMeal.dinner,
      position: 0,
      productName: 'Lachsfilet mit Kartoffeln und Brokkoli',
      brand: null,
      amountGrams: 180,
      per100Grams: const NutritionTotals(kilocalories: 202, proteinGrams: 20),
      source: null,
    ),
  );
}

Finder _verticalScrollable() => find.byWidgetPredicate(
  (widget) =>
      widget is Scrollable && widget.axisDirection == AxisDirection.down,
);

Future<NutritionViewModel> _pumpScreen(
  WidgetTester tester,
  double scale, {
  Future<void> Function(NutritionRepository repository)? seed,
}) async {
  _narrowView(tester);
  final database = LocalDatabase(NativeDatabase.memory());
  addTearDown(database.close);
  final repository = NutritionRepository(
    store: LocalSyncStore(database: database, accountId: _accountId),
    clock: () => DateTime.utc(2026, 10, 12, 10),
    // Ohne Rhythmus und Trainings ist jeder Tag ein Ruhetag; mit Ruhetag-Ziel
    // zeigt der Tag den Tagesart-Chip.
    scheduleProjection: () async => TrainingScheduleProjection(
      schedule: null,
      plans: const [],
      workouts: const [],
      today: LocalDay(2026, 10, 12),
    ),
  );
  await seed?.call(repository);
  final viewModel = NutritionViewModel(
    repository: repository,
    localDate: _date,
  );
  await tester.pumpWidget(_app(scale, NutritionScreen(viewModel: viewModel)));
  await tester.pumpAndSettle();
  return viewModel;
}
