import 'package:flutter/foundation.dart';

import '../../../data/repositories/training/training_log_repository.dart';
import '../../../domain/models/training/exercise_catalog_model.dart';
import 'exercise_catalog_format.dart';

/// Hält die Übungen der Übungsverwaltung mit Suche, Regionsfilter und
/// Gruppierung nach Körperregion.
class ExerciseLibraryViewModel extends ChangeNotifier {
  ExerciseLibraryViewModel({
    required this.repository,
    this.onlyWithoutMuscles = false,
  });

  final TrainingLogRepository repository;

  /// Alle Übungen inklusive archivierter, nach Name sortiert.
  List<CatalogExercise> exercises = const [];

  bool isLoading = false;
  String? errorMessage;
  String query = '';

  /// Gewählte Region; null zeigt alle.
  ExerciseRegionGroup? region;
  bool showArchived = false;

  /// Nur eigene Übungen ohne Muskeln ([CatalogExercise.needsMuscles]).
  bool onlyWithoutMuscles;
  bool _disposed = false;
  ExerciseRegionIndex _regions = ExerciseRegionIndex(const []);

  Future<void> load() async {
    if (_disposed) return;
    isLoading = true;
    errorMessage = null;
    _notify();
    try {
      final loadedExercises = await repository.readExercises(
        includeArchived: true,
      );
      if (_disposed) return;
      exercises = loadedExercises;
      _regions = ExerciseRegionIndex(loadedExercises);
      _dropUnavailableRegion();
    } catch (_) {
      if (!_disposed) {
        errorMessage = 'Die Übungen konnten nicht geladen werden.';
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

  void setRegion(ExerciseRegionGroup? value) {
    region = value;
    _notify();
  }

  void setShowArchived(bool value) {
    showArchived = value;
    _dropUnavailableRegion();
    _notify();
  }

  void setOnlyWithoutMuscles(bool value) {
    onlyWithoutMuscles = value;
    _dropUnavailableRegion();
    _notify();
  }

  /// Übungen nach Archiv- und Muskel-Schalter, vor Suche und Region.
  List<CatalogExercise> get _switchedExercises => [
    for (final exercise in exercises)
      if ((showArchived || !exercise.isArchived) &&
          (!onlyWithoutMuscles || exercise.needsMuscles))
        exercise,
  ];

  /// Regionen für den Filter; „Ohne Muskelzuordnung“ nur, wenn es solche
  /// Übungen gibt.
  List<ExerciseRegionGroup> get regionGroups =>
      _regions.groups(_switchedExercises);

  /// Setzt eine gewählte Region zurück, die der Filter nicht mehr anbietet.
  void _dropUnavailableRegion() {
    final selected = region;
    if (selected != null && !regionGroups.contains(selected)) region = null;
  }

  bool get isSearching => query.trim().isNotEmpty;

  /// Übungen nach Suche, Region, Archiv- und Muskel-Schalter gefiltert, jede
  /// einmal. Die Suche läuft über alle Regionen, wenn keine gewählt ist.
  List<CatalogExercise> get visibleExercises {
    final needle = foldCatalogSearch(query.trim());
    final selected = region;
    return [
      for (final exercise in _switchedExercises)
        if ((selected == null || _regions.contains(selected, exercise)) &&
            (needle.isEmpty ||
                foldCatalogSearch(exercise.name).contains(needle)))
          exercise,
    ];
  }

  /// [visibleExercises] nach Region gruppiert, ohne leere Gruppen. Eine
  /// Übung mit Hauptmuskeln in mehreren Regionen steht in jeder davon.
  List<(ExerciseRegionGroup, List<CatalogExercise>)> get visibleGroups {
    final visible = visibleExercises;
    final selected = region;
    return [
      for (final group in selected == null ? regionGroups : [selected])
        if ([
              for (final exercise in visible)
                if (_regions.contains(group, exercise)) exercise,
            ]
            case final items when items.isNotEmpty)
          (group, items),
    ];
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }
}
