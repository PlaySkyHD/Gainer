import '../training/training_schedule.dart';
import '../training/workout_model.dart';
import 'share_link.dart';

/// Ob das Teilen-Sheet den Schalter „Puls“ zeigt (#843): beim Training, wenn
/// dieses beendete Training eine Pulsreihe mit Signal hat, beim Tag, wenn
/// eines der an diesem lokalen Tag begonnenen und beendeten Trainings eine
/// hat. Laufende Trainings teilt der Server nicht; Woche und Monat zeigen
/// keinen Puls.
Future<bool> shareLinkHeartRateAvailable(
  ShareLinkTarget target, {
  required Future<Workout?> Function(String workoutId) readWorkout,
  required Future<List<Workout>> Function(LocalDay day) readWorkoutsStartedOn,
}) async {
  switch (target.kind) {
    case ShareLinkKind.workout:
      final workoutId = target.workoutId;
      if (workoutId == null) return false;
      final workout = await readWorkout(workoutId);
      return workout != null && _measured(workout);
    case ShareLinkKind.day:
      final date = target.localDate;
      if (date == null) return false;
      final workouts = await readWorkoutsStartedOn(LocalDay.parse(date));
      return workouts.any(_measured);
    case ShareLinkKind.week || ShareLinkKind.month:
      return false;
  }
}

bool _measured(Workout workout) =>
    workout.endedAtUtc != null &&
    workout.deletedAtUtc == null &&
    (workout.heartRate?.hasSignal ?? false);
