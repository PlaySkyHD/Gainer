import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/set_outliers.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';

import '../insights/year_review_test_support.dart';

/// Prüft [checked] gegen [usual] andere Sätze mit [usualReps] × [usualKg].
SetOutlier? _check(
  LoggedSet checked, {
  int usual = 8,
  int usualReps = 10,
  double? usualKg = 40,
  ExerciseKind kind = ExerciseKind.strength,
}) {
  final found = findSetOutliers([
    workout(
      noon(0),
      blocks: [
        block('Rudern', [
          for (var i = 0; i < usual; i++) reps(usualReps, kg: usualKg),
        ], kind: kind),
      ],
    ),
    workout(
      noon(1),
      id: 'checked',
      blocks: [
        block('Rudern', [checked], kind: kind),
      ],
    ),
  ], checks: (workout) => workout.workoutId == 'checked');
  return found.firstOrNull;
}

void main() {
  test('Wiederholungen ab dem Dreifachen mit genug Abstand', () {
    expect(_check(reps(101, kg: 40))?.usualRepetitions, 10);
    expect(_check(reps(30, kg: 40)), isNotNull);
    expect(_check(reps(29, kg: 40)), isNull);
    expect(_check(reps(1, kg: 40)), isNull);
    // Dreifach, aber erst ab 10 Wiederholungen Abstand.
    expect(_check(reps(13, kg: 40), usualReps: 4), isNull);
    expect(_check(reps(14, kg: 40), usualReps: 4), isNotNull);
  });

  test('Gewicht ab dem Dreifachen oder bis zum Drittel', () {
    expect(_check(reps(10, kg: 400))?.usualWeightKg, 40);
    expect(_check(reps(10, kg: 120)), isNotNull);
    expect(_check(reps(10, kg: 119.5)), isNull);
    expect(_check(reps(10, kg: 4))?.usualWeightKg, 40);
    expect(_check(reps(10, kg: 20), usualKg: 60), isNotNull);
    expect(_check(reps(10, kg: 20.5), usualKg: 60), isNull);
    // Erst ab 5 kg Abstand.
    expect(_check(reps(10, kg: 2.4), usualKg: 7.3), isNull);
    expect(_check(reps(10, kg: 2.5), usualKg: 7.5), isNotNull);
  });

  test('Aufwärmsätze nie, Dropsätze nicht nach unten', () {
    expect(_check(reps(101, kg: 400, type: SetType.warmup)), isNull);
    expect(_check(reps(10, kg: 4, type: SetType.dropset)), isNull);
    expect(_check(reps(10, kg: 400, type: SetType.dropset)), isNotNull);
  });

  test('braucht acht Vergleichswerte ohne Aufwärmsätze', () {
    expect(_check(reps(101, kg: 40), usual: 7), isNull);
    final warmups = findSetOutliers([
      workout(
        noon(0),
        blocks: [
          block('Rudern', [
            for (var i = 0; i < 7; i++) reps(10, kg: 40),
            reps(10, kg: 40, type: SetType.warmup),
            reps(101, kg: 40),
          ]),
        ],
      ),
    ], checks: (_) => true);
    expect(warmups, isEmpty);
  });

  test('Gewicht nur über 0 und nur bei Arten mit Gewichtsvergleich', () {
    const loaded = ExerciseKind.bodyweightLoaded;
    expect(_check(reps(10), kind: loaded), isNull);
    // Ohne Zusatzgewicht gibt es keine Vergleichswerte.
    expect(_check(reps(10, kg: 50), kind: loaded, usualKg: null), isNull);
    expect(_check(reps(10, kg: 400), kind: ExerciseKind.assisted), isNull);
    expect(
      _check(reps(101), kind: ExerciseKind.bodyweightOnly, usualKg: null),
      isNotNull,
    );
  });

  test('Median bei gerader Anzahl, beide Werte, andere Art zählt nicht', () {
    final sets = [
      for (final value in [8, 8, 8, 8, 10, 10, 10, 10]) reps(value, kg: 40),
    ];
    final both = reps(90, kg: 400);
    final found = findSetOutliers([
      workout(
        noon(0),
        blocks: [
          block('Rudern', [
            reps(5, kg: 20, type: SetType.warmup),
            ...sets,
            both,
          ]),
          block('Rudern', [
            for (var i = 0; i < 30; i++) reps(90),
          ], kind: ExerciseKind.bodyweightOnly),
        ],
      ),
    ], checks: (_) => true).single;
    expect(found.set, both);
    expect(found.usualRepetitions, 9);
    expect(found.usualWeightKg, 40);
    expect(found.setLabel, '9');
  });

  test('laufende und gelöschte Trainings zählen nicht', () {
    final deleted = workout(
      noon(0),
      blocks: [
        block('Rudern', [for (var i = 0; i < 8; i++) reps(10, kg: 40)]),
      ],
    ).copyWith(deletedAtUtc: () => noon(1).toUtc());
    final checked = workout(
      noon(2),
      blocks: [
        block('Rudern', [reps(101, kg: 40)]),
      ],
    );
    expect(findSetOutliers([deleted, checked], checks: (_) => true), isEmpty);
  });
}
