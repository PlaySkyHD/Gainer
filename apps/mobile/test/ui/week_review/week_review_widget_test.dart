import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/training/training_statistics_section.dart';
import 'package:gainer_mobile/ui/features/week_review/week_review_sheet.dart';

import '../calendar/calendar_test_support.dart';
import '../training/training_plans_test_support.dart';
import '../training/training_test_support.dart';

/// Heute ist Donnerstag, 22. Oktober 2026 ([calendarNow]); die Vorwoche
/// geht vom 12. bis 18. Oktober.
void main() {
  final card = find.byKey(const ValueKey('week-review-card'));
  final sheet = find.byType(WeekReviewSheet);

  LocalDay oct(int day) => LocalDay(2026, 10, day);

  Future<void> closeSheet(WidgetTester tester) async {
    Navigator.of(tester.element(sheet)).pop();
    await settle(tester);
  }

  Finder inSheet(String text) =>
      find.descendant(of: sheet, matching: find.text(text));

  Future<void> scrollSheetTo(WidgetTester tester, Finder target) async {
    await tester.scrollUntilVisible(
      target,
      200,
      scrollable: find.descendant(
        of: find.byKey(const ValueKey('week-review-scroll')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
  }

  GainerToolbarButton arrow(WidgetTester tester, String key) =>
      tester.widget<GainerToolbarButton>(find.byKey(ValueKey(key)));

  testWidgets('Karte oben in der Übersicht öffnet das Sheet der Vorwoche', (
    tester,
  ) async {
    usePhoneSize(tester);
    final harness = await createCalendarHarness(tester);
    await tester.runAsync(() async {
      await harness.finishedEmpty('Push', oct(14));
      await harness.food(oct(14), kcal: 2100, protein: 150);
    });
    await pumpCalendar(tester, harness, weekReview: harness.weekReview());

    expect(card, findsOneWidget);
    expect(find.text('Deine Woche'), findsOneWidget);
    expect(find.text('12.–18. Oktober'), findsOneWidget);
    final pressable = tester.widget<GainerPressable>(card);
    expect(
      pressable.semanticLabel,
      'Deine Woche, 12. bis 18. Oktober, 1 Trainingstag. '
      '1 von 7 Tagen erfasst. Training am Mittwoch.',
    );
    expect(
      arrow(tester, 'week-review-dismiss').semanticLabel,
      'Wochenrückschau ausblenden',
    );

    await tester.tap(card);
    await settle(tester);

    expect(sheet, findsOneWidget);
    expect(inSheet('Wochenrückschau'), findsOneWidget);
    expect(inSheet('12.–18. Oktober'), findsOneWidget);
    expect(arrow(tester, 'week-review-next').onPressed, isNull);
    expect(arrow(tester, 'week-review-previous').onPressed, isNull);

    await closeSheet(tester);
    expect(card, findsNothing);
  });

  testWidgets('Doppeltipp auf die Karte öffnet das Sheet nur einmal', (
    tester,
  ) async {
    usePhoneSize(tester);
    final harness = await createCalendarHarness(tester);
    await tester.runAsync(() async {
      await harness.finishedEmpty('Push', oct(14));
    });
    await pumpCalendar(tester, harness, weekReview: harness.weekReview());

    await tester.tap(card);
    await tester.tap(card);
    await settle(tester);

    expect(sheet, findsOneWidget);
  });

  testWidgets('× blendet die Karte aus, auch nach erneutem Laden', (
    tester,
  ) async {
    usePhoneSize(tester);
    final harness = await createCalendarHarness(tester);
    await tester.runAsync(() => harness.food(oct(13), kcal: 1800));
    final source = harness.weekReview();
    await pumpCalendar(tester, harness, weekReview: source);
    expect(card, findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('week-review-dismiss')));
    await settle(tester);
    expect(card, findsNothing);

    await pumpCalendar(tester, harness, weekReview: source);
    expect(card, findsNothing);
  });

  testWidgets('ohne Daten in der Vorwoche keine Karte', (tester) async {
    usePhoneSize(tester);
    final harness = await createCalendarHarness(tester);
    await tester.runAsync(() => harness.food(oct(6), kcal: 1800));
    await pumpCalendar(tester, harness, weekReview: harness.weekReview());

    expect(card, findsNothing);
  });

  testWidgets('nur Cardio: Karte nennt die übrigen Bereiche', (tester) async {
    usePhoneSize(tester);
    final harness = await createCalendarHarness(tester);
    await tester.runAsync(() => harness.cardioOn(oct(15)));
    await pumpCalendar(tester, harness, weekReview: harness.weekReview());

    expect(find.text('Cardio, Schritte und Wasser ansehen'), findsOneWidget);
  });

  testWidgets('Blättern bis zur ersten Woche mit Daten; leere Woche', (
    tester,
  ) async {
    usePhoneSize(tester);
    final harness = await createCalendarHarness(tester);
    await tester.runAsync(() async {
      await harness.food(LocalDay(2026, 9, 23), kcal: 2000);
      await harness.food(oct(14), kcal: 2100);
    });
    await pumpCalendar(tester, harness, weekReview: harness.weekReview());
    await tester.tap(card);
    await settle(tester);

    expect(arrow(tester, 'week-review-next').onPressed, isNull);
    await tester.tap(find.byKey(const ValueKey('week-review-previous')));
    await settle(tester);
    expect(inSheet('5.–11. Oktober'), findsOneWidget);
    expect(inSheet(weekReviewEmptyWeek), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('week-review-previous')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('week-review-previous')));
    await settle(tester);
    expect(inSheet('21.–27. September'), findsOneWidget);
    expect(arrow(tester, 'week-review-previous').onPressed, isNull);
    expect(arrow(tester, 'week-review-next').onPressed, isNotNull);
    expect(inSheet('1 von 7 Tagen erfasst'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('week-review-next')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('week-review-next')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('week-review-next')));
    await settle(tester);
    expect(inSheet('12.–18. Oktober'), findsOneWidget);
    expect(arrow(tester, 'week-review-next').onPressed, isNull);
  });

  testWidgets('Bereich ohne Daten zeigt „Keine Daten“, Hinweis unten', (
    tester,
  ) async {
    usePhoneSize(tester);
    final harness = await createCalendarHarness(tester);
    await tester.runAsync(() => harness.food(oct(14), kcal: 2100));
    await pumpCalendar(tester, harness, weekReview: harness.weekReview());
    await tester.tap(card);
    await settle(tester);

    final training = find.byKey(const ValueKey('week-review-section-Training'));
    expect(
      find.descendant(of: training, matching: find.text(weekReviewNoData)),
      findsOneWidget,
    );
    expect(inSheet('1 von 7 Tagen erfasst'), findsWidgets);
    expect(inSheet('2.100 kcal'), findsOneWidget);
    final footnote = inSheet(weekReviewFootnote);
    await scrollSheetTo(tester, footnote);
    expect(footnote, findsOneWidget);
    expect(inSheet(weekReviewNoData), findsNWidgets(5));
  });

  testWidgets('offline nachgetragen: Werte beim nächsten Öffnen neu', (
    tester,
  ) async {
    usePhoneSize(tester);
    final harness = await createCalendarHarness(tester);
    await tester.runAsync(() => harness.food(oct(12), kcal: 2000));
    await pumpCalendar(tester, harness, weekReview: harness.weekReview());
    await tester.tap(card);
    await settle(tester);
    expect(inSheet('1 von 7 Tagen erfasst'), findsWidgets);
    await closeSheet(tester);

    await tester.runAsync(() => harness.food(oct(14), kcal: 2200));
    await pumpWidgetWithStatistics(tester, harness);
    await tester.tap(find.byKey(const ValueKey('statistics-week-review')));
    await settle(tester);

    expect(inSheet('2 von 7 Tagen erfasst'), findsWidgets);
    expect(inSheet('2.100 kcal'), findsOneWidget);
  });

  testWidgets('Statistik: Zeile mit Zeitraum der Vorwoche öffnet das Sheet', (
    tester,
  ) async {
    usePhoneSize(tester);
    final harness = await createCalendarHarness(tester);
    await tester.runAsync(() => harness.finishedEmpty('Push', oct(14)));
    await pumpWidgetWithStatistics(tester, harness);

    final row = find.byKey(const ValueKey('statistics-week-review'));
    expect(row, findsOneWidget);
    expect(
      find.descendant(of: row, matching: find.text('12.–18. Oktober')),
      findsOneWidget,
    );
    await tester.tap(row);
    await settle(tester);
    expect(inSheet('Trainingstag'), findsOneWidget);
    expect(inSheet('1 Trainingstag.'), findsNothing);
  });

  testWidgets('Statistik ohne Daten: keine Zeile', (tester) async {
    usePhoneSize(tester);
    final harness = await createCalendarHarness(tester);
    await pumpWidgetWithStatistics(tester, harness);

    expect(find.byKey(const ValueKey('statistics-week-review')), findsNothing);
    expect(find.text('Wochenrückschau'), findsNothing);
  });
}

Future<void> pumpWidgetWithStatistics(
  WidgetTester tester,
  CalendarHarness harness,
) async {
  await tester.pumpWidget(
    trainingTestApp(
      home: CupertinoPageScaffold(
        child: SingleChildScrollView(
          child: TrainingStatisticsSection(
            repository: harness.repository,
            weekReview: harness.weekReview(),
          ),
        ),
      ),
    ),
  );
  await settle(tester);
}
