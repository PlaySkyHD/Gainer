import 'exercise_alternatives.dart';
import 'exercise_catalog_model.dart';
import 'muscle_volume.dart' show MuscleRole;
import 'muscles.dart';
import 'training_analysis.dart';
import 'training_plan_model.dart';
import 'training_schedule.dart';
import 'training_statistics.dart' show roundToTwoDecimals;
import 'training_trends.dart';

/// Standardzahl der letzten Einheiten im Kontext.
const exerciseContextSessions = 5;

/// Eintrag eines aktiven Plans mit der Übung; [position] zählt ab 1.
/// Pläne haben kein Wiederholungsziel; der Bereich steht in der Empfehlung.
class ExercisePlanUse {
  const ExercisePlanUse({
    required this.planId,
    required this.planName,
    required this.position,
    required this.entryCount,
    required this.warmupSets,
    required this.workingSets,
    required this.notes,
  });

  final String planId;
  final String planName;
  final int position;
  final int entryCount;
  final int warmupSets;
  final int workingSets;
  final String? notes;
}

/// Anteil der Übung an den Wochensätzen eines ihrer Muskeln im Zeitraum
/// (Hilfsmuskeln zählen halb). [sharePercent] ist `null` ohne Sätze.
class MuscleShare {
  const MuscleShare({
    required this.muscle,
    required this.role,
    required this.exerciseSetsPerWeek,
    required this.muscleSetsPerWeek,
    required this.sharePercent,
  });

  final Muscle muscle;
  final MuscleRole role;
  final double exerciseSetsPerWeek;
  final double muscleSetsPerWeek;
  final double? sharePercent;
}

/// Kontext einer Übung aus der Trainingsanalyse. Die Regeln stehen in
/// `contracts/fixtures/exercise-context.json`; der Server rechnet gleich
/// (`get_exercise_context`).
class ExerciseContext {
  const ExerciseContext({
    required this.period,
    required this.start,
    required this.today,
    required this.exercise,
    required this.muscles,
    required this.plans,
    required this.recentSessions,
    required this.analysis,
    required this.muscleShares,
  });

  /// [catalog] enthält auch archivierte Übungen, [plans] alle Pläne.
  factory ExerciseContext.compute(
    TrainingAnalysis analysis,
    CatalogExercise exercise, {
    required List<CatalogExercise> catalog,
    required List<TrainingPlanModel> plans,
    int sessions = exerciseContextSessions,
  }) {
    ExerciseAnalysis? own;
    for (final item in analysis.exercises) {
      if (item.exerciseId == exercise.id) {
        own = item;
        break;
      }
    }
    return ExerciseContext(
      period: analysis.period,
      start: analysis.start,
      today: analysis.today,
      exercise: exercise,
      muscles: ExerciseMuscles.of(exercise),
      plans: _planUses(exercise.id, plans),
      recentSessions: own == null
          ? const []
          : own.sessions.reversed.take(sessions).toList(growable: false),
      analysis: own,
      muscleShares: _shares(analysis, exercise, catalog),
    );
  }

  final TrendPeriod period;
  final LocalDay start;
  final LocalDay today;
  final CatalogExercise exercise;
  final ExerciseMuscles muscles;
  final List<ExercisePlanUse> plans;

  /// Neueste zuerst.
  final List<AnalysisSession> recentSessions;

  /// `null` ohne Einheit im Zeitraum.
  final ExerciseAnalysis? analysis;
  final List<MuscleShare> muscleShares;
}

/// Einträge nicht archivierter Pläne nach Reihenfolge, Name und ID.
List<ExercisePlanUse> _planUses(
  String exerciseId,
  List<TrainingPlanModel> plans,
) {
  final active = [
    for (final plan in plans)
      if (!plan.isArchived) plan,
  ]..sort(_byPlanOrder);
  return [
    for (final plan in active)
      for (final (index, entry) in plan.entries.indexed)
        if (entry.exerciseId == exerciseId)
          ExercisePlanUse(
            planId: plan.planId,
            planName: plan.name,
            position: index + 1,
            entryCount: plan.entries.length,
            warmupSets: entry.warmupSets,
            workingSets: entry.workingSets,
            notes: entry.notes,
          ),
  ];
}

int _byPlanOrder(TrainingPlanModel a, TrainingPlanModel b) {
  final byOrder = a.sortOrder.compareTo(b.sortOrder);
  if (byOrder != 0) return byOrder;
  final byName = a.name.compareTo(b.name);
  return byName != 0 ? byName : a.planId.compareTo(b.planId);
}

List<MuscleShare> _shares(
  TrainingAnalysis analysis,
  CatalogExercise exercise,
  List<CatalogExercise> catalog,
) {
  final muscles = <String, ExerciseMuscles>{};
  for (final item in catalog) {
    muscles.putIfAbsent(item.id, () => ExerciseMuscles.of(item));
  }
  final own = ExerciseMuscles.of(exercise);
  muscles[exercise.id] = own;
  final sets = analysisMuscleSets(
    analysis.exercises,
    muscles,
    analysis.start,
    analysis.today,
  );
  final days = analysis.start.daysUntil(analysis.today) + 1;
  return [
    for (final (muscle, role) in own.all)
      _share(muscle, role, sets, exercise.id, days),
  ];
}

MuscleShare _share(
  Muscle muscle,
  MuscleRole role,
  Map<Muscle, Map<String, double>> sets,
  String exerciseId,
  int days,
) {
  final total = analysisMuscleTotal(sets, muscle);
  final own = sets[muscle]?[exerciseId] ?? 0;
  return MuscleShare(
    muscle: muscle,
    role: role,
    exerciseSetsPerWeek: own * 7 / days,
    muscleSetsPerWeek: total * 7 / days,
    sharePercent: total == 0 ? null : roundToTwoDecimals(own / total * 100),
  );
}
