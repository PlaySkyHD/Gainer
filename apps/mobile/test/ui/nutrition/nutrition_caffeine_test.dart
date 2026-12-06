// Koffein im Ernährungstag (#709): Zeile unter dem Panel Tagesziel, Sheet mit
// Kurve, Hinweisen und Schätzungshinweis, Weg zu den Einstellungen und die
// Anzeige im Mengenschritt.
import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/profile/personal_data.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/nutrition/caffeine_curve.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/nutrition/caffeine_sheet.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_screen.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_view_model.dart';
import 'package:gainer_mobile/ui/features/profile/caffeine_settings_section.dart';

import '../../support/personal_data_support.dart';
import '../training/training_test_support.dart' show settle;

const _accountId = '00000000-0000-4000-8000-000000000709';
const _today = '2026-10-12';
const _yesterday = '2026-10-11';
const _row = ValueKey('nutrition-caffeine-row');
const _chart = ValueKey('caffeine-chart');

int _nextEntry = 100;

NutritionEntry _drink(
  String name, {
  double? caffeine,
  NutritionTime time = const NutritionTime(15, 0),
  NutritionMeal meal = NutritionMeal.snacks,
}) => NutritionEntry(
  entryId:
      '00000000-0000-4000-8000-${(_nextEntry++).toString().padLeft(12, '0')}',
  meal: meal,
  position: _nextEntry,
  productName: name,
  brand: null,
  amountGrams: 100,
  per100Grams: NutritionTotals(kilocalories: 2, caffeineMilligrams: caffeine),
  source: null,
  localTime: time,
);

/// Repository, dessen Vortag sich nicht lesen lässt (etwa eine defekte
/// lokale Arbeitskopie).
class _PreviousDayFailingRepository extends NutritionRepository {
  _PreviousDayFailingRepository({required super.store, super.ids, super.clock});

  @override
  Future<NutritionDay> readPreviousDay(String localDate) =>
      Future.error(const FormatException('defekter Vortag'));
}

/// Ernährungstag heute 10:00 mit [today] und [yesterday]; mit [personal]
/// stehen die Koffein-Einstellungen bereit.
Future<NutritionViewModel> _pump(
  WidgetTester tester, {
  List<NutritionEntry> today = const [],
  List<NutritionEntry> yesterday = const [],
  double scale = 1,
  PersonalData? personal,
  bool previousDayFails = false,
}) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final database = LocalDatabase(NativeDatabase.memory());
  addTearDown(database.close);
  var nextId = 500;
  final repository =
      (previousDayFails
      ? _PreviousDayFailingRepository.new
      : NutritionRepository.new)(
        store: LocalSyncStore(database: database, accountId: _accountId),
        ids: () =>
            '00000000-0000-4000-8000-${(nextId++).toString().padLeft(12, '0')}',
        clock: () => DateTime(2026, 10, 12, 10),
      );
  await tester.runAsync(() async {
    for (final entry in yesterday) {
      await repository.saveEntry(_yesterday, entry);
    }
    for (final entry in today) {
      await repository.saveEntry(_today, entry);
    }
  });
  final viewModel = NutritionViewModel(
    repository: repository,
    localDate: _today,
    personalData: personal,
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
  await tester.runAsync(viewModel.load);
  await tester.pumpAndSettle();
  return viewModel;
}

Future<void> _openSheet(WidgetTester tester) async {
  await Scrollable.ensureVisible(tester.element(find.byKey(_row)));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(_row));
  await tester.pumpAndSettle();
  expect(find.byType(CaffeineSheet), findsOneWidget);
}

/// Sheet allein für eine Kurve aus [day] (Minute, mg) mit [settings].
Future<void> _pumpSheet(
  WidgetTester tester,
  List<CaffeineIntake> day, {
  CaffeineSettings settings = const CaffeineSettings(),
  double scale = 1,
  VoidCallback? onOpenSettings,
}) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    CupertinoApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: GainerDesign(child: child!),
      ),
      home: CupertinoPageScaffold(
        child: CaffeineSheet(
          curve: CaffeineCurve(
            day: day,
            previousDay: const [],
            settings: settings,
          ),
          onOpenSettings: onOpenSettings,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('Zeile in der Tageskarte', () {
    testWidgets('ohne Koffein am Tag und am Vortag keine Zeile', (
      tester,
    ) async {
      await _pump(
        tester,
        today: [_drink('Wasser')],
        yesterday: [_drink('Saft')],
      );

      expect(find.byKey(_row), findsNothing);
      expect(find.text('Koffein'), findsNothing);
    });

    testWidgets('150 mg um 15:00: Tagessumme und Restmenge zur Schlafenszeit', (
      tester,
    ) async {
      await _pump(tester, today: [_drink('Kaffee', caffeine: 150)]);

      expect(find.byKey(_row), findsOneWidget);
      expect(find.text('150 mg'), findsOneWidget);
      expect(find.text('zur Schlafenszeit ~49 mg'), findsOneWidget);
    });

    testWidgets('nur der Vortag: Zeile mit Restkoffein', (tester) async {
      await _pump(
        tester,
        yesterday: [
          _drink('Espresso', caffeine: 200, time: const NutritionTime(22, 0)),
        ],
      );

      expect(find.byKey(_row), findsOneWidget);
      expect(find.text('0 mg'), findsOneWidget);
      expect(find.text('zur Schlafenszeit ~6 mg'), findsOneWidget);
    });

    testWidgets('ein unlesbarer Vortag blockiert den Tag nicht', (
      tester,
    ) async {
      await _pump(
        tester,
        today: [_drink('Kaffee', caffeine: 150)],
        previousDayFails: true,
      );

      expect(find.byKey(_row), findsOneWidget);
      expect(find.text('150 mg'), findsOneWidget);
      expect(find.text('zur Schlafenszeit ~49 mg'), findsOneWidget);
    });
  });

  group('Sheet', () {
    testWidgets('zeigt Kurve, Hinweise und Schätzung; VoiceOver liest die '
        'Zusammenfassung', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, today: [_drink('Kaffee', caffeine: 150)]);
      await _openSheet(tester);

      expect(find.byKey(_chart), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(_chart),
          matching: find.byType(CustomPaint),
        ),
        findsWidgets,
      );
      expect(
        tester.getSemantics(find.byKey(_chart)).label,
        'Koffeinverlauf. Tagessumme 150 mg, zur Schlafenszeit 23:00 etwa '
        '49 mg, Toleranz 30 mg.',
      );
      // 49 mg zur Schlafenszeit liegen über 30 mg.
      expect(find.text(caffeineToleranceNote), findsOneWidget);
      expect(find.text(caffeineDailyLimitNote), findsNothing);
      expect(
        find.text(
          'Schätzung. Wie schnell Koffein abgebaut wird, ist sehr individuell '
          '(etwa 1,5 bis 9,5 Stunden Halbwertszeit). Keine medizinische '
          'Aussage.',
        ),
        findsOneWidget,
      );
      // Ohne persönliche Daten gibt es keinen Weg zu den Einstellungen.
      expect(find.byKey(const ValueKey('caffeine-settings')), findsNothing);
      semantics.dispose();
    });

    testWidgets('Markierungen der Schlafenszeit und der Toleranz', (
      tester,
    ) async {
      await _pumpSheet(tester, [(minute: 900, milligrams: 150)]);

      final painter =
          tester
                  .widgetList<CustomPaint>(
                    find.descendant(
                      of: find.byKey(_chart),
                      matching: find.byType(CustomPaint),
                    ),
                  )
                  .map((paint) => paint.painter)
                  .whereType<CustomPainter>()
                  .single
              as dynamic;
      expect(painter.bedtimeMinute, 1380);
      expect(painter.toleranceMilligrams, 30);
      expect(painter.endMinute, 1440);
    });

    testWidgets('400 mg ohne, 401 mg mit Hinweis auf den Richtwert', (
      tester,
    ) async {
      await _pumpSheet(tester, [
        (minute: 480, milligrams: 200),
        (minute: 720, milligrams: 200),
      ]);
      expect(find.text(caffeineDailyLimitNote), findsNothing);

      await _pumpSheet(tester, [
        (minute: 480, milligrams: 201),
        (minute: 720, milligrams: 200),
      ]);
      expect(find.text(caffeineDailyLimitNote), findsOneWidget);
    });

    testWidgets('Toleranz: Hinweis nur über der gerundeten Restmenge', (
      tester,
    ) async {
      // 150 mg um 15:00 sind um 23:00 gerundet 49 mg.
      const at15 = [(minute: 900, milligrams: 150.0)];
      await _pumpSheet(
        tester,
        at15,
        settings: const CaffeineSettings(toleranceMilligrams: 50),
      );
      expect(find.text(caffeineToleranceNote), findsNothing);

      await _pumpSheet(
        tester,
        at15,
        settings: const CaffeineSettings(toleranceMilligrams: 45),
      );
      expect(find.text(caffeineToleranceNote), findsOneWidget);
    });

    for (final scale in [1.3, 2.0]) {
      testWidgets('Textgröße $scale: alles erreichbar, nichts läuft über', (
        tester,
      ) async {
        var opened = 0;
        await _pumpSheet(
          tester,
          [(minute: 480, milligrams: 250), (minute: 720, milligrams: 200)],
          scale: scale,
          onOpenSettings: () => opened++,
        );
        expect(tester.takeException(), isNull);

        final scroll = find.descendant(
          of: find.byKey(const ValueKey('caffeine-sheet-scroll')),
          matching: find.byType(Scrollable),
        );
        for (final key in const [
          ValueKey('caffeine-tolerance-note'),
          ValueKey('caffeine-daily-limit-note'),
          ValueKey('caffeine-estimate-note'),
          ValueKey('caffeine-settings'),
        ]) {
          await tester.scrollUntilVisible(
            find.byKey(key),
            120,
            scrollable: scroll,
          );
          expect(find.byKey(key), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
        await tester.tap(find.byKey(const ValueKey('caffeine-settings')));
        expect(opened, 1);
      });
    }

    testWidgets('„Einstellungen“: Toleranz 50 mg steht danach im Sheet', (
      tester,
    ) async {
      final database = LocalDatabase(NativeDatabase.memory());
      final personal = personalDataFor(
        LocalSyncStore(database: database, accountId: _accountId),
        now: DateTime(2026, 10, 12, 10),
      );
      addTearDown(() async {
        await personal.dispose();
        await database.close();
      });
      final semantics = tester.ensureSemantics();
      await _pump(
        tester,
        today: [_drink('Kaffee', caffeine: 150)],
        personal: personal,
      );
      await settle(tester);
      await _openSheet(tester);

      await tester.tap(find.byKey(const ValueKey('caffeine-settings')));
      await settle(tester);
      expect(find.byType(CaffeineSettingsScreen), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('caffeine-tolerance')));
      await settle(tester);
      for (var i = 0; i < 4; i++) {
        await tester.tap(
          find.byWidgetPredicate(
            (widget) =>
                widget is GainerStepperButton &&
                widget.icon == CupertinoIcons.plus,
          ),
        );
        await tester.pump();
      }
      expect(find.text('50 mg'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('caffeine-setting-save')));
      await settle(tester);
      expect(personal.state.value.values.caffeine.toleranceMilligrams, 50);

      Navigator.of(tester.element(find.byType(CaffeineSettingsScreen))).pop();
      await settle(tester);
      expect(find.byType(CaffeineSheet), findsOneWidget);
      expect(
        tester.getSemantics(find.byKey(_chart)).label,
        contains('Toleranz 50 mg'),
      );
      expect(find.text(caffeineToleranceNote), findsNothing);
      semantics.dispose();
    });
  });

  group('Mengenschritt', () {
    Future<void> openRecent(WidgetTester tester, String name) async {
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
      await tester.tap(find.descendant(of: row, matching: find.text(name)));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('nutrition-amount-add')),
        findsOneWidget,
      );
    }

    testWidgets('zeigt Koffein nur, wenn das Lebensmittel einen Wert hat', (
      tester,
    ) async {
      await _pump(
        tester,
        yesterday: [
          _drink('Espresso', caffeine: 133, meal: NutritionMeal.breakfast),
          _drink('Skyr', meal: NutritionMeal.breakfast),
        ],
      );

      await openRecent(tester, 'Espresso');
      expect(find.text('Koffein 133 mg'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('nutrition-entry-amount')),
        '60',
      );
      await tester.pump();
      expect(find.text('Koffein 80 mg'), findsOneWidget);
      unawaited(tester.binding.handlePopRoute());
      await tester.pumpAndSettle();
    });

    testWidgets('ohne Wert keine Koffeinzeile', (tester) async {
      await _pump(
        tester,
        yesterday: [_drink('Skyr', meal: NutritionMeal.breakfast)],
      );

      await openRecent(tester, 'Skyr');
      expect(
        find.byKey(const ValueKey('nutrition-amount-caffeine')),
        findsNothing,
      );
    });
  });

  group('Formular', () {
    testWidgets('Koffein über 100.000 mg pro 100 g wird am Feld gemeldet', (
      tester,
    ) async {
      await _pump(tester);
      await tester.tap(find.byKey(const ValueKey('meal-add-snacks')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('nutrition-mode-manual')));
      await tester.pumpAndSettle();
      final field = find.byKey(const ValueKey('nutrition-entry-caffeine'));
      await tester.scrollUntilVisible(
        field,
        120,
        scrollable: find
            .byWidgetPredicate(
              (widget) =>
                  widget is Scrollable &&
                  widget.axisDirection == AxisDirection.down,
            )
            .last,
      );

      await tester.enterText(field, '100001');
      await tester.pump();
      expect(
        find.text('Koffein kann höchstens 100.000 mg pro 100 g betragen.'),
        findsOneWidget,
      );
      await tester.enterText(field, '100000');
      await tester.pump();
      expect(
        find.text('Koffein kann höchstens 100.000 mg pro 100 g betragen.'),
        findsNothing,
      );
    });
  });
}
