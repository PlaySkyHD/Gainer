import '../../../domain/models/training/watch_metrics.dart';
import '../sync/local_sync_store.dart';

/// Metadaten-Schlüssel des Zwischenstands der Uhrenergie im Krafttraining.
const workoutWatchMetricsKey = 'workout-watch-metrics';

/// Gezählte Uhrenergie eines aktiven Trainings (#831).
typedef WorkoutWatchMetricsDraft = ({String workoutId, WatchMetrics metrics});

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
    return (workoutId: workoutId, metrics: metrics);
  }

  Future<void> write(WorkoutWatchMetricsDraft draft) => store.writeSyncMetadata(
    workoutWatchMetricsKey,
    {'workoutId': draft.workoutId, 'metrics': draft.metrics.toJson()},
  );

  Future<void> clear() => store.deleteSyncMetadata(workoutWatchMetricsKey);
}
