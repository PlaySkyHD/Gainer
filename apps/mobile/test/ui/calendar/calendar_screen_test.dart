import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/view_models/mobile_shell_view_model.dart';
import 'package:gainer_mobile/ui/features/calendar/calendar_check_in_tiles.dart';
import 'package:gainer_mobile/ui/features/calendar/calendar_screen.dart';
import 'package:gainer_mobile/ui/features/progress/today_overview.dart';

import '../../support/legacy_preferences.dart';
import '../core/kennung_finder.dart';
import '../feedback_test_support.dart';
import '../training/training_plans_test_support.dart';
import '../training/training_test_support.dart';
import 'calendar_test_support.dart';

LocalDay _oct(int day) => LocalDay(2026, 10, day);

void main() {
  testWidgets('Tag antippen gibt Auswahl-Haptik; Rhythmus ohne „…“', (
    tester,
  ) async {
    usePhoneSize(tester);
    final harness = await createCalendarHarness(tester);
    await pumpCalendar(tester, harness);
    final haptics = recordHaptics(tester);

    await tapDay(tester, _oct(14));
    expect(haptics, [hapticSelection]);
    final cell = find.byKey(ValueKey('calendar-day-${_oct(14).toIso()}'));
    expect(tester.widget<GainerPressable>(cell).selected, isTrue);

    // Der Toolbar-Button öffnet direkt den Rhythmus, kein Mehr-Menü.
    final schedule = tester.widget<GainerToolbarButton>(
      find.byKey(const ValueKey('calendar-schedule')),
    );
    // Nummerierte Liste statt Pfeilen, die wie Sync wirkten.
    expect(schedule.icon, CupertinoIcons.list_number);
    expect(schedule.semanticLabel, 'Trainingsrhythmus');
  });

  testWidgets('the legend names only the markers shown in the month', (
    tester,
  ) async {
    usePhoneSize(tester);
    final harness = await createCalendarHarness(tester);
    await tester.runAsync(() async {
      final push = await harness.plan('Push');
      await harness.finishedFromPlan(push, _oct(21));
      await harness.checkIn(_oct(21));
    });
    await pumpCalendar(tester, harness);

    await tester.tap(find.byKey(const ValueKey('calendar-date-pill')));
    await settle(tester);
    final legend = find.byKey(const ValueKey('calendar-legend'));
    await scrollIntoView(tester, legend);
    final shown = tester
        .widgetList<Text>(
          find.descendant(of: legend, matching: find.byType(Text)),
        )
        .map((text) => text.data)
        .toList();
    expect(shown, isNotEmpty);
    expect([
      'Kraft',
      'Cardio',
      'Check-in',
      'Geplant',
      'Verpasst',
    ], containsAll(shown));
    // Die Tageszellen nennen ihre Markierungen selbst.
    expect(
      find.descendant(of: legend, matching: find.byType(Semantics)),
      findsNothing,
    );
  });

  testWidgets('opens on today with title, month and weekday names', (
    tester,
  ) async {
    usePhoneSize(tester);
    final harness = await createCalendarHarness(tester);

    await pumpCalendar(tester, harness);

    expect(find.text('Übersicht'), findsWidgets);
    // Oben die Tages-Pille, ohne zusätzliches „Heute“ für den heutigen Tag.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('calendar-date-pill')),
        matching: find.text('Heute'),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('calendar-today')), findsNothing);
    expect(find.text('Oktober 2026'), findsOneWidget);
    for (final name in ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So']) {
      expect(find.text(name), findsOneWidget);
    }
    expect(dayLabel(tester, calendarToday), 'Heute, Donnerstag, 22. Oktober');
    final today = tester.widget<GainerPressable>(
      find.byKey(ValueKey('calendar-day-${calendarToday.toIso()}')),
    );
    expect(today.selected, isTrue);
    expect(shownDay(_oct(22)), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the day pill steps days, jumps to the calendar and back', (
    tester,
  ) async {
    usePhoneSize(tester);
    final harness = await createCalendarHarness(tester);
    await pumpCalendar(tester, harness);
    final pill = find.byKey(const ValueKey('calendar-date-pill'));
    String pillText() => tester
        .widget<Text>(find.descendant(of: pill, matching: find.byType(Text)))
        .data!;
    final scroll = find
        .descendant(
          of: find.byType(CalendarScreen),
          matching: find.byType(Scrollable),
        )
        .first;
    double offset() => tester.state<ScrollableState>(scroll).position.pixels;

    // Ein Tipp auf den Text scrollt zum Kalender unten, soweit er nicht
    // schon ganz sichtbar ist.
    await tester.tap(pill);
    await settle(tester);
    expect(find.text('Oktober 2026').hitTestable(), findsOneWidget);

    // Ein Tag im Kalender führt zurück nach oben zu seinen Werten.
    await tapDay(tester, LocalDay(2026, 10, 14));
    expect(offset(), 0);
    expect(pillText(), 'Mi. 14. Okt.');
    expect(shownDay(_oct(14)), findsOneWidget);

    // Pfeile wechseln den Tag, auch über die Monatsgrenze.
    await tester.tap(find.bySemanticsLabel('Vorheriger Tag'));
    await settle(tester);
    expect(shownDay(_oct(13)), findsOneWidget);
    for (var i = 0; i < 19; i++) {
      await tester.tap(find.bySemanticsLabel('Nächster Tag'));
      await settle(tester);
    }
    expect(pillText(), 'So. 1. Nov.');
    expect(shownDay(LocalDay(2026, 11, 1)), findsOneWidget);
    await scrollIntoView(tester, find.text('November 2026'));
    expect(find.text('November 2026'), findsOneWidget);

    // „Heute“ am Kalender steht nur bei einem anderen Tag oder Monat.
    await scrollIntoView(tester, find.byKey(const ValueKey('calendar-today')));
    await tester.tap(find.byKey(const ValueKey('calendar-today')));
    await settle(tester);
    expect(pillText(), 'Heute');
    expect(find.byKey(const ValueKey('calendar-today')), findsNothing);
    expect(shownDay(_oct(22)), findsOneWidget);
  });

  for (final scale in [1.3, 2.0]) {
    testWidgets('month header with „Heute“ fits 320 pt at text scale $scale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final harness = await createCalendarHarness(tester);
      await pumpCalendar(tester, harness, textScale: scale);

      await tester.tap(find.bySemanticsLabel('Vorheriger Tag'));
      await settle(tester);
      final today = find.byKey(const ValueKey('calendar-today'));
      await scrollIntoView(tester, today);
      expect(today, findsOneWidget);
      expect(find.text('Oktober 2026'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final scale in [1.0, 2.0]) {
    testWidgets('both day arrows are tappable at 320 pt, text scale $scale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final harness = await createCalendarHarness(tester);
      await pumpCalendar(tester, harness, textScale: scale);
      final pill = find.byKey(const ValueKey('calendar-date-pill'));
      String pillText() => tester
          .widget<Text>(find.descendant(of: pill, matching: find.byType(Text)))
          .data!;
      // Der Monatskalender hat eigene Pfeile: nur die der Tages-Pille.
      Finder arrow(IconData icon) => find.descendant(
        of: find.byType(GainerDayNavigator),
        matching: find.byIcon(icon),
      );
      final previous = arrow(CupertinoIcons.chevron_left);
      final next = arrow(CupertinoIcons.chevron_right);
      expect(previous.hitTestable(), findsOneWidget);
      expect(next.hitTestable(), findsOneWidget);
      expect(
        find.byKey(const ValueKey('calendar-schedule')).hitTestable(),
        findsOneWidget,
      );

      await tester.tap(next);
      await settle(tester);
      expect(pillText(), 'Morgen');
      await tester.tap(previous);
      await tester.tap(previous);
      await settle(tester);
      expect(pillText(), 'Gestern');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('without a schedule today points to the rhythm editor', (
    tester,
  ) async {
    usePhoneSize(tester);
    final harness = await createCalendarHarness(tester);

    await pumpCalendar(tester, harness);

    expect(find.text('Rhythmus einrichten'), findsOneWidget);
    await tester.tap(find.text('Rhythmus einrichten'));
    await settle(tester);
    expect(find.text('Zyklus'), findsWidgets);
  });

  testWidgets('the toolbar opens the rhythm editor', (tester) async {
    usePhoneSize(tester);
    final harness = await createCalendarHarness(tester);
    await pumpCalendar(tester, harness);

    await tester.tap(find.byKey(const ValueKey('calendar-schedule')));
    await settle(tester);

    expect(find.text('Feste Tage'), findsWidgets);
  });

  testWidgets('VoiceOver names all markers of a day', (tester) async {
    usePhoneSize(tester);
    final harness = await createCalendarHarness(tester);
    late String pullId;
    await tester.runAsync(() async {
      final push = await harness.plan('Push');
      final pull = await harness.plan('Pull');
      pullId = pull.planId;
      await harness.weekly([
        null,
        null,
        push.planId,
        null,
        pull.planId,
        null,
        null,
      ]);
      await harness.finishedFromPlan(push, _oct(21));
      await harness.checkIn(_oct(21));
      await harness.food(_oct(21), kcal: 2000);
    });
    expect(pullId, isNotEmpty);

    await pumpCalendar(tester, harness);

    expect(
      dayLabel(tester, _oct(21)),
      'Mittwoch, 21. Oktober, Krafttraining, Check-in',
    );
    expect(
      dayLabel(tester, _oct(23)),
      'Freitag, 23. Oktober, Training geplant',
    );
    expect(dayLabel(tester, _oct(20)), 'Dienstag, 20. Oktober');
  });

  testWidgets('a future day shows only the plan card with its actions', (
    tester,
  ) async {
    usePhoneSize(tester);
    final harness = await createCalendarHarness(tester);
    await tester.runAsync(() async {
      final legs = await harness.plan('Beine');
      await harness.cycle([legs.planId, null], todayIndex: 1);
    });
    await pumpCalendar(tester, harness);

    await tapDay(tester, _oct(23));

    expect(shownDay(_oct(23)), findsOneWidget);
    expect(findKennung('Plan'), findsOneWidget);
    expect(find.text('Beine'), findsOneWidget);
    // Die Legende am Kalender nennt „Geplant“ ebenfalls.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('calendar-plan-card')),
        matching: find.text('Geplant'),
      ),
      findsOneWidget,
    );
    expect(find.text('Starten'), findsNothing);
    expect(findKennung('Training'), findsNothing);
    expect(findKennung('Ernährung'), findsNothing);
    expect(findKennung('Check-in'), findsNothing);

    await tester.tap(find.text('Beine'));
    await settle(tester);
    expect(find.text('Verschieben…'), findsOneWidget);
    expect(find.text('Überspringen'), findsOneWidget);
    expect(find.text('Starten'), findsNothing);
  });

  testWidgets('skipping a future training updates day view and marker', (
    tester,
  ) async {
    usePhoneSize(tester);
    final harness = await createCalendarHarness(tester);
    await tester.runAsync(() async {
      final legs = await harness.plan('Beine');
      await harness.cycle([legs.planId, null], todayIndex: 1);
    });
    await pumpCalendar(tester, harness);
    await tapDay(tester, _oct(23));
    expect(dayLabel(tester, _oct(23)), contains('Training geplant'));

    await tester.tap(find.text('Beine'));
    await settle(tester);
    await tester.tap(find.text('Überspringen'));
    await settle(tester);

    expect(find.text('Übersprungen'), findsOneWidget);
    expect(dayLabel(tester, _oct(23)), isNot(contains('Training geplant')));
  });

  testWidgets('sequence: today shows the next plan, skip updates it, no '
      'planned or missed days', (tester) async {
    usePhoneSize(tester);
    final harness = await createCalendarHarness(tester);
    await tester.runAsync(() async {
      final plans = [
        for (final name in ['A', 'B', 'C']) await harness.plan(name),
      ];
      harness.training.now = DateTime.utc(2026, 10, 1, 10);
      await harness.repository.schedule.saveRhythm(
        mode: TrainingScheduleMode.sequence,
        slots: [
          for (final plan in plans) TrainingScheduleSlot(planId: plan.planId),
        ],
      );
      harness.resetClock();
      await harness.finishedFromPlan(plans[0], _oct(21));
    });
    await pumpCalendar(tester, harness);

    Finder todayPanel(String name) =>
        findTodayPanel(name, kicker: 'Heute · Training');
    expect(todayPanel('B'), findsOneWidget);
    expect(find.text('Training starten'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('training-today-actions')));
    await settle(tester);
    expect(find.text('Danach: C'), findsOneWidget);
    await tester.tap(find.text('Überspringen'));
    await settle(tester);
    expect(todayPanel('C'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('calendar-date-pill')));
    await settle(tester);
    final legend = find.byKey(const ValueKey('calendar-legend'));
    await scrollIntoView(tester, legend);
    expect(
      find.descendant(of: legend, matching: find.text('Geplant')),
      findsNothing,
    );
    expect(
      find.descendant(of: legend, matching: find.text('Verpasst')),
      findsNothing,
    );
    expect(dayLabel(tester, _oct(20)), 'Dienstag, 20. Oktober');

    await tapDay(tester, _oct(23));
    expect(find.text('Nichts geplant'), findsOneWidget);
  });

  testWidgets('an empty past day reads "Keine Einträge"', (tester) async {
    usePhoneSize(tester);
    final harness = await createCalendarHarness(tester);
    await pumpCalendar(tester, harness);

    await tapDay(tester, _oct(3));

    expect(shownDay(_oct(3)), findsOneWidget);
    expect(find.text('Keine Einträge'), findsOneWidget);
    expect(findKennung('Plan'), findsNothing);
  });

  testWidgets('a past day shows done plan, training and nutrition', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final harness = await createCalendarHarness(tester);
    await tester.runAsync(() async {
      final pull = await harness.plan('Pull');
      // Mittwoch Pull, gültig seit 1. Oktober.
      await harness.weekly([
        null,
        null,
        pull.planId,
        null,
        null,
        null,
        null,
      ], validFrom: _oct(1));
      await harness.target(from: '2026-10-01');
      await harness.finishedFromPlan(pull, _oct(14));
      await harness.food(_oct(14), kcal: 2350, protein: 142);
      await harness.checkIn(_oct(14), steps: 8432, sleepMinutes: 455);
    });
    final areas = <MobileArea>[];
    final days = <String>[];
    final checkInDays = <String>[];
    await pumpCalendar(
      tester,
      harness,
      onOpenArea: areas.add,
      onOpenNutritionDay: days.add,
      onOpenCheckInDay: checkInDays.add,
    );

    await tapDay(tester, _oct(14));

    expect(find.text('Erledigt'), findsOneWidget);
    expect(find.text('Pull'), findsNWidgets(2));
    expect(find.text('58 min · Volumen 1.200 kg'), findsOneWidget);
    expect(find.textContaining('2.350'), findsOneWidget);
    expect(find.text('kcal übrig'), findsOneWidget);
    expect(find.text('noch 38 g'), findsOneWidget);
    expect(find.text('82,4 kg'), findsOneWidget);
    expect(find.text('8.432'), findsOneWidget);
    expect(find.text('7 h 35 min'), findsOneWidget);
    expect(find.text('Keine Einträge'), findsNothing);

    await tester.tap(find.textContaining('2.350'));
    await settle(tester);
    expect(days, ['2026-10-14']);

    // Der Check-in öffnet den gewählten Tag, nicht nur den Tab.
    await tester.tap(find.text('82,4 kg'));
    await settle(tester);
    expect(checkInDays, ['2026-10-14']);
    expect(areas, isEmpty);
  });

  testWidgets('a logged cardio session shows its stored average heart rate', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final harness = await createCalendarHarness(tester);
    await tester.runAsync(
      () => harness.cardioOn(_oct(14), loggedAverageBpm: 140),
    );
    await pumpCalendar(tester, harness);

    await tapDay(tester, _oct(14));

    expect(find.text('32:00 min · Ø 140 bpm'), findsOneWidget);
  });

  testWidgets('a past day shows body fat and the derived lean mass', (
    tester,
  ) async {
    usePhoneSize(tester);
    final harness = await createCalendarHarness(tester);
    await tester.runAsync(() async {
      await harness.checkIn(_oct(14), weightKg: 80, bodyFatPercent: 15);
      await harness.checkIn(_oct(15), weightKg: 80, leanBodyMassKg: 68);
    });
    await pumpCalendar(tester, harness);

    await tapDay(tester, _oct(14));
    expect(find.text('15 %'), findsOneWidget);
    expect(find.text('68 kg (berechnet)'), findsOneWidget);

    await tapDay(tester, _oct(15));
    expect(find.text('68 kg'), findsOneWidget);
    expect(find.text('15 % (berechnet)'), findsOneWidget);
  });

  testWidgets('a past day shows the training volume in the account unit', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final harness = await createCalendarHarness(tester);
    await tester.runAsync(() async {
      final pull = await harness.plan('Pull');
      await harness.finishedFromPlan(pull, _oct(14));
      await seedTrainingPreferences(
        harness.repository.preferences,
        (await harness.repository.preferences.read()).copyWith(
          weightUnit: WeightUnit.lbs,
        ),
      );
    });
    await pumpCalendar(tester, harness);

    await tapDay(tester, _oct(14));

    // 1.200 kg = 2.645,5 lbs
    expect(find.text('58 min · Volumen 2.646 lbs'), findsOneWidget);
    expect(find.textContaining('kg'), findsNothing);
  });

  testWidgets('the training overview of today uses the account unit', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final harness = await createCalendarHarness(tester);
    await tester.runAsync(
      () async => seedTrainingPreferences(
        harness.repository.preferences,
        (await harness.repository.preferences.read()).copyWith(
          weightUnit: WeightUnit.lbs,
        ),
      ),
    );

    await pumpCalendar(tester, harness, overview: fakeOverview());

    // 42.000 kg = 92.594 lbs
    expect(find.text('Volumen 92.594 lbs · 30 Tage'), findsOneWidget);
  });

  testWidgets('swiping changes the month and "Heute" returns', (tester) async {
    usePhoneSize(tester);
    final harness = await createCalendarHarness(tester);
    await pumpCalendar(tester, harness);
    final grid = find.byKey(const ValueKey('calendar-month-grid'));

    await tester.fling(grid, const Offset(300, 0), 1000);
    await settle(tester);
    expect(find.text('September 2026'), findsOneWidget);
    await tester.fling(grid, const Offset(300, 0), 1000);
    await settle(tester);
    expect(find.text('August 2026'), findsOneWidget);
    expect(shownDay(LocalDay(2026, 8, 1)), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('calendar-today')));
    await settle(tester);
    expect(find.text('Oktober 2026'), findsOneWidget);
    expect(shownDay(_oct(22)), findsOneWidget);

    await tester.fling(grid, const Offset(-300, 0), 1000);
    await settle(tester);
    expect(find.text('November 2026'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Vorheriger Monat'));
    await settle(tester);
    expect(find.text('Oktober 2026'), findsOneWidget);
  });

  testWidgets('today shows the plan, then the weight trend, without '
      'repeating the weight in the check-in card', (tester) async {
    tester.view.physicalSize = const Size(390, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final harness = await createCalendarHarness(tester);
    await tester.runAsync(() async {
      final push = await harness.plan('Push');
      await harness.cycle([push.planId, null]);
      await harness.checkIn(calendarToday, steps: 9000);
      await harness.food(calendarToday, kcal: 1280, protein: 42);
    });
    final overview = fakeOverview();
    final areas = <MobileArea>[];

    await pumpCalendar(
      tester,
      harness,
      overview: overview,
      onOpenArea: areas.add,
    );

    // Panel „HEUTE · TRAINING“ mit Planname und Signaltaste (Spec 9.1).
    expect(findKennung('Heute · Training'), findsOneWidget);
    expect(find.text('Push'), findsOneWidget);
    expect(find.text('Training starten'), findsOneWidget);
    expect(findKennung('Gewicht'), findsOneWidget);
    expect(find.text('82,4'), findsOneWidget);
    expect(find.text('−0,4 kg/Woche'), findsOneWidget);
    expect(findKennung('Trainingsübersicht'), findsOneWidget);
    expect(find.text('1.280'), findsOneWidget);
    expect(find.text('42 g'), findsOneWidget);
    expect(find.text('9.000'), findsOneWidget);
    // Das Gewicht steht nur im Gewichtspanel; Schritte als Kachel.
    final checkIn = find.byKey(const ValueKey('calendar-checkin-card'));
    expect(checkIn, findsOneWidget);
    expect(
      find.descendant(of: checkIn, matching: findKennung('Gewicht')),
      findsNothing,
    );
    expect(
      find.descendant(of: checkIn, matching: findKennung('Schritte')),
      findsOneWidget,
    );

    double top(Finder finder) => tester.getTopLeft(finder).dy;
    final plan = top(find.text('Push'));
    final weight = top(findKennung('Gewicht'));
    final nutrition = top(findKennung('Ernährung'));
    final tiles = top(checkIn);
    final training = top(findKennung('Trainingsübersicht'));
    // Training, Ernährung, Gewicht, Kacheln, Trainingsübersicht.
    expect(plan, lessThan(nutrition));
    expect(nutrition, lessThan(weight));
    expect(weight, lessThan(tiles));
    expect(tiles, lessThan(training));

    await tester.tap(findKennung('Trainingsübersicht'));
    await settle(tester);
    expect(areas, [MobileArea.training]);
  });

  // Ohne Dashboard stehen die Werte von heute als Zeilen; sie stapeln den
  // Wert ab `> 1.4`: 1,3 und 1,4 liegen darunter bzw. genau an der
  // Schwelle, 1,5 darüber.
  for (final scale in [1.3, 1.4, 1.5]) {
    testWidgets('check-in rows at 320 pt and text scale $scale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final harness = await createCalendarHarness(tester);
      await tester.runAsync(
        () => harness.checkIn(calendarToday, steps: 12345, sleepMinutes: 455),
      );
      await pumpCalendar(tester, harness, textScale: scale);

      final card = find.byKey(const ValueKey('calendar-checkin-card'));
      await tester.scrollUntilVisible(
        card,
        200,
        scrollable: find
            .byWidgetPredicate(
              (widget) =>
                  widget is Scrollable &&
                  widget.axisDirection == AxisDirection.down,
            )
            .first,
      );
      await tester.pumpAndSettle();
      expect(card, findsOneWidget);
      for (final label in ['Schritte', 'Schlaf']) {
        expect(
          find.descendant(of: card, matching: find.text(label)),
          findsOneWidget,
        );
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('today without food still offers the nutrition tab', (
    tester,
  ) async {
    usePhoneSize(tester);
    final harness = await createCalendarHarness(tester);
    final days = <String>[];
    await pumpCalendar(tester, harness, onOpenNutritionDay: days.add);

    final card = find.byKey(const ValueKey('calendar-nutrition-card'));
    await scrollIntoView(tester, card);
    // Ohne Ziel nur die gegessene Menge (Spec 6.1).
    expect(find.text('gegessen'), findsOneWidget);
    await tester.tap(card);
    await settle(tester);

    expect(days, ['2026-10-22']);
  });

  testWidgets('returning to the tab reloads local data', (tester) async {
    usePhoneSize(tester);
    final harness = await createCalendarHarness(tester);
    final tab = ValueNotifier<int>(0);
    addTearDown(tab.dispose);
    await pumpCalendar(
      tester,
      harness,
      visibility: tab,
      isVisible: () => tab.value == 0,
    );
    expect(dayLabel(tester, calendarToday), isNot(contains('Krafttraining')));

    tab.value = 1;
    await settle(tester);
    await tester.runAsync(
      () => harness.finishedEmpty('Abendtraining', calendarToday),
    );
    tab.value = 0;
    await settle(tester);

    expect(dayLabel(tester, calendarToday), contains('Krafttraining'));
    expect(find.text('Abendtraining'), findsOneWidget);
  });

  testWidgets('a day requested from outside is shown once', (tester) async {
    usePhoneSize(tester);
    final harness = await createCalendarHarness(tester);
    final tab = ValueNotifier<int>(1);
    addTearDown(tab.dispose);
    LocalDay? requested = LocalDay(2026, 9, 15);
    await tester.runAsync(
      () => harness.finishedEmpty('Septembertraining', requested!),
    );
    LocalDay? take() {
      final day = requested;
      requested = null;
      return day;
    }

    await pumpCalendar(
      tester,
      harness,
      visibility: tab,
      isVisible: () => tab.value == 0,
      takeRequestedDay: take,
    );

    // Beim ersten Bild angefragt: der Tag aus einem anderen Monat.
    expect(shownDay(LocalDay(2026, 9, 15)), findsOneWidget);
    expect(find.text('Septembertraining'), findsOneWidget);

    await tester.runAsync(
      () => harness.finishedEmpty('Oktobertraining', _oct(5)),
    );
    requested = _oct(5);
    tab.value = 0;
    await settle(tester);

    expect(shownDay(_oct(5)), findsOneWidget);
    expect(find.text('Oktobertraining'), findsOneWidget);
    expect(requested, isNull);
  });

  testWidgets('a requested day is taken once the tab shows and ticks', (
    tester,
  ) async {
    usePhoneSize(tester);
    final harness = await createCalendarHarness(tester);
    final tab = ValueNotifier<int>(1);
    addTearDown(tab.dispose);
    LocalDay? requested;
    final tickersAtTake = <bool>[];
    LocalDay? take() {
      final day = requested;
      requested = null;
      if (day != null) {
        final calendar = tester.element(find.byType(CalendarScreen));
        tickersAtTake.add(TickerMode.getValuesNotifier(calendar).value.enabled);
      }
      return day;
    }

    await pumpCalendar(
      tester,
      harness,
      visibility: tab,
      isVisible: () => tab.value == 0,
      takeRequestedDay: take,
      // Wie CupertinoTabScaffold: TickerMode folgt dem Tab erst im
      // nächsten Bild.
      wrap: (calendar) => ValueListenableBuilder<int>(
        valueListenable: tab,
        builder: (context, index, child) =>
            TickerMode(enabled: index == 0, child: child!),
        child: calendar,
      ),
    );

    requested = _oct(5);
    tab.value = 0;
    // Beim Umschalten selbst bleibt die Anfrage liegen.
    expect(requested, _oct(5));
    await settle(tester);

    expect(tickersAtTake, [true]);
    expect(requested, isNull);
    expect(shownDay(_oct(5)), findsOneWidget);
  });

  testWidgets('a refresh signal reloads while visible', (tester) async {
    usePhoneSize(tester);
    final harness = await createCalendarHarness(tester);
    final sync = ValueNotifier<int>(0);
    addTearDown(sync.dispose);
    await pumpCalendar(tester, harness, refresh: sync);

    await tester.runAsync(() => harness.checkIn(_oct(20)));
    sync.value++;
    await settle(tester);

    expect(dayLabel(tester, _oct(20)), contains('Check-in'));
  });

  testWidgets('failing nutrition keeps grid, plan and „Training starten“', (
    tester,
  ) async {
    usePhoneSize(tester);
    final harness = await createCalendarHarness(tester);
    await tester.runAsync(() async {
      final push = await harness.plan('Push');
      await harness.cycle([push.planId, null]);
    });

    await pumpCalendar(
      tester,
      harness,
      nutrition: _FailingNutrition(harness.training.store),
    );

    expect(find.byKey(const ValueKey('calendar-month-grid')), findsOneWidget);
    expect(find.text('Push'), findsOneWidget);
    expect(find.text('Training starten'), findsOneWidget);
    expect(find.text('Nicht geladen: Ernährung.'), findsOneWidget);
  });

  testWidgets('today shows the local weight even if the dashboard is older', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final harness = await createCalendarHarness(tester);
    await tester.runAsync(
      () => harness.checkIn(calendarToday, weightKg: 81.2, steps: 7000),
    );

    await pumpCalendar(tester, harness, overview: fakeOverview());

    expect(find.text('81,2'), findsOneWidget);
    expect(find.text('82,4'), findsNothing);
    final checkIn = find.byKey(const ValueKey('calendar-checkin-card'));
    expect(
      find.descendant(of: checkIn, matching: findKennung('Gewicht')),
      findsNothing,
    );
  });

  testWidgets('today shows a locally saved goal before the dashboard has it', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final harness = await createCalendarHarness(tester);
    // Das Dashboard kennt das Ziel noch nicht (vor dem nächsten Sync).
    await tester.runAsync(
      () => harness.body.activateGoal(
        kind: BodyGoalKind.cut,
        startWeightKg: 84,
        targetWeightKg: 81,
        startDate: '2026-09-01',
        targetDate: null,
      ),
    );

    await pumpCalendar(
      tester,
      harness,
      overview: fakeOverview(),
      body: harness.body,
    );

    // 81 kg liegt unter dem Verlauf: „Ziel 81 kg ↓“ steht darunter.
    expect(find.textContaining('Ziel 81 kg'), findsOneWidget);
  });

  testWidgets('the today menu skips directly, without a second sheet', (
    tester,
  ) async {
    final harness = await createCalendarHarness(tester);
    await tester.runAsync(() async {
      final push = await harness.plan('Push');
      final pull = await harness.plan('Pull');
      await harness.cycle([push.planId, pull.planId, null]);
    });
    await pumpCalendar(tester, harness);

    await tester.tap(find.byKey(const ValueKey('training-today-actions')));
    await settle(tester);
    await tester.tap(find.text('Überspringen'));
    await settle(tester);

    // Kein Kontext-Sheet mit Titel „Push · …“ dazwischen.
    expect(find.textContaining('Push · '), findsNothing);
    expect(find.text('Push: Übersprungen'), findsOneWidget);
  });

  testWidgets('without targets the overview cards only show, no chevron', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final harness = await createCalendarHarness(tester);
    await tester.runAsync(
      () => harness.checkIn(calendarToday, weightKg: 81.2, steps: 7000),
    );

    // Weder onOpenArea noch onOpenCheckInDay: nichts führt weiter.
    await pumpCalendar(tester, harness, overview: fakeOverview());

    for (final title in ['Gewicht', 'Trainingsübersicht', 'Schritte']) {
      expect(findKennung(title), findsOneWidget);
      for (final button in [CupertinoButton, GainerPressable]) {
        expect(
          find.ancestor(of: findKennung(title), matching: find.byType(button)),
          findsNothing,
          reason: '$title darf kein Button sein',
        );
      }
    }
    final steps = tester.widget<CalendarCheckInTile>(
      find.byKey(const ValueKey('calendar-tile-steps')),
    );
    expect(steps.onTap, isNull);
    for (final panel in [TodayWeightOverview, TodayTrainingOverview]) {
      expect(
        find.descendant(
          of: find.byType(panel),
          matching: find.byIcon(CupertinoIcons.chevron_forward),
        ),
        findsNothing,
      );
    }
    // Ohne offenes Training und ohne Ziel gibt es auch kein „Check-in
    // eintragen“: Das Gewicht ist von heute.
    expect(find.byKey(const ValueKey('overview-checkin')), findsNothing);
  });

  testWidgets('showing the tab again also reloads the dashboard', (
    tester,
  ) async {
    usePhoneSize(tester);
    final harness = await createCalendarHarness(tester);
    final api = FakeDashboardApi();
    final tab = ValueNotifier<int>(0);
    addTearDown(tab.dispose);
    await pumpCalendar(
      tester,
      harness,
      overview: fakeOverview(api),
      visibility: tab,
      isVisible: () => tab.value == 0,
    );
    expect(api.calls, 1);

    tab.value = 1;
    await settle(tester);
    tab.value = 0;
    await settle(tester);

    expect(api.calls, 2);
  });

  testWidgets('resuming the app on a new day moves today', (tester) async {
    usePhoneSize(tester);
    final harness = await createCalendarHarness(tester);
    await pumpCalendar(tester, harness);
    expect(shownDay(_oct(22)), findsOneWidget);

    harness.training.now = DateTime.utc(2026, 10, 23, 10);
    for (final state in const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await settle(tester);

    expect(shownDay(_oct(23)), findsOneWidget);
    expect(dayLabel(tester, _oct(23)), startsWith('Heute'));
  });

  testWidgets('a very narrow grid does not throw', (tester) async {
    tester.view.physicalSize = const Size(200, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final harness = await createCalendarHarness(tester);

    await pumpCalendar(tester, harness);

    final exception = tester.takeException();
    expect(exception, isNot(isA<ArgumentError>()));
    expect(find.byKey(const ValueKey('calendar-month-grid')), findsOneWidget);
  });
}

class _FailingNutrition extends NutritionRepository {
  _FailingNutrition(LocalSyncStore store) : super(store: store);

  @override
  Future<({List<NutritionDay> days, NutritionTargetSchedule? targets})>
  readDays(String from, String to) async => throw StateError('kaputt');
}
