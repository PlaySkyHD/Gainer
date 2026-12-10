import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/health/health_authorization.dart';
import 'package:gainer_mobile/data/repositories/health/health_weight_sync.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';

import '../../support/fake_health_activity_platform.dart';
import '../../support/fake_health_platform.dart';
import '../training/training_plans_test_support.dart';
import '../training/training_test_support.dart';
import 'calendar_test_support.dart';

/// Gewicht aus Apple Health kommt ohne Zutun in den Kalender: beim Laden und
/// nach einer Übernahme beim Öffnen der App.
void main() {
  HealthWeightSync syncFor(
    CalendarHarness harness,
    FakeHealthPlatform health,
    MemoryHealthImportAuthorizationFlag flag,
  ) => HealthWeightSync(
    platform: health,
    authorization: HealthAuthorization(
      platform: health,
      weightReadRequested: flag,
    ),
    body: harness.body,
    setting: MemoryHealthWeightAutoImportSetting(),
    clock: () => harness.training.now.toLocal(),
  );

  Finder checkInValue(String text) => find.descendant(
    of: find.byKey(const ValueKey('calendar-checkin-card')),
    matching: find.text(text),
  );

  BodyMassSample scale(String uuid, int hour, double kilograms) =>
      BodyMassSample(
        uuid: uuid,
        measuredAtUtc: calendarToday
            .toDateTime()
            .add(Duration(hours: hour))
            .toUtc(),
        weightKilograms: kilograms,
        sourceName: 'Waage',
      );

  FakeHealthPlatform scaleToday() =>
      FakeHealthPlatform()..bodyMass = [scale('scale-1', 7, 80.4)];

  testWidgets('Laden übernimmt das Gewicht von heute und zeigt es', (
    tester,
  ) async {
    usePhoneSize(tester);
    final harness = await createCalendarHarness(tester);
    final health = scaleToday();
    final sync = syncFor(
      harness,
      health,
      MemoryHealthImportAuthorizationFlag()..requested = true,
    );
    addTearDown(() => tester.runAsync(sync.dispose));
    await tester.runAsync(() => markWeightPulled(sync, health));

    await pumpCalendar(tester, harness, weightSync: sync);
    await scrollIntoView(
      tester,
      find.byKey(const ValueKey('calendar-checkin-card')),
    );

    expect(checkInValue('Gewicht'), findsOneWidget);
    expect(checkInValue('80,4 kg'), findsOneWidget);
    expect(health.healthAuthorizationRequests, 0);
    expect(health.healthAuthorizationRequests, 0);
  });

  testWidgets('eine Übernahme beim Öffnen der App lädt den Kalender neu', (
    tester,
  ) async {
    usePhoneSize(tester);
    final harness = await createCalendarHarness(tester);
    final health = FakeHealthPlatform()..bodyMass = [scale('scale-1', 6, 80.6)];
    final sync = syncFor(
      harness,
      health,
      MemoryHealthImportAuthorizationFlag()..requested = true,
    );
    addTearDown(() => tester.runAsync(sync.dispose));
    await tester.runAsync(() => markWeightPulled(sync, health));
    await pumpCalendar(tester, harness, weightSync: sync);
    await scrollIntoView(
      tester,
      find.byKey(const ValueKey('calendar-checkin-card')),
    );
    expect(checkInValue('80,6 kg'), findsOneWidget);

    // Die Waage misst erneut; die Rückkehr in die App übernimmt die Messung.
    health.bodyMass = [scale('scale-1', 6, 80.6), scale('scale-2', 7, 80.1)];
    expect(await tester.runAsync(sync.run), 1);
    await settle(tester);

    expect(checkInValue('80,1 kg'), findsOneWidget);
    expect(checkInValue('80,6 kg'), findsNothing);
  });
}
