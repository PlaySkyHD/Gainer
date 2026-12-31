import 'package:gainer_mobile/data/repositories/insights/year_review_source.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';

import 'training_test_support.dart';

/// Bankdrücken, üblich 80 kg × 8.
WorkoutBlock benchWith(List<LoggedSet> sets, {String id = 'bench'}) =>
    WorkoutBlock(
      workoutExerciseId: id,
      sourceExerciseId: 'bench-source',
      exerciseNameSnapshot: 'Bankdrücken',
      exerciseTypeSnapshot: ExerciseKind.strength,
      sets: sets,
    );

/// Beendetes Training mit [sets] Sätzen 80 kg × 8.
Future<void> seedUsualBench(TrainingHarness harness, {int sets = 8}) =>
    harness.seedWorkout(
      title: 'Alt',
      start: DateTime.utc(2026, 10, 10, 8),
      end: DateTime.utc(2026, 10, 10, 9),
      blocks: [
        benchWith([
          for (var i = 0; i < sets; i++)
            LoggedSet(setId: 'old-$i', weightKg: 80, repetitions: 8),
        ], id: 'old-bench'),
      ],
    );

/// Lokale Quelle, deren Schreiben mit [fails] und deren Lesen mit [readFails]
/// scheitert.
class FailingConfirmations extends LocalYearReviewSource {
  FailingConfirmations(TrainingHarness harness)
    : super(training: harness.repository);

  bool fails = false;
  bool readFails = false;

  @override
  Future<Set<SetConfirmation>> readConfirmed(int year) async {
    if (readFails) throw StateError('nicht gelesen');
    return super.readConfirmed(year);
  }

  @override
  Future<Set<SetConfirmation>> confirm(int year, SetConfirmation set) async {
    if (fails) throw StateError('nicht gespeichert');
    return super.confirm(year, set);
  }
}
