import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/insights/week_review_source.dart';
import 'package:gainer_mobile/domain/models/insights/week_review.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart';
import 'package:gainer_mobile/ui/features/sharing/share_link_feature.dart';
import 'package:gainer_mobile/ui/features/week_review/week_review_sheet.dart';
import 'package:gainer_mobile/ui/features/week_review/week_review_view_model.dart';

import '../core/components/display_harness.dart';

/// Quelle mit festen Daten; [markSeen] wirkt beim nächsten [read].
class FakeWeekReviewSource implements WeekReviewSource {
  FakeWeekReviewSource(
    this.input, {
    this.seenWeek,
    this.weightUnit = WeightUnit.kg,
  });

  WeekReviewInput input;
  LocalDay? seenWeek;
  WeightUnit weightUnit;
  int reads = 0;

  @override
  Future<WeekReviewData> read() async {
    reads++;
    return WeekReviewData(
      input: input,
      weightUnit: weightUnit,
      seenWeek: seenWeek,
    );
  }

  @override
  Future<void> markSeen(LocalDay weekStart) async => seenWeek = weekStart;
}

/// Wasser an den Tagen [dates] (`YYYY-MM-DD`), je 1.000 ml.
WeekReviewInput waterOn(List<String> dates) => WeekReviewInput(
  weekStart: LocalDay(2026, 11, 23),
  water: [for (final date in dates) (date: date, value: 1000)],
);

/// Montag, 30. November 2026, 9 Uhr: Vorwoche 23.–29. November.
DateTime mondayMorning() => DateTime(2026, 11, 30, 9);

/// Vorwoche 23.–29. November (heute [mondayMorning]); Schritte an drei Tagen,
/// Cardio am Dienstag mit 75 min im Zielbereich (Wochenziel 150 min), in
/// der Woche davor 30 min.
WeekReviewInput sheetInput() => WeekReviewInput(
  weekStart: LocalDay(2026, 11, 23),
  cardioSessions: [
    _session(DateTime.utc(2026, 11, 17, 10), inZone: 30),
    _session(DateTime.utc(2026, 11, 24, 10), inZone: 75),
  ],
  dailySteps: const [
    (date: '2026-11-23', value: 2000),
    (date: '2026-11-25', value: 8000),
    (date: '2026-11-27', value: 12000),
  ],
);

WeekReviewCardioSession _session(DateTime start, {required int inZone}) => (
  startedAtUtc: start,
  endedAtUtc: start.add(const Duration(minutes: 80)),
  paused: Duration.zero,
  timeInZone: Duration(minutes: inZone),
  deleted: false,
);

/// Sheetbreite der Widget-Tests.
const weekReviewSheetWidth = 390.0;

/// Zeigt das Sheet mit [sheetInput] in einer Fläche von [width] × 844 pt.
Future<void> pumpWeekReviewSheet(
  WidgetTester tester, {
  bool disableAnimations = false,
  double textScale = 1,
  bool settle = true,
  double width = weekReviewSheetWidth,
  ShareLinkFeature? shareLinks,
}) async {
  tester.view.physicalSize = Size(width, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final model = WeekReviewViewModel(
    source: FakeWeekReviewSource(sheetInput()),
    clock: mondayMorning,
  );
  addTearDown(model.dispose);
  await model.load();
  await tester.pumpWidget(
    displayHarness(
      disableAnimations: disableAnimations,
      textScale: textScale,
      padding: EdgeInsets.zero,
      child: SizedBox(
        height: 800,
        child: WeekReviewSheet(model: model, shareLinks: shareLinks),
      ),
    ),
  );
  if (settle) await tester.pumpAndSettle();
}

/// Spalte [index] (0 = Montag) des Tagesstreifens im Sheet.
Finder weekReviewDay(int index) =>
    find.byKey(ValueKey('week-review-day-$index'));

/// Lage der Beschriftung „Schritte“ und der Zelle am Dienstag im Streifen.
({Rect label, Rect cell}) stepsRowGeometry(WidgetTester tester) {
  final label = find.descendant(
    of: find.byKey(const ValueKey('week-review-strip')),
    matching: find.text('Schritte'),
  );
  final cell = find.descendant(
    of: find.byKey(const ValueKey('week-review-strip-steps')),
    matching: find.byKey(const ValueKey('week-review-cell-filled-1')),
  );
  return (label: tester.getRect(label), cell: tester.getRect(cell));
}
