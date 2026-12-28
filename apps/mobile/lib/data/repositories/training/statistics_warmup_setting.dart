import '../sync/local_sync_store.dart';

const _includeWarmupsKey = 'trainingStatistics:includeWarmups';

/// Schalter „Aufwärmsätze einbeziehen“. Gerätelokal, kontogebunden, Standard aus.
Future<bool> readIncludeWarmupSets(LocalSyncStore store) async {
  final raw = await store.readSyncMetadata(_includeWarmupsKey);
  return raw is bool && raw;
}

Future<void> writeIncludeWarmupSets(LocalSyncStore store, bool value) =>
    store.writeSyncMetadata(_includeWarmupsKey, value);
