import '../../../domain/models/training/workout_heart_rate_draft.dart';
import '../sync/local_sync_store.dart';

/// Metadaten-Schlüssel des Entwurfs der Pulsaufzeichnung im Krafttraining.
const workoutHeartRateDraftKey = 'workout-heart-rate-draft';

/// Liest und schreibt den einen Entwurf der Pulsaufzeichnung des Kontos
/// (#804), wie den Cardio-Entwurf in den kontogebundenen Sync-Metadaten.
class WorkoutHeartRateDrafts {
  const WorkoutHeartRateDrafts(this.store);

  final LocalSyncStore store;

  /// Gespeicherter Entwurf; null ohne oder bei unlesbarem Entwurf.
  Future<WorkoutHeartRateDraft?> read() async {
    final raw = await store.readSyncMetadata(workoutHeartRateDraftKey);
    if (raw is! Map<String, Object?>) return null;
    try {
      return WorkoutHeartRateDraft.fromJson(raw);
    } on Object {
      return null;
    }
  }

  Future<void> write(WorkoutHeartRateDraft draft) =>
      store.writeSyncMetadata(workoutHeartRateDraftKey, draft.toJson());

  Future<void> clear() => store.deleteSyncMetadata(workoutHeartRateDraftKey);
}
