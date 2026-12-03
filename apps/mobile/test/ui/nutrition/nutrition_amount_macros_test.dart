// Makros der Portion im Mengenschritt (R5 D.2, E #3, Council R4): Protein
// steht hervorgehoben neben den Kalorien, die Zeile darunter
// „■ Kohlenhydrate 50 g  ■ Fett 12,5 g“ nennt nur die übrigen Makros, mit
// Farbmarke vor jedem Namen, in fester Reihenfolge, nur bekannte. VoiceOver
// liest die Zeile als ein Element ohne die Marken.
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

const _accountId = '00000000-0000-4000-8000-000000000044';
const _today = '2026-10-12';
const _yesterday = '2026-10-11';
const _bls = NutritionSource(provider: 'BLS 4.0', basisGrams: 100);
const _macrosKey = ValueKey('nutrition-amount-macros');

var _nextId = 100;

NutritionEntry _entry(String name, double grams, NutritionTotals per100) =>
    NutritionEntry(
      entryId:
          '00000000-0000-4000-8000-${(_nextId++).toString().padLeft(12, '0')}',
      meal: NutritionMeal.snacks,
      position: 0,
      productName: name,
      brand: null,
      amountGrams: grams,
      per100Grams: per100,
      source: _bls,
    );

void main() {
  testWidgets('Makros der Portion mit Farbmarken in fester Reihenfolge; '
      'Protein steht nur hervorgehoben, nicht doppelt', (tester) async {
    final handle = tester.ensureSemantics();
    await _openAmount(tester, 'Skyr natur');

    final line = find.byKey(_macrosKey);
    expect(line, findsOneWidget);
    expect(
      [
        for (final dot in tester.widgetList<GainerMacroDot>(
          find.descendant(of: line, matching: find.byType(GainerMacroDot)),
        ))
          dot.macro,
      ],
      [GainerMacro.carbohydrate, GainerMacro.fat],
    );
    for (final text in ['Kohlenhydrate 50 g', 'Fett 12,5 g']) {
      expect(
        find.descendant(of: line, matching: find.textContaining(text)),
        findsOneWidget,
        reason: text,
      );
    }
    expect(
      find.descendant(of: line, matching: find.textContaining('Protein')),
      findsNothing,
    );
    expect(
      tester.getSemantics(line),
      isSemantics(
        label: 'Makros dieser Menge: Kohlenhydrate 50 Gramm, Fett 12,5 Gramm',
      ),
    );
    // Protein einmal, hervorgehoben neben den Kalorien, mit seiner Marke.
    final protein = find.byKey(const ValueKey('nutrition-amount-protein'));
    expect(
      find.descendant(of: protein, matching: find.text('Protein')),
      findsOneWidget,
    );
    expect(
      tester
          .widget<GainerMacroDot>(
            find.descendant(of: protein, matching: find.byType(GainerMacroDot)),
          )
          .macro,
      GainerMacro.protein,
    );
    // Im Mengenschritt nur einmal, der Tag darunter zählt nicht.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('nutrition-entry-page-amount')),
        matching: find.textContaining('Protein'),
      ),
      findsOneWidget,
    );
    expect(
      tester.getSemantics(
        find.descendant(of: protein, matching: find.byType(GainerReadout)),
      ),
      isSemantics(label: 'Protein 25 Gramm'),
    );
    handle.dispose();
  });

  testWidgets('die Zeile folgt der Menge', (tester) async {
    await _openAmount(tester, 'Skyr natur');

    await tester.enterText(
      find.byKey(const ValueKey('nutrition-entry-amount')),
      '100',
    );
    await tester.pumpAndSettle();

    final line = find.byKey(_macrosKey);
    for (final text in ['Kohlenhydrate 20 g', 'Fett 5 g']) {
      expect(
        find.descendant(of: line, matching: find.textContaining(text)),
        findsOneWidget,
        reason: text,
      );
    }
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('nutrition-amount-protein')),
        matching: find.text('10'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('kennt ein Lebensmittel nur Protein, entfällt die Zeile', (
    tester,
  ) async {
    await _openAmount(tester, 'Eiklar');
    expect(find.byKey(_macrosKey), findsNothing);
    expect(
      find.byKey(const ValueKey('nutrition-amount-protein')),
      findsOneWidget,
    );
  });

  testWidgets('nur bekannte Makros, ohne Makros keine Zeile', (tester) async {
    await _openAmount(tester, 'Apfelsaft');

    final line = find.byKey(_macrosKey);
    expect(
      [
        for (final dot in tester.widgetList<GainerMacroDot>(
          find.descendant(of: line, matching: find.byType(GainerMacroDot)),
        ))
          dot.macro,
      ],
      [GainerMacro.carbohydrate],
    );

    await tester.tap(find.byKey(const ValueKey('nutrition-entry-options')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nutrition-recent-Wasser')));
    await tester.pumpAndSettle();
    expect(find.byKey(_macrosKey), findsNothing);
  });

  for (final scale in [1.3, 2.0]) {
    testWidgets('Textgröße $scale auf 320 pt: Marke bleibt beim Namen', (
      tester,
    ) async {
      await _openAmount(
        tester,
        'Skyr natur',
        scale: scale,
        size: const Size(320, 1400),
      );

      final line = find.byKey(_macrosKey);
      await tester.ensureVisible(line);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final dots = find.descendant(
        of: line,
        matching: find.byType(GainerMacroDot),
      );
      for (final (index, name) in ['Kohlenhydrate', 'Fett'].indexed) {
        final dot = tester.getRect(dots.at(index));
        final label = tester.getRect(
          find.descendant(of: line, matching: find.textContaining(name)),
        );
        // Die Marke steht links vor dem Namen auf seiner ersten Zeile
        // (`meta`: 20 pt Zeilenhöhe bei Textgröße 1).
        expect(dot.right, lessThanOrEqualTo(label.left), reason: name);
        expect(dot.center.dy, greaterThan(label.top), reason: name);
        expect(dot.center.dy, lessThan(label.top + 20 * scale), reason: name);
      }
    });
  }
}

/// Öffnet das Hinzufügen-Sheet für die Snacks und tippt die Zeile [name]
/// unter „Zuletzt verwendet“ (Mengenschritt mit der gewohnten Menge).
Future<void> _openAmount(
  WidgetTester tester,
  String name, {
  double scale = 1,
  Size size = const Size(393, 852),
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
    clock: () => DateTime.utc(2026, 10, 12, 10),
  );
  await repository.saveEntry(
    _yesterday,
    _entry(
      'Skyr natur',
      250,
      const NutritionTotals(
        kilocalories: 63,
        proteinGrams: 10,
        carbohydrateGrams: 20,
        fatGrams: 5,
      ),
    ),
  );
  await repository.saveEntry(
    _yesterday,
    _entry(
      'Apfelsaft',
      200,
      const NutritionTotals(kilocalories: 46, carbohydrateGrams: 11),
    ),
  );
  await repository.saveEntry(
    _yesterday,
    _entry('Wasser', 300, const NutritionTotals(kilocalories: 0)),
  );
  await repository.saveEntry(
    _yesterday,
    _entry(
      'Eiklar',
      100,
      const NutritionTotals(kilocalories: 48, proteinGrams: 11),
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
  final add = find.byKey(const ValueKey('meal-add-snacks'));
  await tester.scrollUntilVisible(
    add,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  await tester.tap(add);
  await tester.pumpAndSettle();
  final row = find.byKey(ValueKey('nutrition-recent-$name'));
  await tester.scrollUntilVisible(
    row,
    200,
    scrollable: find
        .byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.down,
        )
        .last,
  );
  await tester.pumpAndSettle();
  // Auf den Namen tippen, nicht auf „+“: Das öffnet den Mengenschritt.
  await tester.tap(find.descendant(of: row, matching: find.text(name)));
  await tester.pumpAndSettle();
  expect(find.byKey(const ValueKey('nutrition-amount-add')), findsOneWidget);
}
