import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/workout_elapsed_text.dart';

import '../core/signal_budget.dart';
import '../training/training_test_support.dart';
import 'calendar_test_support.dart';

/// Signal-Budget der Übersicht (Spec 12.1, Punkt 4; 12.3, Paket A): im
/// Standardzustand Taste und Kalorienskala, am Ruhetag nur die Skala, und
/// „Check-in eintragen“ wird nur ohne offenes Training zur Signaltaste.
void main() {
  /// iPhone mit 393 × 852 pt, damit das Budget zählt, was oben zu sehen ist.
  void usePhone(WidgetTester tester) {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  /// Signaltasten im ganzen Baum, auch außerhalb des Bildes.
  int keysInTree() => find
      .byType(GainerSignalSurface)
      .evaluate()
      .where(
        (e) => (e.widget as GainerSignalSurface).kind == GainerSignalKind.key,
      )
      .length;

  GainerPillButton checkIn(WidgetTester tester) => tester.widget(
    find.byKey(const ValueKey('overview-checkin'), skipOffstage: false),
  );

  /// Heute: Ziel, etwas gegessen und je nach Fall Training und Check-in.
  Future<CalendarHarness> seed(
    WidgetTester tester, {
    required bool training,
    required bool checkedIn,
  }) async {
    final harness = await createCalendarHarness(tester);
    await tester.runAsync(() async {
      final push = await harness.plan('Push');
      // Heute Push bzw. heute Ruhetag und morgen Push.
      await harness.cycle(training ? [push.planId, null] : [null, push.planId]);
      await harness.target(from: '2026-10-01');
      await harness.food(calendarToday, kcal: 1264, protein: 105);
      if (checkedIn) await harness.checkIn(calendarToday, steps: 8460);
    });
    return harness;
  }

  // R5 H.1 Punkt 4: in Graphit und in Mitternacht dunkel (Stil „Tiefe“
  // mit Glow) dasselbe Budget, höchstens ein Glow.
  for (final (name, world, brightness) in [
    ('Graphit', GainerColorWorlds.standard, Brightness.light),
    ('Mitternacht dunkel', GainerColorWorlds.mitternacht, Brightness.dark),
  ]) {
    Future<void> pumpIn(WidgetTester tester, CalendarHarness harness) =>
        pumpCalendar(
          tester,
          harness,
          overview: fakeOverview(),
          brightness: brightness,
          wrap: (calendar) => GainerDesign(colorWorld: world, child: calendar),
        );

    testWidgets('$name: „Training starten“, Kalorienbogen und ein Glow', (
      tester,
    ) async {
      usePhone(tester);
      final harness = await seed(tester, training: true, checkedIn: true);
      await pumpIn(tester, harness);

      final budget = countSignalSurfaces(tester);
      expect(budget.keys, 1, reason: '$budget');
      expect(budget.progress, 1, reason: '$budget');
      expect(budget.groups, 2, reason: '$budget');
      expect(keysInTree(), 1);
      expectSignalBudget(tester);
      // Der Glow liegt auf dem Jetzt-Panel „Heute · Training“.
      expect(countGlows(tester), 1);
      expect(
        find.descendant(
          of: find.byType(GainerNowPanel),
          matching: find.byType(GainerGlow),
        ),
        findsOneWidget,
      );
      final context = tester.element(find.byType(GainerNowPanel));
      expect(
        GainerDesign.styleOf(context).glow,
        world == GainerColorWorlds.mitternacht,
      );
    });

    // Council R4 S5: Läuft ein Training, trägt die minimierte Leiste es mit
    // Zeit. Die Übersicht nennt es nur als kurze Zeile ohne zweite
    // Zeitanzeige, ohne Taste und ohne Glow; „Check-in eintragen“ bleibt
    // tonal, das laufende Training ist die Hauptsache.
    testWidgets('$name: laufendes Training als kurze Zeile ohne Glow', (
      tester,
    ) async {
      usePhone(tester);
      final harness = await seed(tester, training: true, checkedIn: false);
      final active = ActiveWorkoutController(harness.repository);
      addTearDown(active.dispose);
      await tester.runAsync(() async {
        final push = (await harness.repository.readPlans()).single;
        await harness.repository.startFromPlan(push.planId);
        await active.load();
      });
      await pumpCalendar(
        tester,
        harness,
        overview: fakeOverview(FakeDashboardApi(calendarDashboardWithoutToday)),
        brightness: brightness,
        activeWorkout: active,
        onOpenCheckInDay: (_) {},
        wrap: (calendar) => GainerDesign(colorWorld: world, child: calendar),
      );

      expect(find.text('Push · läuft'), findsOneWidget);
      expect(find.byType(GainerNowPanel), findsNothing);
      expect(find.byType(WorkoutElapsedText), findsNothing);
      expect(find.text('Fortsetzen'), findsNothing);
      expect(countGlows(tester), 0);
      expect(keysInTree(), 0);
      expect(checkIn(tester).variant, GainerPillVariant.tonal);
      expectSignalBudget(tester);
    });

    testWidgets('$name: Ruhetag ohne Jetzt-Panel und ohne Glow', (
      tester,
    ) async {
      usePhone(tester);
      final harness = await seed(tester, training: false, checkedIn: true);
      await pumpIn(tester, harness);

      expect(find.byType(GainerNowPanel), findsNothing);
      expect(countGlows(tester), 0);
      expectSignalBudget(tester);
    });
  }

  testWidgets('Ruhetag mit Check-in: nur die Kalorienskala, keine Taste', (
    tester,
  ) async {
    usePhone(tester);
    final harness = await seed(tester, training: false, checkedIn: true);
    await pumpCalendar(tester, harness, overview: fakeOverview());

    final budget = countSignalSurfaces(tester);
    expect(budget.groups, 1, reason: '$budget');
    expect(budget.progress, 1, reason: '$budget');
    expect(budget.keys, 0, reason: '$budget');
    expect(keysInTree(), 0);
    // Ernährung rückt an die erste Stelle, die Karte wird kompakt.
    expect(
      tester
          .getTopLeft(find.byKey(const ValueKey('calendar-nutrition-card')))
          .dy,
      lessThan(
        tester.getTopLeft(find.byKey(const ValueKey('training-today-card'))).dy,
      ),
    );
    expect(find.byKey(const ValueKey('training-today-start')), findsNothing);
  });

  testWidgets('Ruhetag ohne Check-in: „Check-in eintragen“ ist das Signal', (
    tester,
  ) async {
    usePhone(tester);
    final harness = await seed(tester, training: false, checkedIn: false);
    await pumpCalendar(
      tester,
      harness,
      overview: fakeOverview(FakeDashboardApi(calendarDashboardWithoutToday)),
      onOpenCheckInDay: (_) {},
    );

    expect(checkIn(tester).variant, GainerPillVariant.filled);
    expect(keysInTree(), 1);
    expectSignalBudget(tester, reason: 'oben');
    await scrollIntoView(
      tester,
      find.byKey(const ValueKey('overview-checkin')),
    );
    final budget = countSignalSurfaces(tester);
    expect(budget.keys, 1, reason: '$budget');
    expectSignalBudget(tester, reason: 'beim Gewicht');
  });

  testWidgets('offenes Training ohne Check-in: „Check-in eintragen“ tonal', (
    tester,
  ) async {
    usePhone(tester);
    final harness = await seed(tester, training: true, checkedIn: false);
    await pumpCalendar(
      tester,
      harness,
      overview: fakeOverview(FakeDashboardApi(calendarDashboardWithoutToday)),
      onOpenCheckInDay: (_) {},
    );

    expect(checkIn(tester).variant, GainerPillVariant.tonal);
    expect(keysInTree(), 1);
    expectSignalBudget(tester, reason: 'oben');
    await scrollIntoView(
      tester,
      find.byKey(const ValueKey('overview-checkin')),
    );
    expectSignalBudget(tester, reason: 'beim Gewicht');
  });
}
