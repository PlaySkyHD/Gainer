import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/insights/week_review.dart';
import 'package:gainer_mobile/domain/models/sharing/share_link.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/ui/features/training/training_statistics_section.dart';
import 'package:gainer_mobile/ui/features/week_review/week_review_sheet.dart';
import 'package:gainer_mobile/ui/features/week_review/week_review_view_model.dart';

import '../calendar/calendar_test_support.dart';
import '../core/components/display_harness.dart';
import '../training/training_plans_test_support.dart';
import '../training/training_test_support.dart';
import '../week_review/week_review_test_support.dart';
import 'share_link_test_support.dart';

final _weekRow = find.byKey(const ValueKey('week-review-share-link'));
final _monthButton = find.byKey(const ValueKey('calendar-month-share'));

Future<void> _scrollToWeekRow(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    _weekRow,
    200,
    scrollable: find.descendant(
      of: find.byKey(const ValueKey('week-review-scroll')),
      matching: find.byType(Scrollable),
    ),
  );
  await tester.pumpAndSettle();
}

/// Rückschau der Woche ab 23. November mit [input].
Future<void> _pumpWeek(
  WidgetTester tester,
  ShareLinkTestBed bed,
  WeekReviewInput input,
) async {
  tester.view.physicalSize = const Size(weekReviewSheetWidth, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final model = WeekReviewViewModel(
    source: FakeWeekReviewSource(input),
    clock: mondayMorning,
  );
  addTearDown(model.dispose);
  await model.load();
  await tester.pumpWidget(
    displayHarness(
      padding: EdgeInsets.zero,
      child: SizedBox(
        height: 800,
        child: WeekReviewSheet(model: model, shareLinks: bed.feature),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('Wochenrückschau', () {
    testWidgets('„Woche als Link teilen“ steht am Ende und teilt die Woche', (
      tester,
    ) async {
      final bed = ShareLinkTestBed();
      await pumpWeekReviewSheet(tester, shareLinks: bed.feature);

      await _scrollToWeekRow(tester);
      expect(_weekRow, findsOneWidget);
      expect(
        tester.getTopLeft(_weekRow).dy,
        greaterThan(tester.getTopLeft(find.text(weekReviewFootnote)).dy),
      );

      await tester.tap(_weekRow);
      await tester.pumpAndSettle();
      expect(find.textContaining('Woche · 23.'), findsOneWidget);

      await tapCreate(tester);
      final draft = bed.repository.drafts.single;
      expect(draft.target.kind, ShareLinkKind.week);
      expect(draft.target.localDate, '2026-11-23');
    });

    testWidgets('ohne Teilen-Funktion keine Taste', (tester) async {
      await pumpWeekReviewSheet(tester);

      await tester.scrollUntilVisible(
        find.text(weekReviewFootnote),
        200,
        scrollable: find.descendant(
          of: find.byKey(const ValueKey('week-review-scroll')),
          matching: find.byType(Scrollable),
        ),
      );
      expect(_weekRow, findsNothing);
    });

    testWidgets('eine leere Woche bietet kein Teilen an', (tester) async {
      await _pumpWeek(
        tester,
        ShareLinkTestBed(),
        WeekReviewInput(weekStart: LocalDay(2026, 11, 23)),
      );

      expect(_weekRow, findsNothing);
      expect(find.text('Woche als Link teilen'), findsNothing);
    });

    testWidgets('eine Woche nur mit Wasser bietet kein Teilen an', (
      tester,
    ) async {
      // Der Server meldet sie als leer (share_link_period_empty).
      await _pumpWeek(tester, ShareLinkTestBed(), waterOn(['2026-11-24']));

      await tester.scrollUntilVisible(
        find.text(weekReviewFootnote),
        200,
        scrollable: find.descendant(
          of: find.byKey(const ValueKey('week-review-scroll')),
          matching: find.byType(Scrollable),
        ),
      );
      expect(find.text(weekReviewFootnote), findsOneWidget);
      expect(_weekRow, findsNothing);
    });

    testWidgets('Kalender: die Karte der Wochenrückschau führt zum Teilen', (
      tester,
    ) async {
      usePhoneSize(tester);
      final bed = ShareLinkTestBed();
      final harness = await createCalendarHarness(tester);
      await tester.runAsync(
        () => harness.food(LocalDay(2026, 10, 14), kcal: 2100),
      );
      await pumpCalendar(
        tester,
        harness,
        weekReview: harness.weekReview(),
        shareLinks: bed.feature,
      );
      await tester.tap(find.byKey(const ValueKey('week-review-card')));
      await settle(tester);

      await _scrollToWeekRow(tester);
      await tester.tap(_weekRow);
      await tester.pumpAndSettle();
      await tapCreate(tester);

      expect(bed.repository.drafts.single.target.localDate, '2026-10-12');
    });

    testWidgets('Statistik: die Zeile der Wochenrückschau führt zum Teilen', (
      tester,
    ) async {
      usePhoneSize(tester);
      final bed = ShareLinkTestBed();
      final harness = await createCalendarHarness(tester);
      await tester.runAsync(
        () => harness.food(LocalDay(2026, 10, 14), kcal: 2100),
      );
      await tester.pumpWidget(
        trainingTestApp(
          home: CupertinoPageScaffold(
            child: SingleChildScrollView(
              child: TrainingStatisticsSection(
                repository: harness.repository,
                weekReview: harness.weekReview(),
                shareLinks: bed.feature,
              ),
            ),
          ),
        ),
      );
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('statistics-week-review')));
      await settle(tester);

      await _scrollToWeekRow(tester);
      expect(_weekRow, findsOneWidget);
    });
  });

  group('Monatsansicht', () {
    testWidgets('nur abgeschlossene Monate tragen „Monat teilen“', (
      tester,
    ) async {
      usePhoneSize(tester);
      final bed = ShareLinkTestBed();
      final harness = await createCalendarHarness(tester);
      await pumpCalendar(tester, harness, shareLinks: bed.feature);

      expect(find.text('Oktober 2026'), findsOneWidget);
      expect(_monthButton, findsNothing);

      await tester.tap(find.bySemanticsLabel('Vorheriger Monat'));
      await settle(tester);
      expect(find.text('September 2026'), findsOneWidget);
      expect(_monthButton, findsOneWidget);
      expect(find.bySemanticsLabel('Monat als Link teilen'), findsOneWidget);

      await tester.tap(_monthButton);
      await tester.pumpAndSettle();
      expect(find.text('Monat · September 2026'), findsOneWidget);

      await tapCreate(tester);
      final draft = bed.repository.drafts.single;
      expect(draft.target.kind, ShareLinkKind.month);
      expect(draft.target.localDate, '2026-09-01');
    });

    testWidgets('ohne Teilen-Funktion keine Taste im Monatskopf', (
      tester,
    ) async {
      usePhoneSize(tester);
      final harness = await createCalendarHarness(tester);
      await pumpCalendar(tester, harness);

      await tester.tap(find.bySemanticsLabel('Vorheriger Monat'));
      await settle(tester);
      expect(find.text('September 2026'), findsOneWidget);
      expect(_monthButton, findsNothing);
    });
  });
}
