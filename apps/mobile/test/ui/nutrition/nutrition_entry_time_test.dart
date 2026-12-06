// Uhrzeit je Ernährungseintrag (#711): Zeile „Uhrzeit“ im Mengenschritt und
// im Bearbeiten-Sheet, dezente Anzeige in der Eintragszeile.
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

const _accountId = '00000000-0000-4000-8000-000000000711';
const _today = '2026-10-12';
const _yesterday = '2026-10-11';
const _entryId = '00000000-0000-4000-8000-000000000101';
const _amountTime = ValueKey('nutrition-amount-time');
const _editTime = ValueKey('nutrition-edit-time');

/// Lokale Uhr der Tests; jeder Test beginnt heute um 10:00.
var _now = DateTime(2026, 10, 12, 10);

/// Ein Eintrag „Skyr natur“ gestern um 07:30 in den Snacks; er erscheint
/// heute unter „Zuletzt verwendet“.
NutritionEntry _skyr({String id = _entryId}) => NutritionEntry(
  entryId: id,
  meal: NutritionMeal.snacks,
  position: 0,
  productName: 'Skyr natur',
  brand: 'Hofmolkerei',
  amountGrams: 250,
  per100Grams: const NutritionTotals(kilocalories: 63, proteinGrams: 10),
  source: const NutritionSource(provider: 'BLS 4.0', basisGrams: 100),
  localTime: const NutritionTime(7, 30),
);

Future<NutritionViewModel> _pump(
  WidgetTester tester, {
  String date = _today,
  double scale = 1,
  Size size = const Size(393, 852),
}) async {
  _now = DateTime(2026, 10, 12, 10);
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
    // Heute 10:00 lokal.
    clock: () => _now,
  );
  await repository.saveEntry(_yesterday, _skyr());
  final viewModel = NutritionViewModel(repository: repository, localDate: date);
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

Finder get _downScrollable => find
    .byWidgetPredicate(
      (widget) =>
          widget is Scrollable && widget.axisDirection == AxisDirection.down,
    )
    .last;

/// Öffnet das Hinzufügen-Sheet der Snacks und den Mengenschritt für Skyr.
Future<void> _openAmount(WidgetTester tester) async {
  final add = find.byKey(const ValueKey('meal-add-snacks'));
  await tester.scrollUntilVisible(
    add,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  await tester.tap(add);
  await tester.pumpAndSettle();
  final row = find.byKey(const ValueKey('nutrition-recent-Skyr natur'));
  await tester.scrollUntilVisible(row, 200, scrollable: _downScrollable);
  await tester.pumpAndSettle();
  await tester.tap(find.descendant(of: row, matching: find.text('Skyr natur')));
  await tester.pumpAndSettle();
  expect(find.byKey(const ValueKey('nutrition-amount-add')), findsOneWidget);
}

Future<void> _scrollIntoView(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(finder, 200, scrollable: _downScrollable);
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pumpAndSettle();
}

/// Wählt [time] in der aufgeklappten Zeitwahl unter [row].
Future<void> _pickTime(WidgetTester tester, Key row, NutritionTime time) async {
  final picker = tester.widget<GainerDateRow>(
    find.descendant(of: find.byKey(row), matching: find.byType(GainerDateRow)),
  );
  picker.onChanged!(DateTime(2000, 1, 1, time.hour, time.minute));
  await tester.pumpAndSettle();
}

Future<List<NutritionEntry>> _entriesOf(
  WidgetTester tester,
  NutritionViewModel viewModel,
  String date,
) async =>
    (await tester.runAsync(() => viewModel.repository.read(date)))!.day.entries;

void main() {
  testWidgets('Mengenschritt für heute: Uhrzeit vorbelegt, als Button mit '
      'Wert angesagt, unverändert gespeichert', (tester) async {
    final handle = tester.ensureSemantics();
    final viewModel = await _pump(tester);
    await _openAmount(tester);

    final row = find.byKey(_amountTime);
    await _scrollIntoView(tester, row);
    expect(
      find.descendant(of: row, matching: find.text('Uhrzeit')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: row, matching: find.text('10:00')),
      findsOneWidget,
    );
    final semantics = tester.getSemantics(
      find.descendant(of: row, matching: find.byType(GainerListRow)),
    );
    // Ein Element mit Titel und Wert; VoiceOver liest „Uhrzeit, 10:00“.
    expect(semantics.label, 'Uhrzeit\n10:00');
    expect(semantics.flagsCollection.isButton, isTrue);

    await tester.tap(find.byKey(const ValueKey('nutrition-amount-add')));
    await tester.pumpAndSettle();

    final today = await _entriesOf(tester, viewModel, _today);
    expect(today.single.localTime, const NutritionTime(10, 0));
    expect(today.single.meal, NutritionMeal.snacks);
    handle.dispose();
  });

  testWidgets('Mengenschritt: die angezeigte Uhrzeit gilt, auch wenn der '
      'Schritt Minuten offen bleibt', (tester) async {
    final viewModel = await _pump(tester);
    await _openAmount(tester);
    final row = find.byKey(_amountTime);
    await _scrollIntoView(tester, row);
    expect(
      find.descendant(of: row, matching: find.text('10:00')),
      findsOneWidget,
    );

    _now = DateTime(2026, 10, 12, 10, 7);
    await tester.tap(find.byKey(const ValueKey('nutrition-amount-add')));
    await tester.pumpAndSettle();

    final today = await _entriesOf(tester, viewModel, _today);
    expect(today.single.localTime, const NutritionTime(10, 0));
  });

  testWidgets('Mengenschritt: Antippen öffnet die Zeitwahl, die gewählte '
      'Uhrzeit wird gespeichert', (tester) async {
    final viewModel = await _pump(tester);
    await _openAmount(tester);

    final row = find.byKey(_amountTime);
    await _scrollIntoView(tester, row);
    await tester.tap(find.descendant(of: row, matching: find.text('Uhrzeit')));
    await tester.pumpAndSettle();
    expect(find.byType(GainerTimeOfDayPicker), findsOneWidget);

    await _pickTime(tester, _amountTime, const NutritionTime(7, 45));
    expect(
      find.descendant(of: row, matching: find.text('07:45')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('nutrition-amount-add')));
    await tester.pumpAndSettle();

    final today = await _entriesOf(tester, viewModel, _today);
    expect(today.single.localTime, const NutritionTime(7, 45));
  });

  testWidgets('Mengenschritt für gestern: Standardzeit der Mahlzeit', (
    tester,
  ) async {
    final viewModel = await _pump(tester, date: _yesterday);
    await _openAmount(tester);

    final row = find.byKey(_amountTime);
    await _scrollIntoView(tester, row);
    expect(
      find.descendant(of: row, matching: find.text('15:00')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('nutrition-amount-add')));
    await tester.pumpAndSettle();

    final entries = await _entriesOf(tester, viewModel, _yesterday);
    expect(entries.map((e) => e.localTime?.format()), ['07:30', '15:00']);
  });

  testWidgets('Eintragszeile zeigt die Uhrzeit im Untertitel', (tester) async {
    await _pump(tester, date: _yesterday);
    final row = find.byKey(const ValueKey('nutrition-entry-$_entryId'));
    await _scrollIntoView(tester, row);

    expect(
      find.descendant(
        of: row,
        matching: find.text('07:30 · 250 g · Hofmolkerei'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Bearbeiten-Sheet ändert die Uhrzeit, die Mahlzeit bleibt', (
    tester,
  ) async {
    final viewModel = await _pump(tester, date: _yesterday);
    final entryRow = find.byKey(const ValueKey('nutrition-entry-$_entryId'));
    await _scrollIntoView(tester, entryRow);
    await tester.tap(entryRow);
    await tester.pumpAndSettle();

    final row = find.byKey(_editTime);
    expect(
      find.descendant(of: row, matching: find.text('07:30')),
      findsOneWidget,
    );
    await tester.tap(find.descendant(of: row, matching: find.text('Uhrzeit')));
    await tester.pumpAndSettle();
    await _pickTime(tester, _editTime, const NutritionTime(9, 15));
    await tester.tap(find.text('Sichern'));
    await tester.pumpAndSettle();

    final entry = (await _entriesOf(tester, viewModel, _yesterday)).single;
    expect(entry.localTime, const NutritionTime(9, 15));
    expect(entry.meal, NutritionMeal.snacks);
    expect(
      find.descendant(
        of: entryRow,
        matching: find.text('09:15 · 250 g · Hofmolkerei'),
      ),
      findsOneWidget,
    );
  });

  for (final scale in [1.3, 1.5, 2.0]) {
    testWidgets('Textgröße $scale auf 320 pt: Zeile und Mengenschritt laufen '
        'nicht über', (tester) async {
      await _pump(
        tester,
        date: _yesterday,
        scale: scale,
        size: const Size(320, 1400),
      );
      final entryRow = find.byKey(const ValueKey('nutrition-entry-$_entryId'));
      await _scrollIntoView(tester, entryRow);
      expect(
        find.descendant(of: entryRow, matching: find.textContaining('07:30')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      await _openAmount(tester);
      final row = find.byKey(_amountTime);
      await _scrollIntoView(tester, row);
      await tester.tap(
        find.descendant(of: row, matching: find.text('Uhrzeit')),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
