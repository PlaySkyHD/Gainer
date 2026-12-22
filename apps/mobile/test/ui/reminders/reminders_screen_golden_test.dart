import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/native/reminder_scheduler.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/reminders/reminder_plan.dart';
import 'package:gainer_mobile/domain/models/reminders/reminder_preferences.dart';
import 'package:gainer_mobile/ui/features/reminders/reminders_screen.dart';

import '../../data/services/native/reminder_test_support.dart';
import '../training/training_test_support.dart';

void main() {
  Future<void> pumpPage(
    WidgetTester tester, {
    NotificationPermission permission = NotificationPermission.authorized,
    ReminderTrainingAvailability training =
        ReminderTrainingAvailability.available,
    double textScale = 1,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = FakeReminderRepository()
      ..availability = training
      ..preferences = ReminderPreferences.defaults
          .change(ReminderKind.training, enabled: true)
          .change(ReminderKind.checkIn, enabled: true);
    // Nicht aktiviert: Die Seite liest nur, es laufen keine Timer.
    final scheduler = ReminderScheduler(
      platform: FakeReminderPlatform()..status = permission,
      repository: repository,
      isActive: () => true,
      workoutChanges: ValueNotifier(0),
      activeWorkoutId: () => null,
    );
    await tester.pumpWidget(
      trainingTestApp(
        textScale: textScale,
        home: RemindersScreen(scheduler: scheduler),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> matches(String name) => expectLater(
    find.byType(CupertinoApp),
    matchesGoldenFile('goldens/$name.png'),
  );

  testWidgets('reminders page with open time picker', (tester) async {
    await pumpPage(tester);
    await tester.tap(find.byKey(const ValueKey('reminder-time-check-in')));
    await tester.pumpAndSettle();
    await matches('reminders_light');
  }, tags: ['golden']);

  testWidgets('reminders page without permission and rhythm', (tester) async {
    await pumpPage(
      tester,
      permission: NotificationPermission.denied,
      training: ReminderTrainingAvailability.noSchedule,
    );
    await matches('reminders_denied_light');
  }, tags: ['golden']);

  testWidgets('reminders page with large text', (tester) async {
    await pumpPage(tester, textScale: 2);
    await matches('reminders_large_text_light');
  }, tags: ['golden']);
}
