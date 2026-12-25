import '../../../domain/models/body/body_tracking.dart';
import '../../../domain/models/health/daily_recovery.dart';
import '../../../domain/models/timer/training_rest_settings.dart';
import '../../../domain/models/training/exercise_catalog_model.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../../domain/models/training/workout_model.dart';
import '../training/training_log_repository.dart';

/// Metadaten-Schlüssel des Tages (`YYYY-MM-DD`), für den der Nutzer die
/// Tageshinweise ausgeblendet hat. Gerätelokal und kontogebunden wie
/// `weekReviewSeenWeekKey`, nicht synchronisiert.
const dayHintDismissedDayKey = 'dayHint:dismissedDay';

/// Lokale Eingaben der Trainingsanalyse für den Tageshinweis.
typedef DayHintInputs = ({
  /// Alle nicht gelöschten Trainings, auch ein laufendes.
  List<Workout> workouts,
  List<DailyCheckIn> checkIns,
  List<CatalogExercise> catalog,
  List<BodyGoal> bodyGoals,
  List<DailyRecoveryDay> recoveryDays,

  /// „Vorschläge als Vorwerte“ des Kontos.
  bool suggestionsEnabled,
});

/// Liest die Daten des Tageshinweises und merkt sich das Ausblenden.
abstract interface class DayHintSource {
  Future<DayHintInputs> readInputs();

  /// Zuletzt ausgeblendeter Tag; null ohne lesbaren Merker.
  Future<LocalDay?> readDismissedDay();

  Future<void> saveDismissedDay(LocalDay day);
}

/// Tageshinweis aus dem lokalen Speicher des Kontos, also auch offline.
class LocalDayHintSource implements DayHintSource {
  LocalDayHintSource({required this.training, this.restSettings});

  final TrainingLogRepository training;

  /// Trainingsvorgaben des Kontos; ohne Quelle gelten die Standardwerte.
  final TrainingRestSettingsSource? restSettings;

  @override
  Future<DayHintInputs> readInputs() async {
    final stored = await restSettings?.read();
    return (
      workouts: await training.readDiary(),
      checkIns: await training.readCheckIns(),
      catalog: await training.readExercisesOffline(),
      bodyGoals: await training.readBodyGoals(),
      recoveryDays: await training.readRecoveryDays(),
      suggestionsEnabled: (stored?.settings ?? TrainingRestSettings.defaults)
          .suggestionsAsPreviousValues,
    );
  }

  @override
  Future<LocalDay?> readDismissedDay() async {
    final raw = await training.store.readSyncMetadata(dayHintDismissedDayKey);
    if (raw is! String) return null;
    try {
      return LocalDay.parse(raw);
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> saveDismissedDay(LocalDay day) =>
      training.store.writeSyncMetadata(dayHintDismissedDayKey, day.toIso());
}
