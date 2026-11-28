import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/muscle_roles.dart';
import 'package:gainer_mobile/domain/models/training/muscles.dart';

const _threePrimary = [Muscle.chest, Muscle.triceps, Muscle.frontDelts];
const _sixSecondary = [
  Muscle.biceps,
  Muscle.forearms,
  Muscle.abs,
  Muscle.obliques,
  Muscle.lats,
  Muscle.traps,
];

void main() {
  test('ein Tipp schaltet keiner, primär, sekundär, keiner', () {
    var selection = MuscleSelection(primary: const [], secondary: const []);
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
    final result = MuscleSelection(
      primary: _threePrimary,
      secondary: const [],
    ).cycle(Muscle.biceps);

    expect(result.limit, MuscleLimitHit.primaryFull);
    expect(result.selection.primary, _threePrimary);
    expect(result.selection.secondary, [Muscle.biceps]);
  });

  test('volles Sekundär: primärer Muskel wird entfernt, Grund gemeldet', () {
    final result = MuscleSelection(
      primary: const [Muscle.chest],
      secondary: _sixSecondary,
    ).cycle(Muscle.chest);

    expect(result.limit, MuscleLimitHit.secondaryFull);
    expect(result.selection.roleOf(Muscle.chest), MuscleRole.none);
    expect(result.selection.secondary, _sixSecondary);
  });

  test('beide voll: der Muskel bleibt ohne Rolle', () {
    final result = MuscleSelection(
      primary: _threePrimary,
      secondary: _sixSecondary,
    ).cycle(Muscle.calves);

    expect(result.limit, MuscleLimitHit.bothFull);
    expect(result.selection.roleOf(Muscle.calves), MuscleRole.none);
  });

  test('unbekannte Schlüssel belegen Plätze, nie unter null', () {
    final selection = MuscleSelection(
      primary: const [Muscle.chest, Muscle.triceps],
      secondary: const [],
      unknownPrimary: 1,
      unknownSecondary: 9,
    );
    expect(selection.primaryLimit, 2);
    expect(selection.secondaryLimit, 0);

    final result = selection.cycle(Muscle.biceps);
    expect(result.limit, MuscleLimitHit.bothFull);
    expect(result.selection.unknownPrimary, 1);
  });

  test('normalisiert: ohne Wiederholungen, primär gewinnt, gekürzt', () {
    final selection = MuscleSelection(
      primary: const [
        Muscle.chest,
        Muscle.chest,
        Muscle.triceps,
        Muscle.frontDelts,
        Muscle.sideDelts,
      ],
      secondary: const [Muscle.chest, Muscle.biceps, Muscle.biceps],
      unknownSecondary: 5,
    );

    expect(selection.primary, _threePrimary);
    expect(selection.secondary, [Muscle.biceps]);
  });

  test('Muskel in beiden Listen: Tipp erzeugt keine Doppelung', () {
    final result = MuscleSelection(
      primary: const [Muscle.chest],
      secondary: const [Muscle.chest, Muscle.biceps],
    ).cycle(Muscle.chest);

    expect(result.selection.primary, isEmpty);
    expect(result.selection.secondary, [Muscle.biceps, Muscle.chest]);
  });

  test('ändert die Ausgangslisten nicht', () {
    final primary = [Muscle.chest];
    MuscleSelection(primary: primary, secondary: const []).cycle(Muscle.chest);
    expect(primary, [Muscle.chest]);
  });
}
