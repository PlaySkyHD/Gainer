// Wischbarer Koffeinverlauf im Sheet (#752): Linien, Perioden, Grenzen,
// Zoom, „Zu …“, VoiceOver, reduzierte Bewegung, Laden und Fehler; dazu
// die Kennzahlen unter der Kurve (#753).
import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/nutrition/caffeine_curve.dart';
import 'package:gainer_mobile/domain/models/nutrition/caffeine_period.dart';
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
const _pages = ValueKey('caffeine-pages');
const _toSelected = ValueKey('caffeine-to-selected');
const _legend = ValueKey('caffeine-legend');

typedef _Drink = ({String date, int minute, double milligrams});

/// Repository, das jeden Bereich mitschreibt und auf Wunsch scheitert oder
/// wartet.
class _RecordingRepository extends NutritionRepository {
  _RecordingRepository({required super.store, super.ids, super.clock});

  final ranges = <({String from, String to})>[];
  bool fail = false;
  Completer<void>? hold;

  @override
  Future<List<NutritionDay>> readDaysBetween(String from, String to) async {
    ranges.add((from: from, to: to));
    await hold?.future;
    if (fail) throw const FormatException('defekter Tag');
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
}) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final history = CaffeineHistoryViewModel(
    repository: repository,
    selectedDate: selectedDate,
    settingsOf: () => const CaffeineSettings(),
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

CaffeineChartPainter? _visiblePainter(WidgetTester tester) => tester
    .widgetList<CustomPaint>(
      find.descendant(
        of: find.byKey(_pages),
        matching: find.byType(CustomPaint),
      ),
    )
    .map((paint) => paint.painter)
    .whereType<CaffeineChartPainter>()
    .firstOrNull;

Future<void> _swipe(WidgetTester tester, {required bool toPast}) async {
  await tester.fling(find.byKey(_pages), Offset(toPast ? 300 : -300, 0), 1500);
  await _settle(tester);
}

void main() {
  final morningAndPlanned = <_Drink>[
    (date: _today, minute: 480, milligrams: 100),
    (date: _today, minute: 960, milligrams: 100),
  ];

  group('Linien', () {
    testWidgets('jetzt 12:00 mit Eintrag um 16:00: Hauptlinie, gestrichelt '
        '„Mit Geplantem“ mit Sprung um 16:00 und Legende (AK 2)', (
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
        'Legende (AK 3)', (tester) async {
      final repository = await _repository(tester, [
        (date: _today, minute: 480, milligrams: 100),
      ]);
      await _pumpSheet(tester, repository);

      expect(_visiblePainter(tester)!.data.planned, isNull);
      expect(find.byKey(_legend), findsNothing);
    });

    testWidgets('unter 0,5 mg liegt die Linie auf der Nulllinie (AK 9)', (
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
  });

  group('Perioden', () {
    final days = <_Drink>[
      (date: '2026-10-09', minute: 480, milligrams: 100),
      (date: '2026-10-11', minute: 480, milligrams: 100),
      (date: _today, minute: 480, milligrams: 100),
    ];

    testWidgets('öffnet mit dem gewählten Tag; Wischen rastet auf Vortag, '
        'Zahlen bleiben (AK 6)', (tester) async {
      final repository = await _repository(tester, days);
      final history = await _pumpSheet(tester, repository);

      expect(_titleText(tester), 'Heute');
      final painter = _visiblePainter(tester)!;
      expect(painter.data.end - painter.data.start, 1440);
      expect(find.byKey(_toSelected), findsNothing);

      await _swipe(tester, toPast: true);
      expect(_titleText(tester), 'Gestern');
      expect(history.period.firstDay, history.selectedDay - 1);
      // Tagessumme und Hinweis gehören weiter zum gewählten Tag.
      expect(find.text('100 mg'), findsOneWidget);
      expect(find.byKey(_toSelected), findsOneWidget);
      expect(find.text('Zu Heute'), findsOneWidget);

      await _swipe(tester, toPast: false);
      expect(_titleText(tester), 'Heute');
    });

    testWidgets('Woche Mo–So und Monat über das Segment (AK 6, 8)', (
      tester,
    ) async {
      final repository = await _repository(tester, days);
      final history = await _pumpSheet(tester, repository);

      await tester.tap(find.text('Woche'));
      await _settle(tester);
      expect(_titleText(tester), '12.–18. Okt.');
      expect(history.zoom, CaffeineZoom.week);
      final week = _visiblePainter(tester)!.data;
      expect(week.end - week.start, 7 * 1440);

      await _swipe(tester, toPast: true);
      expect(_titleText(tester), '5.–11. Okt.');
      expect(find.text('Zu Heute'), findsOneWidget);

      await tester.tap(find.text('Monat'));
      await _settle(tester);
      expect(_titleText(tester), 'Oktober 2026');

      // Zurück zu „Tag“: der gewählte Tag liegt im Oktober.
      await tester.tap(find.text('Tag'));
      await _settle(tester);
      expect(_titleText(tester), 'Heute');
    });

    testWidgets('an den Grenzen federt die Kurve zurück (AK 7)', (
      tester,
    ) async {
      final repository = await _repository(tester, [
        (date: _today, minute: 480, milligrams: 100),
      ]);
      final history = await _pumpSheet(tester, repository);

      // Frühester Koffein-Tag ist heute; nach rechts bis zum Ende des
      // Restkoffeins: 100 mg um 08:00 sind am Folgetag bei 0 mg.
      expect(history.pageCount, 2);
      await _swipe(tester, toPast: true);
      expect(_titleText(tester), 'Heute');
      await _swipe(tester, toPast: false);
      expect(_titleText(tester), 'Morgen');
      await _swipe(tester, toPast: false);
      expect(_titleText(tester), 'Morgen');
    });

    testWidgets('„Zu …“ springt zurück; Pinch zoomt (AK 8)', (tester) async {
      final repository = await _repository(tester, days);
      final history = await _pumpSheet(tester, repository);

      await _swipe(tester, toPast: true);
      await _swipe(tester, toPast: true);
      expect(_titleText(tester), 'Sa., 10. Okt.');
      await tester.tap(find.byKey(_toSelected));
      await _settle(tester);
      expect(_titleText(tester), 'Heute');
      expect(find.byKey(_toSelected), findsNothing);

      // Zwei Finger zusammenziehen: gröbere Stufe.
      final center = tester.getCenter(find.byKey(_pages));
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
    });

    testWidgets('„Zu …“ nennt den gewählten Tag, nicht den Wochen- oder '
        'Monatsbeginn', (tester) async {
      // Heute ist Mittwoch, der 14.; gewählt ist heute.
      final repository = await _repository(tester, [
        (date: '2026-09-01', minute: 480, milligrams: 100),
        (date: '2026-10-14', minute: 480, milligrams: 100),
      ], now: DateTime(2026, 10, 14, 12));
      await _pumpSheet(tester, repository, selectedDate: '2026-10-14');

      for (final zoom in const ['Woche', 'Monat']) {
        await tester.tap(find.text(zoom));
        await _settle(tester);
        await _swipe(tester, toPast: true);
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
      await _swipe(tester, toPast: true);
      expect(find.text('Zu 14. Okt.'), findsOneWidget);
    });

    testWidgets('mit reduzierter Bewegung springt „Zu …“ ohne Animation '
        '(AK 12)', (tester) async {
      final repository = await _repository(tester, days);
      await _pumpSheet(tester, repository, disableAnimations: true);

      await _swipe(tester, toPast: true);
      await _swipe(tester, toPast: true);
      final controller = tester
          .widget<PageView>(find.byKey(_pages))
          .controller!;
      final target = controller.page! + 2;

      await tester.tap(find.byKey(_toSelected));
      await tester.pump();
      await tester.pump();
      expect(controller.page, target);
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  group('Barrierefreiheit', () {
    testWidgets('Anpassen wechselt die Periode; andere Seiten lesen die '
        'Zusammenfassung (AK 10)', (tester) async {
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
          hint: 'Zum Wechseln der Periode nach oben oder unten wischen.',
          hasIncreaseAction: true,
          hasDecreaseAction: true,
        ),
      );

      tester.widget<Semantics>(chart).properties.onDecrease!();
      await _settle(tester);
      expect(_titleText(tester), 'Gestern');
      final page = find.descendant(
        of: find.byKey(_pages),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Semantics &&
              (widget.properties.label ?? '').startsWith('Koffeinverlauf '),
        ),
      );
      expect(
        tester.widget<Semantics>(page.first).properties.label,
        startsWith(
          'Koffeinverlauf Gestern. Höchstens etwa 100 mg, am Ende '
          'etwa',
        ),
      );
      handle.dispose();
    });

    for (final scale in const [1.3, 1.5, 2.0]) {
      testWidgets('Textgröße $scale: Kopf, „Zu …“ und Legende laufen nicht '
          'über (AK 11)', (tester) async {
        final repository = await _repository(tester, [
          (date: '2026-10-09', minute: 480, milligrams: 100),
          ...morningAndPlanned,
        ]);
        await _pumpSheet(tester, repository, scale: scale);
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Woche'));
        await _settle(tester);
        await _swipe(tester, toPast: true);
        expect(find.byKey(_toSelected), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('Kennzahlen (#753)', () {
    const metrics = ValueKey('caffeine-metrics');
    // Rechenbeispiel aus #753: Mo 300 mg und Di 100 mg um 08:00, jetzt
    // Mi 12:00; Mi 18:00 ist geplant und zählt nicht (AK 5).
    final example = <_Drink>[
      (date: '2026-10-12', minute: 480, milligrams: 300),
      (date: '2026-10-13', minute: 480, milligrams: 100),
      (date: '2026-10-14', minute: 1080, milligrams: 500),
    ];
    final wednesdayNoon = DateTime(2026, 10, 14, 12);

    testWidgets('Woche zeigt das Rechenbeispiel, „Tag“ keine Kennzahlen '
        '(AK 1, 2, 5)', (tester) async {
      final repository = await _repository(tester, example, now: wednesdayNoon);
      await _pumpSheet(tester, repository, selectedDate: '2026-10-14');
      expect(find.byKey(metrics), findsNothing);

      await tester.tap(find.text('Woche'));
      await _settle(tester);
      expect(find.byKey(metrics), findsOneWidget);
      expect(find.text('Kennzahlen · 12.–18. Okt.'), findsOneWidget);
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

    testWidgets('Wischen wechselt die Kennzahlen; vor dem ersten '
        'Koffein-Tag keine Gruppe (AK 3, 4)', (tester) async {
      final repository = await _repository(tester, example, now: wednesdayNoon);
      // Gewählt ist ein Tag der Vorwoche, vor dem ersten Koffein-Tag.
      await _pumpSheet(tester, repository, selectedDate: '2026-10-07');
      await tester.tap(find.text('Woche'));
      await _settle(tester);
      expect(_titleText(tester), '5.–11. Okt.');
      expect(find.byKey(metrics), findsNothing);

      await _swipe(tester, toPast: false);
      expect(_titleText(tester), '12.–18. Okt.');
      expect(find.text('~48 mg'), findsOneWidget);
      // Der Tageshinweis oben gehört weiter zum gewählten Tag.
      expect(find.text('0 mg'), findsOneWidget);
    });

    testWidgets('Woche in der Zukunft: keine Gruppe (AK 4)', (tester) async {
      final repository = await _repository(tester, example, now: wednesdayNoon);
      await _pumpSheet(tester, repository, selectedDate: '2026-10-20');
      await tester.tap(find.text('Woche'));
      await _settle(tester);
      expect(_titleText(tester), '19.–25. Okt.');
      expect(find.byKey(metrics), findsNothing);
    });

    testWidgets('ohne gezählte Nacht und Tag entfallen die Zeilen; ohne '
        'Koffein bis jetzt „Kein Koffein“ (AK 4, 5)', (tester) async {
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

    testWidgets('VoiceOver liest „Durchschnittlicher …“ statt „Ø“ (AK 6)', (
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
      testWidgets('Textgröße $scale: Kennzahlen laufen nicht über (AK 7)', (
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
    testWidgets('Lesefehler mit „Erneut versuchen“ (AK 13)', (tester) async {
      final repository = await _repository(tester, morningAndPlanned);
      repository.fail = true;
      await _pumpSheet(tester, repository);

      expect(find.text(caffeineHistoryError), findsOneWidget);
      repository.fail = false;
      await tester.tap(find.text('Erneut versuchen'));
      await _settle(tester);
      expect(find.text(caffeineHistoryError), findsNothing);
      expect(_visiblePainter(tester), isNotNull);
    });

    testWidgets('solange nichts gelesen ist, dreht sich die Anzeige (AK 13)', (
      tester,
    ) async {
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
      repository.hold!.complete();
      for (var i = 0; i < 50 && _visiblePainter(tester) == null; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      expect(_visiblePainter(tester), isNotNull);
    });

    test('liest nur Blöcke um den gewählten Tag, nicht alles (AK 7)', () async {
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
      expect(history.pageCount, greaterThan(600));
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

      // Eine Seite im Vormonat lädt ihren Block nach.
      history.showPage(history.pageOf(history.period) - 40);
      await history.ensureLoaded(history.period);
      expect(history.loadOf(history.period), CaffeineHistoryLoad.ready);
    });
  });
}
