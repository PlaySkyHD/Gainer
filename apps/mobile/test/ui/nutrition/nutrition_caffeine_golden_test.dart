import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/nutrition/caffeine_curve.dart';
import 'package:gainer_mobile/domain/models/nutrition/caffeine_window.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/nutrition/caffeine_history_chart.dart';
import 'package:gainer_mobile/ui/features/nutrition/caffeine_history_view_model.dart';
import 'package:gainer_mobile/ui/features/nutrition/caffeine_metrics_section.dart';
import 'package:gainer_mobile/ui/features/nutrition/caffeine_sheet.dart';

const _accountId = '00000000-0000-4000-8000-000000000752';
const _today = '2026-10-12';

/// Feste Uhr mittags, damit „Heute“, „Jetzt“ und die Linien täglich gleich
/// bleiben.
DateTime _goldenNow() => DateTime(2026, 10, 12, 13, 30);

typedef _Drink = ({String date, int minute, double milligrams});

/// Kaffee am Morgen, Espresso mittags, ein für 16:00 geplanter Energy Drink
/// und Restkoffein vom Vorabend: über 400 mg und zur Schlafenszeit über der
/// Toleranz, damit der Über-Satz mit Symbol, der 400-mg-Hinweis, beide
/// Linien mit „Jetzt“ und die Legende im Bild stehen; der Bereich zur
/// Schlafwirkung ist eingeklappt.
const _overDrinks = <_Drink>[
  (date: _today, minute: 480, milligrams: 180),
  (date: _today, minute: 780, milligrams: 133),
  (date: _today, minute: 960, milligrams: 100),
  (date: '2026-10-11', minute: 1260, milligrams: 90),
];

/// Ein Kaffee am Morgen: zur Schlafenszeit unter der Toleranz, damit der
/// Unter-Satz ohne Symbol im Bild steht.
const _underDrinks = <_Drink>[(date: _today, minute: 480, milligrams: 100)];

/// Eine Woche mit Kaffee an mehreren Tagen und einem geplanten Getränk.
const _weekDrinks = <_Drink>[
  (date: '2026-10-05', minute: 480, milligrams: 150),
  (date: '2026-10-07', minute: 900, milligrams: 200),
  (date: '2026-10-09', minute: 1260, milligrams: 120),
  (date: _today, minute: 480, milligrams: 180),
  (date: _today, minute: 960, milligrams: 100),
  (date: '2026-10-14', minute: 540, milligrams: 160),
];

/// Repository und Verlauf mit [drinks]; der Verlauf ist geladen.
Future<CaffeineHistoryViewModel> _history(
  WidgetTester tester,
  List<_Drink> drinks,
) async {
  final database = LocalDatabase(NativeDatabase.memory());
  addTearDown(database.close);
  var nextId = 100;
  final repository = NutritionRepository(
    store: LocalSyncStore(database: database, accountId: _accountId),
    ids: () =>
        '00000000-0000-4000-8000-${(nextId++).toString().padLeft(12, '0')}',
    clock: _goldenNow,
  );
  final history = CaffeineHistoryViewModel(
    repository: repository,
    selectedDate: _today,
    settingsOf: () => const CaffeineSettings(),
  );
  addTearDown(history.dispose);
  await tester.runAsync(() async {
    for (final (index, drink) in drinks.indexed) {
      await repository.saveEntry(
        drink.date,
        NutritionEntry(
          entryId:
              '00000000-0000-4000-8000-${index.toString().padLeft(12, '0')}',
          meal: NutritionMeal.snacks,
          position: index,
          productName: 'Getränk',
          brand: null,
          amountGrams: 100,
          per100Grams: NutritionTotals(
            kilocalories: 2,
            caffeineMilligrams: drink.milligrams,
          ),
          source: null,
          localTime: NutritionTime(drink.minute ~/ 60, drink.minute % 60),
        ),
      );
    }
    await history.load();
  });
  return history;
}

Widget _sheet(CaffeineHistoryViewModel history) => ListenableBuilder(
  listenable: history,
  builder: (context, _) => CaffeineSheet(
    curve: history.timeline().day(_today),
    history: history,
    onOpenSettings: () {},
  ),
);

Widget _app(Brightness brightness, double scale, Widget home) => CupertinoApp(
  debugShowCheckedModeBanner: false,
  theme: GainerTheme.forBrightness(brightness),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      platformBrightness: brightness,
      textScaler: TextScaler.linear(scale),
    ),
    child: GainerDesign(child: child!),
  ),
  home: home,
);

void main() {
  for (final variant in const [
    (name: 'light', brightness: Brightness.light, scale: 1.0),
    (name: 'dark', brightness: Brightness.dark, scale: 1.0),
    (name: 'light_scale2', brightness: Brightness.light, scale: 2.0),
    (name: 'dark_scale2', brightness: Brightness.dark, scale: 2.0),
  ]) {
    testWidgets('caffeine row ${variant.name}', (tester) async {
      final history = await _history(tester, _overDrinks);
      tester.view.physicalSize = const Size(390, 240);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        _app(
          variant.brightness,
          variant.scale,
          CupertinoPageScaffold(
            child: Padding(
              padding: const EdgeInsets.all(GainerSpacing.m),
              child: Align(
                alignment: Alignment.topCenter,
                child: NutritionCaffeineRow(
                  curve: history.timeline().day(_today),
                  onTap: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(CupertinoPageScaffold),
        matchesGoldenFile('goldens/nutrition_caffeine_row_${variant.name}.png'),
      );
    }, tags: ['golden']);

    testWidgets('caffeine sheet ${variant.name}', (tester) async {
      final history = await _history(tester, _overDrinks);
      tester.view.physicalSize = const Size(390, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        _app(
          variant.brightness,
          variant.scale,
          CupertinoPageScaffold(
            child: GainerSheetFrame(child: _sheet(history)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(GainerSheetFrame),
        matchesGoldenFile(
          'goldens/nutrition_caffeine_sheet_${variant.name}.png',
        ),
      );
    }, tags: ['golden']);

    testWidgets('caffeine sheet sleep info open ${variant.name}', (
      tester,
    ) async {
      final history = await _history(tester, _underDrinks);
      tester.view.physicalSize = Size(390, variant.scale > 1 ? 3200 : 1900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        _app(
          variant.brightness,
          variant.scale,
          CupertinoPageScaffold(
            child: GainerSheetFrame(child: _sheet(history)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('caffeine-sleep-info')));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const ValueKey('caffeine-sleep-info-body')),
        findsOneWidget,
      );
      await expectLater(
        find.byType(GainerSheetFrame),
        matchesGoldenFile(
          'goldens/nutrition_caffeine_sheet_sleep_info_${variant.name}.png',
        ),
      );
    }, tags: ['golden']);
  }

  for (final variant in const [
    (name: 'light', brightness: Brightness.light),
    (name: 'dark', brightness: Brightness.dark),
  ]) {
    // Tag über Mitternacht (15:00 bis 15:00), Woche und Monat (#774).
    for (final zoom in CaffeineZoom.values) {
      testWidgets('caffeine history ${zoom.name} ${variant.name}', (
        tester,
      ) async {
        final history = await _history(tester, _weekDrinks);
        await tester.runAsync(() async {
          history.setZoom(zoom);
          if (zoom == CaffeineZoom.day) {
            history.settle(
              CaffeineTimeline.dayNumberOf('2026-10-11') * 1440 + 900,
            );
          }
          await history.ensureLoaded(
            history.window.start - history.window.length,
            history.window.end + history.window.length,
          );
        });
        tester.view.physicalSize = const Size(390, 520);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          _app(
            variant.brightness,
            1,
            CupertinoPageScaffold(
              child: Padding(
                padding: const EdgeInsets.all(GainerSpacing.m),
                child: GainerCard(
                  child: CaffeineHistoryChart(
                    history: history,
                    selected: history.timeline().day(_today),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        await expectLater(
          find.byType(CupertinoPageScaffold),
          matchesGoldenFile(
            'goldens/nutrition_caffeine_history_${zoom.name}_${variant.name}.png',
          ),
        );
      }, tags: ['golden']);
    }

    // Kennzahlen (#753) der abgeschlossenen Vorwoche: alle vier Zeilen.
    testWidgets('caffeine metrics week ${variant.name}', (tester) async {
      final history = await _history(tester, _weekDrinks);
      await tester.runAsync(() async {
        history.setZoom(CaffeineZoom.week);
        history.settle(history.window.start - 7 * 1440);
        await history.ensureLoaded(
          history.window.start - history.window.length,
          history.window.end + history.window.length,
        );
      });
      tester.view.physicalSize = const Size(390, 860);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        _app(
          variant.brightness,
          1,
          CupertinoPageScaffold(
            child: Padding(
              padding: const EdgeInsets.all(GainerSpacing.m),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  GainerCard(
                    child: CaffeineHistoryChart(
                      history: history,
                      selected: history.timeline().day(_today),
                    ),
                  ),
                  CaffeineMetricsSection(history: history),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Kennzahlen · 5.–11. Okt.'), findsOneWidget);
      expect(find.text('Nächte über Toleranz'), findsOneWidget);
      expect(find.text('Tage nie bei 0 mg'), findsOneWidget);
      await expectLater(
        find.byType(CupertinoPageScaffold),
        matchesGoldenFile(
          'goldens/nutrition_caffeine_metrics_week_${variant.name}.png',
        ),
      );
    }, tags: ['golden']);
  }
}
