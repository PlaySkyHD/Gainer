import 'dart:math' as math;

import 'muscles.dart';

/// Rolle eines Muskels in einer Übung.
enum MuscleRole { none, primary, secondary }

/// Warum ein Tipp nicht die nächste Rolle im Zyklus setzen konnte.
enum MuscleLimitHit {
  /// Primär war voll, der Muskel wurde stattdessen sekundär.
  primaryFull,

  /// Sekundär war voll, der primäre Muskel wurde stattdessen entfernt.
  secondaryFull,

  /// Beide Listen waren voll, der Muskel bleibt ohne Rolle.
  bothFull,
}

/// Primäre und sekundäre Muskeln einer Übung. Unbekannte Schlüssel einer
/// neueren App-Version belegen Plätze in den Höchstzahlen
/// [maxPrimaryMuscles] und [maxSecondaryMuscles].
///
/// Der Konstruktor normalisiert: Wiederholungen fallen weg, ein Muskel in
/// beiden Listen bleibt nur primär, und jede Liste wird auf ihre freien
/// Plätze gekürzt.
final class MuscleSelection {
  factory MuscleSelection({
    required List<Muscle> primary,
    required List<Muscle> secondary,
    int unknownPrimary = 0,
    int unknownSecondary = 0,
  }) {
    final primaryLimit = _free(maxPrimaryMuscles, unknownPrimary);
    final secondaryLimit = _free(maxSecondaryMuscles, unknownSecondary);
    final cleanPrimary = <Muscle>[];
    for (final muscle in primary) {
      if (cleanPrimary.length == primaryLimit) break;
      if (!cleanPrimary.contains(muscle)) cleanPrimary.add(muscle);
    }
    final cleanSecondary = <Muscle>[];
    for (final muscle in secondary) {
      if (cleanSecondary.length == secondaryLimit) break;
      if (!cleanPrimary.contains(muscle) && !cleanSecondary.contains(muscle)) {
        cleanSecondary.add(muscle);
      }
    }
    return MuscleSelection._(
      List.unmodifiable(cleanPrimary),
      List.unmodifiable(cleanSecondary),
      unknownPrimary,
      unknownSecondary,
    );
  }

  const MuscleSelection._(
    this.primary,
    this.secondary,
    this.unknownPrimary,
    this.unknownSecondary,
  );

  final List<Muscle> primary;
  final List<Muscle> secondary;

  /// Plätze, die unbekannte Schlüssel einer neueren App-Version belegen.
  final int unknownPrimary;
  final int unknownSecondary;

  static int _free(int maximum, int occupied) =>
      math.max(0, maximum - occupied);

  int get primaryLimit => _free(maxPrimaryMuscles, unknownPrimary);
  int get secondaryLimit => _free(maxSecondaryMuscles, unknownSecondary);

  MuscleRole roleOf(Muscle muscle) {
    if (primary.contains(muscle)) return MuscleRole.primary;
    if (secondary.contains(muscle)) return MuscleRole.secondary;
    return MuscleRole.none;
  }

  bool get _primaryFull => primary.length >= primaryLimit;
  bool get _secondaryFull => secondary.length >= secondaryLimit;

  /// Ein Tipp: keiner → primär → sekundär → keiner.
  ///
  /// - Ohne Rolle und Primär voll: sekundär, Grund [MuscleLimitHit.primaryFull].
  /// - Ohne Rolle und beide voll: bleibt ohne Rolle, [MuscleLimitHit.bothFull].
  /// - Primär und Sekundär voll: ohne Rolle, [MuscleLimitHit.secondaryFull].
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
        unknownPrimary: unknownPrimary,
        unknownSecondary: unknownSecondary,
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
