import '../../../domain/models/training/exercise_catalog_model.dart';
import '../../../domain/models/training/muscle_regions.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../../domain/models/training/workout_validation.dart';

/// Suchnormalisierung: Groß-/Kleinschreibung und Umlaut-Schreibweise sind gleich.
String foldCatalogSearch(String value) => value
    .toLowerCase()
    .replaceAll('ä', 'ae')
    .replaceAll('ö', 'oe')
    .replaceAll('ü', 'ue')
    .replaceAll('ß', 'ss');

String catalogKindLabel(ExerciseKind kind) => switch (kind) {
  ExerciseKind.strength => 'Kraft',
  ExerciseKind.bodyweightLoaded => 'Körpergewicht mit Zusatzlast',
  ExerciseKind.bodyweightOnly => 'Reines Körpergewicht',
  ExerciseKind.assisted => 'Assistiert',
};

/// Anzeige eines Körpergewichtsfaktors (0–1) als Prozent, z. B. 0,64 → „64“.
String formatBodyweightPercent(double factor) {
  final percent = double.parse((factor * 100).toStringAsFixed(2));
  return _formatDecimal(percent);
}

/// Anzeige eines Zusatzgewichtsfaktors, z. B. 1,5 → „1,5“.
String formatWeightFactor(double factor) => _formatDecimal(factor);

String _formatDecimal(double value) {
  if (value == value.roundToDouble()) return value.round().toString();
  return value.toString().replaceAll('.', ',');
}

/// Nutzertext zu einem Fehler aus dem Repository. Unbekannte Fehler erhalten [fallback].
String catalogErrorMessage(Object error, String fallback) => switch (error) {
  StateError(:final message) => message,
  WorkoutValidationException(:final fields) when fields.isNotEmpty =>
    fields.values.first,
  _ => fallback,
};

/// Gruppe in Übungsauswahl und Übungsverwaltung: eine Körperregion oder, ohne
/// [region], „Ohne Muskelzuordnung“ für Übungen ohne bekannten Hauptmuskel.
class ExerciseRegionGroup {
  const ExerciseRegionGroup(this.region);

  final MuscleRegion? region;

  String get label => region?.label ?? withoutMuscleRegionLabel;

  /// Stabiler Schlüssel für Widget-Keys, z. B. `arms` oder `none`.
  String get key => region?.wireValue ?? 'none';

  /// Eine Übung steht in jeder Region ihrer Hauptmuskeln.
  bool contains(CatalogExercise exercise) {
    final regions = MuscleRegion.ofPrimary(exercise.primaryMuscles);
    final target = region;
    return target == null ? regions.isEmpty : regions.contains(target);
  }

  @override
  bool operator ==(Object other) =>
      other is ExerciseRegionGroup && other.region == region;

  @override
  int get hashCode => region.hashCode;
}

/// Die sechs Regionen in Anzeigereihenfolge, dazu „Ohne Muskelzuordnung“ nur,
/// wenn [exercises] eine Übung ohne Hauptmuskel enthält.
List<ExerciseRegionGroup> exerciseRegionGroups(
  Iterable<CatalogExercise> exercises,
) {
  const without = ExerciseRegionGroup(null);
  return [
    for (final region in MuscleRegion.values) ExerciseRegionGroup(region),
    if (exercises.any(without.contains)) without,
  ];
}
