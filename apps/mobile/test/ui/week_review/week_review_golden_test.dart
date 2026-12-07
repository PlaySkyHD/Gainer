import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/ui/features/week_review/week_review_card.dart';
import 'package:gainer_mobile/ui/features/week_review/week_review_sheet.dart';

import '../calendar/calendar_test_support.dart';
import '../training/training_plans_test_support.dart';
import '../training/training_test_support.dart';

LocalDay _oct(int day) => LocalDay(2026, 10, day);

/// Vorwoche 12.–18. Oktober mit allen Bereichen.
Future<void> _seedFull(CalendarHarness harness) async {
  await harness.target(from: '2026-10-01', kcal: 2400, protein: 160);
  await harness.finishedEmpty('Push', _oct(7));
  await harness.finishedEmpty('Pull', _oct(13));
  await harness.finishedEmpty('Beine', _oct(15));
  for (final (day, kcal) in [(12, 2300.0), (13, 2450.0), (14, 2600.0)]) {
    await harness.food(_oct(day), kcal: kcal, protein: 150);
  }
  await harness.checkIn(_oct(8), weightKg: 82.9);
  await harness.checkIn(_oct(13), weightKg: 82.6, steps: 8400);
  await harness.checkIn(_oct(16), weightKg: 82.4, steps: 10250);
  await harness.cardioOn(_oct(15));
  await harness.nutrition.water.setAmount('2026-10-14', 1750);
}

/// Vorwoche nur mit Ernährung und Cardio.
Future<void> _seedPartial(CalendarHarness harness) async {
  await harness.food(_oct(14), kcal: 2100, protein: 120);
  await harness.cardioOn(_oct(15));
}

/// Daten in der ersten Woche (28. September) und der Vorwoche; dazwischen
/// eine leere Woche.
Future<void> _seedWithGap(CalendarHarness harness) async {
  await harness.food(LocalDay(2026, 10, 1), kcal: 2000);
  await harness.food(_oct(14), kcal: 2100);
}

void main() {
  final scenarios = {
    'voll': _seedFull,
    'teilweise': _seedPartial,
    'leer': _seedWithGap,
  };
  for (final MapEntry(key: name, value: seed) in scenarios.entries) {
    for (final (scale, brightness) in [
      (1.0, Brightness.light),
      (2.0, Brightness.light),
      if (name == 'voll') (1.0, Brightness.dark),
    ]) {
      final dark = brightness == Brightness.dark ? '_dunkel' : '';
      final suffix = '${name}_${scale.toStringAsFixed(0)}x$dark';

      Future<void> pump(WidgetTester tester) async {
        usePhoneSize(tester);
        final harness = await createCalendarHarness(tester);
        await tester.runAsync(() => seed(harness));
        await pumpCalendar(
          tester,
          harness,
          textScale: scale,
          brightness: brightness,
          weekReview: harness.weekReview(),
        );
      }

      testWidgets('Karte Deine Woche $name, Textgröße $scale$dark', (
        tester,
      ) async {
        await pump(tester);

        expect(tester.takeException(), isNull);
        await expectLater(
          find.byType(WeekReviewCard),
          matchesGoldenFile('goldens/week_review_card_$suffix.png'),
        );
      }, tags: ['golden']);

      testWidgets('Sheet Wochenrückschau $name, Textgröße $scale$dark', (
        tester,
      ) async {
        await pump(tester);
        await tester.tap(find.byKey(const ValueKey('week-review-card')));
        await settle(tester);
        if (name == 'leer') {
          await tester.tap(find.byKey(const ValueKey('week-review-previous')));
          await settle(tester);
          expect(find.text(weekReviewEmptyWeek), findsOneWidget);
        }

        expect(tester.takeException(), isNull);
        await expectLater(
          find.byType(WeekReviewSheet),
          matchesGoldenFile('goldens/week_review_sheet_$suffix.png'),
        );
      }, tags: ['golden']);
    }
  }
}
