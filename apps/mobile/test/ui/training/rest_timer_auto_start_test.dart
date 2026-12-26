import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/timer/rest_timer_state.dart';
import 'package:gainer_mobile/domain/models/timer/training_rest_settings.dart';
import 'package:gainer_mobile/domain/models/training/warmup.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/workout_view_model.dart';

import 'rest_timer_test_support.dart';
import 'training_test_support.dart';

WorkoutBlock _emptyBench() => WorkoutBlock(
  workoutExerciseId: 'bench',
  sourceExerciseId: 'bench-source',
  exerciseNameSnapshot: 'Bankdrücken',
  exerciseTypeSnapshot: ExerciseKind.strength,
  sets: [
    const LoggedSet(setId: 'set-0'),
    const LoggedSet(setId: 'set-1'),
  ],
);

void main() {
  late TrainingHarness harness;
  late RestTimerFixture fixture;
  late ActiveWorkoutController active;
  late String workoutId;

  setUp(() async {
    harness = await TrainingHarness.create();
    fixture = RestTimerFixture();
    active = activeWorkoutWithTimers(harness, fixture);
    // Vorwert aus einem früheren Training, damit der Aufwärmhinweis erscheint.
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
          sets: [const LoggedSet(setId: 'old-0', weightKg: 80, repetitions: 8)],
        ),
      ],
    );
    final workout = await harness.seedWorkout(
      title: 'Push',
      start: DateTime.utc(2026, 10, 17, 8),
      blocks: [_emptyBench()],
    );
    workoutId = workout.workoutId;
    await active.load();
  });

  tearDown(() async {
    fixture.disposeControllers();
    active.dispose();
    await harness.dispose();
  });

  Future<WorkoutViewModel> openModel({required bool autoStart}) async {
    await harness.repository.preferences.update(
      (v) => v.copyWith(autoStartRestTimer: autoStart),
    );
    final model = WorkoutViewModel(
      repository: harness.repository,
      activeWorkout: active,
      workoutId: workoutId,
    );
    addTearDown(model.dispose);
    await model.load();
    return model;
  }

  // Die Pause folgt auf das Speichern des Satzes (#1208).
  Future<void> record(WorkoutViewModel model, String setId) async {
    await model.setWeight('bench', setId, 80);
    await model.setRepetitions('bench', setId, 8);
    await active.lastRestUpdate;
  }

  test('Satz nach einer Pause, die bei angehaltener App ablief, startet die '
      'nächste Pause (#1188)', () async {
    final model = await openModel(autoStart: true);
    await record(model, 'set-0');
    final first = active.restTimer!.state.targetAtUtc!;

    // iOS hielt die App an: Die Uhr läuft weiter, der Sekundentakt nicht.
    fixture.clock.now = first.add(const Duration(minutes: 5));
    expect(active.restTimer!.phase, RestTimerPhase.running);
    await record(model, 'set-1');

    expect(active.restTimer!.phase, RestTimerPhase.running);
    expect(
      active.restTimer!.state.targetAtUtc!.isAfter(fixture.clock.now),
      isTrue,
    );
    expect(fixture.notifications.scheduled, hasLength(2));
  });

  test('ohne Auto-Start startet ein erfasster Satz keinen Timer', () async {
    final model = await openModel(autoStart: false);

    await record(model, 'set-0');

    expect(active.restTimer!.phase, RestTimerPhase.ready);
    expect(fixture.notifications.scheduled, isEmpty);
  });

  test(
    'mit Auto-Start startet der Timer erst beim vollständigen Satz',
    () async {
      final model = await openModel(autoStart: true);

      await model.setWeight('bench', 'set-0', 80);
      await active.lastRestUpdate;
      expect(active.restTimer!.phase, RestTimerPhase.ready);

      await model.setRepetitions('bench', 'set-0', 8);
      await active.lastRestUpdate;
      expect(active.restTimer!.phase, RestTimerPhase.running);
      expect(active.restTimer!.remainingSeconds, 180);
      expect(fixture.notifications.scheduled, hasLength(1));
    },
  );

  test('Bearbeiten eines erfassten Satzes startet nichts', () async {
    final model = await openModel(autoStart: true);
    await record(model, 'set-0');
    await active.restTimer!.close();
    expect(active.restTimer!.phase, RestTimerPhase.ready);

    await model.setWeight('bench', 'set-0', 82.5);
    await active.lastRestUpdate;

    expect(active.restTimer!.phase, RestTimerPhase.ready);
  });

  test(
    'laufender Timer bleibt beim nächsten erfassten Satz unverändert',
    () async {
      final model = await openModel(autoStart: true);
      await record(model, 'set-0');
      fixture.clock.now = fixture.clock.now.add(const Duration(seconds: 140));
      final before = active.restTimer!.state;
      expect(active.restTimer!.remainingSeconds, 40);

      await record(model, 'set-1');

      expect(identical(active.restTimer!.state, before), isTrue);
      expect(active.restTimer!.remainingSeconds, 40);
      expect(fixture.notifications.scheduled, hasLength(1));
    },
  );

  test('abgelaufener Timer startet mit dem nächsten Satz neu', () async {
    final model = await openModel(autoStart: true);
    await record(model, 'set-0');
    final timer = active.restTimer!;
    fixture.clock.now = fixture.clock.now.add(const Duration(seconds: 200));
    await timer.load();
    expect(timer.phase, RestTimerPhase.expired);

    await record(model, 'set-1');

    expect(timer.phase, RestTimerPhase.running);
    expect(timer.remainingSeconds, 180);
  });

  test('Auto-Start nutzt die Vorgabe, nicht den letzten Shortcut', () async {
    final model = await openModel(autoStart: true);
    await active.restTimer!.startShortcut(90);
    await active.restTimer!.close();

    await record(model, 'set-0');

    expect(active.restTimer!.phase, RestTimerPhase.running);
    expect(active.restTimer!.remainingSeconds, 180);
  });

  test('historisches Training startet nie einen Timer', () async {
    harness.now = DateTime.utc(2026, 10, 17, 9);
    final finished = await harness.repository.finishWorkout(workoutId);
    await active.load();
    expect(active.restTimer, isNull);
    await harness.repository.preferences.update(
      (v) => v.copyWith(autoStartRestTimer: true),
    );
    final model = WorkoutViewModel(
      repository: harness.repository,
      activeWorkout: active,
      workoutId: finished.workoutId,
    );
    addTearDown(model.dispose);
    await model.load();

    await record(model, 'set-0');

    expect(fixture.notifications.scheduled, isEmpty);
  });

  group('Satzart wählt die Pausenart vor', () {
    test('Aufwärmsatz ohne Automatik: keine Pause, 2:00 bereit', () async {
      final model = await openModel(autoStart: false);
      await model.setSetType('bench', 'set-0', SetType.warmup);
      expect(active.restTimer!.nextKind, RestKind.normal);

      await record(model, 'set-0');

      expect(active.restTimer!.phase, RestTimerPhase.ready);
      expect(active.restTimer!.nextKind, RestKind.warmup);
      expect(active.restTimer!.remainingSeconds, 120);
      expect(fixture.notifications.scheduled, isEmpty);

      await record(model, 'set-1');
      expect(active.restTimer!.nextKind, RestKind.normal);
      expect(active.restTimer!.remainingSeconds, 180);
    });

    test('Aufwärmsatz mit Automatik startet mit 2:00', () async {
      final model = await openModel(autoStart: true);
      await model.setSetType('bench', 'set-0', SetType.warmup);

      await record(model, 'set-0');

      expect(active.restTimer!.phase, RestTimerPhase.running);
      expect(active.restTimer!.remainingSeconds, 120);
      expect(fixture.notifications.scheduled, hasLength(1));
    });

    test('Automatik nutzt die synchronisierte Vorgabe', () async {
      fixture.restSettings.emit(
        const TrainingRestSettings(normalRestSeconds: 150),
      );
      final model = await openModel(autoStart: true);
      await Future<void>.delayed(Duration.zero);

      await record(model, 'set-0');

      expect(active.restTimer!.remainingSeconds, 150);
    });

    test('Dropsatz gilt als Normal', () async {
      final model = await openModel(autoStart: false);
      await active.restTimer!.selectNextKind(RestKind.warmup);
      await model.setSetType('bench', 'set-1', SetType.dropset);

      await record(model, 'set-1');

      expect(active.restTimer!.nextKind, RestKind.normal);
      expect(active.restTimer!.remainingSeconds, 180);
    });

    test('Korrektur eines fertigen Aufwärmsatzes wählt nichts', () async {
      final model = await openModel(autoStart: false);
      await model.setSetType('bench', 'set-0', SetType.warmup);
      await record(model, 'set-0');
      await record(model, 'set-1');
      expect(active.restTimer!.nextKind, RestKind.normal);

      await model.setWeight('bench', 'set-0', 60);
      await model.setSetType('bench', 'set-1', SetType.warmup);
      await active.lastRestUpdate;

      expect(active.restTimer!.nextKind, RestKind.normal);
      expect(active.restTimer!.remainingSeconds, 180);
    });

    test(
      'Aufwärmsatz während laufender Pause ändert die Restzeit nicht',
      () async {
        final model = await openModel(autoStart: false);
        await active.restTimer!.startRest(RestKind.normal);
        fixture.clock.now = fixture.clock.now.add(const Duration(seconds: 30));
        await model.setSetType('bench', 'set-0', SetType.warmup);

        await record(model, 'set-0');

        expect(active.restTimer!.phase, RestTimerPhase.running);
        expect(active.restTimer!.remainingSeconds, 150);
        expect(fixture.notifications.scheduled, hasLength(1));
        await active.restTimer!.close();
        expect(active.restTimer!.remainingSeconds, 120);
      },
    );

    test('„Als Aufwärmsätze eintragen“ wählt genau einmal vor', () async {
      await harness.repository.preferences.update(
        (v) => v.copyWith(
          warmup: const WarmupSettings(
            showRepetitions: true,
            steps: [
              WarmupStep(percent: 50, repetitions: 8),
              WarmupStep(percent: 80, repetitions: 3),
            ],
          ),
        ),
      );
      final model = await openModel(autoStart: true);
      final timer = active.restTimer!;
      var commits = 0;
      timer.addListener(() => commits++);

      await model.enterWarmupSets('bench');
      await active.lastRestUpdate;

      final sets = model.workout!.exercises.single.sets;
      expect(sets.where((s) => s.setType == SetType.warmup), hasLength(2));
      expect(timer.nextKind, RestKind.warmup);
      expect(timer.phase, RestTimerPhase.running);
      expect(timer.remainingSeconds, 120);
      expect(fixture.notifications.scheduled, hasLength(1));
      // Art wählen und starten: zwei Änderungen, nicht je Satz.
      expect(commits, 2);
    });

    test('Aufwärmsätze ohne Wiederholungen wählen nichts vor', () async {
      final model = await openModel(autoStart: true);

      await model.enterWarmupSets('bench');
      await active.lastRestUpdate;

      final sets = model.workout!.exercises.single.sets;
      expect(sets.where((s) => s.setType == SetType.warmup), hasLength(2));
      expect(active.restTimer!.nextKind, RestKind.normal);
      expect(active.restTimer!.phase, RestTimerPhase.ready);
    });
  });
}
