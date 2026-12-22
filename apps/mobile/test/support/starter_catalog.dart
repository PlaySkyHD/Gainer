import 'package:gainer_mobile/data/repositories/training/api_exercise_catalog_provider.dart';
import 'package:gainer_mobile/domain/models/training/exercise_catalog_model.dart';
import 'package:gainer_mobile/domain/models/training/starter_plans.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';

/// Katalog mit den Übungen der Startpläne. [cached]: Er liegt schon auf dem
/// Gerät; [online]: Ein Abruf gelingt. Ohne beides fehlt er.
class StarterCatalog
    implements ExerciseCatalogProvider, CachedExerciseCatalogProvider {
  StarterCatalog({
    this.cached = true,
    this.online = false,
    this.missing = const {},
  });

  bool cached;
  bool online;
  final Set<StarterExercise> missing;

  BaseCatalog get _catalog => BaseCatalog(
    exercises: [
      for (final exercise in StarterExercise.values)
        if (!missing.contains(exercise))
          CatalogExercise(
            id: exercise.id,
            name: exercise.catalogName,
            exerciseType: exercise == StarterExercise.plank
                ? ExerciseKind.bodyweightOnly
                : ExerciseKind.strength,
            isBase: true,
          ),
    ],
  );

  @override
  bool get lastLoadWasStale => !online;

  @override
  Future<BaseCatalog?> readCachedBaseCatalog() async =>
      cached ? _catalog : null;

  @override
  Future<BaseCatalog> loadBaseCatalog() async {
    if (!online) throw StateError('offline');
    cached = true;
    return _catalog;
  }
}
