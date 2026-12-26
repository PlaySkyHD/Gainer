import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/training/training_log_repository.dart';
import 'package:gainer_mobile/data/repositories/training/training_preferences.dart';
import 'package:gainer_mobile/data/services/native/workout_set_commands.dart';
import 'package:gainer_mobile/data/services/platform/watch_platform.dart';
import 'package:gainer_mobile/domain/models/timer/rest_timer_state.dart';
import 'package:gainer_mobile/domain/models/timer/training_rest_settings.dart';
import 'package:gainer_mobile/domain/models/training/warmup.dart';
import 'package:gainer_mobile/domain/models/training/workout_heart_rate.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/domain/models/training/workout_rules.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/rest_timer_controller.dart';
import 'package:gainer_mobile/ui/features/training/workout_view_model.dart';

import 'rest_timer_test_support.dart';
import 'training_test_support.dart';

/// Repository, dessen Speichern sich für Tests gezielt fehlschlagen lässt.
class _FlakyRepository extends TrainingLogRepository {
  _FlakyRepository({required super.store, required super.catalog, super.clock});

  bool failSaves = false;

  /// Hält das Beenden an, nachdem es gespeichert ist.
  Completer<void>? finishGate;

  @override
  Future<Workout> finishWorkout(
    String workoutId, {
    bool applyPreviousValues = false,
    WorkoutHeartRate? Function(Workout finished)? heartRate,
    double? watchEnergyKcal,
  }) async {
    final finished = await super.finishWorkout(
      workoutId,
      applyPreviousValues: applyPreviousValues,
      heartRate: heartRate,
      watchEnergyKcal: watchEnergyKcal,
    );
    await finishGate?.future;
    return finished;
  }

  @override
  Future<Workout> saveWorkout(Workout workout) async {
    if (failSaves) throw StateError('Speicher nicht verfügbar.');
    return super.saveWorkout(workout);
  }
}

void main() {
  late TrainingHarness harness;
  late _FlakyRepository repository;
  late ActiveWorkoutController activeWorkout;
  late String workoutId;

  setUp(() async {
    harness = await TrainingHarness.create();
    repository = _FlakyRepository(
      store: harness.store,
      catalog: harness.repository.catalog,
      clock: () => harness.now,
    );
    activeWorkout = ActiveWorkoutController(repository);
    final workout = await harness.seedWorkout(
      title: 'Push',
      start: DateTime.utc(2026, 10, 17, 8),
      blocks: [strengthBlock('Bankdrücken', 2, id: 'bench')],
    );
    workoutId = workout.workoutId;
  });

  tearDown(() async {
    activeWorkout.dispose();
    await harness.dispose();
  });

  WorkoutViewModel viewModel() => WorkoutViewModel(
    repository: repository,
    activeWorkout: activeWorkout,
    workoutId: workoutId,
  );

  test('Änderungen werden gespeichert', () async {
    final model = viewModel();
    addTearDown(model.dispose);
    await model.load();

    await model.edit((w) => w.copyWith(title: 'Push B'));

    expect(model.errorMessage, isNull);
    expect(model.hasUnsavedChanges, isFalse);
    final stored = await repository.readWorkout(workoutId);
    expect(stored?.title, 'Push B');
  });

  test('Fehler melden und Änderung ohne Datenverlust halten', () async {
    final model = viewModel();
    addTearDown(model.dispose);
    await model.load();

    repository.failSaves = true;
    await model.edit((w) => w.copyWith(title: 'Push B'));

    expect(model.errorMessage, isNotNull);
    expect(model.hasUnsavedChanges, isTrue);
    expect(model.workout?.title, 'Push B');
    expect((await repository.readWorkout(workoutId))?.title, 'Push');

    repository.failSaves = false;
    await model.retrySave();

    expect(model.errorMessage, isNull);
    expect(model.hasUnsavedChanges, isFalse);
    expect((await repository.readWorkout(workoutId))?.title, 'Push B');
  });

  test('Beenden speichert offene Änderungen und endet das Training', () async {
    final model = viewModel();
    addTearDown(model.dispose);
    await model.load();
    await model.edit((w) => w.copyWith(title: 'Push C'));

    harness.now = DateTime.utc(2026, 10, 17, 9);
    final outcome = await model.requestFinish();

    expect(outcome, WorkoutFinishOutcome.finished);
    final stored = await repository.readWorkout(workoutId);
    expect(stored?.title, 'Push C');
    expect(stored?.endedAtUtc, DateTime.utc(2026, 10, 17, 9));
    expect(activeWorkout.hasActiveWorkout, isFalse);
  });

  test(
    'Beenden meldet Apple Health; ein Fehler dort bricht nicht ab',
    () async {
      final model = viewModel();
      addTearDown(model.dispose);
      await model.load();
      var calls = 0;
      activeWorkout.onWorkoutFinished = () async {
        calls++;
        throw StateError('Apple Health antwortet nicht');
      };

      harness.now = DateTime.utc(2026, 10, 17, 9);
      final outcome = await model.requestFinish();

      await pumpEventQueue();
      expect(outcome, WorkoutFinishOutcome.finished);
      expect(calls, 1);
      expect(
        (await repository.readWorkout(workoutId))?.endedAtUtc,
        DateTime.utc(2026, 10, 17, 9),
      );
    },
  );

  test('Ein gescheitertes Beenden meldet Apple Health nichts', () async {
    final model = viewModel();
    addTearDown(model.dispose);
    await model.load();
    var calls = 0;
    activeWorkout.onWorkoutFinished = () async => calls++;
    await model.edit((w) => w.copyWith(title: 'Push D'));
    repository.failSaves = true;
    await model.edit((w) => w.copyWith(title: 'Push E'));

    final outcome = await model.requestFinish();

    expect(outcome, WorkoutFinishOutcome.failed);
    expect(calls, 0);
  });

  group('Aufwärmhinweis', () {
    const previous = [LoggedSet(setId: 'p1', weightKg: 40, repetitions: 8)];

    WorkoutBlock block(ExerciseKind kind) => WorkoutBlock(
      workoutExerciseId: 'we-$kind',
      sourceExerciseId: 'src-$kind',
      exerciseNameSnapshot: 'Übung',
      exerciseTypeSnapshot: kind,
      sets: const [LoggedSet(setId: 's1')],
    );

    test('erscheint bei Kraftübungen mit Vorwert', () async {
      final model = viewModel();
      addTearDown(model.dispose);
      await model.load();

      final hint = model.warmupHintFor(block(ExerciseKind.strength), previous);

      expect(hint?.map((t) => t.weightKg), [20, 32.5]);
    });

    test('fehlt bei assistierten Übungen', () async {
      final model = viewModel();
      addTearDown(model.dispose);
      await model.load();

      expect(
        model.warmupHintFor(block(ExerciseKind.assisted), previous),
        isNull,
      );
    });
  });

  group('Pause nach dem Speichern (#1208)', () {
    late RestTimerFixture fixture;
    late WorkoutViewModel model;

    WorkoutBlock bench() => WorkoutBlock(
      workoutExerciseId: 'bench',
      sourceExerciseId: 'source-bench',
      exerciseNameSnapshot: 'Bankdrücken',
      exerciseTypeSnapshot: ExerciseKind.strength,
      sets: const [
        LoggedSet(setId: 's1'),
        LoggedSet(setId: 's2'),
      ],
    );

    /// Startet die App neu: frische Einstellungen, frischer Pausentimer.
    Future<void> restart() async {
      repository = _FlakyRepository(
        store: harness.store,
        catalog: harness.repository.catalog,
        clock: () => harness.now,
      );
      activeWorkout.dispose();
      activeWorkout = ActiveWorkoutController(
        repository,
        restSettings: fixture.restSettings,
        restTimerFactory: (workoutId) => RestTimerController(
          workoutId: workoutId,
          store: fixture.store,
          notifications: fixture.notifications,
          haptics: fixture.haptics,
          alerts: fixture.alerts,
          preferences: repository.preferences,
          restSettings: fixture.restSettings,
          clock: fixture.clock.read,
          observeLifecycle: false,
        ),
      );
      await activeWorkout.load();
      model = viewModel();
      await model.loadLocal();
    }

    setUp(() async {
      fixture = RestTimerFixture();
      await repository.preferences.write(
        const TrainingPreferenceValues(autoStartRestTimer: true),
      );
      final workout = (await repository.readWorkout(workoutId))!;
      await repository.saveWorkout(workout.copyWith(exercises: [bench()]));
      await restart();
    });

    tearDown(() async {
      model.dispose();
      await pumpEventQueue();
      fixture.disposeControllers();
    });

    const values = (
      weightKg: 80.0,
      repetitions: 8,
      durationSeconds: null,
      distanceMeters: null,
    );

    /// Tippt den Satz vollständig, ohne die Eingabe abzuschließen.
    Future<void> type(String setId) async {
      await model.setWeight('bench', setId, 80, typing: true);
      await model.setRepetitions('bench', setId, 8, typing: true);
    }

    Future<void> settled() async {
      await activeWorkout.lastRestUpdate;
      await pumpEventQueue();
    }

    test('scheitert das Speichern, startet keine Pause, auch nicht nach '
        '„Erneut versuchen“', () async {
      await repository.preferences.read();
      repository.failSaves = true;
      await model.applySetValues('bench', 's1', values);
      await settled();

      expect(activeWorkout.restTimer!.phase, RestTimerPhase.ready);
      expect(fixture.notifications.scheduled, isEmpty);

      repository.failSaves = false;
      await model.retrySave();
      await settled();
      expect(model.hasUnsavedChanges, isFalse);
      expect(activeWorkout.restTimer!.phase, RestTimerPhase.ready);

      await model.applySetValues('bench', 's2', values);
      await settled();
      expect(activeWorkout.restTimer!.phase, RestTimerPhase.running);
      expect(fixture.notifications.scheduled, hasLength(1));
    });

    test(
      'eine abgeschlossene Eingabe startet die Pause nur gespeichert',
      () async {
        await repository.preferences.read();
        repository.failSaves = true;
        await type('s1');
        model.settleSet('s1');
        await settled();
        expect(activeWorkout.restTimer!.phase, RestTimerPhase.ready);

        repository.failSaves = false;
        await type('s2');
        model.settleSet('s2');
        await settled();
        expect(activeWorkout.restTimer!.phase, RestTimerPhase.running);
      },
    );

    test(
      'nicht gespeicherte Aufwärmsätze wählen keine Pausenart vor',
      () async {
        final start = DateTime.utc(2026, 10, 10, 8);
        harness.now = DateTime.utc(2026, 10, 17, 9);
        await repository.finishWorkout(workoutId);
        await harness.seedWorkout(
          title: 'Push',
          start: start,
          end: start.add(const Duration(hours: 1)),
          blocks: [
            bench().copyWith(
              sets: const [
                LoggedSet(setId: 'p1', weightKg: 80, repetitions: 8),
              ],
            ),
          ],
        );
        harness.now = DateTime.utc(2026, 10, 17, 9);
        await repository.resumeWorkout(workoutId);
        await repository.preferences.update(
          (v) => v.copyWith(
            warmup: const WarmupSettings(
              steps: [WarmupStep(percent: 50, repetitions: 5)],
            ),
          ),
        );
        model.dispose();
        await restart();
        await model.load();

        repository.failSaves = true;
        await model.enterWarmupSets('bench');
        await settled();

        expect(model.workout!.exercises.single.sets.length, greaterThan(2));
        expect(activeWorkout.restTimer!.nextKind, RestKind.normal);
        expect(activeWorkout.restTimer!.phase, RestTimerPhase.ready);
      },
    );

    test('Einstellung und Vorgabe gelten schon für den ersten Befehl nach dem '
        'Start', () async {
      fixture.restSettings.current = const StoredTrainingRestSettings(
        settings: TrainingRestSettings(normalRestSeconds: 95),
        pending: false,
        saved: true,
      );
      fixture.store.loadGate = Completer<void>();
      model.dispose();
      await restart();
      expect(repository.preferences.autoStartRestTimer.value, isFalse);

      await model.applySetValues('bench', 's1', values);
      fixture.store.loadGate!.complete();
      await settled();

      expect(activeWorkout.restTimer!.phase, RestTimerPhase.running);
      expect(
        fixture.notifications.scheduled.single.targetAtUtc,
        restTimerStart.add(const Duration(seconds: 95)),
      );
    });
  });

  group('Befehl der Uhr während „Beenden“ (#1208)', () {
    late WorkoutViewModel model;
    late WorkoutSetCommands commands;

    const command = WatchSetValues(weightKg: 80, repetitions: 5);

    setUp(() async {
      final workout = (await repository.readWorkout(workoutId))!;
      final block = workout.exercises.single;
      await repository.saveWorkout(
        workout.copyWith(
          exercises: [
            block.copyWith(
              sets: [
                block.sets.first,
                const LoggedSet(setId: 'open'),
              ],
            ),
          ],
        ),
      );
      harness.now = DateTime.utc(2026, 10, 17, 9);
      await activeWorkout.load();
      model = viewModel();
      addTearDown(model.dispose);
      await model.loadLocal();
      activeWorkout.attachScreen(
        WorkoutScreenLink(
          workoutId: workoutId,
          applyPreviousValues: model.applyPreviousValues,
          applySetValues: model.applySetValues,
          finish: () async {},
        ),
      );
      commands = WorkoutSetCommands(
        training: repository,
        activeWorkout: activeWorkout,
        clock: () => harness.now,
      );
    });

    Future<SetCommandOutcome> complete() => commands.run(
      workoutId,
      () => commands.complete(workoutId, 'open', command),
    );

    test('öffnet das Training nicht wieder', () async {
      repository.finishGate = Completer<void>();
      final finishing = model.requestFinish();
      await pumpEventQueue();
      final late = complete();
      await pumpEventQueue();
      repository.finishGate!.complete();

      expect(await finishing, WorkoutFinishOutcome.finished);
      expect(await late, SetCommandOutcome.rejected);
      final stored = (await repository.readWorkout(workoutId))!;
      expect(stored.isActive, isFalse);
      final sets = stored.exercises.single.sets;
      expect(sets.first.weightKg, 40);
      expect(isSetRecorded(sets.last, ExerciseKind.strength), isFalse);
      expect(activeWorkout.hasActiveWorkout, isFalse);
    });

    test('läuft nach gescheitertem Beenden normal', () async {
      repository.failSaves = true;
      final finishing = model.requestFinish();
      final late = complete();

      expect(await finishing, WorkoutFinishOutcome.failed);
      repository.failSaves = false;
      expect(await late, SetCommandOutcome.recorded);
      expect((await repository.readWorkout(workoutId))!.isActive, isTrue);
    });
  });
}
