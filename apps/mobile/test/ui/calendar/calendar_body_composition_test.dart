import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/health/check_in_health_coordinator.dart';
import 'package:gainer_mobile/data/repositories/health/health_authorization.dart';
import 'package:gainer_mobile/data/repositories/health/health_body_composition_sync.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';

import '../../support/fake_health_platform.dart';
import '../training/training_plans_test_support.dart';
import '../training/training_test_support.dart';
import 'calendar_test_support.dart';

void main() {
  HealthBodyCompositionSync syncFor(
    CalendarHarness harness,
    FakeHealthPlatform health,
  ) => HealthBodyCompositionSync(
    health: CheckInHealthCoordinator(
      platform: health,
      authorization: HealthAuthorization(platform: health),
      accountId: 'acc',
      clock: () => harness.training.now.toLocal(),
    ),
    body: harness.body,
    clock: () => harness.training.now.toLocal(),
  );

  Finder checkInValue(String text) => find.descendant(
    of: find.byKey(const ValueKey('calendar-checkin-card')),
    matching: find.text(text),
  );

  // Die Zeilen stapeln den Wert ab `> 1.4`: 1,3 liegt darunter, 2 darüber.
  for (final scale in [1.0, 1.3, 2.0]) {
    testWidgets('Öffnen übernimmt Waagenwerte ohne Zutun und zeigt sie am Tag '
        '(Textgröße $scale)', (tester) async {
      usePhoneSize(tester);
      final harness = await createCalendarHarness(tester);
      final yesterday = calendarToday.addDays(-1);
      await tester.runAsync(() => harness.checkIn(yesterday));
      final measuredAt = yesterday.toDateTime().add(const Duration(hours: 7));
      final health = FakeHealthPlatform()
        ..bodyComposition = [
          scaleBodyFat(measuredAt, 23),
          scaleLeanBodyMass(measuredAt, 62.79),
        ];

      await pumpCalendar(
        tester,
        harness,
        textScale: scale,
        bodyComposition: syncFor(harness, health),
      );
      await tapDay(tester, yesterday);
      await scrollIntoView(
        tester,
        find.byKey(const ValueKey('calendar-checkin-card')),
      );

      expect(checkInValue('Körperfett'), findsOneWidget);
      expect(checkInValue('23 %'), findsOneWidget);
      expect(checkInValue('Fettfreie Masse'), findsOneWidget);
      expect(checkInValue('62,8 kg'), findsOneWidget);
      expect(health.healthAuthorizationRequests, 0);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('ohne Messung fehlen die Zeilen', (tester) async {
    usePhoneSize(tester);
    final harness = await createCalendarHarness(tester);
    await tester.runAsync(() => harness.checkIn(calendarToday));

    await pumpCalendar(
      tester,
      harness,
      bodyComposition: syncFor(harness, FakeHealthPlatform()),
    );
    await scrollIntoView(
      tester,
      find.byKey(const ValueKey('calendar-checkin-card')),
    );

    expect(checkInValue('Gewicht'), findsOneWidget);
    expect(checkInValue('Körperfett'), findsNothing);
    expect(checkInValue('Fettfreie Masse'), findsNothing);
  });

  testWidgets('das lokal gesicherte Ziel kommt wie in der App über den '
      'Waagen-Abgleich in den Gewichtsverlauf', (tester) async {
    tester.view.physicalSize = const Size(390, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final harness = await createCalendarHarness(tester);
    await tester.runAsync(
      () => harness.body.activateGoal(
        kind: BodyGoalKind.cut,
        startWeightKg: 84,
        targetWeightKg: 81,
        startDate: '2026-09-01',
        targetDate: null,
      ),
    );

    // Wie die Shell: kein eigenes `body`, nur der Abgleich mit Apple Health.
    await pumpCalendar(
      tester,
      harness,
      overview: fakeOverview(),
      bodyComposition: syncFor(harness, FakeHealthPlatform()),
    );

    expect(find.textContaining('Ziel 81 kg'), findsOneWidget);
  });
}
