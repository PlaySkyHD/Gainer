// Panel Tagesziel im Essen (R5 D.2, E #3, E #6): Die Makros tragen ihre
// Domänenfarbe ausdrücklich, nicht nur über die Position; „Tagesziele
// festlegen“ ist eine Zeilenaktion in 500.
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

const _accountId = '00000000-0000-4000-8000-000000000042';
const _today = '2026-10-12';

const _target = NutritionDayTarget(
  inputMode: NutritionTargetInputMode.grams,
  kilocalories: 2400,
  proteinGrams: 165,
  carbohydrateGrams: 260,
  fatGrams: 75,
);

void main() {
  testWidgets('Makros mit ausdrücklicher Domänenfarbe in fester Reihenfolge', (
    tester,
  ) async {
    await _pump(tester, withTargets: true);

    final summary = tester.widget<GainerNutritionSummary>(
      find.byKey(const ValueKey('nutrition-day-summary')),
    );
    expect(
      [for (final value in summary.macros) (value.name, value.macro)],
      [
        ('Protein', GainerMacro.protein),
        ('Kohlenhydrate', GainerMacro.carbohydrate),
        ('Fett', GainerMacro.fat),
      ],
    );
    expect([
      for (final bar in tester.widgetList<GainerMacroBar>(
        find.byType(GainerMacroBar),
      ))
        bar.macro,
    ], GainerMacro.values);
  });

  testWidgets('ohne Ziel: „Tagesziele festlegen“ als Zeilenaktion in 500', (
    tester,
  ) async {
    await _pump(tester, withTargets: false);

    final cue = tester.widget<Text>(find.text('Tagesziele festlegen'));
    expect(cue.style?.fontWeight, FontWeight.w500);
  });
}

Future<void> _pump(WidgetTester tester, {required bool withTargets}) async {
  tester.view.physicalSize = const Size(393, 852);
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
  if (withTargets) {
    await repository.saveTargets(
      training: _target,
      restDay: _target,
      saltGrams: null,
      fiberGrams: null,
    );
  }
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
