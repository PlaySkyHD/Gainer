import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_screen.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_view_model.dart';

const _accountId = '00000000-0000-4000-8000-000000000004';
const _notes =
    '190 °C Heißluft, 26 Minuten\nnach der Hälfte wenden\n'
    'Danach 5 Minuten ruhen lassen und mit dem Reis anrichten.';

ReusableMeal _meal(String name, {String? notes}) => ReusableMeal(
  name: name,
  description: null,
  preparationNotes: notes,
  standardPortion: 1,
  components: [
    ReusableMealComponent(
      componentId: name == 'Airfryer' ? _id(70) : _id(71),
      position: 0,
      name: 'Hähnchenbrust',
      brand: null,
      amountGrams: 150,
      per100Grams: const NutritionTotals(kilocalories: 165),
      source: null,
    ),
  ],
);

String _id(int value) =>
    '00000000-0000-4000-8000-${value.toString().padLeft(12, '0')}';

Future<({NutritionRepository repository, NutritionViewModel viewModel})> _pump(
  WidgetTester tester, {
  double textScale = 1,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final database = LocalDatabase(NativeDatabase.memory());
  addTearDown(database.close);
  var nextId = 100;
  final repository = NutritionRepository(
    store: LocalSyncStore(database: database, accountId: _accountId),
    ids: () => _id(nextId++),
    clock: () => DateTime.utc(2026, 10, 12, 10),
  );
  await repository.saveReusableMeal(_meal('Airfryer', notes: _notes));
  await repository.saveReusableMeal(_meal('Ohne Notiz'));
  final viewModel = NutritionViewModel(
    repository: repository,
    localDate: '2026-10-12',
  );
  addTearDown(viewModel.dispose);
  await tester.pumpWidget(
    CupertinoApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: NutritionScreen(viewModel: viewModel),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('nutrition-more-menu')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Bibliothek'));
  await tester.pumpAndSettle();
  return (repository: repository, viewModel: viewModel);
}

ReusableMeal _stored(NutritionViewModel viewModel, String name) => viewModel
    .snapshot!
    .meals
    .map((entry) => entry.value)
    .firstWhere((meal) => meal.name == name);

void main() {
  testWidgets('library marks only meals that have preparation notes', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester);

    expect(find.bySemanticsLabel(RegExp('Mit Zubereitung')), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.doc_text), findsOneWidget);
    // Kein Textauszug in der Zeile.
    expect(find.textContaining('Heißluft'), findsNothing);
    semantics.dispose();
  });

  testWidgets('editor saves multi-line notes and clears them again', (
    tester,
  ) async {
    final harness = await _pump(tester);

    await tester.tap(find.byKey(const ValueKey('reusable-meal-Ohne Notiz')));
    await tester.pumpAndSettle();
    final field = find.byKey(const ValueKey('nutrition-recipe-preparation'));
    expect(find.text('Zubereitung'), findsOneWidget);
    expect(tester.widget<CupertinoTextField>(field).controller!.text, isEmpty);
    await tester.enterText(field, '  190 °C\n26 Min.  ');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sichern'));
    await tester.pumpAndSettle();
    expect(
      _stored(harness.viewModel, 'Ohne Notiz').preparationNotes,
      '190 °C\n26 Min.',
    );

    await tester.tap(find.byKey(const ValueKey('reusable-meal-Ohne Notiz')));
    await tester.pumpAndSettle();
    await tester.enterText(field, '');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sichern'));
    await tester.pumpAndSettle();
    expect(_stored(harness.viewModel, 'Ohne Notiz').preparationNotes, isNull);
  });

  testWidgets('editor rejects more than 4000 characters at the field', (
    tester,
  ) async {
    final harness = await _pump(tester);

    await tester.tap(find.byKey(const ValueKey('reusable-meal-Ohne Notiz')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('nutrition-recipe-preparation')),
      'a' * 4001,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sichern'));
    await tester.pumpAndSettle();

    expect(find.text('Zubereitung: maximal 4.000 Zeichen.'), findsOneWidget);
    expect(_stored(harness.viewModel, 'Ohne Notiz').preparationNotes, isNull);
  });

  testWidgets('add sheet shows the notes but the diary entry has none', (
    tester,
  ) async {
    final harness = await _pump(tester);

    await tester.longPress(find.text('Airfryer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Übernehmen'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('nutrition-recipe-preparation-text')),
      findsOneWidget,
    );
    expect(find.textContaining('nach der Hälfte wenden'), findsOneWidget);
    await tester.tap(find.text('Übernehmen').last);
    await tester.pumpAndSettle();

    final entry = harness.viewModel.snapshot!.day.entries.single;
    expect(entry.toJson().toString(), isNot(contains('Heißluft')));
  });

  testWidgets('add sheet of a meal without notes has no preparation card', (
    tester,
  ) async {
    await _pump(tester);

    await tester.longPress(find.text('Ohne Notiz'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Übernehmen'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('nutrition-recipe-preparation-text')),
      findsNothing,
    );
  });

  for (final scale in [1.3, 1.5, 2.0]) {
    testWidgets('editor and add sheet do not overflow at text scale $scale', (
      tester,
    ) async {
      await _pump(tester, textScale: scale);

      // Der Abschnitt „Lebensmittel“ steht vor den Gerichten.
      final airfryer = find.byKey(const ValueKey('reusable-meal-Airfryer'));
      await tester.scrollUntilVisible(
        airfryer,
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
      await tester.tap(airfryer);
      await tester.pumpAndSettle();
      final field = find.byKey(const ValueKey('nutrition-recipe-preparation'));
      await tester.ensureVisible(field);
      await tester.pumpAndSettle();
      expect(field, findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const ValueKey('nutrition-recipe-close')));
      await tester.pumpAndSettle();

      await tester.longPress(find.text('Airfryer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Übernehmen'));
      await tester.pumpAndSettle();
      expect(find.textContaining('nach der Hälfte wenden'), findsOneWidget);
      expect(find.text('Übernehmen'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('add sheet edits a saved meal directly without adding it', (
    tester,
  ) async {
    final harness = await _pump(tester);
    // Zurück vom Bereich „Bibliothek“ ins Tagebuch.
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();
    final meals = find.byKey(const ValueKey('nutrition-mode-meals'));
    await tester.ensureVisible(meals);
    await tester.pumpAndSettle();
    await tester.tap(meals);
    await tester.pumpAndSettle();
    // Keine Anleitung zum Menü mehr, sondern Aktionen am Inhalt.
    expect(find.textContaining('Bearbeiten im Menü'), findsNothing);
    expect(find.byKey(const ValueKey('reusable-meal-new')), findsOneWidget);

    // „Bearbeiten“ ist nachrangig: im Kontext-Sheet der Zeile, „+“ fügt hinzu.
    await tester.longPress(
      find.byKey(const ValueKey('reusable-meal-Airfryer')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bearbeiten'));
    await tester.pumpAndSettle();
    expect(find.text('Gericht bearbeiten'), findsOneWidget);
    expect(harness.viewModel.snapshot!.day.entries, isEmpty);

    await tester.tap(find.byKey(const ValueKey('nutrition-recipe-close')));
    await tester.pumpAndSettle();
    // Zurück im Hinzufügen-Sheet; der Tag bleibt unverändert.
    expect(find.text('Gericht bearbeiten'), findsNothing);
    expect(
      find.byKey(const ValueKey('reusable-meal-Airfryer')),
      findsOneWidget,
    );
    expect(harness.viewModel.snapshot!.day.entries, isEmpty);
  });
}
