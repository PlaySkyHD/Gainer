// Durchgehender Koffeinverlauf im Sheet (#752, #774): Linien, freies
// Wischen, Grenzen, Skala, Titel, Zoom, „Zu …“, Gesten, VoiceOver,
// reduzierte Bewegung, Laden und Fehler; dazu die Kennzahlen unter der
// Kurve (#753) über die gezählten Tage.
import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/nutrition/caffeine_curve.dart';
import 'package:gainer_mobile/domain/models/nutrition/caffeine_window.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/nutrition/caffeine_curve_chart.dart';
import 'package:gainer_mobile/ui/features/nutrition/caffeine_history_chart.dart';
import 'package:gainer_mobile/ui/features/nutrition/caffeine_history_view_model.dart';
import 'package:gainer_mobile/ui/features/nutrition/caffeine_metrics_section.dart';
import 'package:gainer_mobile/ui/features/nutrition/caffeine_sheet.dart';

const _accountId = '00000000-0000-4000-8000-000000000752';
const _today = '2026-10-12'; // Montag
const _title = ValueKey('caffeine-period-title');
const _strip = ValueKey('caffeine-strip');
const _toSelected = ValueKey('caffeine-to-selected');
const _legend = ValueKey('caffeine-legend');

typedef _Drink = ({String date, int minute, double milligrams});

/// Repository, das jeden Bereich mitschreibt und auf Wunsch scheitert oder
/// wartet.
class _RecordingRepository extends NutritionRepository {
  _RecordingRepository({required super.store, super.ids, super.clock});

  final ranges = <({String from, String to})>[];
  bool fail = false;

  /// Bereiche ab diesem Datum scheitern.
  String? failFrom;
  Completer<void>? hold;

  @override
  Future<List<NutritionDay>> readDaysBetween(String from, String to) async {
    ranges.add((from: from, to: to));
    await hold?.future;
    if (fail || (failFrom != null && from.compareTo(failFrom!) >= 0)) {
      throw const FormatException('defekter Tag');
    }
    return super.readDaysBetween(from, to);
  }
}

int _nextId = 1;

Future<_RecordingRepository> _repository(
  WidgetTester tester,
  List<_Drink> drinks, {
  DateTime? now,
}) async {
  final database = LocalDatabase(NativeDatabase.memory());
  addTearDown(database.close);
  final repository = _RecordingRepository(
    store: LocalSyncStore(database: database, accountId: _accountId),
    ids: () =>
        '00000000-0000-4000-8000-${(_nextId++).toString().padLeft(12, '0')}',
    clock: () => now ?? DateTime(2026, 10, 12, 12),
  );
  await tester.runAsync(() async {
    for (final drink in drinks) {
      await repository.saveEntry(
        drink.date,
        NutritionEntry(
          entryId:
              '00000000-0000-4000-8000-${(_nextId++).toString().padLeft(12, '0')}',
          meal: NutritionMeal.snacks,
          position: _nextId,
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
  });
  return repository;
}

/// Sheet des heutigen Tags; jetzt ist 12:00, sofern nicht anders gesetzt.
Future<CaffeineHistoryViewModel> _pumpSheet(
  WidgetTester tester,
  NutritionRepository repository, {
  double scale = 1,
  bool disableAnimations = false,
  bool load = true,
  String selectedDate = _today,
  CaffeineSettings settings = const CaffeineSettings(),
  double height = 852,
}) async {
  tester.view.physicalSize = Size(393, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final history = CaffeineHistoryViewModel(
    repository: repository,
    selectedDate: selectedDate,
    settingsOf: () => settings,
  );
  addTearDown(history.dispose);
  if (load) await tester.runAsync(history.load);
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
            curve: history.timeline().day(selectedDate),
            history: history,
          ),
        ),
      ),
    ),
  );
  if (load) {
    await _settle(tester);
  } else {
    await tester.pump();
  }
  return history;
}

/// Wartet auf Lesen außerhalb der Fake-Uhr und Animationen.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
  }
}

String _titleText(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(_title)).data!;

int _day(String date) => CaffeineTimeline.dayNumberOf(date);

/// Absolute Minute am Tag [date].
int _at(String date, int hour, [int minute = 0]) =>
    _day(date) * 1440 + hour * 60 + minute;

CaffeineChartPainter? _visiblePainter(WidgetTester tester) => tester
    .widgetList<CustomPaint>(
      find.descendant(
        of: find.byType(CaffeineHistoryChart),
        matching: find.byType(CustomPaint),
      ),
    )
    .map((paint) => paint.painter)
    .whereType<CaffeineChartPainter>()
    .firstOrNull;

/// Beginn des gerade gezeichneten Ausschnitts.
int _start(WidgetTester tester) => _visiblePainter(tester)!.visible.start;

/// Gerade gezeichnete Skala.
double _top(WidgetTester tester) => _visiblePainter(tester)!.top.value;

/// Verschiebt den Streifen über seine Scroll-Position um [windows]
/// Ausschnittslängen (positiv in die Zukunft), genau und ohne die
/// Touch-Schwelle; wie beim Wischen folgt das Ausrollen.
Future<void> _drag(WidgetTester tester, double windows) async {
  final width = tester.getSize(find.byKey(_strip)).width;
  final position = tester
      .state<ScrollableState>(
        find.descendant(
          of: find.byKey(_strip),
          matching: find.byType(Scrollable),
        ),
      )
      .position;
  position.jumpTo(
    (position.pixels + windows * width).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    ),
  );
  await _settle(tester);
}

/// Scrollt den Streifen, bis der Ausschnitt bei [start] beginnt.
Future<void> _scrollTo(
  WidgetTester tester,
  CaffeineHistoryViewModel history,
  int start,
) => _drag(tester, (start - _start(tester)) / history.window.length);

Future<void> _fling(WidgetTester tester, {required bool toPast}) async {
  await tester.fling(find.byKey(_strip), Offset(toPast ? 150 : -150, 0), 600);
  await _settle(tester);
}

void main() {
  final morningAndPlanned = <_Drink>[
    (date: _today, minute: 480, milligrams: 100),
    (date: _today, minute: 960, milligrams: 100),
  ];

  group('Linien', () {
    testWidgets('jetzt 12:00 mit Eintrag um 16:00: Hauptlinie, gestrichelt '
        '„Mit Geplantem“ mit Sprung um 16:00 und Legende (AK 14)', (
      tester,
    ) async {
      final repository = await _repository(tester, morningAndPlanned);
      await _pumpSheet(tester, repository);

      expect(find.text('~13 mg'), findsOneWidget);
      expect(
        find.text(
          'Zur Schlafenszeit voraussichtlich etwa 13 mg, unter deiner '
          'Toleranz von 30 mg.',
        ),
        findsOneWidget,
      );
      expect(find.byKey(_legend), findsOneWidget);
      expect(find.text('Ohne weiteres Koffein'), findsOneWidget);
      expect(find.text('Mit Geplantem'), findsOneWidget);

      final data = _visiblePainter(tester)!.data;
      final start = data.start;
      final planned = data.planned!;
      expect(planned.first.minute, start + 720);
      double at(List<CaffeineSample> line, int minute) =>
          line.firstWhere((s) => s.minute == start + minute).milligrams;
      expect(at(planned, 960) - at(planned, 959), closeTo(100, 0.1));
      expect(at(data.main, 960), closeTo(at(data.main, 959), 0.1));
      expect(at(planned, 1380).round(), 50);
      expect(at(data.main, 1380).round(), 13);
    });

    testWidgets('ohne Einträge nach jetzt weder gestrichelte Linie noch '
        'Legende (AK 14)', (tester) async {
      final repository = await _repository(tester, [
        (date: _today, minute: 480, milligrams: 100),
      ]);
      await _pumpSheet(tester, repository);

      expect(_visiblePainter(tester)!.data.planned, isNull);
      expect(find.byKey(_legend), findsNothing);
    });

    testWidgets('unter 0,5 mg liegt die Linie auf der Nulllinie (AK 14)', (
      tester,
    ) async {
      final repository = await _repository(tester, [
        (date: '2026-10-11', minute: 0, milligrams: 100),
      ]);
      await _pumpSheet(tester, repository);

      final main = _visiblePainter(tester)!.data.main;
      expect(main.last.milligrams, 0);
      expect(main.first.milligrams, greaterThan(0.5));
    });

    test('die Skala umfasst die Linien an den Rändern des Ausschnitts, auch '
        'zwischen zwei Punkten', () {
      // „Mit Geplantem“ beginnt jetzt (Minute 0) und hat den nächsten Punkt
      // erst nach dem Monats-Abstand; am linken Rand (Minute 2) steht die
      // gezeichnete Linie noch bei etwa 198 mg.
      const CaffeineChartData data = (
        zoom: CaffeineZoom.month,
        start: 2,
        end: 1000,
        main: [(minute: 0, milligrams: 0.0), (minute: 1000, milligrams: 0.0)],
        planned: [
          (minute: 0, milligrams: 200.0),
          (minute: 120, milligrams: 80.0),
          (minute: 1000, milligrams: 0.0),
        ],
        now: 0,
        marks: (tolerance: 30, bedtime: 1380),
        atEnd: (main: 0.0, planned: 0.0),
      );

      expect(caffeineWindowTop(data), greaterThanOrEqualTo(198));
    });
  });

  group('Durchgehender Streifen', () {
    final days = <_Drink>[
      (date: '2026-10-09', minute: 480, milligrams: 100),
      (date: '2026-10-11', minute: 480, milligrams: 100),
      (date: _today, minute: 480, milligrams: 100),
    ];

    testWidgets('öffnet mit 00:00–24:00 des gewählten Tags (AK 4)', (
      tester,
    ) async {
      final repository = await _repository(tester, days);
      final history = await _pumpSheet(tester, repository);

      expect(_titleText(tester), 'Heute');
      expect(_start(tester), _at(_today, 0));
      expect(history.window.length, 1440);
      expect(find.byKey(_toSelected), findsNothing);
    });

    testWidgets('Schlafenszeit 01:00: Ausschnitt bis 02:00 (AK 4)', (
      tester,
    ) async {
      final repository = await _repository(tester, days);
      final history = await _pumpSheet(
        tester,
        repository,
        settings: const CaffeineSettings(bedtime: NutritionTime(1, 0)),
      );

      expect(history.window.length, 1560);
      final data = _visiblePainter(tester)!.data;
      expect(data.start, _at(_today, 0));
      expect(data.end, _at(_today, 0) + 1560);
    });

    testWidgets('geänderte Schlafenszeit bei offenem Sheet passt die Länge '
        'an (AK 4)', (tester) async {
      var settings = const CaffeineSettings(bedtime: NutritionTime(1, 0));
      final repository = await _repository(tester, days);
      final history = CaffeineHistoryViewModel(
        repository: repository,
        selectedDate: _today,
        settingsOf: () => settings,
      );
      addTearDown(history.dispose);
      await tester.runAsync(history.load);
      expect(history.window.length, 1560);

      settings = const CaffeineSettings();
      expect(history.window.length, 1440);
      expect(history.window.start, _at(_today, 0));
    });

    testWidgets('über Mitternacht: eine durchgehende Linie mit einer Skala, '
        'Zahlen bleiben beim gewählten Tag (AK 1)', (tester) async {
      final repository = await _repository(tester, days);
      final history = await _pumpSheet(
        tester,
        repository,
        selectedDate: '2026-10-11',
      );

      await _drag(tester, 15 / 24);
      expect(history.window.start, _at('2026-10-11', 15));
      expect(_start(tester), _at('2026-10-11', 15));
      final data = _visiblePainter(tester)!.data;
      // Eine Linie ohne Lücke von vor 15:00 bis nach 15:00 am Folgetag.
      expect(data.main.first.minute, lessThan(data.start));
      expect(data.main.last.minute, greaterThan(data.end));
      for (var i = 1; i < data.main.length; i++) {
        expect(
          data.main[i].minute - data.main[i - 1].minute,
          lessThanOrEqualTo(10),
        );
      }
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is CustomPaint && widget.painter is CaffeineYAxisPainter,
        ),
        findsOneWidget,
      );
      expect(_top(tester), caffeineWindowTop(data));
      // Mitteltag ist der 12.; Tagessumme oben bleibt die des 11.
      expect(_titleText(tester), 'Heute');
      expect(find.text('Zu 11. Okt.'), findsOneWidget);
      expect(find.text('100 mg'), findsOneWidget);
    });

    for (final zoom in CaffeineZoom.values) {
      testWidgets('Schwung rastet in ${zoom.name} nicht ein (AK 2)', (
        tester,
      ) async {
        final repository = await _repository(tester, [
          (date: '2026-03-02', minute: 480, milligrams: 100),
          ...days,
        ]);
        final history = await _pumpSheet(tester, repository);
        history.setZoom(zoom);
        await _settle(tester);

        await _fling(tester, toPast: true);
        final start = history.window.start;
        expect(start, _start(tester));
        expect(start % 1440, isNot(0));
        expect(start, greaterThan(history.minStart));
        expect(start, lessThan(history.maxStart));
      });
    }

    testWidgets('an den Grenzen federt der Ausschnitt zurück und endet dort '
        '(AK 3)', (tester) async {
      final repository = await _repository(tester, [
        (date: _today, minute: 480, milligrams: 100),
      ]);
      final history = await _pumpSheet(tester, repository);

      // Frühester Koffein-Tag ist heute; nach rechts bis zum Ende des
      // Restkoffeins: 100 mg um 08:00 sind am Folgetag bei 0 mg.
      await _fling(tester, toPast: true);
      expect(history.window.start, history.left);
      expect(_start(tester), _at(_today, 0));
      expect(_titleText(tester), 'Heute');
      await tester.fling(find.byKey(_strip), const Offset(-400, 0), 3000);
      await _settle(tester);
      expect(history.window.start, history.right - 1440);
      expect(_start(tester), _at('2026-10-13', 0));
      expect(_titleText(tester), 'Morgen');
    });

    testWidgets('kürzerer Verlauf als der Ausschnitt endet rechts (AK 3)', (
      tester,
    ) async {
      final repository = await _repository(tester, [
        (date: _today, minute: 480, milligrams: 100),
      ]);
      final history = await _pumpSheet(tester, repository);
      await tester.tap(find.text('Woche'));
      await _settle(tester);

      expect(history.window.start, history.right - 7 * 1440);
      await _drag(tester, -0.5);
      expect(_start(tester), history.right - 7 * 1440);
      await _drag(tester, 0.5);
      expect(_start(tester), history.right - 7 * 1440);
    });

    testWidgets('Woche: Titel nach der Mittagsregel (AK 6)', (tester) async {
      final repository = await _repository(tester, [
        (date: '2026-09-01', minute: 480, milligrams: 100),
        (date: '2026-10-30', minute: 480, milligrams: 100),
      ]);
      final history = await _pumpSheet(tester, repository);
      await tester.tap(find.text('Woche'));
      await _settle(tester);

      // Donnerstag, 15. Okt.
      await _scrollTo(tester, history, _at('2026-10-15', 12));
      expect(_start(tester), _at('2026-10-15', 12));
      expect(_titleText(tester), '15.–21. Okt.');
      await _scrollTo(tester, history, _at('2026-10-15', 12, 1));
      expect(_titleText(tester), '16.–22. Okt.');
      await _scrollTo(tester, history, _at('2026-09-28', 0));
      expect(_titleText(tester), '28. Sept. – 4. Okt.');
    });

    testWidgets('Skala steht während des Ziehens und passt sich danach an '
        '(AK 5)', (tester) async {
      final repository = await _repository(tester, [
        (date: '2026-10-11', minute: 480, milligrams: 400),
        (date: _today, minute: 480, milligrams: 50),
      ]);
      final history = await _pumpSheet(tester, repository);
      final before = _top(tester);
      expect(before, caffeineWindowTop(_visiblePainter(tester)!.data));

      final width = tester.getSize(find.byKey(_strip)).width;
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(_strip)),
      );
      for (var i = 0; i < 10; i++) {
        await gesture.moveBy(Offset(width / 10, 0));
        await tester.pump(const Duration(milliseconds: 16));
        expect(_top(tester), before);
      }
      await gesture.up();
      await tester.pump();
      expect(_start(tester), lessThan(_at(_today, 0)));

      await tester.pump(const Duration(milliseconds: 120));
      final middle = _top(tester);
      final target = caffeineWindowTop(_visiblePainter(tester)!.data);
      expect(target, greaterThan(before));
      expect(middle, greaterThan(before));
      expect(middle, lessThan(target));

      // Neues Ziehen hält die Skala auf dem Zwischenwert an.
      final again = await tester.startGesture(
        tester.getCenter(find.byKey(_strip)),
      );
      await again.moveBy(const Offset(30, 0));
      await tester.pump(const Duration(milliseconds: 16));
      await again.moveBy(const Offset(30, 0));
      final held = _top(tester);
      await tester.pump(const Duration(milliseconds: 200));
      expect(_top(tester), held);
      await again.up();
      await _settle(tester);
      expect(_top(tester), caffeineWindowTop(_visiblePainter(tester)!.data));
      expect(history.window.start, _start(tester));
    });

    testWidgets('reduzierte Bewegung: Skala ohne Übergang (AK 5)', (
      tester,
    ) async {
      final repository = await _repository(tester, [
        (date: '2026-10-11', minute: 480, milligrams: 400),
        (date: _today, minute: 480, milligrams: 50),
      ]);
      await _pumpSheet(tester, repository, disableAnimations: true);

      await tester.drag(find.byKey(_strip), const Offset(300, 0));
      await tester.pump();
      await tester.pump();
      expect(_top(tester), caffeineWindowTop(_visiblePainter(tester)!.data));
    });
  });

  group('Zoom und „Zu …“', () {
    final days = <_Drink>[
      (date: '2026-10-09', minute: 480, milligrams: 100),
      (date: '2026-10-11', minute: 480, milligrams: 100),
      (date: _today, minute: 480, milligrams: 100),
    ];

    testWidgets('„Zu …“ in „Tag“ führt zu 00:00 des gewählten Tags (AK 8)', (
      tester,
    ) async {
      final repository = await _repository(tester, days);
      final history = await _pumpSheet(tester, repository);

      await _drag(tester, -1);
      expect(_titleText(tester), 'Gestern');
      expect(_start(tester), _at('2026-10-11', 0));
      // Tagessumme und Hinweis gehören weiter zum gewählten Tag.
      expect(find.text('100 mg'), findsOneWidget);
      expect(find.text('Zu Heute'), findsOneWidget);

      await _drag(tester, -0.6);
      await tester.tap(find.byKey(_toSelected));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(tester.hasRunningAnimations, isTrue);
      await _settle(tester);
      expect(_start(tester), _at(_today, 0));
      expect(history.window.start, _at(_today, 0));
      expect(_titleText(tester), 'Heute');
      expect(find.byKey(_toSelected), findsNothing);
    });

    testWidgets('„Zu …“ während des Ausrollens führt zum gewählten Tag '
        '(AK 8)', (tester) async {
      final repository = await _repository(tester, [
        (date: '2026-06-01', minute: 480, milligrams: 100),
        ...days,
      ]);
      final history = await _pumpSheet(tester, repository);

      await tester.fling(find.byKey(_strip), const Offset(300, 0), 2000);
      for (
        var i = 0;
        i < 20 && find.byKey(_toSelected).evaluate().isEmpty;
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(tester.hasRunningAnimations, isTrue);
      await tester.tap(find.byKey(_toSelected));
      await _settle(tester);
      expect(_start(tester), _at(_today, 0));
      expect(history.window.start, _at(_today, 0));
      expect(_titleText(tester), 'Heute');
    });

    testWidgets('„Zu …“ in Woche stellt den Mittag in die Mitte (AK 8)', (
      tester,
    ) async {
      final repository = await _repository(tester, [
        (date: '2026-09-01', minute: 480, milligrams: 100),
        (date: '2026-10-14', minute: 480, milligrams: 100),
      ], now: DateTime(2026, 10, 14, 12));
      final history = await _pumpSheet(
        tester,
        repository,
        selectedDate: '2026-10-14',
      );
      await tester.tap(find.text('Woche'));
      await _settle(tester);
      expect(find.byKey(_toSelected), findsNothing);

      await _drag(tester, -1.2);
      expect(find.text('Zu Heute'), findsOneWidget);
      await tester.tap(find.byKey(_toSelected));
      await _settle(tester);
      // Rechts endet der Verlauf am 15.: Der Mittag des 14. steht so weit
      // in der Mitte, wie die Grenze es zulässt.
      final target = CaffeineWindow.atSelected(
        CaffeineZoom.week,
        _day('2026-10-14'),
        length: 7 * 1440,
      ).clamp(history.left, history.right);
      expect(history.window, target);
      expect(_start(tester), target.start);
      expect(target.counts(_day('2026-10-14')), isTrue);
      expect(find.byKey(_toSelected), findsNothing);
    });

    testWidgets('„Zu …“ nennt den gewählten Tag in Woche und Monat', (
      tester,
    ) async {
      // Heute ist Mittwoch, der 14.; gewählt ist heute.
      final repository = await _repository(tester, [
        (date: '2026-06-01', minute: 480, milligrams: 100),
        (date: '2026-10-14', minute: 480, milligrams: 100),
      ], now: DateTime(2026, 10, 14, 12));
      await _pumpSheet(tester, repository, selectedDate: '2026-10-14');

      for (final zoom in const ['Woche', 'Monat']) {
        await tester.tap(find.text(zoom));
        await _settle(tester);
        await _drag(tester, -1);
        expect(find.text('Zu Heute'), findsOneWidget, reason: zoom);
      }
    });

    testWidgets('„Zu …“ für einen anderen gewählten Tag nennt sein Datum', (
      tester,
    ) async {
      // Heute ist Montag, der 12.; gewählt ist Mittwoch, der 14.
      final repository = await _repository(tester, [
        (date: '2026-10-01', minute: 480, milligrams: 100),
        (date: '2026-10-14', minute: 480, milligrams: 100),
      ]);
      await _pumpSheet(tester, repository, selectedDate: '2026-10-14');

      await tester.tap(find.text('Woche'));
      await _settle(tester);
      await _drag(tester, -1);
      expect(find.text('Zu 14. Okt.'), findsOneWidget);
    });

    testWidgets('reduzierte Bewegung: „Zu …“ springt ohne Animation (AK 8)', (
      tester,
    ) async {
      final repository = await _repository(tester, days);
      await _pumpSheet(tester, repository, disableAnimations: true);

      await _drag(tester, -2);
      expect(_start(tester), _at('2026-10-10', 0));
      await tester.tap(find.byKey(_toSelected));
      await tester.pump();
      await tester.pump();
      expect(_start(tester), _at(_today, 0));
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('Segment behält die Mitte; zu „Tag“ der gewählte Tag (AK 9)', (
      tester,
    ) async {
      final repository = await _repository(tester, [
        (date: '2026-09-01', minute: 480, milligrams: 100),
        (date: '2026-10-30', minute: 480, milligrams: 100),
        ...days,
      ]);
      final history = await _pumpSheet(tester, repository);

      await tester.tap(find.text('Woche'));
      await _settle(tester);
      expect(history.zoom, CaffeineZoom.week);
      expect(history.window.length, 7 * 1440);
      expect(history.window.middle, _at(_today, 12));
      expect(_titleText(tester), '9.–15. Okt.');

      await tester.tap(find.text('Monat'));
      await _settle(tester);
      expect(history.window.length, 30 * 1440);
      expect(history.window.middle, _at(_today, 12));

      await tester.tap(find.text('Tag'));
      await _settle(tester);
      expect(_start(tester), _at(_today, 0));
      expect(_titleText(tester), 'Heute');

      // Gestern in der Mitte: Woche um gestern 12:00.
      await _drag(tester, -1);
      await tester.tap(find.text('Woche'));
      await _settle(tester);
      expect(history.window.middle, _at('2026-10-11', 12));
    });

    testWidgets('Pinch zoomt mit Haptik, Wischen ohne (AK 9)', (tester) async {
      var haptics = 0;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') haptics++;
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final repository = await _repository(tester, days);
      final history = await _pumpSheet(tester, repository);
      await _fling(tester, toPast: true);
      expect(haptics, 0);

      // Zwei Finger zusammenziehen: gröbere Stufe.
      final center = tester.getCenter(find.byKey(_strip));
      final first = await tester.startGesture(
        center - const Offset(100, 0),
        kind: PointerDeviceKind.touch,
      );
      final second = await tester.startGesture(
        center + const Offset(100, 0),
        pointer: 7,
        kind: PointerDeviceKind.touch,
      );
      await first.moveTo(center - const Offset(30, 0));
      await second.moveTo(center + const Offset(30, 0));
      await first.up();
      await second.up();
      await _settle(tester);
      expect(history.zoom, CaffeineZoom.week);
      expect(haptics, 1);

      // Auseinander: wieder feiner, der gewählte Tag liegt in der Woche.
      final third = await tester.startGesture(
        center - const Offset(20, 0),
        pointer: 8,
      );
      final fourth = await tester.startGesture(
        center + const Offset(20, 0),
        pointer: 9,
      );
      await third.moveTo(center - const Offset(120, 0));
      await fourth.moveTo(center + const Offset(120, 0));
      await third.up();
      await fourth.up();
      await _settle(tester);
      expect(history.zoom, CaffeineZoom.day);
      expect(_titleText(tester), 'Heute');
      expect(_start(tester), _at(_today, 0));
      expect(haptics, 2);
    });

    testWidgets('schneller Zoom hin und zurück während eines Sprungs: der '
        'ausblendende Streifen ändert nichts mehr', (tester) async {
      final repository = await _repository(tester, [
        (date: '2026-09-01', minute: 480, milligrams: 100),
        ...days,
      ]);
      final history = await _pumpSheet(tester, repository);

      history.step(-1);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(find.text('Woche'));
      await tester.pump(const Duration(milliseconds: 30));
      await tester.tap(find.text('Tag'));
      await _settle(tester);
      expect(history.zoom, CaffeineZoom.day);
      expect(history.window.start, _start(tester));
      expect(
        _titleText(tester),
        caffeineDayTitle(
          history.window.middleDay,
          today: caffeineDateOfDay(_day(_today)),
        ),
      );
    });

    testWidgets('senkrechtes Ziehen scrollt das Sheet, nicht den Ausschnitt '
        '(AK 10)', (tester) async {
      final repository = await _repository(tester, days);
      final history = await _pumpSheet(tester, repository, height: 500);
      final sheet = tester
          .state<ScrollableState>(
            find
                .descendant(
                  of: find.byKey(const ValueKey('caffeine-sheet-scroll')),
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position;
      expect(sheet.pixels, 0);

      await tester.drag(find.byKey(_strip), const Offset(0, -150));
      await _settle(tester);
      expect(sheet.pixels, greaterThan(0));
      expect(history.window.start, _at(_today, 0));
      expect(_start(tester), _at(_today, 0));
    });
  });

  group('Barrierefreiheit', () {
    testWidgets('Anpassen verschiebt um eine Länge; an der Grenze fehlt die '
        'Aktion; andere Ausschnitte lesen die Zusammenfassung (AK 12)', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final repository = await _repository(tester, [
        (date: '2026-10-11', minute: 480, milligrams: 100),
        ...morningAndPlanned,
      ]);
      await _pumpSheet(tester, repository);

      final chart = find.byKey(const ValueKey('caffeine-chart'));
      expect(
        tester.getSemantics(chart),
        matchesSemantics(
          label:
              'Koffeinverlauf. Tagessumme 200 mg, zur Schlafenszeit 23:00 '
              'etwa 13 mg, Toleranz 30 mg.',
          hint: 'Zum Verschieben nach oben oder unten wischen.',
          hasIncreaseAction: true,
          hasDecreaseAction: true,
        ),
      );

      tester.widget<Semantics>(chart).properties.onDecrease!();
      await _settle(tester);
      expect(_titleText(tester), 'Gestern');
      expect(_start(tester), _at('2026-10-11', 0));
      final semantics = tester.widget<Semantics>(chart).properties;
      expect(
        semantics.label,
        startsWith(
          'Koffeinverlauf Gestern. Höchstens etwa 100 mg, am Ende '
          'etwa',
        ),
      );
      // Frühester Koffein-Tag ist gestern: links geht es nicht weiter.
      expect(semantics.onDecrease, isNull);
      expect(semantics.onIncrease, isNotNull);
      handle.dispose();
    });

    for (final scale in const [1.3, 1.5, 2.0]) {
      testWidgets('Textgröße $scale: Kopf, „Zu …“, Legende und Achsen laufen '
          'nicht über (AK 13)', (tester) async {
        final repository = await _repository(tester, [
          (date: '2026-09-01', minute: 480, milligrams: 100),
          ...morningAndPlanned,
        ]);
        await _pumpSheet(tester, repository, scale: scale);
        expect(tester.takeException(), isNull);

        await _drag(tester, -0.6);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Woche'));
        await _settle(tester);
        await _drag(tester, -1);
        expect(find.byKey(_toSelected), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('Kennzahlen (#753)', () {
    const metrics = ValueKey('caffeine-metrics');
    // Rechenbeispiel aus #753: Mo 300 mg und Di 100 mg um 08:00, jetzt
    // Mi 12:00; Mi 18:00 ist geplant und zählt nicht.
    final example = <_Drink>[
      (date: '2026-10-12', minute: 480, milligrams: 300),
      (date: '2026-10-13', minute: 480, milligrams: 100),
      (date: '2026-10-14', minute: 1080, milligrams: 500),
    ];
    final wednesdayNoon = DateTime(2026, 10, 14, 12);

    testWidgets('Woche zeigt das Rechenbeispiel über die gezählten Tage, '
        '„Tag“ keine Kennzahlen (AK 7)', (tester) async {
      final repository = await _repository(tester, example, now: wednesdayNoon);
      final history = await _pumpSheet(
        tester,
        repository,
        selectedDate: '2026-10-14',
      );
      expect(find.byKey(metrics), findsNothing);

      await tester.tap(find.text('Woche'));
      await _settle(tester);
      // Der Verlauf ist kürzer als eine Woche: Der Ausschnitt endet rechts.
      expect(history.window.end, history.right);
      expect(_titleText(tester), '10.–16. Okt.');
      expect(find.byKey(metrics), findsOneWidget);
      expect(find.text('Kennzahlen · 10.–16. Okt.'), findsOneWidget);
      expect(find.text('Ø Koffeinspiegel'), findsOneWidget);
      expect(find.text('~48 mg'), findsOneWidget);
      expect(find.text('Nächte über Toleranz'), findsOneWidget);
      expect(find.text('Tage nie bei 0 mg'), findsOneWidget);
      expect(find.text('1 von 2'), findsNWidgets(2));
      expect(find.text('Ø Tagessumme'), findsOneWidget);
      expect(find.text('200 mg'), findsOneWidget);
      expect(find.text('an 2 Tagen mit Koffein'), findsOneWidget);
      expect(find.text(caffeineMetricsNote), findsOneWidget);
      // Zahlen oben bleiben beim gewählten Tag (Mi: nur das Geplante).
      expect(find.text('500 mg'), findsOneWidget);

      await tester.tap(find.text('Tag'));
      await _settle(tester);
      expect(find.byKey(metrics), findsNothing);
    });

    testWidgets('nach dem Ausrollen wechseln Titel und Kennzahlen; vor dem '
        'ersten Koffein-Tag keine Gruppe (AK 7)', (tester) async {
      final repository = await _repository(tester, example, now: wednesdayNoon);
      // Gewählt ist ein Tag weit vor dem ersten Koffein-Tag.
      final history = await _pumpSheet(
        tester,
        repository,
        selectedDate: '2026-09-20',
      );
      await tester.tap(find.text('Woche'));
      await _settle(tester);
      expect(_titleText(tester), '20.–26. Sept.');
      expect(find.byKey(metrics), findsNothing);

      // Rechts endet der Verlauf am 16.: Der Ausschnitt bleibt dort.
      await _scrollTo(tester, history, _at('2026-10-12', 0));
      expect(_start(tester), _at('2026-10-10', 0));
      expect(_titleText(tester), '10.–16. Okt.');
      expect(find.text('Kennzahlen · 10.–16. Okt.'), findsOneWidget);
      expect(find.text('~48 mg'), findsOneWidget);
      // Der Tageshinweis oben gehört weiter zum gewählten Tag.
      expect(find.text('0 mg'), findsOneWidget);
    });

    testWidgets('gezählte Tage in der Zukunft: keine Gruppe (AK 7)', (
      tester,
    ) async {
      final repository = await _repository(tester, example, now: wednesdayNoon);
      await _pumpSheet(tester, repository, selectedDate: '2026-11-10');
      await tester.tap(find.text('Woche'));
      await _settle(tester);
      expect(_titleText(tester), '4.–10. Nov.');
      expect(find.byKey(metrics), findsNothing);
    });

    testWidgets('ohne gezählte Nacht und Tag entfallen die Zeilen; ohne '
        'Koffein bis jetzt „Kein Koffein“ (AK 7)', (tester) async {
      final repository = await _repository(tester, [
        (date: _today, minute: 720, milligrams: 200),
      ], now: DateTime(2026, 10, 12, 10));
      await _pumpSheet(tester, repository);
      await tester.tap(find.text('Woche'));
      await _settle(tester);

      expect(find.byKey(metrics), findsOneWidget);
      expect(
        find.descendant(of: find.byKey(metrics), matching: find.text('~0 mg')),
        findsOneWidget,
      );
      expect(find.text('Nächte über Toleranz'), findsNothing);
      expect(find.text('Tage nie bei 0 mg'), findsNothing);
      expect(find.text('Kein Koffein'), findsOneWidget);
      expect(find.textContaining('Tagen mit Koffein'), findsNothing);
    });

    testWidgets('VoiceOver liest „Durchschnittlicher …“ statt „Ø“', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final repository = await _repository(tester, example, now: wednesdayNoon);
      await _pumpSheet(tester, repository, selectedDate: '2026-10-14');
      await tester.tap(find.text('Woche'));
      await _settle(tester);

      expect(
        find.bySemanticsLabel(
          'Durchschnittlicher Koffeinspiegel, etwa 48 Milligramm',
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          'Durchschnittliche Tagessumme, 200 Milligramm, an 2 Tagen mit '
          'Koffein',
        ),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel(RegExp('Ø')), findsNothing);
      // Keine Wertung und keine Schlafminuten.
      for (final word in ['zu viel', 'ungesund', 'Minuten Schlaf']) {
        expect(find.textContaining(word), findsNothing);
      }
      handle.dispose();
    });

    for (final scale in const [1.3, 1.5, 2.0]) {
      testWidgets('Textgröße $scale: Kennzahlen laufen nicht über (AK 13)', (
        tester,
      ) async {
        final repository = await _repository(
          tester,
          example,
          now: wednesdayNoon,
        );
        await _pumpSheet(
          tester,
          repository,
          scale: scale,
          selectedDate: '2026-10-14',
        );
        await tester.tap(find.text('Woche'));
        await _settle(tester);
        await tester.scrollUntilVisible(
          find.text(caffeineMetricsNote),
          200,
          scrollable: find
              .descendant(
                of: find.byKey(const ValueKey('caffeine-sheet-scroll')),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.pumpAndSettle();
        expect(find.text('an 2 Tagen mit Koffein'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('Laden', () {
    testWidgets('Lesefehler mit „Erneut versuchen“, das die Blöcke des '
        'Ausschnitts neu liest (AK 11)', (tester) async {
      final repository = await _repository(tester, morningAndPlanned);
      repository.fail = true;
      final history = await _pumpSheet(tester, repository);

      expect(find.text(caffeineHistoryError), findsOneWidget);
      expect(history.windowLoad, CaffeineHistoryLoad.failed);
      repository.fail = false;
      repository.ranges.clear();
      await tester.tap(find.text('Erneut versuchen'));
      await _settle(tester);
      expect(find.text(caffeineHistoryError), findsNothing);
      expect(_visiblePainter(tester), isNotNull);
      // Erst liest „Erneut versuchen“ den Block des Ausschnitts.
      final block =
          (_day(_today) / CaffeineHistoryViewModel.blockDays).floor() *
          CaffeineHistoryViewModel.blockDays;
      expect(
        repository.ranges.first.from,
        CaffeineTimeline.dateOfDayNumber(block - 7),
      );
    });

    testWidgets('ein beim Ziehen sichtbar werdender fehlerhafter Block zeigt '
        'den Fehler sofort (AK 11)', (tester) async {
      // Gewählt ist der letzte Tag eines Blocks; der nächste Block scheitert.
      var selected = _day(_today);
      while ((selected + 1) % CaffeineHistoryViewModel.blockDays != 0) {
        selected++;
      }
      final date = CaffeineTimeline.dateOfDayNumber(selected);
      final next = CaffeineTimeline.dateOfDayNumber(selected + 1);
      final repository = await _repository(tester, [
        (date: date, minute: 480, milligrams: 100),
        (date: next, minute: 480, milligrams: 100),
      ], now: DateTime.parse('${next}T12:00:00'));
      repository.failFrom = CaffeineTimeline.dateOfDayNumber(selected + 1 - 7);
      await _pumpSheet(tester, repository, selectedDate: date);
      expect(find.text(caffeineHistoryError), findsNothing);

      final width = tester.getSize(find.byKey(_strip)).width;
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(_strip)),
      );
      await gesture.moveBy(const Offset(-20, 0));
      await tester.pump();
      await gesture.moveBy(Offset(-width * 3 / 24, 0));
      await tester.pump();
      // Mitteltag unverändert, der Fehler steht trotzdem schon da.
      expect(_titleText(tester), isNot('Heute'));
      expect(find.text(caffeineHistoryError), findsOneWidget);
      await gesture.up();
      await _settle(tester);
    });

    testWidgets('solange nichts gelesen ist, dreht sich die Anzeige; bis der '
        'Ausschnitt geladen ist, mit Achsen (AK 11)', (tester) async {
      final repository = await _repository(tester, morningAndPlanned);
      repository.hold = Completer<void>();
      final history = await _pumpSheet(tester, repository, load: false);
      await tester.runAsync(() async => unawaited(history.load()));
      await tester.pump();

      expect(
        find.descendant(
          of: find.byType(CaffeineHistoryChart),
          matching: find.byType(CupertinoActivityIndicator),
        ),
        findsOneWidget,
      );
      for (var i = 0; i < 50 && _visiblePainter(tester) == null; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      if (_visiblePainter(tester) != null) {
        expect(
          find.byKey(const ValueKey('caffeine-window-loading')),
          findsOneWidget,
        );
      }
      repository.hold!.complete();
      for (
        var i = 0;
        i < 50 && history.windowLoad != CaffeineHistoryLoad.ready;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(_visiblePainter(tester), isNotNull);
      expect(
        find.byKey(const ValueKey('caffeine-window-loading')),
        findsNothing,
      );
    });

    test('liest nur Blöcke um den gewählten Tag, nicht alles', () async {
      final database = LocalDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = _RecordingRepository(
        store: LocalSyncStore(database: database, accountId: _accountId),
        clock: () => DateTime(2026, 10, 12, 12),
      );
      Future<void> save(String date) => repository.saveEntry(
        date,
        NutritionEntry(
          entryId:
              '00000000-0000-4000-8000-${(_nextId++).toString().padLeft(12, '0')}',
          meal: NutritionMeal.snacks,
          position: 0,
          productName: 'Kaffee',
          brand: null,
          amountGrams: 100,
          per100Grams: const NutritionTotals(
            kilocalories: 2,
            caffeineMilligrams: 100,
          ),
          source: null,
          localTime: const NutritionTime(8, 0),
        ),
      );
      await save('2025-01-01');
      await save(_today);
      final history = CaffeineHistoryViewModel(
        repository: repository,
        selectedDate: _today,
        settingsOf: () => const CaffeineSettings(),
      );
      addTearDown(history.dispose);
      await history.load();

      // Die Grenze reicht bis Anfang 2025, gelesen wird nur um heute.
      expect(history.right - history.left, greaterThan(600 * 1440));
      final selected = DateTime(2026, 10, 12);
      for (final range in repository.ranges) {
        expect(
          selected.difference(DateTime.parse(range.from)).inDays,
          lessThanOrEqualTo(CaffeineHistoryViewModel.blockDays + 8),
        );
        expect(
          DateTime.parse(range.to).difference(selected).inDays,
          lessThanOrEqualTo(CaffeineHistoryViewModel.blockDays + 1),
        );
      }

      // Ein Ausschnitt im Vormonat lädt seinen Block nach.
      history.settle(history.window.start - 40 * 1440);
      await history.ensureLoaded(history.window.start, history.window.end);
      expect(history.windowLoad, CaffeineHistoryLoad.ready);
    });
  });

  test('VoiceOver nennt den Endwert genau am rechten Rand', () {
    // Jetzt 30. Okt. 12:07, geplant 200 mg um 16:00; Monat bis 31. Okt.
    final now = _at('2026-10-30', 12, 7);
    final timeline = CaffeineTimeline(
      doses: [(minute: _at('2026-10-30', 16), milligrams: 200)],
      settings: const CaffeineSettings(),
      now: now,
    );
    final window = CaffeineWindow(
      zoom: CaffeineZoom.month,
      start: _at('2026-10-31', 0) - 30 * 1440,
      length: 30 * 1440,
    );
    final label = caffeineWindowLabel(
      caffeineChartData(timeline, window),
      'Titel',
    );
    expect(label, contains('am Ende etwa 0 mg'));
    expect(label, contains('Mit Geplantem am Ende etwa 66 mg.'));
  });

  test(
    'Datum am Tageswechsel folgt der Uhr des Verlaufs, nicht der echten',
    () {
      // Jetzt liegt im Jahr 2025: Das Datum desselben Jahres steht ohne Jahr.
      expect(
        caffeineDayChangeLabel(_day('2025-10-12'), now: _at('2025-10-12', 12)),
        '12. Okt.',
      );
      expect(
        caffeineDayChangeLabel(_day('2026-01-01'), now: _at('2025-12-31', 12)),
        contains('2026'),
      );
    },
  );
}
