import '../../../domain/models/training/unit_energy.dart';
import '../../../domain/models/training/watch_metrics.dart';
import '../../../domain/models/training/workout_model.dart';
import '../sync/local_sync_store.dart';

/// Metadaten-Schlüssel des Zwischenstands der Uhrenergie im Krafttraining.
const workoutWatchMetricsKey = 'workout-watch-metrics';

/// Gezählte Uhrenergie eines aktiven Trainings (#831). [keepEnergy]: Das
/// Training war beendet und hatte Energie, die nicht von der Uhr stammt; die
/// Uhr misst nur den Teil nach dem Fortsetzen, beim Beenden bleibt seine
/// Energie.
typedef WorkoutWatchMetricsDraft = ({
  String workoutId,
  WatchMetrics metrics,
  bool keepEnergy,
});

/// Liest und schreibt den einen Zwischenstand der Uhrenergie des Kontos, wie
/// den Entwurf der Pulsaufzeichnung in den kontogebundenen Sync-Metadaten.
class WorkoutWatchMetricsDrafts {
  const WorkoutWatchMetricsDrafts(this.store);

  final LocalSyncStore store;

  /// Gespeicherter Zwischenstand; null ohne oder bei unlesbarem Stand.
  Future<WorkoutWatchMetricsDraft?> read() async {
    final raw = await store.readSyncMetadata(workoutWatchMetricsKey);
    if (raw is! Map<String, Object?>) return null;
    final workoutId = raw['workoutId'];
    final metrics = WatchMetrics.fromJson(raw['metrics']);
    if (workoutId is! String || metrics == null) return null;
    return (
      workoutId: workoutId,
      metrics: metrics,
      keepEnergy: raw['keepEnergy'] == true,
    );
  }

  Future<void> write(WorkoutWatchMetricsDraft draft) =>
      store.writeSyncMetadata(workoutWatchMetricsKey, {
        'workoutId': draft.workoutId,
        'metrics': draft.metrics.toJson(),
        if (draft.keepEnergy) 'keepEnergy': true,
      });

  /// Sichert den Beginn des fortgesetzten Trainings [workout] ab [resumedAt].
  Future<void> startResumed(Workout workout, DateTime resumedAt) =>
      write(resumedWatchMetricsDraft(workout, resumedAt));

  Future<void> clear() => store.deleteSyncMetadata(workoutWatchMetricsKey);
}

/// Beginn eines fortgesetzten Trainings [workout] ab [resumedAt]: Uhrenergie
/// zählt ab ihrem Wert weiter, jede andere Energie bleibt beim Beenden. Stände
/// bis [resumedAt] gelten nur als Ausgangsstand.
WorkoutWatchMetricsDraft resumedWatchMetricsDraft(
  Workout workout,
  DateTime resumedAt,
) {
  final energy = workout.energy;
  final fromWatch = energy.method == UnitEnergyMethod.watch;
  return (
    workoutId: workout.workoutId,
    metrics: WatchMetrics.start(
      resumedAt,
      energyKcal: fromWatch ? energy.energyKcal : null,
    ),
    keepEnergy: !fromWatch && energy.energyKcal != null,
  );
}
