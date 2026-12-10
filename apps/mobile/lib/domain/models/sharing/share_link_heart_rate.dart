import '../cardio/cardio_session.dart';
import '../training/training_schedule.dart';
import '../training/workout_model.dart';
import 'share_link.dart';

/// Ob das Teilen-Sheet den Schalter „Puls“ zeigt (#843): beim Training, wenn
/// dieses beendete Training eine Pulsreihe mit Signal hat, beim Tag, wenn
/// eines der an diesem lokalen Tag begonnenen und beendeten Trainings eine
/// hat, bei Cardio (#844), wenn die Einheit eine Pulsreihe mit Signal oder
/// einen Ø-Puls hat. Laufende Trainings teilt der Server nicht; Woche und
/// Monat zeigen keinen Puls.
Future<bool> shareLinkHeartRateAvailable(
  ShareLinkTarget target, {
  required Future<Workout?> Function(String workoutId) readWorkout,
  required Future<List<Workout>> Function(LocalDay day) readWorkoutsStartedOn,
  Future<CardioSession?> Function(String sessionId)? readCardioSession,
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
    case ShareLinkKind.cardio:
      final sessionId = target.cardioSessionId;
      if (sessionId == null || readCardioSession == null) return false;
      final session = await readCardioSession(sessionId);
      return session != null && cardioSessionHasHeartRate(session);
    case ShareLinkKind.week || ShareLinkKind.month:
      return false;
  }
}

/// Pulsdaten wie beim Server: ein Wert über 0 in der Reihe oder ein Ø-Puls
/// ohne Reihe (#834).
bool cardioSessionHasHeartRate(CardioSession session) =>
    session.heartRateBpm.any((bpm) => bpm > 0) ||
    session.averageHeartRateBpm != null;

bool _measured(Workout workout) =>
    workout.endedAtUtc != null &&
    workout.deletedAtUtc == null &&
    (workout.heartRate?.hasSignal ?? false);
