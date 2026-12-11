import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/calendar/calendar_format.dart';
import 'package:gainer_mobile/ui/features/calendar/calendar_month_grid.dart';
import 'package:gainer_mobile/ui/features/calendar/calendar_view_model.dart';
import 'package:gainer_mobile/ui/features/training/contrast_tones.dart';

import '../core/real_fonts.dart';
import '../training/training_test_support.dart';
import 'calendar_test_support.dart';

/// Übersicht in Graphit Signal (Spec 9.1, 12.1): Überlauf mit echten
/// Schriften auf 320 pt, Kontrast der Kalendermarken.
void main() {
  setUpAll(loadGainerFonts);

  void useSmallPhone(WidgetTester tester) {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  /// Heute Push offen, Ziel, Essen und ein Check-in mit Schritten und
  /// Schlaf; [checkedIn] false lässt den Check-in weg.
  Future<CalendarHarness> seed(
    WidgetTester tester, {
    bool training = true,
    bool checkedIn = true,
  }) async {
    final harness = await createCalendarHarness(tester);
    await tester.runAsync(() async {
      final push = await harness.plan('Kurzhantel-Schrägbankdrücken');
      await harness.cycle(training ? [push.planId, null] : [null, push.planId]);
      await harness.target(from: '2026-10-01');
      await harness.food(calendarToday, kcal: 1264, protein: 105, fat: 20);
      if (checkedIn) {
        await harness.checkIn(calendarToday, steps: 12460, sleepMinutes: 438);
      }
    });
    return harness;
  }

  Finder verticalList() => find
      .byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      )
      .first;

  /// Holt jeden Teil der Übersicht ins Bild und prüft, dass nichts überläuft.
  Future<void> expectEveryPanelFits(
    WidgetTester tester,
    List<String> keys,
  ) async {
    for (final key in keys) {
      final finder = find.byKey(ValueKey(key));
      await tester.scrollUntilVisible(finder, 120, scrollable: verticalList());
      await tester.pumpAndSettle();
      expect(finder, findsOneWidget, reason: key);
      expect(tester.takeException(), isNull, reason: key);
    }
  }

  const todayPanels = [
    'training-today-card',
    'calendar-nutrition-card',
    'overview-weight',
    'calendar-checkin-card',
    'overview-training-count',
    'calendar-month-grid',
    'calendar-legend',
  ];

  // Schwellen: Kacheln einzeln ab 1,5 (1,4 knapp darunter), Makros als
  // Zeilen ab 1,15 (1,1 knapp darunter); 2,0 ist das Maximum. Den
  // Kalenderkopf (`> 1.3`) prüft `calendar_month_share_real_font_test.dart`.
  for (final scale in [1.1, 1.4, 2.0]) {
    testWidgets('Übersicht auf 320 pt bei Textgröße $scale läuft nicht über', (
      tester,
    ) async {
      useSmallPhone(tester);
      final harness = await seed(tester);
      await pumpCalendar(
        tester,
        harness,
        overview: fakeOverview(),
        textScale: scale,
        onOpenCheckInDay: (_) {},
        onOpenArea: (_) {},
      );
      expect(tester.takeException(), isNull);
      await expectEveryPanelFits(tester, todayPanels);
    });
  }

  testWidgets('Ruhetag ohne Check-in auf 320 pt bei Textgröße 2,0', (
    tester,
  ) async {
    useSmallPhone(tester);
    final harness = await seed(tester, training: false, checkedIn: false);
    await pumpCalendar(
      tester,
      harness,
      overview: fakeOverview(FakeDashboardApi(calendarDashboardWithoutToday)),
      textScale: 2,
      onOpenCheckInDay: (_) {},
    );
    await expectEveryPanelFits(tester, [
      'calendar-nutrition-card',
      'training-today-card',
      'overview-checkin',
      'calendar-month-grid',
    ]);
  });

  testWidgets('anderer Tag auf 320 pt bei Textgröße 2,0', (tester) async {
    useSmallPhone(tester);
    final harness = await seed(tester);
    await tester.runAsync(() async {
      await harness.checkIn(
        calendarToday.addDays(-1),
        steps: 9120,
        sleepMinutes: 412,
        bodyFatPercent: 18.4,
      );
      await harness.food(calendarToday.addDays(-1), kcal: 2210, protein: 160);
    });
    await pumpCalendar(tester, harness, textScale: 2);
    await tester.tap(find.bySemanticsLabel('Vorheriger Tag'));
    await settle(tester);
    await expectEveryPanelFits(tester, [
      'calendar-nutrition-card',
      'calendar-checkin-card',
      'calendar-month-grid',
    ]);
  });

  test('Kennung über dem Titel: höchstens 20 Zeichen, auch im September', () {
    final today = LocalDay(2026, 12, 1);
    expect(calendarEyebrow(today, today), 'Di · 1. Dezember');
    for (final day in [
      LocalDay(2026, 9, 30),
      LocalDay(2025, 9, 29),
      LocalDay(2027, 12, 31),
    ]) {
      final eyebrow = calendarEyebrow(day, today);
      expect(kennungFits(eyebrow), isTrue, reason: eyebrow);
    }
    expect(
      calendarEyebrow(LocalDay(2025, 9, 29), today),
      'Mo · 29. Sept. 2025',
    );
  });

  test('Kalendermarken halten 3:1 auf dem Panel in allen Paletten', () {
    const palettes = {
      'light': GainerColors.light,
      'dark': GainerColors.dark,
      'lightHighContrast': GainerColors.lightHighContrast,
      'darkHighContrast': GainerColors.darkHighContrast,
    };
    for (final MapEntry(key: name, value: colors) in palettes.entries) {
      for (final marker in CalendarMarker.values) {
        final ratio = contrastRatio(
          calendarMarkerColor(marker, colors),
          colors.surface,
        );
        expect(
          ratio,
          greaterThanOrEqualTo(3),
          reason: '$name ${marker.name}: ${ratio.toStringAsFixed(2)}',
        );
      }
      // Heute als Umkehrung, gewählt als Rahmen in Textfarbe.
      expect(contrastRatio(colors.onAccent, colors.accent), greaterThan(4.5));
      expect(
        contrastRatio(colors.primaryText, colors.surface),
        greaterThan(4.5),
      );
    }
  });
}
