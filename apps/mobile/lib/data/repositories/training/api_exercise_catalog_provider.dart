import '../../../domain/models/training/exercise_catalog_model.dart';
import '../../../domain/models/training/muscles.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../models/api/api_models.dart';
import '../../services/api/api_client.dart';
import '../sync/local_sync_store.dart';
import '../sync/sync_protocol.dart';

/// Unveränderlicher Basiskatalog. Eigene Übungen kommen aus dem lokalen
/// Konto-Store, nicht aus diesem Katalog.
class BaseCatalog {
  const BaseCatalog({required this.exercises});

  final List<CatalogExercise> exercises;
}

abstract interface class ExerciseCatalogProvider {
  /// True, wenn der letzte Abruf nicht frisch war und ein Cache-Stand dient.
  bool get lastLoadWasStale;

  Future<BaseCatalog> loadBaseCatalog();
}

/// Ein Katalog, der seinen zuletzt geladenen Stand ohne Netz liefern kann.
abstract interface class CachedExerciseCatalogProvider {
  /// Zuletzt geladener oder gespeicherter Basiskatalog; null, wenn es noch
  /// keinen gibt. Fragt nie das Netz an.
  Future<BaseCatalog?> readCachedBaseCatalog();
}

class ApiExerciseCatalogProvider
    implements ExerciseCatalogProvider, CachedExerciseCatalogProvider {
  ApiExerciseCatalogProvider(this.api, {this.store});

  static const _cacheKey = 'local-cache:exercise-catalog:v2';
  final ApiClient api;
  final LocalSyncStore? store;

  @override
  bool lastLoadWasStale = false;
  DateTime? lastLoadedAtUtc;
  BaseCatalog? _lastLoaded;

  @override
  Future<BaseCatalog?> readCachedBaseCatalog() async =>
      _lastLoaded ?? (await _readCache())?.$2;

  @override
  Future<BaseCatalog> loadBaseCatalog() async {
    try {
      final page = await _fetchBase();
      lastLoadWasStale = false;
      lastLoadedAtUtc = DateTime.now().toUtc();
      _lastLoaded = page;
      final accountStore = store;
      if (accountStore != null) {
        try {
          await accountStore.writeSyncMetadata(_cacheKey, {
            'schemaVersion': 2,
            'cachedAtUtc': lastLoadedAtUtc!.toIso8601String(),
            'exercises': [for (final item in page.exercises) item.toJson()],
          });
        } on Object {
          // The fresh catalog remains usable if local cache writing fails.
        }
      }
      return page;
    } on Object {
      final cached = await _readCache();
      if (cached == null) rethrow;
      lastLoadWasStale = true;
      lastLoadedAtUtc = cached.$1;
      _lastLoaded = cached.$2;
      return cached.$2;
    }
  }

  /// Liest alle Seiten und übernimmt nur Basiseinträge; eigene Übungen des
  /// Kontos liefert der Store. Ändert sich der Bestand zwischen zwei Seiten
  /// (z. B. eine eigene Übung kommt per Sync hinzu), beginnt das Lesen bis zu
  /// zweimal neu.
  Future<BaseCatalog> _fetchBase() async {
    for (var attempt = 1; ; attempt++) {
      try {
        return await _readAllPages();
      } on _CatalogChangedMidRead {
        if (attempt >= 3) {
          throw const FormatException(
            'Exercise catalog pages changed mid-read.',
          );
        }
      }
    }
  }

  Future<BaseCatalog> _readAllPages() async {
    const pageSize = 100;
    final items = <ApiExerciseCatalogItem>[];
    var offset = 0;
    int? total;
    while (true) {
      final page = await api.getExercises(
        offset: offset,
        limit: pageSize,
        protocolVersion: nativeSyncProtocolVersion,
      );
      if (page.offset != offset || (total != null && total != page.total)) {
        throw const _CatalogChangedMidRead();
      }
      total = page.total;
      items.addAll(page.items);
      offset += page.items.length;
      if (offset >= page.total) break;
      if (page.items.isEmpty) {
        throw const FormatException('Exercise catalog is incomplete.');
      }
    }
    if (items.length != total) {
      throw const FormatException('Exercise catalog is incomplete.');
    }
    return _toDomain(items);
  }

  /// Ältere Cache-Stände enthalten noch `categories` und `categoryIds`
  /// (vor Sync-Protokoll 5); beides wird ignoriert.
  Future<(DateTime, BaseCatalog)?> _readCache() async {
    final accountStore = store;
    if (accountStore == null) return null;
    final raw = await accountStore.readSyncMetadata(_cacheKey);
    if (raw is! Map<String, dynamic> ||
        raw['schemaVersion'] != 2 ||
        raw['exercises'] is! List) {
      return null;
    }
    final timestamp = raw['cachedAtUtc'];
    if (timestamp is! String) return null;
    final cachedAt = DateTime.tryParse(timestamp)?.toUtc();
    if (cachedAt == null) return null;
    try {
      final catalog = BaseCatalog(
        exercises: [
          for (final item in raw['exercises'] as List)
            CatalogExercise.fromJson(Map<String, dynamic>.from(item as Map)),
        ],
      );
      return (cachedAt, catalog);
    } on Object {
      return null;
    }
  }

  BaseCatalog _toDomain(List<ApiExerciseCatalogItem> items) {
    return BaseCatalog(
      exercises: [
        for (final item in items)
          if (!item.isCustom)
            CatalogExercise(
              id: item.id,
              name: item.name,
              exerciseType: ExerciseKind.fromWireValue(item.exerciseType),
              englishName: item.englishName,
              description: item.description,
              targetMuscle: item.targetMuscle,
              muscleGroup: item.muscleGroup,
              equipment: item.equipment,
              notes: item.notes,
              bodyweightFactor: item.bodyweightFactor,
              weightFactor: item.weightFactor,
              primaryMuscles: Muscle.listFromJson(item.primaryMuscles),
              secondaryMuscles: Muscle.listFromJson(item.secondaryMuscles),
              isBase: true,
            ),
      ],
    );
  }
}

/// Der Katalog hat sich während des seitenweisen Lesens geändert.
class _CatalogChangedMidRead implements Exception {
  const _CatalogChangedMidRead();
}
