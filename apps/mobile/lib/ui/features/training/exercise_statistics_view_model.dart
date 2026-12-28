import 'package:flutter/foundation.dart';

import '../../../data/repositories/training/training_log_repository.dart';
import '../../../domain/models/training/exercise_alternatives.dart';
import '../../../domain/models/training/exercise_context.dart';
import '../../../domain/models/training/training_analysis.dart';
import '../../../domain/models/training/training_plan_model.dart';
import '../../../domain/models/training/training_statistics.dart';
import '../../../domain/models/training/training_trends.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../../domain/models/training/workout_model.dart';
import 'training_statistics_view_model.dart';

/// Zeitraum des Kontexts, wie der Standard von `get_exercise_context`.
const contextPeriod = TrendPeriod.threeMonths;

enum ChartMetric {
  estimatedOneRepMax,
  maxWeight,
  volume,

  /// Kennzahlen für Sätze auf Zeit oder Strecke (#1189).
  maxLoad,
  maxDistance,
  maxDuration;

  bool get isTimed => switch (this) {
    estimatedOneRepMax || maxWeight || volume => false,
    maxLoad || maxDistance || maxDuration => true,
  };
}

enum ChartPeriod { threeMonths, oneYear, all }

class ChartPoint {
  const ChartPoint({required this.startedAtUtc, required this.value});

  final DateTime startedAtUtc;
  final double value;
}

/// Statistik einer Übung: Trainings, Rekorde und Graph. Alles aus lokalen Daten
/// mit den Funktionen aus `training_statistics.dart`.
class ExerciseStatisticsViewModel extends ChangeNotifier {
  ExerciseStatisticsViewModel({
    required this.repository,
    required this.exerciseId,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    repository.preferences.weightUnit.addListener(_onWeightUnitChanged);
  }

  final TrainingLogRepository repository;
  final String exerciseId;
  final DateTime Function() _clock;

  String? exerciseName;

  /// Trainings mit der Übung, chronologisch, älteste zuerst. Kennzahlen kommen
  /// aus der Domäne (`exerciseTotalsPerWorkout`).
  List<ExerciseWorkoutTotals> sessions = const [];
  final Map<String, String> _titles = {};
  ExerciseRecords? records;

  /// Muskeln, Pläne, Analyse und Wochenanteile der letzten 3 Monate; `null`,
  /// solange nicht geladen oder wenn die Übung nicht im Katalog steht. Der
  /// Kontext lädt erst mit [loadContext] und unabhängig von Verlauf, Graph und
  /// Rekorden; ein Fehler dort betrifft die anderen Tabs nicht.
  ExerciseContext? exerciseContext;

  /// Alternativen nach Muskelüberschneidung (wie `get_exercise_alternatives`).
  List<ExerciseAlternative> alternatives = const [];

  /// Die Übung hat im Zeitraum Einheiten, zuletzt aber auf Zeit oder Strecke:
  /// Dafür gibt es keine Empfehlung (#1189).
  bool contextIsTimed = false;
  bool isContextLoading = false;
  bool hasLoadedContext = false;
  String? contextErrorMessage;
  bool includeWarmups = false;

  /// Gewichtseinheit des Kontos für die Anzeige.
  WeightUnit weightUnit = WeightUnit.kg;
  bool isLoading = false;
  bool hasLoaded = false;
  String? errorMessage;
  ChartMetric metric = ChartMetric.estimatedOneRepMax;
  ChartPeriod period = ChartPeriod.all;
  bool _metricChosen = false;
  bool _disposed = false;

  bool get bodyweightMissing =>
      sessions.any((session) => session.bodyweightMissing);

  /// Erfasste Sätze in Wiederholungen bzw. auf Zeit oder Strecke. Nach einem
  /// Typwechsel hat eine Übung beides.
  bool get hasRepetitionSets =>
      sessions.any((session) => session.sets.isNotEmpty);
  bool get hasTimedSets =>
      sessions.any((session) => session.timedSets.isNotEmpty);

  /// Kennzahlen der gewählten Messart, zu denen es Werte gibt.
  List<ChartMetric> get metricOptions => _metricsOf(timed: metric.isTimed);

  List<ChartMetric> _metricsOf({required bool timed}) => [
    for (final option in ChartMetric.values)
      if (option.isTimed == timed && (!timed || _hasValues(option))) option,
  ];

  bool _hasValues(ChartMetric option) =>
      sessions.any((session) => _valueFor(session, option) != null);

  /// Name des Trainings für die Anzeige im Verlauf.
  String titleOf(String workoutId) => _titles[workoutId] ?? '';

  /// Chronologische Punkte der gewählten Kennzahl im gewählten Zeitraum.
  List<ChartPoint> get chartPoints {
    final cutoff = _cutoff();
    return [
      for (final session in sessions)
        if (_valueFor(session, metric) case final value?)
          if (cutoff == null ||
              !session.startedAtUtc.toLocal().isBefore(cutoff))
            ChartPoint(startedAtUtc: session.startedAtUtc, value: value),
    ];
  }

  /// Datum, zu dem ein Rekordwert erzielt wurde.
  DateTime? recordDate(String workoutId) {
    for (final session in sessions) {
      if (session.workoutId == workoutId) return session.startedAtUtc;
    }
    return null;
  }

  Future<void> load() async {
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
      _apply(inputs);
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

  Future<void> setIncludeWarmups(bool value) async {
    await writeIncludeWarmupSets(repository.store, value);
    await load();
  }

  void selectMetric(ChartMetric value) {
    metric = value;
    _metricChosen = true;
    _notify();
  }

  /// Wechselt zwischen Wiederholungen und Zeit oder Strecke.
  void selectTimedMetrics(bool timed) => selectMetric(_firstMetric(timed));

  ChartMetric _firstMetric(bool timed) =>
      _metricsOf(timed: timed).firstOrNull ?? metric;

  /// Vorauswahl nach der jüngsten Einheit: beim Halten die Zeit, beim Tragen
  /// das Gewicht. Eine eigene Wahl bleibt, solange es Werte dazu gibt. Hat die
  /// Vorauswahl keine, gilt die erste Kennzahl mit Werten.
  void _preselectMetric() {
    if (sessions.isEmpty) return;
    if (_metricChosen && _hasValues(metric)) return;
    final latest = sessions.last;
    final ChartMetric preferred;
    if (latest.sets.isNotEmpty) {
      preferred = ChartMetric.estimatedOneRepMax;
    } else if (latest.timedSets.last.values.measure == SetMeasure.duration) {
      preferred = ChartMetric.maxDuration;
    } else {
      preferred = _firstMetric(true);
    }
    metric = [
      preferred,
      ..._metricsOf(timed: preferred.isTimed),
      ..._metricsOf(timed: !preferred.isTimed),
    ].firstWhere(_hasValues, orElse: () => preferred);
  }

  void selectPeriod(ChartPeriod value) {
    period = value;
    _notify();
  }

  void _apply(StatisticsInputs inputs) {
    _titles
      ..clear()
      ..addEntries([
        for (final workout in inputs.workouts)
          MapEntry(workout.workoutId, workout.title),
      ]);
    final totals = exerciseTotalsPerWorkout(
      inputs.workouts,
      checkIns: inputs.checkIns,
      catalog: inputs.catalog,
      includeWarmups: includeWarmups,
    );
    sessions = totals[exerciseId] ?? const [];
    // Ohne Einheit bleibt der Katalogname aus dem Kontext stehen.
    if (sessions.isNotEmpty) exerciseName = sessions.last.exerciseName;
    records = exerciseRecords(
      inputs.workouts,
      checkIns: inputs.checkIns,
      catalog: inputs.catalog,
      includeWarmups: includeWarmups,
    )[exerciseId];
    _preselectMetric();
  }

  /// Lädt den Kontext beim ersten Öffnen des Tabs. Der Schalter für
  /// Aufwärmsätze ändert ihn nicht und lädt ihn deshalb nicht neu.
  Future<void> loadContext() async {
    if (_disposed || isContextLoading || hasLoadedContext) return;
    isContextLoading = true;
    contextErrorMessage = null;
    _notify();
    try {
      final (inputs, plans) = await (
        loadStatisticsInputs(repository),
        repository.readPlans(),
      ).wait;
      if (_disposed) return;
      _applyContext(inputs, plans);
    } catch (_) {
      if (!_disposed) {
        contextErrorMessage = 'Der Kontext konnte nicht berechnet werden.';
      }
    } finally {
      if (!_disposed) {
        isContextLoading = false;
        hasLoadedContext = true;
        _notify();
      }
    }
  }

  void _applyContext(StatisticsInputs inputs, List<TrainingPlanModel> plans) {
    final index = ExerciseCatalogIndex.of(inputs.catalog);
    final exercise = index.find(exerciseId);
    if (exercise == null) {
      exerciseContext = null;
      alternatives = const [];
      return;
    }
    exerciseName ??= exercise.name;
    final analysis = TrainingAnalysis.compute(
      inputs.workouts,
      checkIns: inputs.checkIns,
      catalog: inputs.catalog,
      period: contextPeriod,
      today: repository.schedule.today(),
      options: TrainingAnalysisOptions(
        index: index,
        bodyGoals: inputs.bodyGoals,
        recoveryDays: inputs.recoveryDays,
        plans: plans,
      ),
    );
    exerciseContext = ExerciseContext.compute(
      analysis,
      exercise,
      catalog: index,
      plans: plans,
    );
    contextIsTimed =
        exerciseContext?.analysis == null &&
        analysis.loads.any((load) => load.exerciseId == exerciseId);
    alternatives = rankExerciseAlternatives(
      exercise,
      index,
      limit: contextAlternatives,
    );
  }

  DateTime? _cutoff() {
    final now = _clock();
    return switch (period) {
      ChartPeriod.threeMonths => DateTime(now.year, now.month - 3, now.day),
      ChartPeriod.oneYear => DateTime(now.year - 1, now.month, now.day),
      ChartPeriod.all => null,
    };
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

double? _valueFor(ExerciseWorkoutTotals session, ChartMetric metric) =>
    switch (metric) {
      ChartMetric.estimatedOneRepMax => session.estimatedOneRepMaxKg,
      ChartMetric.maxWeight => session.maxWeightKg,
      ChartMetric.volume => session.sets.isEmpty ? null : session.volumeKg,
      ChartMetric.maxLoad => session.maxLoadKg,
      ChartMetric.maxDistance => session.maxDistanceMeters,
      ChartMetric.maxDuration => session.maxDurationSeconds,
    };
