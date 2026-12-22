import '../../../domain/models/insights/week_review.dart';
import '../../../domain/models/reminders/reminder_plan.dart';
import '../../../domain/models/reminders/reminder_preferences.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../models/local/local_mutation.dart';
import '../insights/week_review_source.dart';
import '../sync/local_sync_store.dart';
import '../training/training_log_repository.dart';

/// Einstellungen der Erinnerungen je Gerät und Konto; nicht synchronisiert.
const reminderPreferencesKey = 'reminderPreferences';

/// Einstellungen und Anlässe der Erinnerungen aus dem lokalen Speicher.
class ReminderRepository {
  ReminderRepository({required this.training, required this.weekReview});

  final TrainingLogRepository training;
  final WeekReviewSource weekReview;

  LocalSyncStore get _store => training.store;

  /// Jede lokale Änderung des Kontos kann einen Anlass schaffen oder erledigen.
  Stream<LocalMutation> get changes => _store.committedMutations;

  Future<ReminderPreferences> readPreferences() async =>
      ReminderPreferences.fromJson(
        await _store.readSyncMetadata(reminderPreferencesKey),
      );

  Future<void> savePreferences(ReminderPreferences preferences) =>
      _store.writeSyncMetadata(reminderPreferencesKey, preferences.toJson());

  Future<ReminderTrainingAvailability> readTrainingAvailability() async =>
      ReminderTrainingAvailability.of(await training.schedule.read());

  /// Liest nur, was die eingeschalteten Erinnerungen brauchen.
  Future<ReminderFacts> readFacts(
    ReminderPreferences preferences, {
    required LocalDay today,
    required bool workoutRunning,
  }) async => ReminderFacts(
    projection: preferences[ReminderKind.training].enabled
        ? await training.readScheduleProjection()
        : null,
    workoutRunning: workoutRunning,
    checkInDays: preferences[ReminderKind.checkIn].enabled
        ? {
            for (final checkIn in await training.readCheckIns())
              if (checkIn.weightKg > 0) checkIn.localDate,
          }
        : const {},
    openReviewWeeks: preferences[ReminderKind.weekReview].enabled
        ? await _openReviewWeeks(today)
        : const {},
  );

  /// Vorwoche und laufende Woche, soweit sie Daten haben und die Rückschau
  /// noch nicht gesehen ist.
  Future<Set<LocalDay>> _openReviewWeeks(LocalDay today) async {
    final data = await weekReview.read();
    final monday = mondayOf(today);
    return {
      for (final week in [monday.addDays(-7), monday])
        if (data.seenWeek != week &&
            computeWeekReview(data.input.forWeek(week)).hasData)
          week,
    };
  }
}
