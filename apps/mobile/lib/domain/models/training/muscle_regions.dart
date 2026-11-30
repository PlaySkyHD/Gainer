import 'muscles.dart';

/// Körperregionen für Übungsauswahl und Übungsverwaltung. Sie folgen aus den
/// Primärmuskeln einer Übung, wie `MuscleRegions` im Backend
/// (`contracts/fixtures/muscle-regions.json`).
enum MuscleRegion {
  chest('Brust', [Muscle.chest]),
  back('Rücken', [Muscle.lats, Muscle.traps, Muscle.lowerBack]),
  shoulders('Schultern', [
    Muscle.frontDelts,
    Muscle.sideDelts,
    Muscle.rearDelts,
    Muscle.rotatorCuff,
  ]),
  arms('Arme', [Muscle.biceps, Muscle.triceps, Muscle.forearms]),
  legs('Beine', [
    Muscle.glutes,
    Muscle.quads,
    Muscle.hamstrings,
    Muscle.adductors,
    Muscle.calves,
  ]),
  core('Rumpf', [Muscle.abs, Muscle.obliques]);

  const MuscleRegion(this.label, this.muscles);

  final String label;

  /// Muskeln dieser Region; jeder Muskel gehört zu genau einer Region.
  final List<Muscle> muscles;

  String get wireValue => name;

  /// Region eines Muskels.
  static MuscleRegion of(Muscle muscle) =>
      values.firstWhere((region) => region.muscles.contains(muscle));

  /// Regionen der Primärmuskeln, jede einmal, in Anzeigereihenfolge. Leer,
  /// wenn die Übung keine Primärmuskeln hat.
  static List<MuscleRegion> ofPrimary(Iterable<Muscle> primaryMuscles) {
    final regions = {for (final muscle in primaryMuscles) of(muscle)};
    return [
      for (final region in values)
        if (regions.contains(region)) region,
    ];
  }
}

/// Überschrift der Gruppe für Übungen ohne Primärmuskeln.
const withoutMuscleRegionLabel = 'Ohne Muskelzuordnung';
