import 'muscles.dart';

/// Rolle eines Muskels in einer Übung.
enum MuscleRole { none, primary, secondary }

/// Warum ein Tipp nicht die nächste Rolle im Zyklus setzen konnte.
enum MuscleLimitHit {
  /// Primär war voll, der Muskel wurde stattdessen sekundär.
  primaryFull,

  /// Sekundär war voll, der Muskel wurde stattdessen entfernt.
  secondaryFull,

  /// Beide Listen waren voll, der Muskel bleibt ohne Rolle.
  bothFull,
}

/// Haupt- und Hilfsmuskeln einer Übung mit ihren freien Plätzen.
/// [primaryLimit] und [secondaryLimit] sind schon um unbekannte Schlüssel
/// einer neueren App-Version gekürzt.
final class MuscleSelection {
  const MuscleSelection({
    required this.primary,
    required this.secondary,
    required this.primaryLimit,
    required this.secondaryLimit,
  });

  final List<Muscle> primary;
  final List<Muscle> secondary;
  final int primaryLimit;
  final int secondaryLimit;

  MuscleRole roleOf(Muscle muscle) {
    if (primary.contains(muscle)) return MuscleRole.primary;
    if (secondary.contains(muscle)) return MuscleRole.secondary;
    return MuscleRole.none;
  }

  bool get _primaryFull => primary.length >= primaryLimit;
  bool get _secondaryFull => secondary.length >= secondaryLimit;

  /// Ein Tipp: keiner → primär → sekundär → keiner. Ist die nächste Rolle
  /// voll, springt der Muskel zur übernächsten und [MuscleCycleResult.limit]
  /// nennt den Grund.
  MuscleCycleResult cycle(Muscle muscle) {
    final nextPrimary = [...primary];
    final nextSecondary = [...secondary];
    MuscleLimitHit? limit;
    switch (roleOf(muscle)) {
      case MuscleRole.none:
        if (!_primaryFull) {
          nextPrimary.add(muscle);
        } else if (!_secondaryFull) {
          nextSecondary.add(muscle);
          limit = MuscleLimitHit.primaryFull;
        } else {
          limit = MuscleLimitHit.bothFull;
        }
      case MuscleRole.primary:
        nextPrimary.remove(muscle);
        if (_secondaryFull) {
          limit = MuscleLimitHit.secondaryFull;
        } else {
          nextSecondary.add(muscle);
        }
      case MuscleRole.secondary:
        nextSecondary.remove(muscle);
    }
    return MuscleCycleResult(
      MuscleSelection(
        primary: nextPrimary,
        secondary: nextSecondary,
        primaryLimit: primaryLimit,
        secondaryLimit: secondaryLimit,
      ),
      limit,
    );
  }
}

/// Ergebnis von [MuscleSelection.cycle].
final class MuscleCycleResult {
  const MuscleCycleResult(this.selection, this.limit);

  final MuscleSelection selection;
  final MuscleLimitHit? limit;
}
