import 'package:flutter/foundation.dart';

import '../../../data/repositories/cardio/cardio_repository.dart';
import '../../../data/repositories/sync/local_sync_store.dart';
import '../../../data/repositories/training/training_log_repository.dart';
import '../../../data/repositories/training/training_preferences.dart';
import '../../../domain/models/body/body_tracking.dart';
import '../../../domain/models/cardio/cardio_session.dart';
import '../../../domain/models/german_number_format.dart';
import '../../../domain/models/health/daily_recovery.dart';
import '../../../domain/models/training/exercise_catalog_model.dart';
import '../../../domain/models/training/training_heatmap.dart';
import '../../../domain/models/training/training_plan_model.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../../domain/models/training/training_statistics.dart';
import '../../../domain/models/training/training_trends.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../../domain/models/training/workout_model.dart';

const _includeWarmupsKey = 'trainingStatistics:includeWarmups';

/// Schalter „Aufwärmsätze einbeziehen“. Gerätelokal, kontogebunden, Standard aus.
Future<bool> readIncludeWarmupSets(LocalSyncStore store) async {
  final raw = await store.readSyncMetadata(_includeWarmupsKey);
  return raw is bool && raw;
}

/// Gewichtseinheit des Kontos aus den gemeinsamen Trainingseinstellungen. Sind
/// sie nicht lesbar, gilt kg, damit die Statistik trotzdem angezeigt wird.
Future<WeightUnit> readStatisticsWeightUnit(
  TrainingPreferences preferences,
) async {
  try {
    return (await preferences.read()).weightUnit;
  } catch (_) {
    return WeightUnit.kg;
  }
}

/// Gewicht in der Kontoeinheit auf eine Nachkommastelle gerundet, mit Komma,
/// Tausenderpunkt und ohne überflüssige Null, z. B. „82,5 kg“ oder
/// „1.102,3 lbs“; ohne Wert „–“.
String formatStatisticsWeight(double? kg, WeightUnit unit) {
  if (kg == null) return '–';
  return '${formatGermanNumber(unit.fromKg(kg))} ${unit.label}';
}

Future<void> writeIncludeWarmupSets(LocalSyncStore store, bool value) =>
    store.writeSyncMetadata(_includeWarmupsKey, value);

/// Eingaben aller Kennzahlen: beendete, nicht gelöschte Trainings in
/// chronologischer Reihenfolge sowie Check-ins und Katalog für die Gewichte
/// und die Körperziele und Pläne (auch archivierte) für die Trainingsanalyse.
typedef StatisticsInputs = ({
  List<Workout> workouts,
  List<DailyCheckIn> checkIns,
  List<CatalogExercise> catalog,
  List<BodyGoal> bodyGoals,
  List<DailyRecoveryDay> recoveryDays,
  List<TrainingPlanModel> plans,
});

Future<StatisticsInputs> loadStatisticsInputs(
  TrainingLogRepository repository,
) async {
  final workouts =
      [
        for (final workout in await repository.readDiary())
          if (isCountedWorkout(workout)) workout,
      ]..sort((a, b) {
        final byStart = a.startedAtUtc.compareTo(b.startedAtUtc);
        return byStart == 0 ? a.workoutId.compareTo(b.workoutId) : byStart;
      });
  return (
    workouts: workouts,
    checkIns: await repository.readCheckIns(),
    catalog: await repository.readExercises(includeArchived: true),
    bodyGoals: await repository.readBodyGoals(),
    recoveryDays: await repository.readRecoveryDays(),
    plans: await repository.readPlans(includeArchived: true),
  );
}

/// Eine trainierte Übung mit ihrem aktuellen Rekord für die Statistikliste.
class TrainedExerciseSummary {
  const TrainedExerciseSummary({
    required this.exerciseId,
    required this.name,
    required this.lastTrainedAtUtc,
    required this.estimatedOneRepMaxKg,
    required this.maxWeightKg,
    this.timed,
  });

  final String exerciseId;

  /// Name aus dem jüngsten Training, damit die Liste auch ohne Katalog stimmt.
  final String name;
  final DateTime lastTrainedAtUtc;
  final double? estimatedOneRepMaxKg;
  final double? maxWeightKg;

  /// Rekorde auf Zeit oder Strecke, wenn das jüngste Training der Übung nur
  /// solche Sätze hat; sonst null.
  final TimedRecordValues? timed;
}

/// Höchstes Gewicht, weiteste Strecke und längste Zeit einer Übung.
typedef TimedRecordValues = ({
  double? loadKg,
  int? distanceMeters,
  int? durationSeconds,
});

TimedRecordValues? _timedRecords(
  ExerciseWorkoutTotals last,
  ExerciseRecords? records,
) {
  if (last.sets.isNotEmpty || last.timedSets.isEmpty) return null;
  double? best(RecordKind kind) => records?.eventsOf(kind).lastOrNull?.value;
  return (
    loadKg: best(RecordKind.maxLoad),
    distanceMeters: best(RecordKind.maxDistance)?.round(),
    durationSeconds: best(RecordKind.maxDuration)?.round(),
  );
}

/// Nur Übungen mit mindestens einem gezählten Satz. Die Reihenfolge ist
/// „zuletzt trainiert“ zuerst, bei Gleichstand alphabetisch.
List<TrainedExerciseSummary> summarizeTrainedExercises(
  StatisticsInputs inputs, {
  required bool includeWarmups,
}) {
  final totals = exerciseTotalsPerWorkout(
    inputs.workouts,
    checkIns: inputs.checkIns,
    catalog: inputs.catalog,
    includeWarmups: includeWarmups,
  );
  final records = exerciseRecords(
    inputs.workouts,
    checkIns: inputs.checkIns,
    catalog: inputs.catalog,
    includeWarmups: includeWarmups,
  );
  final summaries = [
    for (final entry in totals.entries)
      TrainedExerciseSummary(
        exerciseId: entry.key,
        name: entry.value.last.exerciseName,
        lastTrainedAtUtc: entry.value.last.startedAtUtc,
        estimatedOneRepMaxKg:
            records[entry.key]?.estimatedOneRepMax.lastOrNull?.value,
        maxWeightKg: records[entry.key]?.maxWeight.lastOrNull?.value,
        timed: _timedRecords(entry.value.last, records[entry.key]),
      ),
  ];
  summaries.sort((a, b) {
    final byDate = b.lastTrainedAtUtc.compareTo(a.lastTrainedAtUtc);
    return byDate != 0 ? byDate : a.name.compareTo(b.name);
  });
  return summaries;
}

/// Heatmap der letzten 12 Monate aus gezählten Trainings und nicht gelöschten
/// Cardio-Einheiten. [CardioRepository.readSessions] liefert schon keine
/// gelöschten; der Filter schützt andere Aufrufer.
TrainingHeatmap trainingHeatmapOf(
  List<Workout> countedWorkouts,
  List<CardioSession> cardioSessions, {
  required LocalDay today,
}) {
  return buildTrainingHeatmap([
    for (final workout in countedWorkouts)
      if (workout.endedAtUtc case final ended?)
        (
          startedAtUtc: workout.startedAtUtc,
          endedAtUtc: ended,
          paused: Duration.zero,
        ),
    for (final session in cardioSessions)
      if (session.deletedAtUtc == null)
        (
          startedAtUtc: session.startedAtUtc,
          endedAtUtc: session.endedAtUtc,
          paused: session.pausedDuration,
        ),
  ], today: today);
}

/// Liste der trainierten Übungen mit Suche und Aufwärmsatz-Schalter sowie
/// die Heatmap der Trainingstage.
class TrainingStatisticsViewModel extends ChangeNotifier {
  TrainingStatisticsViewModel({required this.repository, this.cardio}) {
    repository.preferences.weightUnit.addListener(_onWeightUnitChanged);
  }

  final TrainingLogRepository repository;

  /// Cardio-Einheiten für die Heatmap; ohne Wert zählt nur Krafttraining.
  final CardioRepository? cardio;

  List<TrainedExerciseSummary> exercises = const [];

  /// Null, solange nicht geladen oder wenn die Einheiten nicht lesbar sind.
  TrainingHeatmap? heatmap;

  /// Verlaufskacheln für [trendPeriod]; null, solange nicht geladen.
  TrainingTrends? trends;
  TrendPeriod trendPeriod = TrendPeriod.threeMonths;
  List<WorkoutTrendEntry> _trendEntries = const [];
  List<DailyCheckIn> _checkIns = const [];

  /// Ohne Training und Check-in entfällt der Bereich „Verlauf“.
  bool get hasTrendData => _trendEntries.isNotEmpty || _checkIns.isNotEmpty;
  bool includeWarmups = false;

  /// Gewichtseinheit des Kontos für die Anzeige.
  WeightUnit weightUnit = WeightUnit.kg;
  bool isLoading = false;
  bool hasLoaded = false;
  String? errorMessage;
  String _query = '';
  bool _disposed = false;

  String get query => _query;

  /// Trainierte Übungen, deren Name die Suche enthält.
  List<TrainedExerciseSummary> get visibleExercises {
    final needle = _query.trim().toLowerCase();
    if (needle.isEmpty) return exercises;
    return [
      for (final exercise in exercises)
        if (exercise.name.toLowerCase().contains(needle)) exercise,
    ];
  }

  void setQuery(String value) {
    _query = value;
    _notify();
  }

  /// Lädt Übungen und Heatmap.
  Future<void> load() => _load(withHeatmap: true);

  Future<void> _load({required bool withHeatmap}) async {
    if (_disposed) return;
    isLoading = true;
    errorMessage = null;
    _notify();
    weightUnit = await readStatisticsWeightUnit(repository.preferences);
    if (_disposed) return;
    try {
      includeWarmups = await readIncludeWarmupSets(repository.store);
      final inputs = await loadStatisticsInputs(repository);
      if (_disposed) return;
      exercises = summarizeTrainedExercises(
        inputs,
        includeWarmups: includeWarmups,
      );
      _checkIns = inputs.checkIns;
      _trendEntries = workoutTrendEntries(
        inputs.workouts,
        checkIns: inputs.checkIns,
        catalog: inputs.catalog,
        includeWarmups: includeWarmups,
      );
      _computeTrends();
      if (withHeatmap) {
        final sessions = await _readCardioSessions();
        if (_disposed) return;
        // Ohne lesbare Cardio-Einheiten wäre die Heatmap unvollständig.
        heatmap = sessions == null
            ? null
            : trainingHeatmapOf(
                inputs.workouts,
                sessions,
                today: repository.schedule.today(),
              );
      }
    } catch (_) {
      if (!_disposed) {
        errorMessage = 'Die Statistik konnte nicht berechnet werden.';
      }
    } finally {
      if (!_disposed) {
        isLoading = false;
        hasLoaded = true;
        _notify();
      }
    }
  }

  /// Cardio-Einheiten für die Heatmap; ohne [cardio] keine. Sind sie nicht
  /// lesbar, wird der Fehler gemeldet und das Ergebnis ist `null`.
  Future<List<CardioSession>?> _readCardioSessions() async {
    final cardio = this.cardio;
    if (cardio == null) return const [];
    try {
      return await cardio.readSessions();
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'Trainingsstatistik',
          context: ErrorDescription(
            'beim Lesen der Cardio-Einheiten für die Heatmap',
          ),
        ),
      );
      return null;
    }
  }

  /// Wechselt den Zeitraum der Verlaufskacheln; die Daten bleiben geladen.
  void selectTrendPeriod(TrendPeriod period) {
    if (period == trendPeriod) return;
    trendPeriod = period;
    if (trends != null) _computeTrends();
    _notify();
  }

  void _computeTrends() {
    trends = TrainingTrends.compute(
      _trendEntries,
      checkIns: _checkIns,
      period: trendPeriod,
      today: repository.schedule.today(),
    );
  }

  /// Speichert den Schalter und berechnet Übungen und Verlauf neu; Cardio und
  /// Heatmap hängen nicht von Aufwärmsätzen ab.
  Future<void> setIncludeWarmups(bool value) async {
    await writeIncludeWarmupSets(repository.store, value);
    await _load(withHeatmap: false);
  }

  void _onWeightUnitChanged() {
    final unit = repository.preferences.weightUnit.value;
    if (unit == weightUnit) return;
    weightUnit = unit;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    repository.preferences.weightUnit.removeListener(_onWeightUnitChanged);
    super.dispose();
  }
}
