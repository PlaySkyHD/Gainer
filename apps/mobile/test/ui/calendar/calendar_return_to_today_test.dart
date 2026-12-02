import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/features/calendar/calendar_screen.dart';

import '../training/training_plans_test_support.dart';
import '../training/training_test_support.dart';
import 'calendar_test_support.dart';

/// Rückkehr in die App: Nach längerer Pause zeigt die Übersicht wieder heute.
void main() {
  late DateTime now;
  final pill = find.byKey(const ValueKey('calendar-date-pill'));

  String pillText(WidgetTester tester) => tester
      .widget<Text>(find.descendant(of: pill, matching: find.byType(Text)))
      .data!;

  double offset(WidgetTester tester) => tester
      .state<ScrollableState>(
        find
            .descendant(
              of: find.byType(CalendarScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      )
      .position
      .pixels;

  /// Schickt die App für [away] in den Hintergrund und holt sie zurück.
  Future<void> background(WidgetTester tester, Duration away) async {
    for (final state in const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    now = now.add(away);
    for (final state in const [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await settle(tester);
  }

  Future<void> pumpOnYesterday(
    WidgetTester tester, {
    Listenable? visibility,
    bool Function()? isVisible,
    Widget Function(Widget calendar)? wrap,
  }) async {
    usePhoneSize(tester);
    // Niedrig, damit auch ein leerer Tag scrollt.
    tester.view.physicalSize = const Size(390, 420);
    now = DateTime(2026, 10, 22, 21);
    final harness = await createCalendarHarness(tester);
    await pumpCalendar(
      tester,
      harness,
      clock: () => now,
      visibility: visibility,
      isVisible: isVisible,
      wrap: wrap,
    );
    await tester.tap(find.bySemanticsLabel('Vorheriger Tag'));
    await settle(tester);
    expect(pillText(tester), 'Gestern');
  }

  testWidgets('nach 31 Minuten im Hintergrund steht heute oben', (
    tester,
  ) async {
    await pumpOnYesterday(tester);
    // Die Pille scrollt zum Kalender unten.
    await tester.tap(pill);
    await settle(tester);
    expect(offset(tester), greaterThan(0));

    await background(tester, const Duration(minutes: 31));

    expect(pillText(tester), 'Heute');
    expect(offset(tester), 0);
  });

  testWidgets('nach 5 Minuten bleibt der gewählte Tag', (tester) async {
    await pumpOnYesterday(tester);
    await background(tester, const Duration(minutes: 5));

    expect(pillText(tester), 'Gestern');
  });

  testWidgets('nur inaktiv (Face ID, Mitteilungen) setzt nichts zurück', (
    tester,
  ) async {
    await pumpOnYesterday(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    now = now.add(const Duration(hours: 1));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);

    expect(pillText(tester), 'Gestern');
  });

  testWidgets('ein offenes Sheet behält den Tag', (tester) async {
    // Wie in der App im Tab: Sheets liegen im Root-Navigator darüber.
    await pumpOnYesterday(
      tester,
      wrap: (calendar) => CupertinoTabView(builder: (_) => calendar),
    );
    await tester.tap(find.byKey(const ValueKey('calendar-schedule')));
    await settle(tester);

    await background(tester, const Duration(minutes: 45));
    await tester.tapAt(const Offset(4, 4));
    await settle(tester);

    expect(pillText(tester), 'Gestern');
  });

  testWidgets('mit heute gewählt bleibt die Scrollposition', (tester) async {
    await pumpOnYesterday(tester);
    await tester.tap(find.bySemanticsLabel('Nächster Tag'));
    await settle(tester);
    // Die Pille scrollt zum Kalender unten.
    await tester.tap(pill);
    await settle(tester);
    final before = offset(tester);
    expect(before, greaterThan(0));

    await background(tester, const Duration(hours: 2));

    expect(pillText(tester), 'Heute');
    expect(offset(tester), before);
  });

  testWidgets('verdeckt springt die Liste erst beim Anzeigen nach oben', (
    tester,
  ) async {
    final visible = ValueNotifier(true);
    addTearDown(visible.dispose);
    await pumpOnYesterday(
      tester,
      visibility: visible,
      isVisible: () => visible.value,
    );
    // Die Pille scrollt zum Kalender unten.
    await tester.tap(pill);
    await settle(tester);
    final before = offset(tester);
    expect(before, greaterThan(0));
    visible.value = false;

    await background(tester, const Duration(minutes: 40));
    expect(pillText(tester), 'Heute');
    expect(offset(tester), before);

    visible.value = true;
    await settle(tester);
    expect(offset(tester), 0);
  });
}
