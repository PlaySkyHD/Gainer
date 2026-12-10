import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/workout_view_model.dart';

import 'rest_timer_test_support.dart';
import 'training_test_support.dart';

/// Satzzeit (#804): gesetzt, wenn ein Satz im aktiven Training vollständig
/// wird, geleert beim Zurücknehmen, nie beim Nachtragen.
void main() {
  late TrainingHarness harness;
  late RestTimerFixture fixture;
  late ActiveWorkoutController active;
  late String workoutId;

  setUp(() async {
    harness = await TrainingHarness.create();
    fixture = RestTimerFixture();
    active = activeWorkoutWithTimers(harness, fixture);
    // Vorwert 80 kg × 8 aus einem früheren Training.
    await harness.seedWorkout(
      title: 'Alt',
      start: DateTime.utc(2026, 10, 10, 8),
      end: DateTime.utc(2026, 10, 10, 9),
      blocks: [
        WorkoutBlock(
          workoutExerciseId: 'old-bench',
          sourceExerciseId: 'bench-source',
          exerciseNameSnapshot: 'Bankdrücken',
          exerciseTypeSnapshot: ExerciseKind.strength,
          sets: [
            const LoggedSet(setId: 'old-0', weightKg: 80, repetitions: 8),
            const LoggedSet(setId: 'old-1', weightKg: 80, repetitions: 8),
          ],
        ),
      ],
    );
    final workout = await harness.seedWorkout(
      title: 'Push',
      start: DateTime.utc(2026, 10, 17, 18),
      blocks: [
        WorkoutBlock(
          workoutExerciseId: 'bench',
          sourceExerciseId: 'bench-source',
          exerciseNameSnapshot: 'Bankdrücken',
          exerciseTypeSnapshot: ExerciseKind.strength,
          sets: [
            const LoggedSet(setId: 'set-0'),
            const LoggedSet(setId: 'set-1'),
          ],
        ),
      ],
    );
    workoutId = workout.workoutId;
    await active.load();
  });

  tearDown(() async {
    fixture.disposeControllers();
    active.dispose();
    await harness.dispose();
  });

  Future<WorkoutViewModel> openModel() async {
    final model = WorkoutViewModel(
      repository: harness.repository,
      activeWorkout: active,
      workoutId: workoutId,
    );
    await model.load();
    return model;
  }

  LoggedSet setOf(Workout? workout, String setId) =>
      workout!.exercises.single.sets.firstWhere((set) => set.setId == setId);

  Future<LoggedSet> storedSet(String setId) async {
    final model = await openModel();
    addTearDown(model.dispose);
    return setOf(model.workout, setId);
  }

  test('Vorwerte über Statusfeld oder Uhr setzen die Satzzeit '
      'sekundengenau', () async {
    final model = await openModel();
    addTearDown(model.dispose);
    harness.now = DateTime.utc(2026, 10, 17, 18, 5, 30, 750);

    // Die Uhr ruft „Satz erledigt“ über denselben Weg wie das Statusfeld.
    await model.applyPreviousValues('bench', 'set-0');

    expect(
      setOf(model.workout, 'set-0').completedAtUtc,
      DateTime.utc(2026, 10, 17, 18, 5, 30),
    );
    expect(setOf(model.workout, 'set-1').completedAtUtc, isNull);
    expect(
      (await storedSet('set-0')).completedAtUtc,
      DateTime.utc(2026, 10, 17, 18, 5, 30),
    );
  });

  test('ein getippter Satz trägt den Zeitpunkt, zu dem er vollständig '
      'wurde, und behält ihn bei Korrekturen', () async {
    final model = await openModel();
    addTearDown(model.dispose);
    harness.now = DateTime.utc(2026, 10, 17, 18, 2);
    await model.setWeight('bench', 'set-0', 80, typing: true);
    expect(setOf(model.workout, 'set-0').completedAtUtc, isNull);

    harness.now = DateTime.utc(2026, 10, 17, 18, 2, 10);
    await model.setRepetitions('bench', 'set-0', 8, typing: true);
    harness.now = DateTime.utc(2026, 10, 17, 18, 3);
    model.settleSet('set-0');
    await model.setRepetitions('bench', 'set-0', 10);

    expect(
      setOf(model.workout, 'set-0').completedAtUtc,
      DateTime.utc(2026, 10, 17, 18, 2, 10),
    );
  });

  test('Zurücknehmen leert die Satzzeit', () async {
    final model = await openModel();
    addTearDown(model.dispose);
    harness.now = DateTime.utc(2026, 10, 17, 18, 5);
    await model.applyPreviousValues('bench', 'set-0');
    expect(setOf(model.workout, 'set-0').completedAtUtc, isNotNull);

    await model.clearSetValues('bench', 'set-0');

    expect(setOf(model.workout, 'set-0').completedAtUtc, isNull);
    expect((await storedSet('set-0')).completedAtUtc, isNull);
  });

  test('im beendeten Training nachgetragene Sätze bleiben ohne Satzzeit, '
      'geöffnete verlieren sie', () async {
    final model = await openModel();
    harness.now = DateTime.utc(2026, 10, 17, 18, 5);
    await model.applyPreviousValues('bench', 'set-0');
    model.dispose();
    harness.now = DateTime.utc(2026, 10, 17, 19);
    await harness.repository.finishWorkout(workoutId);

    final finished = await openModel();
    addTearDown(finished.dispose);
    await finished.setWeight('bench', 'set-1', 80);
    await finished.setRepetitions('bench', 'set-1', 8);
    expect(setOf(finished.workout, 'set-1').completedAtUtc, isNull);
    expect(
      setOf(finished.workout, 'set-0').completedAtUtc,
      DateTime.utc(2026, 10, 17, 18, 5),
    );

    await finished.setRepetitions('bench', 'set-0', null);
    expect(setOf(finished.workout, 'set-0').completedAtUtc, isNull);
  });
}
