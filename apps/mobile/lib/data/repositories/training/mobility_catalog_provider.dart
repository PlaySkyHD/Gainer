import '../../../domain/models/training/mobility_exercise.dart';
import '../../services/api/api_client.dart';
import '../sync/local_sync_store.dart';

/// Katalog für Dehnen, Mobilität und Faszienrolle. Er ist statisch und gilt für
/// alle Konten; die App lädt ihn vollständig und hält ihn lokal.
abstract interface class MobilityCatalogProvider {
  /// True, wenn der letzte Abruf nicht frisch war und ein Cache-Stand dient.
  bool get lastLoadWasStale;

  /// Zuletzt geladener oder gespeicherter Katalog; null, wenn es noch keinen
  /// gibt. Fragt nie das Netz an.
  Future<List<MobilityExercise>?> readCachedCatalog();

  /// Lädt den Katalog vom Server; ohne Netz dient der Cache-Stand.
  Future<List<MobilityExercise>> loadCatalog();
}

class ApiMobilityCatalogProvider implements MobilityCatalogProvider {
  ApiMobilityCatalogProvider(this.api, {this.store});

  static const _cacheKey = 'local-cache:mobility-catalog:v1';
  final ApiClient api;
  final LocalSyncStore? store;

  @override
  bool lastLoadWasStale = false;
  List<MobilityExercise>? _lastLoaded;

  @override
  Future<List<MobilityExercise>?> readCachedCatalog() async =>
      _lastLoaded ?? await _readCache();

  @override
  Future<List<MobilityExercise>> loadCatalog() async {
    try {
      final items = await api.getMobilityExercises();
      lastLoadWasStale = false;
      _lastLoaded = items;
      final accountStore = store;
      if (accountStore != null) {
        try {
          await accountStore.writeSyncMetadata(_cacheKey, {
            'schemaVersion': 1,
            'exercises': [for (final item in items) item.toJson()],
          });
        } on Object {
          // Der frische Katalog bleibt nutzbar, wenn das Cachen scheitert.
        }
      }
      return items;
    } on Object {
      final cached = await _readCache();
      if (cached == null) rethrow;
      lastLoadWasStale = true;
      _lastLoaded = cached;
      return cached;
    }
  }

  Future<List<MobilityExercise>?> _readCache() async {
    final accountStore = store;
    if (accountStore == null) return null;
    final raw = await accountStore.readSyncMetadata(_cacheKey);
    if (raw is! Map<String, dynamic> ||
        raw['schemaVersion'] != 1 ||
        raw['exercises'] is! List) {
      return null;
    }
    try {
      return [
        for (final item in raw['exercises'] as List)
          MobilityExercise.fromJson(Map<String, dynamic>.from(item as Map)),
      ];
    } on Object {
      return null;
    }
  }
}
