import '../../../domain/models/training/workout_model.dart';
import '../../repositories/training/training_log_repository.dart';

/// Tagebuch ohne das aktive Training für die Vorwerte auf Uhr und
/// Live-Aktivität. Gelesen wird es einmal je Training und Übungs-IDs: Führt der
/// Nutzer Übungen zusammen, zählen auch frühere Trainings zur Zielübung (#1208).
class WorkoutHistoryCache {
  WorkoutHistoryCache(this._training);

  final TrainingLogRepository _training;
  String? _key;
  List<Workout> _workouts = const [];

  /// Zuletzt gelesener Verlauf; leer vor dem ersten [load].
  List<Workout> get workouts => _workouts;

  /// Liest den Verlauf zu [workout], falls er noch fehlt. Ein Lesefehler gilt
  /// als leer.
  Future<void> load(Workout workout) async {
    final key = [
      workout.workoutId,
      for (final block in workout.exercises) block.sourceExerciseId,
    ].join('\n');
    if (_key == key) return;
    List<Workout> workouts;
    try {
      workouts = [
        for (final candidate in await _training.readDiary())
          if (candidate.workoutId != workout.workoutId) candidate,
      ];
    } on Object {
      workouts = const [];
    }
    _workouts = workouts;
    _key = key;
  }
}
