// Tageskarte mit Aktivitätsausgleich (#819): Ziel inklusive Ausgleich und die
// Zeile darunter, einmal mit Plus und einmal mit Minus.
import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/health/daily_activity_repository.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/health/daily_activity.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_screen.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_view_model.dart';

const _accountId = '00000000-0000-4000-8000-000000000820';

/// Fester Mittag, damit „Heute“ und das Datum nie mit der echten Uhr kippen.
DateTime _goldenNow() => DateTime.utc(2026, 10, 12, 12);

const _rest = NutritionDayTarget(
  inputMode: NutritionTargetInputMode.grams,
  kilocalories: 2730,
  proteinGrams: 180,
  carbohydrateGrams: 350,
  fatGrams: 85,
);

const _training = NutritionDayTarget(
  inputMode: NutritionTargetInputMode.grams,
  kilocalories: 3000,
  proteinGrams: 180,
  carbohydrateGrams: 400,
  fatGrams: 85,
);

void main() {
  for (final variant in const [
    // Gestern 1.150 kcal gegen 630 kcal üblich: +390 kcal.
    (name: 'plus_light', brightness: Brightness.light, yesterday: 1150),
    (name: 'plus_dark', brightness: Brightness.dark, yesterday: 1150),
    // Gestern 450 kcal gegen 630 kcal üblich: −135 kcal.
    (name: 'minus_light', brightness: Brightness.light, yesterday: 450),
  ]) {
    testWidgets('nutrition day with activity adjustment ${variant.name}', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final database = LocalDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      var nextId = 700;
      String ids() =>
          '00000000-0000-4000-8000-${(nextId++).toString().padLeft(12, '0')}';
      final store = LocalSyncStore(database: database, accountId: _accountId);
      final repository = NutritionRepository(
        store: store,
        ids: ids,
        clock: _goldenNow,
      );
      await repository.saveTargets(
        training: _training,
        restDay: _rest,
        saltGrams: null,
        fiberGrams: null,
        activityAdjustment: true,
      );
      final activity = DailyActivityRepository(
        store: store,
        ids: ids,
        clock: _goldenNow,
      );
      final today = LocalDay.parse('2026-10-12');
      for (var back = 2; back <= 13; back++) {
        await activity.save(
          DailyActivityDay(
            localDate: today.addDays(-back).toIso(),
            activeEnergyKcal: 630,
          ),
        );
      }
      await activity.save(
        DailyActivityDay(
          localDate: today.addDays(-1).toIso(),
          activeEnergyKcal: variant.yesterday,
        ),
      );
      final viewModel = NutritionViewModel(
        repository: repository,
        localDate: today.toIso(),
      );
      addTearDown(viewModel.dispose);
      await tester.pumpWidget(
        CupertinoApp(
          debugShowCheckedModeBanner: false,
          theme: GainerTheme.forBrightness(variant.brightness),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(platformBrightness: variant.brightness),
            child: GainerDesign(child: child!),
          ),
          home: NutritionScreen(viewModel: viewModel),
        ),
      );
      await viewModel.load();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const ValueKey('nutrition-activity-adjustment-row')),
        findsOneWidget,
      );
      await expectLater(
        find.byType(NutritionScreen),
        matchesGoldenFile(
          'goldens/nutrition_activity_adjustment_${variant.name}.png',
        ),
      );
    }, tags: ['golden']);
  }
}
