import '../../../domain/models/body/body_tracking.dart';
import '../../../domain/models/cardio/cardio_analysis.dart';
import '../../../domain/models/cardio/cardio_session.dart';
import '../../../domain/models/insights/week_review.dart';
import '../../../domain/models/nutrition/day_target.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../../domain/models/training/training_statistics.dart';
import '../../../domain/models/training/workout_input.dart';
import '../body/body_repository.dart';
import '../cardio/cardio_preferences.dart';
import '../cardio/cardio_repository.dart';
import '../health/daily_activity_repository.dart';
import '../nutrition/nutrition_repository.dart';
import '../sync/local_sync_store.dart';
import '../training/training_log_repository.dart';

/// Metadaten-Schlüssel der zuletzt gesehenen Wochenrückschau: Montag der
/// Woche als `YYYY-MM-DD`. Gerätelokal und kontogebunden wie die übrigen
/// Telefon-Einstellungen, nicht synchronisiert.
const weekReviewSeenWeekKey = 'weekReview:seenWeek';

/// Alle Daten der Wochenrückschau; [input] gilt für jede Woche
/// ([WeekReviewInput.forWeek]).
final class WeekReviewData {
  const WeekReviewData({
    required this.input,
    this.weightUnit = WeightUnit.kg,
    this.cardioWeeklyTargetMinutes =
        CardioPreferenceValues.defaultWeeklyTargetMinutes,
    this.seenWeek,
  });

  final WeekReviewInput input;
  final WeightUnit weightUnit;

  /// Cardio-Wochenziel des Telefons in Minuten im Zielbereich.
  final int cardioWeeklyTargetMinutes;

  /// Montag der zuletzt gesehenen Woche auf diesem Gerät.
  final LocalDay? seenWeek;
}

/// Liest die Daten der Wochenrückschau und merkt sich die gesehene Woche.
abstract interface class WeekReviewSource {
  Future<WeekReviewData> read();

  Future<void> markSeen(LocalDay weekStart);
}

/// Wochenrückschau aus den lokalen Repositories, also auch offline. Jeder
/// Aufruf von [read] liest neu.
class LocalWeekReviewSource implements WeekReviewSource {
  LocalWeekReviewSource({
    required this.training,
    this.nutrition,
    this.body,
    this.cardio,
    this.onSeen,
    DailyActivityRepository? dailyActivity,
  }) : dailyActivity =
           dailyActivity ??
           DailyActivityRepository(
             store: training.store,
             ids: newUuidV4,
             clock: DateTime.now,
           );

  final TrainingLogRepository training;
  final NutritionRepository? nutrition;
  final BodyRepository? body;
  final CardioRepository? cardio;
  final DailyActivityRepository dailyActivity;

  /// Läuft, nachdem eine Woche als gesehen gespeichert ist.
  final void Function()? onSeen;

  LocalSyncStore get _store => training.store;

  @override
  Future<WeekReviewData> read() async {
    final projection = await _projection();
    final schedule = projection?.schedule;
    final days = await nutrition?.readDays('0001-01-01', '9999-12-31');
    final activityDays = await dailyActivity.readAll();
    return WeekReviewData(
      input: WeekReviewInput(
        weekStart: mondayOf(LocalDay.of(DateTime.now())),
        workouts: await training.readDiary(),
        catalog: await training.readExercisesOffline(),
        weeklyGoal: schedule != null && schedule.isSequence
            ? schedule.weeklyGoal
            : null,
        nutritionDays: days?.days ?? const [],
        nutritionTargets: days?.targets,
        projection: projection,
        checkIns: await training.readCheckIns(),
        bodyGoals: await _goals(),
        cardioSessions: await _cardioSessions(),
        dailySteps: [
          for (final day in activityDays)
            if (day.steps case final steps?)
              (date: day.localDate, value: steps),
        ],
        water: [
          for (final MapEntry(:key, :value)
              in (await nutrition?.water.readAll() ?? const {}).entries)
            (date: key, value: value),
        ],
        activity: ActivityHistory.from(
          activity: activityDays,
          days: days?.days ?? const [],
        ),
      ),
      weightUnit: await _weightUnit(),
      cardioWeeklyTargetMinutes: await _cardioTarget(),
      seenWeek: await _seenWeek(),
    );
  }

  @override
  Future<void> markSeen(LocalDay weekStart) async {
    await _store.writeSyncMetadata(weekReviewSeenWeekKey, weekStart.toIso());
    onSeen?.call();
  }

  /// Rhythmus für Wochenziel und Tagesart; ohne lesbaren Rhythmus null.
  Future<TrainingScheduleProjection?> _projection() async {
    try {
      return await training.readScheduleProjection();
    } on Object {
      return null;
    }
  }

  Future<List<WeekReviewGoal>> _goals() async {
    final repository = body;
    if (repository == null) return const [];
    final snapshot = await repository.read();
    return [
      if (snapshot.activeGoal case final active?) _goal(active.value),
      for (final item in snapshot.goalHistory) _goal(item.value),
    ];
  }

  static WeekReviewGoal _goal(BodyGoal goal) => (
    goal: (
      kind: goal.kind,
      startWeightKg: goal.startWeightKg,
      targetWeightKg: goal.targetWeightKg,
      startDate: goal.startDate,
      targetDate: goal.targetDate,
    ),
    endedOn: _localDayOf(goal.endedAtUtc),
  );

  /// Lokaler Tag eines UTC-Zeitstempels; null ohne lesbaren Wert.
  static String? _localDayOf(String? utc) {
    final parsed = utc == null ? null : DateTime.tryParse(utc);
    return parsed == null ? null : deviceLocalDay(parsed);
  }

  Future<List<WeekReviewCardioSession>> _cardioSessions() async => [
    for (final session
        in await cardio?.readSessions() ?? const <CardioSession>[])
      (
        startedAtUtc: session.startedAtUtc,
        endedAtUtc: session.endedAtUtc,
        paused: session.pausedDuration,
        timeInZone: CardioAnalysis.of(session).timeInZone,
        deleted: session.deletedAtUtc != null,
      ),
  ];

  Future<WeightUnit> _weightUnit() async {
    try {
      return (await training.preferences.read()).weightUnit;
    } on Object {
      return WeightUnit.kg;
    }
  }

  Future<int> _cardioTarget() async {
    final preferences = cardio?.preferences;
    if (preferences == null) {
      return CardioPreferenceValues.defaultWeeklyTargetMinutes;
    }
    try {
      return (await preferences.read()).weeklyTargetMinutes;
    } on Object {
      return CardioPreferenceValues.defaultWeeklyTargetMinutes;
    }
  }

  Future<LocalDay?> _seenWeek() async {
    final raw = await _store.readSyncMetadata(weekReviewSeenWeekKey);
    if (raw is! String) return null;
    try {
      return LocalDay.parse(raw);
    } on FormatException {
      return null;
    }
  }
}
