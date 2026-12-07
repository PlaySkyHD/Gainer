// Koffein im Ernährungstag (#709): Zeile unter dem Panel Tagesziel, Sheet mit
// Kurve, Hinweisen und Schätzungshinweis, Weg zu den Einstellungen und die
// Anzeige im Mengenschritt. Tageshinweis und Bereich zur Schlafwirkung: #716.
import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/profile/personal_data.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/nutrition/caffeine_curve.dart';
import 'package:gainer_mobile/domain/models/nutrition/caffeine_sleep.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/nutrition/caffeine_curve_chart.dart';
import 'package:gainer_mobile/ui/features/nutrition/caffeine_history_view_model.dart';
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
const _bedtimeNote = ValueKey('caffeine-bedtime-note');
const _sleepInfo = ValueKey('caffeine-sleep-info');
const _sleepInfoBody = ValueKey('caffeine-sleep-info-body');

String _over(int mg, int tolerance) =>
    'Zur Schlafenszeit sind voraussichtlich noch etwa $mg mg aktiv, über '
    'deiner Toleranz von $tolerance mg. Das kann Einschlafen und Tiefschlaf '
    'beeinträchtigen.';

String _under(int mg, int tolerance) =>
    'Zur Schlafenszeit voraussichtlich etwa $mg mg, unter deiner Toleranz '
    'von $tolerance mg.';

/// Warnsymbol im Tageshinweis.
Finder _bedtimeWarning() => find.descendant(
  of: find.byKey(_bedtimeNote),
  matching: find.byIcon(CupertinoIcons.exclamationmark_triangle),
);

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

/// Repository, dessen Bereichslesen scheitert (etwa eine defekte lokale
/// Arbeitskopie eines Vortags).
class _PreviousDayFailingRepository extends NutritionRepository {
  _PreviousDayFailingRepository({required super.store, super.ids, super.clock});

  @override
  Future<List<NutritionDay>> readDaysBetween(String from, String to) =>
      Future.error(const FormatException('defekter Vortag'));
}

/// Ernährungstag heute 16:00 mit [today] und [yesterday]; mit [personal]
/// stehen die Koffein-Einstellungen bereit. [localDate] wählt den
/// angezeigten Tag.
Future<NutritionViewModel> _pump(
  WidgetTester tester, {
  List<NutritionEntry> today = const [],
  List<NutritionEntry> yesterday = const [],
  Map<String, List<NutritionEntry>> otherDays = const {},
  double scale = 1,
  PersonalData? personal,
  bool previousDayFails = false,
  String localDate = _today,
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
        clock: () => DateTime(2026, 10, 12, 16),
      );
  await tester.runAsync(() async {
    for (final entry in yesterday) {
      await repository.saveEntry(_yesterday, entry);
    }
    for (final entry in today) {
      await repository.saveEntry(_today, entry);
    }
    for (final MapEntry(key: date, value: entries) in otherDays.entries) {
      for (final entry in entries) {
        await repository.saveEntry(date, entry);
      }
    }
  });
  final viewModel = NutritionViewModel(
    repository: repository,
    localDate: localDate,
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

/// Sheet allein für einen heutigen Tag mit [day] (Minute, mg) und
/// [settings]; jetzt ist 23:30, alle Einträge liegen davor.
Future<CaffeineHistoryViewModel> _pumpSheet(
  WidgetTester tester,
  List<({int minute, double milligrams})> day, {
  CaffeineSettings settings = const CaffeineSettings(),
  double scale = 1,
  VoidCallback? onOpenSettings,
  DateTime? now,
  NutritionRepository Function(LocalSyncStore store, DateTime Function() clock)?
  repositoryOf,
  bool disableAnimations = false,
}) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final database = LocalDatabase(NativeDatabase.memory());
  addTearDown(database.close);
  final store = LocalSyncStore(database: database, accountId: _accountId);
  DateTime clock() => now ?? DateTime(2026, 10, 12, 23, 30);
  final repository =
      repositoryOf?.call(store, clock) ??
      NutritionRepository(store: store, clock: clock);
  await tester.runAsync(() async {
    for (final intake in day) {
      await repository.saveEntry(
        _today,
        _drink(
          'Getränk',
          caffeine: intake.milligrams,
          time: NutritionTime(intake.minute ~/ 60, intake.minute % 60),
        ),
      );
    }
  });
  final history = CaffeineHistoryViewModel(
    repository: repository,
    selectedDate: _today,
    settingsOf: () => settings,
  );
  addTearDown(history.dispose);
  await tester.runAsync(history.load);
  await tester.pumpWidget(
    CupertinoApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(scale),
          disableAnimations: disableAnimations,
        ),
        child: GainerDesign(child: child!),
      ),
      home: CupertinoPageScaffold(
        child: ListenableBuilder(
          listenable: history,
          builder: (context, _) => CaffeineSheet(
            curve: history.timeline().day(_today),
            history: history,
            onOpenSettings: onOpenSettings,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return history;
}

/// Painter der Seite des gewählten Tags.
CaffeineChartPainter _painter(WidgetTester tester) => tester
    .widgetList<CustomPaint>(
      find.descendant(
        of: find.byKey(_chart),
        matching: find.byType(CustomPaint),
      ),
    )
    .map((paint) => paint.painter)
    .whereType<CaffeineChartPainter>()
    .single;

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

  group('Tageswerte mit 7-Tage-Fenster und Tageslinie (#752)', () {
    testWidgets('Restkoffein von vor zwei Tagen zeigt die Zeile', (
      tester,
    ) async {
      // 200 mg · 0,5^(26 / 5) ≈ 5 mg um 00:00; bisher zählte nur der Vortag.
      await _pump(
        tester,
        otherDays: {
          '2026-10-10': [
            _drink('Energy', caffeine: 200, time: const NutritionTime(22, 0)),
          ],
        },
      );

      expect(find.byKey(_row), findsOneWidget);
      expect(find.text('0 mg'), findsOneWidget);
    });

    testWidgets('ein künftiger Tag rechnet mit Geplantem (Beispiel 4)', (
      tester,
    ) async {
      await _pump(
        tester,
        today: [
          _drink('Kaffee', caffeine: 100, time: const NutritionTime(8, 0)),
        ],
        otherDays: {
          '2026-10-13': [
            _drink('Kaffee', caffeine: 200, time: const NutritionTime(9, 0)),
          ],
        },
        localDate: '2026-10-13',
      );

      expect(find.text('zur Schlafenszeit ~29 mg'), findsOneWidget);
      await _openSheet(tester);
      expect(
        find.text(
          'Zur Schlafenszeit voraussichtlich etwa 29 mg, unter deiner '
          'Toleranz von 30 mg.',
        ),
        findsOneWidget,
      );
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
      expect(find.text(_over(49, 30)), findsOneWidget);
      expect(
        tester.getSemantics(find.byKey(_sleepInfo)).flagsCollection.isExpanded,
        Tristate.isFalse,
      );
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

      final painter = _painter(tester);
      expect(painter.data.marks.bedtime, 1380);
      expect(painter.data.marks.tolerance, 30);
      expect(painter.data.end - painter.data.start, 1440);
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

    testWidgets('Tageshinweis: über nur oberhalb der gerundeten Restmenge', (
      tester,
    ) async {
      // 150 mg um 15:00 sind um 23:00 gerundet 49 mg.
      const at15 = [(minute: 900, milligrams: 150.0)];
      await _pumpSheet(
        tester,
        at15,
        settings: const CaffeineSettings(toleranceMilligrams: 50),
      );
      expect(find.text(_under(49, 50)), findsOneWidget);
      expect(_bedtimeWarning(), findsNothing);

      await _pumpSheet(
        tester,
        at15,
        settings: const CaffeineSettings(toleranceMilligrams: 45),
      );
      expect(find.text(_over(49, 45)), findsOneWidget);
      expect(_bedtimeWarning(), findsOneWidget);
    });

    testWidgets('60 mg bei Toleranz 30 mg: Über-Satz mit Symbol direkt unter '
        'der Kurve', (tester) async {
      final semantics = tester.ensureSemantics();
      // 60 mg genau zur Schlafenszeit 23:00.
      await _pumpSheet(tester, [(minute: 1380, milligrams: 60)]);

      expect(find.text(_over(60, 30)), findsOneWidget);
      expect(_bedtimeWarning(), findsOneWidget);
      expect(
        tester.getTopLeft(find.byKey(_bedtimeNote)).dy,
        greaterThan(tester.getBottomLeft(find.byKey(_chart)).dy),
      );
      expect(
        tester.getSemantics(find.text(_over(60, 30))).label,
        _over(60, 30),
      );
      semantics.dispose();
    });

    testWidgets('30 mg bei Toleranz 30 mg: Gleichstand zählt als unter', (
      tester,
    ) async {
      await _pumpSheet(tester, [(minute: 1380, milligrams: 30)]);

      expect(find.text(_under(30, 30)), findsOneWidget);
      expect(_bedtimeWarning(), findsNothing);
    });

    testWidgets('gestern: „rechnerisch“ in der Vergangenheit', (tester) async {
      final viewModel = await _pump(
        tester,
        yesterday: [_drink('Kaffee', caffeine: 150)],
        localDate: _yesterday,
      );
      expect(viewModel.caffeineDayIsPast, isTrue);
      await _openSheet(tester);

      expect(
        find.text(
          'Zur Schlafenszeit waren rechnerisch noch etwa 49 mg aktiv, über '
          'deiner Toleranz von 30 mg. Das konnte Einschlafen und Tiefschlaf '
          'beeinträchtigen.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('voraussichtlich'), findsNothing);
    });

    testWidgets('Schlafwirkung: eingeklappt, auf- und zuklappbar, bei jedem '
        'Öffnen wieder eingeklappt', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, today: [_drink('Kaffee', caffeine: 150)]);
      await _openSheet(tester);
      Tristate expanded() => tester
          .getSemantics(find.byKey(_sleepInfo))
          .flagsCollection
          .isExpanded;

      expect(find.byKey(_sleepInfoBody), findsNothing);
      expect(expanded(), Tristate.isFalse);

      await tester.ensureVisible(find.byKey(_sleepInfo));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(_sleepInfo));
      await tester.pumpAndSettle();
      expect(find.byKey(_sleepInfoBody), findsOneWidget);
      expect(expanded(), Tristate.isTrue);
      for (final text in [
        'Gesamtschlafzeit −45 min',
        'Schlafeffizienz −7 %',
        'Einschlaflatenz +9 min',
        'Wachzeit nach dem Einschlafen +12 min',
        'Leichter Schlaf (N1) +6,1 min',
        'Tiefschlaf (N3/N4) −11,4 min',
        'Kaffee (107 mg): etwa 9 Stunden',
        'Pre-Workout (217,5 mg): etwa 13 Stunden',
        'Durchschnittswerte aus Studien, nicht deine persönliche Wirkung.',
        'Quelle: Gardiner et al. (2023), Sleep Medicine Reviews.',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      // Der Bereich steht zwischen Tageshinweis und Schätzungshinweis.
      final top = tester.getTopLeft(find.byKey(_sleepInfo)).dy;
      expect(
        top,
        greaterThan(tester.getBottomLeft(find.byKey(_bedtimeNote)).dy),
      );
      expect(
        tester.getBottomLeft(find.byKey(_sleepInfoBody)).dy,
        lessThan(
          tester
              .getTopLeft(find.byKey(const ValueKey('caffeine-estimate-note')))
              .dy,
        ),
      );

      await tester.tap(find.byKey(_sleepInfo));
      await tester.pumpAndSettle();
      expect(find.byKey(_sleepInfoBody), findsNothing);
      expect(expanded(), Tristate.isFalse);

      // Aufklappen, Sheet schließen und neu öffnen: wieder eingeklappt.
      await tester.tap(find.byKey(_sleepInfo));
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.byType(CaffeineSheet))).pop();
      await tester.pumpAndSettle();
      expect(find.byType(CaffeineSheet), findsNothing);
      await _openSheet(tester);
      expect(find.byKey(_sleepInfoBody), findsNothing);
      expect(expanded(), Tristate.isFalse);
      semantics.dispose();
    });

    testWidgets('keine persönliche Minutenangabe außerhalb der Studienwerte', (
      tester,
    ) async {
      for (final past in [false, true]) {
        for (final mg in [10.0, 30.0, 90.0]) {
          final sentence = caffeineBedtimeSentence(
            milligrams: mg.round(),
            toleranceMilligrams: 30,
            past: past,
          );
          expect(sentence.text, isNot(contains('min')));
          expect(sentence.text, isNot(contains('Stunde')));
        }
      }
      await _pumpSheet(tester, [(minute: 1380, milligrams: 90)]);
      final texts = tester
          .widgetList<Text>(
            find.descendant(
              of: find.byType(CaffeineSheet),
              matching: find.byType(Text),
            ),
          )
          .map((text) => text.data ?? '')
          .where((text) => text.contains('min'));
      expect(texts, isEmpty);
    });

    for (final scale in [1.3, 1.5, 2.0]) {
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

        final scroll = find
            .descendant(
              of: find.byKey(const ValueKey('caffeine-sheet-scroll')),
              matching: find.byType(Scrollable),
            )
            .first;
        for (final key in const [
          ValueKey('caffeine-bedtime-note'),
          ValueKey('caffeine-sleep-info'),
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

        // Ausgeklappt bleibt jede Zeile per Scrollen erreichbar.
        await tester.scrollUntilVisible(
          find.byKey(_sleepInfo),
          -120,
          scrollable: scroll,
        );
        await tester.tap(find.byKey(_sleepInfo));
        await tester.pumpAndSettle();
        final source = find.text(CaffeineSleepInfo.source);
        await tester.scrollUntilVisible(source, 120, scrollable: scroll);
        expect(source, findsOneWidget);
        expect(tester.takeException(), isNull);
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

      // Der Bereich zur Schlafwirkung schiebt die Zeile nach unten.
      await tester.ensureVisible(
        find.byKey(const ValueKey('caffeine-settings')),
      );
      await tester.pumpAndSettle();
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
      expect(find.text(_under(49, 50)), findsOneWidget);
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
