import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/insights/day_hint_source.dart';
import '../../../domain/models/body/body_tracking.dart';
import '../../../domain/models/health/daily_recovery.dart';
import '../../../domain/models/training/day_hint.dart';
import '../../../domain/models/training/exercise_catalog_model.dart';
import '../../../domain/models/training/training_analysis.dart';
import '../../../domain/models/training/training_plan_model.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../../domain/models/training/training_trends.dart';
import '../../../domain/models/training/workout_model.dart';
import '../training/active_workout_controller.dart';

/// Tageshinweis der Übersicht: hält die Trainingsanalyse von heute und das
/// Ausblenden; den Rhythmus liefert der Kalender ([hintFor]).
///
/// Während eines Trainings wird nichts gerechnet. Nach dessen Ende gibt es
/// erst wieder einen Hinweis, wenn der neue Stand gelesen ist.
class DayHintViewModel extends ChangeNotifier {
  DayHintViewModel({
    required this.source,
    required this.activeWorkout,
    required this._today,
  }) : _wasRunning = activeWorkout.active != null {
    activeWorkout.addListener(_onActiveWorkout);
  }

  final DayHintSource source;
  final ActiveWorkoutController activeWorkout;
  final LocalDay Function() _today;

  /// Letzter Ladestand; null, solange nicht geladen und während eines
  /// Trainings.
  ({LocalDay today, DayHintInputs? inputs, bool suggestions, bool trained})?
  _loaded;

  LocalDay? _dismissedDay;
  _AnalysisKey? _analyzedKey;
  TrainingAnalysis? _analysis;
  int _loads = 0;
  bool _wasRunning;
  bool _disposed = false;

  bool get _running => activeWorkout.active != null;

  /// Hinweis für den heutigen Tag von [projection]; null ohne Hinweis, vor
  /// dem ersten Laden und nach dem Ausblenden.
  DayHint? hintFor(TrainingScheduleProjection projection) {
    final loaded = _loaded;
    final today = projection.today;
    if (loaded == null ||
        loaded.today != today ||
        loaded.trained ||
        _dismissedDay == today) {
      return null;
    }
    return dayHint(
      projection: projection,
      analysis: _analysisOf(loaded.inputs, projection),
      running: _running,
      suggestionsEnabled: loaded.suggestions,
    );
  }

  /// Liest die lokalen Daten neu; [hintFor] rechnet die Analyse bei geänderten
  /// Eingaben. Ein Lesefehler lässt nur den Hinweis auf ein verpasstes
  /// Training übrig.
  Future<void> load() async {
    final load = ++_loads;
    if (_running) return;
    final inputs = await _orNull(source.readInputs);
    final dismissed = await _orNull(source.readDismissedDay);
    if (_disposed || load != _loads) return;
    // Ein nicht gespeicherter Merker gilt bis zum Neustart weiter.
    _dismissedDay ??= dismissed;
    final today = _today();
    _loaded = (
      today: today,
      inputs: inputs,
      suggestions: inputs?.suggestionsEnabled ?? false,
      trained: inputs != null && _hasTrained(inputs.workouts, today),
    );
    notifyListeners();
  }

  /// Blendet alle Tageshinweise für [day] aus. Schlägt das Speichern fehl,
  /// bleiben sie bis zum Neustart ausgeblendet.
  Future<void> dismiss(LocalDay day) async {
    _dismissedDay = day;
    notifyListeners();
    await _orNull(() => source.saveDismissedDay(day));
  }

  void _onActiveWorkout() {
    final running = _running;
    if (running == _wasRunning) return;
    _wasRunning = running;
    // Der Stand von vor dem Training gilt nicht mehr, auch nicht der eines
    // noch laufenden Ladevorgangs.
    _loads++;
    _loaded = null;
    notifyListeners();
    if (!running) unawaited(load());
  }

  /// Läuft ein Training, das der Controller noch nicht kennt, oder wurde
  /// heute eines beendet?
  static bool _hasTrained(List<Workout> workouts, LocalDay today) =>
      workouts.any(
        (workout) =>
            workout.isActive || localDayOfUtc(workout.startedAtUtc) == today,
      );

  /// Analyse nach den Wiederholungszielen der heute offenen Pläne; ohne sie
  /// oder ohne Vorschläge braucht der Hinweis keine.
  TrainingAnalysis? _analysisOf(
    DayHintInputs? inputs,
    TrainingScheduleProjection projection,
  ) {
    final planIds = openPlanIdsOfToday(projection);
    if (inputs == null || !inputs.suggestionsEnabled || planIds.isEmpty) {
      return null;
    }
    final today = projection.today;
    final plans = projection.plans;
    final key = _AnalysisKey(inputs, today, plans, planIds);
    if (key == _analyzedKey) return _analysis;
    _analyzedKey = key;
    try {
      _analysis = TrainingAnalysis.compute(
        inputs.workouts,
        checkIns: inputs.checkIns,
        catalog: inputs.catalog,
        period: TrendPeriod.threeMonths,
        today: today,
        options: TrainingAnalysisOptions(
          bodyGoals: inputs.bodyGoals,
          recoveryDays: inputs.recoveryDays,
          plans: plans,
          planIds: planIds,
        ),
      );
    } catch (_) {
      _analysis = null;
    }
    return _analysis;
  }

  static Future<T?> _orNull<T>(Future<T?> Function() run) async {
    try {
      return await run();
    } on Object {
      return null;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    activeWorkout.removeListener(_onActiveWorkout);
    super.dispose();
  }
}

/// Alles, wovon die Analyse abhängt. Der lokale Tag je Training gehört dazu,
/// weil ein Zeitzonenwechsel ihn verschiebt.
@immutable
class _AnalysisKey {
  _AnalysisKey(DayHintInputs inputs, this.today, this.plans, this.planIds)
    : workouts = inputs.workouts,
      recoveryDays = inputs.recoveryDays,
      catalog = inputs.catalog,
      days = [
        for (final workout in inputs.workouts)
          localDayOfUtc(workout.startedAtUtc),
      ],
      checkIns = [
        for (final item in inputs.checkIns)
          (date: item.localDate, kg: item.weightKg, sleep: item.sleepMinutes),
      ],
      goals = [
        for (final goal in inputs.bodyGoals)
          (kind: goal.kind, from: goal.startDate, ended: goal.endedAtUtc),
      ];

  final LocalDay today;
  final List<TrainingPlanModel> plans;
  final List<String> planIds;
  final List<Workout> workouts;
  final List<DailyRecoveryDay> recoveryDays;
  final List<CatalogExercise> catalog;
  final List<LocalDay> days;
  final List<({String date, double kg, int? sleep})> checkIns;
  final List<({BodyGoalKind kind, String from, String? ended})> goals;

  @override
  bool operator ==(Object other) =>
      other is _AnalysisKey &&
      other.today == today &&
      listEquals(other.planIds, planIds) &&
      listEquals(other.plans, plans) &&
      listEquals(other.days, days) &&
      listEquals(other.checkIns, checkIns) &&
      listEquals(other.goals, goals) &&
      listEquals(other.recoveryDays, recoveryDays) &&
      listEquals(other.workouts, workouts) &&
      listEquals(other.catalog, catalog);

  @override
  int get hashCode => Object.hash(today, workouts.length, checkIns.length);
}
