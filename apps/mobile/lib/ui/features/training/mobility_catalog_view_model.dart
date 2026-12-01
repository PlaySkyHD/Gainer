import 'package:flutter/foundation.dart';

import '../../../data/repositories/training/mobility_catalog_provider.dart';
import '../../../domain/models/training/mobility_exercise.dart';
import '../../../domain/models/training/muscle_regions.dart';
import 'exercise_catalog_format.dart';

/// Hält den Katalog für Dehnen, Mobilität und Faszienrolle mit Suche und
/// Filtern nach Art und Region. Der Katalog liegt nach dem ersten Laden auch
/// offline im lokalen Cache.
class MobilityCatalogViewModel extends ChangeNotifier {
  MobilityCatalogViewModel({required this.provider});

  final MobilityCatalogProvider provider;

  /// Alle Einträge, nach Name sortiert.
  List<MobilityExercise> exercises = const [];
  bool isLoading = false;
  bool isStale = false;
  String? errorMessage;
  String query = '';

  /// Gewählte Art; null zeigt alle.
  MobilityKind? kind;

  /// Gewählte Region; null zeigt alle.
  MuscleRegion? region;
  bool _disposed = false;

  Future<void> load() async {
    if (_disposed) return;
    isLoading = true;
    errorMessage = null;
    _notify();
    try {
      // Zuerst der Cache, damit der Katalog sofort und offline erscheint.
      final cached = await provider.readCachedCatalog();
      if (_disposed) return;
      if (cached != null && exercises.isEmpty) {
        exercises = _sorted(cached);
        _notify();
      }
      final loaded = await provider.loadCatalog();
      if (_disposed) return;
      exercises = _sorted(loaded);
      isStale = provider.lastLoadWasStale;
    } catch (_) {
      if (!_disposed && exercises.isEmpty) {
        errorMessage = 'Der Katalog konnte nicht geladen werden.';
      }
    } finally {
      if (!_disposed) {
        isLoading = false;
        _notify();
      }
    }
  }

  void setQuery(String value) {
    query = value;
    _notify();
  }

  void setKind(MobilityKind? value) {
    kind = value;
    _notify();
  }

  void setRegion(MuscleRegion? value) {
    region = value;
    _notify();
  }

  /// Treffer von Suche und Filtern. Jedes Suchwort steht im deutschen oder
  /// englischen Namen, wie in der Übungsverwaltung.
  List<MobilityExercise> get visibleExercises => [
    for (final exercise in exercises)
      if ((kind == null || exercise.kind == kind) &&
          (region == null || exercise.regions.contains(region!.wireValue)) &&
          (query.trim().isEmpty ||
              matchesMobilitySearch(exercise, query.trim())))
        exercise,
  ];

  static List<MobilityExercise> _sorted(List<MobilityExercise> items) =>
      [...items]..sort((a, b) => a.name.compareTo(b.name));

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Ob [exercise] zur Suche [query] passt; gleiche Regeln wie
/// [matchesCatalogSearch] (beide Namen, Umlaute, optionales Plural-s).
bool matchesMobilitySearch(MobilityExercise exercise, String query) {
  final words = foldCatalogSearch(query)
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty);
  final names = [
    foldCatalogSearch(exercise.name),
    if (exercise.englishName case final english?) foldCatalogSearch(english),
  ];
  return words.every(
    (word) => names.any(
      (name) =>
          name.contains(word) ||
          (word.length >= 4 &&
              word.endsWith('s') &&
              name.contains(word.substring(0, word.length - 1))),
    ),
  );
}
