import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/muscle_roles.dart';
import 'package:gainer_mobile/domain/models/training/muscles.dart';

MuscleSelection _selection({
  List<Muscle> primary = const [],
  List<Muscle> secondary = const [],
  int primaryLimit = maxPrimaryMuscles,
  int secondaryLimit = maxSecondaryMuscles,
}) => MuscleSelection(
  primary: primary,
  secondary: secondary,
  primaryLimit: primaryLimit,
  secondaryLimit: secondaryLimit,
);

void main() {
  test('ein Tipp schaltet keiner, primär, sekundär, keiner', () {
    var selection = _selection();
    final roles = <MuscleRole>[];
    for (var i = 0; i < 3; i++) {
      final result = selection.cycle(Muscle.chest);
      expect(result.limit, isNull);
      selection = result.selection;
      roles.add(selection.roleOf(Muscle.chest));
    }
    expect(roles, [MuscleRole.primary, MuscleRole.secondary, MuscleRole.none]);
    expect(selection.primary, isEmpty);
    expect(selection.secondary, isEmpty);
  });

  test('volles Primär setzt sekundär und meldet es', () {
    final result = _selection(
      primary: const [Muscle.chest, Muscle.triceps, Muscle.frontDelts],
    ).cycle(Muscle.biceps);

    expect(result.limit, MuscleLimitHit.primaryFull);
    expect(result.selection.primary, hasLength(3));
    expect(result.selection.secondary, [Muscle.biceps]);
  });

  test('volles Sekundär entfernt den primären Muskel und meldet es', () {
    final result = _selection(
      primary: const [Muscle.chest],
      secondary: const [Muscle.biceps],
      secondaryLimit: 1,
    ).cycle(Muscle.chest);

    expect(result.limit, MuscleLimitHit.secondaryFull);
    expect(result.selection.roleOf(Muscle.chest), MuscleRole.none);
    expect(result.selection.secondary, [Muscle.biceps]);
  });

  test('beide voll: der Muskel bleibt ohne Rolle', () {
    final result = _selection(
      primary: const [Muscle.chest],
      secondary: const [Muscle.biceps],
      primaryLimit: 1,
      secondaryLimit: 1,
    ).cycle(Muscle.calves);

    expect(result.limit, MuscleLimitHit.bothFull);
    expect(result.selection.roleOf(Muscle.calves), MuscleRole.none);
  });

  test('ändert die Ausgangslisten nicht', () {
    final primary = [Muscle.chest];
    _selection(primary: primary).cycle(Muscle.chest);
    expect(primary, [Muscle.chest]);
  });
}
