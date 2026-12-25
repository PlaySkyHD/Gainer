import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/features/training/completed_block_card.dart';

/// Kurzform der erfassten Werte in der zugeklappten Übung.
LoggedSet _set({double? kg, int? reps, int? seconds, int? meters}) =>
    LoggedSet.withValues(
      setId: 's',
      values: (
        weightKg: kg,
        repetitions: reps,
        durationSeconds: seconds,
        distanceMeters: meters,
      ),
    );

void main() {
  final cases = <(String, ExerciseKind, List<LoggedSet>, String)>[
    (
      'Kraft',
      ExerciseKind.strength,
      [_set(kg: 95, reps: 8), _set(kg: 95, reps: 7), _set(kg: 60, reps: 10)],
      '95 kg × 8, 7 · 60 kg × 10',
    ),
    (
      'auf Zeit',
      ExerciseKind.duration,
      [_set(seconds: 90), _set(seconds: 45), _set()],
      '1:30 min, 45 s',
    ),
    (
      'auf Zeit mit Gewicht',
      ExerciseKind.durationLoaded,
      [_set(kg: 10, seconds: 45), _set(kg: 10, seconds: 40), _set(seconds: 60)],
      '+10 kg · 45 s, 40 s; 1:00 min',
    ),
    (
      'Tragen',
      ExerciseKind.carry,
      [_set(kg: 32, meters: 40), _set(kg: 32, meters: 30)],
      '32 kg · 40 m, 30 m',
    ),
  ];
  for (final (name, kind, sets, expected) in cases) {
    test(name, () {
      final block = WorkoutBlock(
        workoutExerciseId: 'b',
        sourceExerciseId: 'x',
        exerciseNameSnapshot: 'Übung',
        exerciseTypeSnapshot: kind,
        sets: sets,
      );
      expect(completedBlockValues(block, WeightUnit.kg), expected);
    });
  }
}
