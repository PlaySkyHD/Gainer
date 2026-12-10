import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/timer/rest_timer_state.dart';
import 'package:gainer_mobile/domain/models/timer/training_rest_settings.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/workout_view_model.dart';

import 'rest_timer_test_support.dart';
import 'training_test_support.dart';

/// Getippte Satzwerte gelten erst mit dem Abschluss der Eingabe als erfasst
/// (#816). Gespeichert wird weiter jede Eingabe sofort.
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
      start: DateTime.utc(2026, 10, 17, 8),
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

  /// ViewModel des Screens; [recorded] sammelt die Meldungen „Satz erfasst“.
  Future<WorkoutViewModel> openModel(
    List<String> recorded, {
    bool autoStart = true,
  }) async {
    await harness.repository.preferences.update(
      (v) => v.copyWith(autoStartRestTimer: autoStart),
    );
    final model = WorkoutViewModel(
      repository: harness.repository,
      activeWorkout: active,
      workoutId: workoutId,
    );
    model.onSetRecorded = (_, setId) => recorded.add(setId);
    await model.load();
    return model;
  }

  Future<void> typeSet(WorkoutViewModel model, String setId) async {
    await model.setWeight('bench', setId, 80, typing: true);
    await model.setRepetitions('bench', setId, 1, typing: true);
    await model.setRepetitions('bench', setId, 12, typing: true);
  }

  test('Tippen speichert sofort, erfasst aber erst beim Abschluss', () async {
    final recorded = <String>[];
    final model = await openModel(recorded);
    addTearDown(model.dispose);

    await typeSet(model, 'set-0');

    final stored = await harness.repository.readWorkout(workoutId);
    expect(stored!.exercises.single.sets.first.repetitions, 12);
    expect(recorded, isEmpty);
    expect(model.pendingSetId, 'set-0');
    expect(active.pendingSetId, 'set-0');
    expect(active.restTimer!.phase, RestTimerPhase.ready);

    model.settleSet('set-0');
    await pumpEventQueue();

    expect(recorded, ['set-0']);
    expect(model.pendingSetId, isNull);
    expect(active.pendingSetId, isNull);
    expect(active.restTimer!.phase, RestTimerPhase.running);
    expect(model.wasJustRecorded('set-0'), isTrue);

    // Ein zweiter Abschluss meldet nichts nach.
    model.settleSet('set-0');
    expect(recorded, ['set-0']);
  });

  test('wieder unvollständig vor dem Abschluss: keine Rückmeldung', () async {
    final recorded = <String>[];
    final model = await openModel(recorded);
    addTearDown(model.dispose);

    await model.setWeight('bench', 'set-0', 80, typing: true);
    await model.setRepetitions('bench', 'set-0', 1, typing: true);
    await model.setRepetitions('bench', 'set-0', null, typing: true);
    model.settleSet('set-0');
    await pumpEventQueue();

    expect(recorded, isEmpty);
    expect(model.pendingSetId, isNull);
    expect(active.restTimer!.phase, RestTimerPhase.ready);
  });

  test('ohne typing erfasst eine Änderung sofort', () async {
    final recorded = <String>[];
    final model = await openModel(recorded, autoStart: false);
    addTearDown(model.dispose);

    await model.setWeight('bench', 'set-0', 80);
    await model.setRepetitions('bench', 'set-0', 8);

    expect(recorded, ['set-0']);
    expect(model.pendingSetId, isNull);
  });

  test('Aufwärmsatz wählt Aufwärmen erst nach dem Abschluss vor', () async {
    final recorded = <String>[];
    final model = await openModel(recorded, autoStart: false);
    addTearDown(model.dispose);
    await model.setSetType('bench', 'set-0', SetType.warmup);
    await model.setWeight('bench', 'set-0', 40, typing: true);
    await pumpEventQueue();
    expect(active.restTimer!.nextKind, RestKind.normal);

    await model.setRepetitions('bench', 'set-0', 5, typing: true);
    await pumpEventQueue();
    expect(active.restTimer!.nextKind, RestKind.normal);

    model.settleSet('set-0');
    await pumpEventQueue();
    expect(active.restTimer!.nextKind, RestKind.warmup);
    expect(active.restTimer!.phase, RestTimerPhase.ready);
  });

  test('ein neuer ausstehender Satz schließt den vorherigen ab', () async {
    final recorded = <String>[];
    final model = await openModel(recorded, autoStart: false);
    addTearDown(model.dispose);

    await typeSet(model, 'set-0');
    await typeSet(model, 'set-1');

    expect(recorded, ['set-0']);
    expect(model.pendingSetId, 'set-1');
  });

  test('gelöschter ausstehender Satz endet ohne Rückmeldung', () async {
    final recorded = <String>[];
    final model = await openModel(recorded);
    addTearDown(model.dispose);
    await typeSet(model, 'set-0');

    await model.removeSet('bench', 'set-0');

    expect(model.pendingSetId, isNull);
    expect(active.pendingSetId, isNull);
    expect(recorded, isEmpty);
    expect(active.restTimer!.phase, RestTimerPhase.ready);
  });

  test('„Satz erledigt“ der Uhr schließt einen ausstehenden Satz ab', () async {
    final recorded = <String>[];
    final model = await openModel(recorded, autoStart: false);
    addTearDown(model.dispose);
    await typeSet(model, 'set-0');

    await model.applyPreviousValues('bench', 'set-0');

    expect(recorded, ['set-0']);
    expect(model.pendingSetId, isNull);
    final stored = await harness.repository.readWorkout(workoutId);
    expect(stored!.exercises.single.sets.first.repetitions, 12);
  });

  test(
    'Schließen des Screens schließt die Eingabe nach dem Abbau ab',
    () async {
      final recorded = <String>[];
      final model = await openModel(recorded);
      await typeSet(model, 'set-0');

      model.dispose();
      expect(active.pendingSetId, 'set-0', reason: 'erst nach dem Abbau');
      await pumpEventQueue();

      expect(recorded, ['set-0']);
      expect(active.pendingSetId, isNull);
      expect(active.restTimer!.phase, RestTimerPhase.running);
    },
  );

  test(
    'Neustart nach „12“ ohne Abschluss: Satz erfasst, keine Meldung',
    () async {
      final first = <String>[];
      final model = await openModel(first);
      await typeSet(model, 'set-0');
      // Prozessabbruch: kein Abschluss, kein Abbau.

      final restarted = ActiveWorkoutController(harness.repository);
      addTearDown(restarted.dispose);
      await restarted.load();
      final again = <String>[];
      final fresh = WorkoutViewModel(
        repository: harness.repository,
        activeWorkout: restarted,
        workoutId: workoutId,
      );
      addTearDown(fresh.dispose);
      fresh.onSetRecorded = (_, setId) => again.add(setId);
      await fresh.load();

      final set = fresh.workout!.exercises.single.sets.first;
      expect(set.repetitions, 12);
      expect(fresh.pendingSetId, isNull);
      expect(restarted.pendingSetId, isNull);
      expect(again, isEmpty);
      expect(first, isEmpty);
    },
  );
}
