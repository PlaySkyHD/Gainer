import 'training_analysis.dart';
import 'training_plan_model.dart';
import 'training_schedule.dart';

/// Der eine Hinweis der Karte „Heute wichtig“ in der Übersicht.
sealed class DayHint {
  const DayHint();
}

/// [exercise] braucht heute einen Deload.
final class DeloadHint extends DayHint {
  const DeloadHint(this.exercise);

  final ExerciseAnalysis exercise;
}

/// Die Schlafbremse hält heute das Gewicht der Übungen [exerciseNames].
final class ShortNightHint extends DayHint {
  const ShortNightHint({
    required this.sleepMinutes,
    required this.exerciseNames,
  });

  final int sleepMinutes;

  /// Betroffene Übungen in Planreihenfolge, mindestens eine.
  final List<String> exerciseNames;
}

/// Ruhepuls und HRV sind heute beide auffällig schlechter; die Bremse hält das
/// Gewicht der Übungen [exerciseNames].
final class RecoveryHint extends DayHint {
  const RecoveryHint({required this.brake, required this.exerciseNames});

  final RecoveryBrake brake;

  /// Betroffene Übungen in Planreihenfolge, mindestens eine.
  final List<String> exerciseNames;
}

/// [training] ist ausgefallen und lässt sich heute nachholen.
final class MissedTrainingHint extends DayHint {
  const MissedTrainingHint(this.training);

  final ScheduledTraining training;
}

/// [exercise] stagniert und braucht einen neuen Reiz.
final class StagnationHint extends DayHint {
  const StagnationHint(this.exercise);

  final ExerciseAnalysis exercise;
}

/// Wichtigster Hinweis für den heutigen Tag von [projection] oder `null`
/// (Spec „Karte Heute wichtig“): Deload, kurze Nacht, Ruhepuls und HRV
/// auffällig, nachholbares verpasstes Training, Stagnation.
///
/// Übungshinweise betreffen nur Übungen des heute offenen Plans und brauchen
/// [analysis] sowie „Vorschläge als Vorwerte“ ([suggestionsEnabled]). Bei
/// laufendem ([running]) oder heute beendetem Training und an einem Pausentag
/// gibt es keinen Hinweis.
DayHint? dayHint({
  required TrainingScheduleProjection projection,
  required TrainingAnalysis? analysis,
  required bool running,
  required bool suggestionsEnabled,
}) {
  final today = projection.today;
  if (running ||
      projection.hasFinishedOn(today) ||
      projection.breakOn(today) != null) {
    return null;
  }
  final exercises = suggestionsEnabled && analysis != null
      ? _exercisesOfToday(projection, analysis)
      : const <ExerciseAnalysis>[];
  return _deload(exercises) ??
      _braked(exercises) ??
      _missed(projection) ??
      _stagnation(exercises);
}

/// Pläne der heute offenen Trainings in Reihenfolge, mehrere etwa nach einem
/// Verschieben. Nach ihren Wiederholungszielen rechnet die Analyse für
/// [dayHint]; je Übung gilt der erste Plan mit ihr.
List<String> openPlanIdsOfToday(TrainingScheduleProjection projection) {
  final next = projection.nextInSequence();
  if (next != null) return [next];
  return [
    for (final training in projection.day(projection.today).trainings)
      if (training.isOpen) training.planId,
  ];
}

/// Ausgewertete Übungen der heute offenen Pläne in Planreihenfolge, jede
/// einmal; ohne die mit zu wenigen Daten oder ohne passenden Vorschlag.
List<ExerciseAnalysis> _exercisesOfToday(
  TrainingScheduleProjection projection,
  TrainingAnalysis analysis,
) {
  final byId = {
    for (final item in analysis.exercises)
      if (item.status != ExerciseProgressStatus.insufficientData &&
          item.suggestsForPlan)
        item.exerciseId: item,
  };
  final ids = {
    for (final planId in openPlanIdsOfToday(projection))
      for (final entry
          in projection.plan(planId)?.entries ?? const <PlanEntry>[])
        entry.exerciseId,
  };
  return [for (final id in ids) ?byId[id]];
}

DayHint? _deload(List<ExerciseAnalysis> exercises) {
  for (final item in exercises) {
    if (item.recommendation.kind == RecommendationKind.deload) {
      return DeloadHint(item);
    }
  }
  return null;
}

/// Je Tag greift höchstens eine Bremse, für alle Übungen dieselbe.
DayHint? _braked(List<ExerciseAnalysis> exercises) {
  final braked = [
    for (final item in exercises)
      if (item.recommendation.brake != null) item,
  ];
  if (braked.isEmpty) return null;
  final names = [for (final item in braked) item.name];
  return switch (braked.first.recommendation.brake!) {
    SleepBrake(:final sleepMinutes) => ShortNightHint(
      sleepMinutes: sleepMinutes,
      exerciseNames: names,
    ),
    final RecoveryBrake brake => RecoveryHint(
      brake: brake,
      exerciseNames: names,
    ),
  };
}

/// Jüngstes verpasstes Training, das `actionsFor` heute nachholen lässt.
DayHint? _missed(TrainingScheduleProjection projection) {
  for (var back = 1; back <= catchUpWindowDays; back++) {
    final day = projection.day(projection.today.addDays(-back));
    for (final training in day.trainings) {
      if (training.status == ScheduledTrainingStatus.missed &&
          projection
              .actionsFor(training)
              .contains(const ScheduleAction.catchUpToday())) {
        return MissedTrainingHint(training);
      }
    }
  }
  return null;
}

/// „Reiz wechseln“ ohne Wiederholungsbereich stammt aus Stagnation; mit
/// Bereich ist nur die nächste Stufe der Progression gemeint.
DayHint? _stagnation(List<ExerciseAnalysis> exercises) {
  for (final item in exercises) {
    final recommendation = item.recommendation;
    if (recommendation.kind == RecommendationKind.changeStimulus &&
        recommendation.range == null) {
      return StagnationHint(item);
    }
  }
  return null;
}
