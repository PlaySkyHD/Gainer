import '../../../domain/models/insights/week_review.dart';
import '../../../domain/models/insights/year_review.dart';
import '../../../domain/models/reminders/reminder_plan.dart';
import '../../../domain/models/reminders/reminder_preferences.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../models/local/local_mutation.dart';
import '../insights/week_review_source.dart';
import '../insights/year_review_source.dart';
import '../sync/local_sync_store.dart';
import '../training/training_log_repository.dart';

/// Einstellungen der Erinnerungen je Gerät und Konto; nicht synchronisiert.
const reminderPreferencesKey = 'reminderPreferences';

/// Metadaten-Schlüssel der geplanten Mitteilung zum Jahresrückblick: Ortszeit
/// ohne Zeitzone. Liegt sie in der Vergangenheit, gilt die Mitteilung als
/// gekommen, denn iOS meldet einer beendeten App die Zustellung nicht.
const yearReviewNoticeKey = 'yearReview:notice';

/// Neuer Merker für [ReminderRepository.saveYearReviewTime].
DateTime? nextYearReviewTime({
  required DateTime? saved,
  required DateTime? planned,
  required DateTime now,
}) {
  if (planned != null || saved == null) return planned;
  return saved.isAfter(now)
      ? null
      : DateTime(saved.year, saved.month, saved.day);
}

/// Einstellungen und Anlässe der Erinnerungen aus dem lokalen Speicher.
class ReminderRepository {
  ReminderRepository({
    required this.training,
    required this.weekReview,
    required this.yearReview,
  });

  final TrainingLogRepository training;
  final WeekReviewSource weekReview;
  final YearReviewSource yearReview;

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
    openYearReview: preferences[ReminderKind.yearReview].enabled
        ? await _openYearReview(today)
        : null,
  );

  /// Außerhalb der Wochen um Neujahr liest das nichts.
  Future<OpenYearReview?> _openYearReview(LocalDay today) async {
    final year = yearReviewReminderYear(today);
    if (year == null ||
        await yearReview.isSeen(year) ||
        await yearReview.isDismissed(year) ||
        await yearReview.readTrainingDays(year) < minYearReviewDays) {
      return null;
    }
    return OpenYearReview(year: year, plannedFor: await _readYearReviewTime());
  }

  Future<DateTime?> _readYearReviewTime() async {
    final raw = await _store.readSyncMetadata(yearReviewNoticeKey);
    return raw is String ? DateTime.tryParse(raw) : null;
  }

  /// Merkt sich, für wann die Mitteilung zum Jahresrückblick geplant ist. Ohne
  /// [planned] entfällt ein Zeitpunkt nach [now]. Von einem vergangenen bleibt
  /// der Tagesanfang: Die Ortszeit kann bei einer Reise nach Westen zurück
  /// springen, und die Mitteilung käme sonst am selben Tag noch einmal.
  Future<void> saveYearReviewTime(
    DateTime? planned, {
    required DateTime now,
  }) async {
    final saved = await _readYearReviewTime();
    final next = nextYearReviewTime(saved: saved, planned: planned, now: now);
    if (next == saved) return;
    if (next == null) {
      await _store.deleteSyncMetadata(yearReviewNoticeKey);
    } else {
      await _store.writeSyncMetadata(
        yearReviewNoticeKey,
        next.toIso8601String(),
      );
    }
  }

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
