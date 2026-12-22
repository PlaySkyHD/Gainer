import '../../../domain/models/reminders/reminder_plan.dart';
import 'generated/mobile_platform_api.dart';
import 'platform_ports.dart';

/// [ReminderPlatform] über die Pigeon-API (`NativeReminders.swift`).
class PigeonReminderPlatform implements ReminderPlatform {
  PigeonReminderPlatform({MobilePlatformApi? api})
    : _api = api ?? MobilePlatformApi();

  final MobilePlatformApi _api;

  @override
  Future<NotificationPermission> permission() async =>
      switch (await _api.notificationPermission()) {
        PlatformNotificationPermission.notDetermined =>
          NotificationPermission.notDetermined,
        PlatformNotificationPermission.denied => NotificationPermission.denied,
        PlatformNotificationPermission.authorized =>
          NotificationPermission.authorized,
      };

  @override
  Future<bool> requestPermission() => _api.requestNotificationPermission();

  @override
  Future<void> openSettings() => _api.openAppSettings();

  @override
  Future<int> beginSession() => _api.beginReminderSession();

  @override
  Future<void> replaceAll({
    required int generation,
    required ReminderPlan plan,
  }) => _api.replaceReminders(generation, [
    for (final reminder in plan.scheduled)
      PlatformReminder(
        id: reminder.id,
        destination: reminder.kind.destination,
        title: reminder.title,
        body: reminder.body,
        year: reminder.day.year,
        month: reminder.day.month,
        day: reminder.day.day,
        hour: reminder.minuteOfDay ~/ 60,
        minute: reminder.minuteOfDay % 60,
      ),
  ], plan.keepDelivered.toList());

  @override
  Future<void> clearAll({required int generation}) =>
      _api.clearReminders(generation);
}
