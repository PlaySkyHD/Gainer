import 'exercise_catalog_model.dart';
import 'muscle_volume.dart' show MuscleRole;
import 'muscles.dart';
import 'workout_model.dart';

/// Punkte je Hauptmuskel der Übung, der auch Hauptmuskel der Alternative ist.
const alternativePrimaryPoints = 4;

/// Punkte je Muskel, der in der einen Übung Haupt- und in der anderen
/// Hilfsmuskel ist.
const alternativeCrossPoints = 2;

/// Punkte je gemeinsamem Hilfsmuskel.
const alternativeSecondaryPoints = 1;

/// Alternativen, die eine Empfehlung „Reiz wechseln“ nennt.
const alternativesForRecommendation = 3;

/// Alternativen im Übungskontext und beim Ersetzen, wie der Standard von
/// `get_exercise_alternatives`.
const contextAlternatives = 5;

/// Haupt- und Hilfsmuskeln ohne Wiederholungen; ein Muskel in beiden Listen
/// zählt als Hauptmuskel.
class ExerciseMuscles {
  const ExerciseMuscles(this.primary, this.secondary);

  factory ExerciseMuscles.of(CatalogExercise exercise) {
    final primary = <Muscle>[];
    for (final muscle in exercise.primaryMuscles) {
      if (!primary.contains(muscle)) primary.add(muscle);
    }
    final secondary = <Muscle>[];
    for (final muscle in exercise.secondaryMuscles) {
      if (!primary.contains(muscle) && !secondary.contains(muscle)) {
        secondary.add(muscle);
      }
    }
    return ExerciseMuscles(primary, secondary);
  }

  final List<Muscle> primary;
  final List<Muscle> secondary;

  /// Erst die Haupt-, dann die Hilfsmuskeln in der Reihenfolge der Übung.
  List<(Muscle, MuscleRole)> get all => [
    for (final muscle in primary) (muscle, MuscleRole.primary),
    for (final muscle in secondary) (muscle, MuscleRole.secondary),
  ];
}

/// Katalog mit einmal abgeleiteten Muskeln je Übung; der erste Eintrag einer
/// ID gilt. Rangfolge, Gründe und Anteile einer Berechnung nutzen denselben
/// Index statt der rohen Liste.
class ExerciseCatalogIndex {
  ExerciseCatalogIndex._(this.items, this._byId, this.muscles);

  factory ExerciseCatalogIndex.of(Iterable<CatalogExercise> catalog) {
    final byId = <String, CatalogExercise>{};
    for (final exercise in catalog) {
      byId.putIfAbsent(exercise.id, () => exercise);
    }
    return ExerciseCatalogIndex._(
      List.unmodifiable(byId.values),
      byId,
      Map.unmodifiable({
        for (final entry in byId.entries)
          entry.key: ExerciseMuscles.of(entry.value),
      }),
    );
  }

  final List<CatalogExercise> items;
  final Map<String, CatalogExercise> _byId;
  final Map<String, ExerciseMuscles> muscles;

  CatalogExercise? find(String exerciseId) => _byId[exerciseId];

  /// Muskeln eines Katalogeintrags; für Übungen außerhalb des Katalogs neu
  /// abgeleitet.
  ExerciseMuscles musclesOf(CatalogExercise exercise) =>
      muscles[exercise.id] ?? ExerciseMuscles.of(exercise);
}

/// Eine gerankte Alternative. [sameEquipment] ist `null`, wenn das Gerät
/// einer der beiden Übungen fehlt. Muskellisten folgen der Reihenfolge von
/// [Muscle.values].
class ExerciseAlternative {
  const ExerciseAlternative({
    required this.exerciseId,
    required this.name,
    required this.exerciseType,
    required this.equipment,
    required this.sameEquipment,
    required this.isCustom,
    required this.score,
    required this.sharedPrimaryMuscles,
    required this.sharedOtherMuscles,
    required this.otherPrimaryMuscles,
  });

  final String exerciseId;
  final String name;
  final ExerciseKind exerciseType;
  final String? equipment;
  final bool? sameEquipment;
  final bool isCustom;
  final int score;

  /// Hauptmuskeln beider Übungen.
  final List<Muscle> sharedPrimaryMuscles;

  /// Weitere gemeinsame Muskeln (Haupt- und Hilfsmuskel gekreuzt oder beide
  /// Hilfsmuskel).
  final List<Muscle> sharedOtherMuscles;

  /// Hauptmuskeln der Alternative, die die Übung gar nicht trainiert.
  final List<Muscle> otherPrimaryMuscles;
}

/// Rangfolge von Übungen nach Muskelüberschneidung. Die Regeln stehen in
/// `contracts/fixtures/exercise-alternatives.json`; der Server rechnet gleich
/// (`get_exercise_alternatives`).
///
/// Kandidaten brauchen mindestens einen Hauptmuskel der Übung als eigenen
/// Hauptmuskel; die Übung selbst und archivierte Übungen fallen weg.
/// Reihenfolge: Punkte absteigend, weniger fremde Hauptmuskeln, eigene
/// Übungen vor Katalogübungen, Name (ordinal), ID.
List<ExerciseAlternative> rankExerciseAlternatives(
  CatalogExercise target,
  ExerciseCatalogIndex catalog, {
  required int limit,
}) {
  final muscles = catalog.musclesOf(target);
  final ranked = [
    for (final candidate in catalog.items)
      if (candidate.id != target.id && !candidate.isArchived)
        ?_score(target, muscles, candidate, catalog.muscles[candidate.id]!),
  ]..sort(_compare);
  return ranked.take(limit).toList(growable: false);
}

int _compare(ExerciseAlternative a, ExerciseAlternative b) {
  final byScore = b.score.compareTo(a.score);
  if (byScore != 0) return byScore;
  final byOther = a.otherPrimaryMuscles.length.compareTo(
    b.otherPrimaryMuscles.length,
  );
  if (byOther != 0) return byOther;
  // Eigene Übungen vor Katalogübungen, sonst verdrängt der große Katalog sie.
  if (a.isCustom != b.isCustom) return a.isCustom ? -1 : 1;
  final byName = a.name.compareTo(b.name);
  return byName != 0 ? byName : a.exerciseId.compareTo(b.exerciseId);
}

ExerciseAlternative? _score(
  CatalogExercise target,
  ExerciseMuscles muscles,
  CatalogExercise candidate,
  ExerciseMuscles other,
) {
  final sharedPrimary = _inOrder(muscles.primary.where(other.primary.contains));
  if (sharedPrimary.isEmpty) return null;
  final cross = _inOrder([
    ...muscles.primary.where(other.secondary.contains),
    ...muscles.secondary.where(other.primary.contains),
  ]);
  final secondary = _inOrder(muscles.secondary.where(other.secondary.contains));
  final targetMuscles = {...muscles.primary, ...muscles.secondary};
  final otherPrimary = _inOrder(
    other.primary.where((muscle) => !targetMuscles.contains(muscle)),
  );
  return ExerciseAlternative(
    exerciseId: candidate.id,
    name: candidate.name,
    exerciseType: candidate.exerciseType,
    equipment: candidate.equipment,
    sameEquipment: _sameEquipment(target.equipment, candidate.equipment),
    isCustom: !candidate.isBase,
    score:
        sharedPrimary.length * alternativePrimaryPoints +
        cross.length * alternativeCrossPoints +
        secondary.length * alternativeSecondaryPoints,
    sharedPrimaryMuscles: sharedPrimary,
    sharedOtherMuscles: _inOrder([...cross, ...secondary]),
    otherPrimaryMuscles: otherPrimary,
  );
}

/// Gleich nach Trimmen, ohne Groß- und Kleinschreibung; `null`, wenn eines
/// fehlt.
bool? _sameEquipment(String? left, String? right) {
  final a = left?.trim() ?? '';
  final b = right?.trim() ?? '';
  if (a.isEmpty || b.isEmpty) return null;
  return a.toLowerCase() == b.toLowerCase();
}

List<Muscle> _inOrder(Iterable<Muscle> muscles) {
  final set = muscles.toSet();
  return [
    for (final muscle in Muscle.values)
      if (set.contains(muscle)) muscle,
  ];
}
