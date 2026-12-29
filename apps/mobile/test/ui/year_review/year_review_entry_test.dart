import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/insights/year_review_source.dart';
import 'package:gainer_mobile/domain/models/insights/year_review.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/training_home_screen.dart';
import 'package:gainer_mobile/ui/features/training/training_statistics_section.dart';
import 'package:gainer_mobile/ui/features/week_review/week_review_card.dart';
import 'package:gainer_mobile/ui/features/year_review/year_review_deck.dart';

import '../../domain/insights/year_review_test_support.dart';
import '../calendar/calendar_test_support.dart';
import '../training/training_plans_test_support.dart';
import '../training/training_test_support.dart';
import 'year_review_ui_test_support.dart';

final _card = find.byKey(const ValueKey('year-review-card'));
final _row = find.byKey(const ValueKey('statistics-year-review'));
final _close = find.byKey(const ValueKey('year-review-close'));

Future<CalendarHarness> _harnessOn(WidgetTester tester, DateTime now) async {
  usePhoneSize(tester);
  final harness = await tester.runAsync(() => CalendarHarness.create(now: now));
  addTearDown(() => tester.runAsync(harness!.dispose));
  return harness!;
}

Future<void> _pumpCalendarOn(
  WidgetTester tester,
  DateTime now,
  FakeYearReviewSource source, {
  CalendarHarness? harness,
}) async {
  final calendar = harness ?? await _harnessOn(tester, now);
  await pumpCalendar(
    tester,
    calendar,
    weekReview: calendar.weekReview(),
    yearReview: yearReviewFeature(source, clock: () => now),
  );
}

Future<void> _pumpStatistics(
  WidgetTester tester,
  FakeYearReviewSource source, {
  DateTime? now,
  DateTime Function()? clock,
  CalendarHarness? existing,
}) async {
  final today = now ?? yearReviewNow;
  final harness = existing ?? await _harnessOn(tester, today);
  await tester.pumpWidget(
    trainingTestApp(
      home: CupertinoPageScaffold(
        child: SingleChildScrollView(
          child: TrainingStatisticsSection(
            repository: harness.repository,
            reviews: (
              week: null,
              year: yearReviewFeature(source, clock: clock ?? () => today),
            ),
          ),
        ),
      ),
    ),
  );
  await settle(tester);
}

void main() {
  for (final (now, shown) in [
    (DateTime(2026, 12, 31, 12), false),
    (DateTime(2027, 1, 1, 12), true),
    (DateTime(2027, 1, 31, 12), true),
    (DateTime(2027, 2, 1, 12), false),
  ]) {
    testWidgets('Karte am ${now.day}.${now.month}.${now.year}: $shown', (
      tester,
    ) async {
      final source = FakeYearReviewSource(smallYearInput());
      await _pumpCalendarOn(tester, now, source);

      expect(_card, shown ? findsOneWidget : findsNothing);
      if (!shown) expect(source.reads, 0);
    });
  }

  testWidgets('Karte steht nur heute und über „Deine Woche“', (tester) async {
    final harness = await _harnessOn(tester, yearReviewNow);
    await tester.runAsync(
      () => harness.food(LocalDay(2026, 12, 30), kcal: 2100),
    );
    harness.training.now = yearReviewNow;
    await _pumpCalendarOn(
      tester,
      yearReviewNow,
      FakeYearReviewSource(smallYearInput()),
      harness: harness,
    );

    expect(
      tester.getTopLeft(_card).dy,
      lessThan(tester.getTopLeft(find.byType(WeekReviewCard)).dy),
    );

    await tester.tap(find.bySemanticsLabel(RegExp('Vorheriger Tag')).first);
    await settle(tester);
    expect(_card, findsNothing);
  });

  testWidgets('Tippen öffnet den Rückblick, danach steht die Karte noch', (
    tester,
  ) async {
    await _pumpCalendarOn(
      tester,
      yearReviewNow,
      FakeYearReviewSource(smallYearInput()),
    );

    await tester.tap(_card);
    await settle(tester);
    expect(find.byType(YearReviewDeck), findsOneWidget);

    await tester.tap(_close);
    await settle(tester);
    expect(_card, findsOneWidget);
  });

  for (final scale in [1.3, 2.0]) {
    testWidgets('Karte auf 320 pt mit Textgröße $scale läuft nicht über', (
      tester,
    ) async {
      final harness = await _harnessOn(tester, yearReviewNow);
      tester.view.physicalSize = const Size(320, 568);
      await pumpCalendar(
        tester,
        harness,
        textScale: scale,
        yearReview: yearReviewFeature(FakeYearReviewSource(smallYearInput())),
      );

      expect(_card, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('× blendet die Karte dauerhaft aus, die Zeile bleibt', (
    tester,
  ) async {
    final source = FakeYearReviewSource(smallYearInput());
    await _pumpCalendarOn(tester, yearReviewNow, source);

    await tester.tap(find.byKey(const ValueKey('year-review-dismiss')));
    await settle(tester);
    expect(_card, findsNothing);
    expect(find.byType(YearReviewDeck), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await _pumpCalendarOn(tester, yearReviewNow, source);
    expect(_card, findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await _pumpStatistics(tester, source);
    expect(_row, findsOneWidget);
  });

  testWidgets('mit vier Trainingstagen oder Lesefehler fehlen beide', (
    tester,
  ) async {
    for (final source in [
      FakeYearReviewSource(smallYearInput(days: 4)),
      FakeYearReviewSource(smallYearInput())..failReads = true,
    ]) {
      await _pumpCalendarOn(tester, yearReviewNow, source);
      expect(_card, findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());

      await _pumpStatistics(tester, source);
      expect(_row, findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('die Karte folgt der Mitternacht bei offener Übersicht', (
    tester,
  ) async {
    var now = DateTime(2026, 12, 31, 12);
    final harness = await _harnessOn(tester, now);
    await pumpCalendar(
      tester,
      harness,
      clock: () => now,
      yearReview: yearReviewFeature(
        FakeYearReviewSource(smallYearInput()),
        clock: () => now,
      ),
    );

    Future<void> nextDay(DateTime to) async {
      now = to;
      harness.training.now = to;
      await tester.pump(const Duration(hours: 25));
      await settle(tester);
    }

    expect(_card, findsNothing);
    await nextDay(DateTime(2027, 1, 1, 12));
    expect(_card, findsOneWidget);
    await nextDay(DateTime(2027, 1, 2, 12));
    expect(_card, findsOneWidget);
    await nextDay(DateTime(2027, 2, 1, 12));
    expect(_card, findsNothing);
  });

  testWidgets('die Zeile wechselt an Neujahr das Jahr', (tester) async {
    var now = DateTime(2027, 12, 31, 12);
    await _pumpStatistics(
      tester,
      FakeYearReviewSource(smallYearInput()),
      now: now,
      clock: () => now,
    );
    expect(find.text('Dein 2026'), findsOneWidget);

    // Für 2027 gibt es keine Trainings.
    now = DateTime(2028, 1, 1, 12);
    await tester.pump(const Duration(hours: 13));
    await settle(tester);

    expect(_row, findsNothing);
  });

  testWidgets('nach dem Rückblick liest auch die übrige Statistik neu', (
    tester,
  ) async {
    final harness = await _harnessOn(tester, yearReviewNow);
    await _pumpStatistics(
      tester,
      FakeYearReviewSource(smallYearInput()),
      existing: harness,
    );
    expect(find.text('Kreuzheben'), findsNothing);
    await tester.tap(_row);
    await settle(tester);
    await tester.runAsync(
      () => harness.finishedEmpty('Pull', LocalDay(2026, 10, 7)),
    );

    await tester.tap(_close);
    await settle(tester);

    expect(find.text('Kreuzheben'), findsOneWidget);
  });

  testWidgets('spätes „Rückgängig“ aktualisiert die Karte der Übersicht', (
    tester,
  ) async {
    // Nur mit dem auffälligen Satz erreicht das Jahr 6 t.
    final source = FakeYearReviewSource(
      YearReviewInput(
        year: 2026,
        workouts: [
          for (var i = 0; i < 5; i++)
            workout(
              noon(20 + i),
              minutes: 10,
              blocks: [
                block('Rudern', [
                  reps(10, kg: 45),
                  reps(10, kg: 45),
                  if (i == 4) reps(100, kg: 45, id: 'odd'),
                ]),
              ],
            ),
        ],
      ),
    );
    final open = (await source.read(2026)).openSets.single;
    await source.confirm(2026, confirmationOf(open.set));
    await _pumpCalendarOn(tester, yearReviewNow, source);
    expect(find.text('5 Trainingstage, drei Karten.'), findsOneWidget);

    await source.revoke(2026, confirmationOf(open.set));
    await settle(tester);
    expect(find.text('5 Trainingstage, zwei Karten.'), findsOneWidget);

    // Nach × bringt eine Änderung die Karte nicht zurück.
    await tester.tap(find.byKey(const ValueKey('year-review-dismiss')));
    await source.confirm(2026, confirmationOf(open.set));
    await settle(tester);
    expect(_card, findsNothing);
  });

  group('Tagebuch nach einer Korrektur', () {
    Future<CalendarHarness> pumpHome(
      WidgetTester tester, {
      TrainingTab? tab,
    }) async {
      final harness = await _harnessOn(tester, yearReviewNow);
      final active = ActiveWorkoutController(harness.repository);
      addTearDown(active.dispose);
      await tester.pumpWidget(
        trainingTestApp(
          home: TrainingHomeScreen(
            repository: harness.repository,
            activeWorkout: active,
            reviews: (
              week: null,
              year: yearReviewFeature(FakeYearReviewSource(smallYearInput())),
            ),
            tab: tab,
          ),
        ),
      );
      await settle(tester);
      expect(find.text('Pull'), findsNothing);
      return harness;
    }

    Future<void> change(WidgetTester tester, CalendarHarness harness) => tester
        .runAsync(() => harness.finishedEmpty('Pull', LocalDay(2026, 10, 7)));

    testWidgets('aus der Statistik', (tester) async {
      final harness = await pumpHome(tester);
      await tester.tap(find.text('Statistik'));
      await settle(tester);
      await tester.tap(_row);
      await settle(tester);
      await change(tester, harness);
      await tester.tap(_close);
      await settle(tester);

      await tester.tap(find.text('Tagebuch'));
      await settle(tester);

      expect(find.text('Pull'), findsOneWidget);
    });

    for (final (segment, text) in [
      ('Tagebuch', 'Pull'),
      ('Statistik', 'Kreuzheben'),
    ]) {
      testWidgets('aus der Übersicht im offenen Segment $segment', (
        tester,
      ) async {
        final visible = ValueNotifier(true);
        addTearDown(visible.dispose);
        final harness = await pumpHome(
          tester,
          tab: (
            changes: visible,
            isVisible: () => visible.value,
            openCalendarDay: (_) {},
          ),
        );
        await tester.tap(find.text(segment));
        await settle(tester);
        visible.value = false;
        await change(tester, harness);
        await settle(tester);
        expect(find.text(text), findsNothing);

        visible.value = true;
        await settle(tester);

        expect(find.text(text), findsOneWidget);
      });
    }
  });

  testWidgets('die Zeile steht ganzjährig und öffnet den Rückblick', (
    tester,
  ) async {
    await _pumpStatistics(
      tester,
      FakeYearReviewSource(smallYearInput()),
      now: DateTime(2027, 7, 1, 12),
    );
    expect(find.text('Dein 2026'), findsOneWidget);

    await tester.tap(_row);
    await settle(tester);

    expect(find.byType(YearReviewDeck), findsOneWidget);
  });
}
