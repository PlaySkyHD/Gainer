import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/local/local_mutation.dart';
import 'package:gainer_mobile/data/repositories/insights/week_review_source.dart';
import 'package:gainer_mobile/data/repositories/insights/year_review_source.dart';
import 'package:gainer_mobile/data/repositories/reminders/reminder_repository.dart';
import 'package:gainer_mobile/data/repositories/training/training_log_repository.dart';
import 'package:gainer_mobile/data/services/native/reminder_scheduler.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/reminders/reminder_plan.dart';
import 'package:gainer_mobile/domain/models/reminders/reminder_preferences.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';

/// Beendet [scheduler] im Widget-Test. Das Abbestellen des Streams läuft in
/// echter Zeit, der Rest unter der Fake-Uhr; ein `await` allein hinge.
Future<void> disposeScheduler(
  WidgetTester tester,
  ReminderScheduler scheduler,
) async {
  var done = false;
  unawaited(scheduler.dispose().whenComplete(() => done = true));
  for (var i = 0; i < 20 && !done; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
  expect(done, isTrue);
}

/// Mitteilungen im Speicher mit den Regeln aus `NativeReminders.swift`: Nur die
/// laufende Generation plant, [clearAll] beendet sie.
class FakeReminderPlatform implements ReminderPlatform {
  NotificationPermission status = NotificationPermission.authorized;

  /// Antwort auf die iOS-Frage.
  bool grants = true;
  int requests = 0;
  int settingsOpened = 0;
  int replaceCalls = 0;
  int clearCalls = 0;
  Object? replaceError;

  /// Hält [replaceAll] vor der Generationsprüfung an.
  Completer<void>? replaceGate;

  int generation = 0;
  Set<String> pending = {};
  Set<String> delivered = {};

  @override
  Future<NotificationPermission> permission() async => status;

  @override
  Future<bool> requestPermission() async {
    requests++;
    if (status == NotificationPermission.notDetermined) {
      status = grants
          ? NotificationPermission.authorized
          : NotificationPermission.denied;
    }
    return status == NotificationPermission.authorized;
  }

  @override
  Future<void> openSettings() async => settingsOpened++;

  @override
  Future<int> beginSession() async => ++generation;

  @override
  Future<void> replaceAll({
    required int generation,
    required ReminderPlan plan,
  }) async {
    replaceCalls++;
    await replaceGate?.future;
    if (replaceError case final error?) throw error;
    if (generation != this.generation) return;
    pending = {for (final reminder in plan.scheduled) reminder.id};
    delivered = delivered.intersection(plan.keepDelivered);
  }

  @override
  Future<void> clearAll({required int generation}) async {
    clearCalls++;
    if (generation != this.generation) return;
    this.generation++;
    pending = {};
    delivered = {};
  }
}

/// Alle Erinnerungen aus, auch die anfangs eingeschaltete.
final remindersOff = ReminderKind.values.fold(
  ReminderPreferences.defaults,
  (preferences, kind) => preferences.change(kind, enabled: false),
);

/// Einstellungen und Anlässe im Speicher, ohne Datenbank.
class FakeReminderRepository implements ReminderRepository {
  final StreamController<LocalMutation> _changes = StreamController.broadcast();

  ReminderPreferences preferences = remindersOff;
  ReminderTrainingAvailability availability =
      ReminderTrainingAvailability.available;
  ReminderFacts facts = const ReminderFacts();
  Object? readError;
  Object? saveError;

  /// Hält [savePreferences] an.
  Completer<void>? saveGate;
  int factReads = 0;

  /// Zuletzt gemerkter Termin der Mitteilung zum Jahresrückblick.
  DateTime? yearReviewTime;

  void announceChange() => _changes.add(
    LocalMutation(
      mutationId: 'm',
      accountId: 'a',
      aggregateType: 'daily-check-in',
      aggregateId: 'e',
      sequence: 1,
      status: LocalMutationStatus.pending,
      createdAtUtc: DateTime.utc(2026),
      operation: LocalMutationOperation.create,
      baseVersion: null,
      body: const <String, Object?>{},
    ),
  );

  @override
  Stream<LocalMutation> get changes => _changes.stream;

  @override
  Future<ReminderPreferences> readPreferences() async {
    if (readError case final error?) throw error;
    return preferences;
  }

  @override
  Future<void> savePreferences(ReminderPreferences preferences) async {
    await saveGate?.future;
    if (saveError case final error?) throw error;
    this.preferences = preferences;
  }

  @override
  Future<ReminderTrainingAvailability> readTrainingAvailability() async =>
      availability;

  @override
  Future<ReminderFacts> readFacts(
    ReminderPreferences preferences, {
    required LocalDay today,
    required bool workoutRunning,
  }) async {
    factReads++;
    return ReminderFacts(
      projection: facts.projection,
      workoutRunning: workoutRunning,
      checkInDays: facts.checkInDays,
      openReviewWeeks: facts.openReviewWeeks,
      openYearReview: switch (facts.openYearReview) {
        final open? when preferences[ReminderKind.yearReview].enabled =>
          OpenYearReview(year: open.year, plannedFor: yearReviewTime),
        _ => null,
      },
    );
  }

  @override
  Future<void> saveYearReviewTime(
    DateTime? planned, {
    required DateTime now,
  }) async {
    yearReviewTime = nextYearReviewTime(
      saved: yearReviewTime,
      planned: planned,
      now: now,
    );
  }

  @override
  TrainingLogRepository get training => throw UnimplementedError();

  @override
  WeekReviewSource get weekReview => throw UnimplementedError();

  @override
  YearReviewSource get yearReview => throw UnimplementedError();
}
