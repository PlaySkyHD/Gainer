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

/// Ob [exercise] zur Suche [query] passt: Jedes Wort steht im deutschen oder
/// englischen Namen (Groß-/Kleinschreibung und Umlautschreibweise egal). Ein
/// Wort ab vier Buchstaben mit „s“ am Ende passt auch ohne, damit „Squats“
/// „Squat“ findet. Der Server sucht gleich (`ExerciseSearchTerms`).
bool matchesCatalogSearch(CatalogExercise exercise, String query) {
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

String catalogKindLabel(ExerciseKind kind) => switch (kind) {
  ExerciseKind.strength => 'Kraft',
  ExerciseKind.bodyweightLoaded => 'Körpergewicht mit Zusatzlast',
  ExerciseKind.bodyweightOnly => 'Reines Körpergewicht',
  ExerciseKind.assisted => 'Assistiert',
  ExerciseKind.duration => 'Auf Zeit',
  ExerciseKind.durationLoaded => 'Auf Zeit mit Gewicht',
  ExerciseKind.carry => 'Tragen (Strecke oder Zeit)',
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

  /// Ob eine Übung mit den Hauptmuskel-[regions] in dieser Gruppe steht:
  /// in jeder Region ihrer Hauptmuskeln, ohne Hauptmuskel in „Ohne
  /// Muskelzuordnung“.
  bool _containsRegions(List<MuscleRegion> regions) {
    final target = region;
    return target == null ? regions.isEmpty : regions.contains(target);
  }

  @override
  bool operator ==(Object other) =>
      other is ExerciseRegionGroup && other.region == region;

  @override
  int get hashCode => region.hashCode;
}

/// Regionen je Übung, einmal beim Laden berechnet statt bei jedem Build je
/// Gruppe und Übung. Übungen außerhalb des Index werden direkt berechnet.
class ExerciseRegionIndex {
  ExerciseRegionIndex(Iterable<CatalogExercise> exercises)
    : _regions = Map.identity()
        ..addEntries([
          for (final exercise in exercises)
            MapEntry(exercise, MuscleRegion.ofPrimary(exercise.primaryMuscles)),
        ]);

  final Map<CatalogExercise, List<MuscleRegion>> _regions;

  /// Ob [exercise] in [group] steht; eine Übung steht in jeder Region ihrer
  /// Hauptmuskeln.
  bool contains(ExerciseRegionGroup group, CatalogExercise exercise) =>
      group._containsRegions(
        _regions[exercise] ?? MuscleRegion.ofPrimary(exercise.primaryMuscles),
      );

  /// Die sechs Regionen in Anzeigereihenfolge, dazu „Ohne Muskelzuordnung“
  /// nur, wenn [exercises] eine Übung ohne Hauptmuskel enthält.
  List<ExerciseRegionGroup> groups(Iterable<CatalogExercise> exercises) {
    const without = ExerciseRegionGroup(null);
    return [
      for (final region in MuscleRegion.values) ExerciseRegionGroup(region),
      if (exercises.any((exercise) => contains(without, exercise))) without,
    ];
  }
}
