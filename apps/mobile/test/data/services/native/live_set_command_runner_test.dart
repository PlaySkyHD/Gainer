import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/training/api_exercise_catalog_provider.dart';
import 'package:gainer_mobile/data/repositories/training/training_preferences.dart';
import 'package:gainer_mobile/data/services/native/live_set_command_runner.dart';
import 'package:gainer_mobile/data/services/native/training_live_activity_coordinator.dart';
import 'package:gainer_mobile/data/services/native/workout_set_commands.dart';
import 'package:gainer_mobile/data/services/platform/live_set_platform.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/data/services/platform/watch_platform.dart';
import 'package:gainer_mobile/domain/models/timer/rest_timer_state.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/workout_view_model.dart';

import '../../../ui/training/rest_timer_test_support.dart';
import '../../../ui/training/training_test_support.dart';

final _now = DateTime.utc(2026, 10, 17, 9);

/// Karte und Befehlsschlange in einem: [log] zeigt die Reihenfolge von neuem
/// Stand und Bestätigung.
class _FakePlatform implements LiveActivityPlatform, LiveSetCommandPlatform {
  final states = <LiveActivityState>[];
  final log = <String>[];
  final finished = <(String, bool)>[];
  final queued = <LiveSetCommand>[];
  final _available = StreamController<void>.broadcast();

  void send(LiveSetCommand command) {
    queued.add(command);
    _available.add(null);
  }

  @override
  Stream<void> get commandsAvailable => _available.stream;

  @override
  Future<List<LiveSetCommand>> takeCommands() async {
    final commands = List.of(queued);
    queued.clear();
    if (commands.isNotEmpty) log.add('take');
    return commands;
  }

  @override
  Future<void> finishCommand(String id, {required bool confirmed}) async {
    log.add('finish');
    finished.add((id, confirmed));
  }

  @override
  Future<bool> start({required LiveActivityState state}) async => _show(state);

  @override
  Future<bool> update({required LiveActivityState state}) async => _show(state);

  bool _show(LiveActivityState state) {
    log.add('state');
    states.add(state);
    return true;
  }

  @override
  Future<void> end(String sessionId) async => log.add('end');

  @override
  Future<void> endAll() async => log.add('endAll');

  @override
  Future<bool> isEnabled() async => true;

  @override
  Future<void> openSettings() async {}
}

/// Katalog, dessen Abruf mit [hang] nie endet, wie ohne Netz bis zum Timeout.
class _Catalog implements ExerciseCatalogProvider {
  bool hang = false;

  @override
  bool get lastLoadWasStale => false;

  @override
  Future<BaseCatalog> loadBaseCatalog() => hang
      ? Completer<BaseCatalog>().future
      : Future.value(const BaseCatalog(exercises: []));
}

WorkoutBlock _bench(List<LoggedSet> sets) => WorkoutBlock(
  workoutExerciseId: 'bench',
  sourceExerciseId: 'source-bench',
  exerciseNameSnapshot: 'Bankdrücken',
  exerciseTypeSnapshot: ExerciseKind.strength,
  sets: sets,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late TrainingHarness harness;
  late _Catalog catalog;
  late RestTimerFixture fixture;
  late ActiveWorkoutController active;
  late _FakePlatform platform;
  late TrainingLiveActivityCoordinator liveActivity;
  late WorkoutSetCommands commands;
  late LiveSetCommandRunner runner;
  late Workout workout;
  var sessionActive = true;

  setUp(() async {
    sessionActive = true;
    catalog = _Catalog();
    harness = await TrainingHarness.create(now: _now, catalog: catalog);
    fixture = RestTimerFixture(start: _now);
    active = activeWorkoutWithTimers(harness, fixture);
    platform = _FakePlatform();
    commands = WorkoutSetCommands(
      training: harness.repository,
      activeWorkout: active,
      clock: fixture.clock.read,
    );
    liveActivity = TrainingLiveActivityCoordinator(
      activeWorkout: active,
      platform: platform,
      preferences: harness.repository.preferences,
      isSessionActive: () => sessionActive,
      clock: fixture.clock.read,
      setCommands: commands,
    );
    runner = LiveSetCommandRunner(
      platform: platform,
      commands: commands,
      liveActivity: liveActivity,
      isSessionActive: () => sessionActive,
      restTimeout: const Duration(milliseconds: 50),
    );
    workout = await harness.seedWorkout(
      title: 'Push',
      start: _now.subtract(const Duration(minutes: 20)),
      blocks: [
        _bench(const [
          LoggedSet(setId: 's1', weightKg: 80, repetitions: 8),
          LoggedSet(setId: 's2', rir: 2, notes: 'Notiz'),
          LoggedSet(setId: 's3'),
        ]),
      ],
    );
    harness.now = _now;
    await active.load();
  });

  tearDown(() async {
    await runner.dispose();
    await liveActivity.dispose();
    fixture.disposeControllers();
    active.dispose();
    await harness.dispose();
  });

  Future<void> activate() async {
    await liveActivity.activate();
    runner.activate();
    await pumpEventQueue();
  }

  LiveSetCommand command({
    String id = 'c1',
    String? workoutId,
    String setId = 's2',
    double weightKg = 80,
    int repetitions = 8,
    DateTime? editedAt,
    DateTime? expiresAt,
  }) => LiveSetCommand(
    id: id,
    workoutId: workoutId ?? workout.workoutId,
    setId: setId,
    values: WatchSetValues(
      weightKg: weightKg,
      repetitions: repetitions,
      editedAtUtc: editedAt,
    ),
    expiresAtUtc: expiresAt,
  );

  Future<void> send(LiveSetCommand command) async {
    platform.send(command);
    for (var i = 0; i < 5; i++) {
      await pumpEventQueue();
    }
  }

  Future<List<LoggedSet>> sets() async =>
      (await harness.repository.readActiveWorkout())!.exercises.single.sets;

  String? shownSet() => switch (platform.states.last.detail?.controls) {
    final LiveSetEntry entry => entry.setId,
    _ => null,
  };

  test(
    'erfasst den gezeigten Satz und bestätigt nach dem neuen Stand',
    () async {
      await activate();
      platform.log.clear();

      await send(command(repetitions: 7));

      final second = (await sets())[1];
      expect((second.weightKg, second.repetitions), (80, 7));
      expect(second.completedAtUtc, _now);
      expect((second.rir, second.notes), (2, 'Notiz'));
      expect(shownSet(), 's3');
      expect(platform.finished, [('c1', true)]);
      expect(platform.log.last, 'finish');
      expect(platform.log.where((entry) => entry == 'state'), isNotEmpty);
    },
  );

  test('derselbe Befehl zweimal erfasst genau einen Satz', () async {
    await activate();

    await send(command());
    await send(command(id: 'c2', repetitions: 5));

    final all = await sets();
    expect((all[1].weightKg, all[1].repetitions), (80, 8));
    expect(all[2].weightKg, isNull);
    expect(platform.finished, [('c1', true), ('c2', true)]);
  });

  test('fremdes Training, anderer und erfasster Satz ändern nichts', () async {
    await activate();
    final before = await sets();

    await send(command(workoutId: 'other'));
    await send(command(id: 'c2', setId: 's3'));
    // Auch eine neuere Anpassung ändert einen erfassten Satz nicht.
    await send(
      command(
        id: 'c3',
        setId: 's1',
        repetitions: 5,
        editedAt: _now.add(const Duration(minutes: 1)),
      ),
    );
    await send(command(id: 'c4', repetitions: 0));

    expect(await sets(), before);
    expect(platform.finished.every((entry) => entry.$2), isTrue);
    expect(shownSet(), 's2');
  });

  test('die jüngere Änderung gilt', () async {
    await activate();
    fixture.clock.now = _now.add(const Duration(minutes: 1));
    await harness.repository.saveWorkout(
      workout.copyWith(
        exercises: [
          _bench([
            workout.exercises.single.sets[0],
            const LoggedSet(setId: 's2', weightKg: 90),
            const LoggedSet(setId: 's3'),
          ]),
        ],
      ),
    );
    await active.load();
    await pumpEventQueue();

    // Anpassung auf der Karte vor der Änderung in der App: Nur das leere Feld
    // wird gefüllt.
    await send(command(repetitions: 6, editedAt: _now));
    final second = (await sets())[1];
    expect((second.weightKg, second.repetitions), (90, 6));

    await send(
      command(
        id: 'c2',
        setId: 's3',
        weightKg: 70,
        editedAt: _now.add(const Duration(minutes: 2)),
      ),
    );
    expect((await sets())[2].weightKg, 70);
  });

  test('startet die Pause vor der Bestätigung', () async {
    await harness.repository.preferences.update(
      (v) => v.copyWith(autoStartRestTimer: true),
    );
    await activate();

    await send(command());

    expect(active.restTimer!.phase, RestTimerPhase.running);
    expect(fixture.notifications.scheduled, hasLength(1));
    expect(platform.states.last.timerPhase, RestTimerPhase.running);
    expect(platform.finished, [('c1', true)]);
  });

  test('eine hängende Pause hält die Bestätigung nicht auf', () async {
    await activate();
    // Etwa eine offene Berechtigungsfrage für Mitteilungen.
    final update = commands.run(workout.workoutId, () async {
      active.lastRestUpdate = Completer<void>().future;
    });
    await update;

    await send(command());
    await Future<void>.delayed(const Duration(milliseconds: 80));
    await pumpEventQueue();

    expect((await sets())[1].weightKg, 80);
    expect(platform.finished, [('c1', true)]);
  });

  test(
    'scheitert das Speichern, gibt es weder Bestätigung noch Pause',
    () async {
      await harness.repository.preferences.update(
        (v) => v.copyWith(autoStartRestTimer: true),
      );
      await activate();
      await harness.database.customStatement(
        'CREATE TRIGGER block_save BEFORE UPDATE ON local_resources '
        "BEGIN SELECT RAISE(ABORT, 'voll'); END",
      );

      await send(command());

      expect((await sets())[1].weightKg, isNull);
      expect(platform.finished, [('c1', false)]);
      expect(active.restTimer!.phase, RestTimerPhase.ready);
      expect(fixture.notifications.scheduled, isEmpty);
      expect(shownSet(), 's2');
    },
  );

  test('ohne Netz erfasst der Befehl den Satz trotzdem', () async {
    catalog.hang = true;
    await activate();

    await send(command());

    expect((await sets())[1].weightKg, 80);
    expect(platform.finished, [('c1', true)]);
  });

  test('nach Ablauf der Wartezeit ändert ein abgeholter Befehl '
      'nichts', () async {
    await activate();
    final expiresAt = _now.add(const Duration(seconds: 8));
    // Ein früherer Befehl läuft noch, während iOS schon aufgibt.
    final earlier = Completer<void>();
    final running = commands.run(workout.workoutId, () => earlier.future);

    await send(command(expiresAt: expiresAt));
    fixture.clock.now = expiresAt;
    earlier.complete();
    await running;
    for (var i = 0; i < 5; i++) {
      await pumpEventQueue();
    }

    expect((await sets())[1].weightKg, isNull);
    expect(platform.finished, [('c1', false)]);

    await send(
      command(
        id: 'c2',
        expiresAt: expiresAt.add(const Duration(milliseconds: 1)),
      ),
    );
    expect((await sets())[1].weightKg, 80);
    expect(platform.finished.last, ('c2', true));
  });

  test('ohne Detailfreigabe wird der Befehl verworfen', () async {
    await harness.repository.preferences.write(
      const TrainingPreferenceValues(liveActivityDetails: false),
    );
    await activate();

    await send(command());

    expect((await sets())[1].weightKg, isNull);
  });

  test('nach dem Abmelden wird nichts mehr abgeholt', () async {
    await activate();
    sessionActive = false;

    await send(command());

    expect(platform.queued, hasLength(1));
    expect((await sets())[1].weightKg, isNull);
    expect(platform.finished, isEmpty);

    sessionActive = true;
    await runner.dispose();
    await send(command(id: 'c2'));
    expect(platform.finished, isEmpty);
  });

  test('ein vor dem Start wartender Befehl läuft beim Aktivieren', () async {
    platform.queued.add(command());

    await activate();
    for (var i = 0; i < 5; i++) {
      await pumpEventQueue();
    }

    expect((await sets())[1].repetitions, 8);
    expect(platform.finished, [('c1', true)]);
  });

  test('offener Trainingsscreen übernimmt die Werte', () async {
    final calls = <(String, String, SetValues, bool)>[];
    active.attachScreen(
      WorkoutScreenLink(
        workoutId: workout.workoutId,
        applyPreviousValues: (_, _) async => false,
        applySetValues: (block, set, values, {onlyEmpty = false}) async {
          calls.add((block, set, values, onlyEmpty));
          return true;
        },
        finish: () async {},
      ),
    );
    await activate();

    await send(command());

    expect(calls.single.$1, 'bench');
    expect(calls.single.$2, 's2');
    // Der Screen hat hier nichts gespeichert, also gibt es keine Bestätigung.
    expect(platform.finished, [('c1', false)]);
  });

  test('gleichzeitige Befehle von Uhr und Karte überschreiben sich '
      'nicht', () async {
    await activate();
    const values = WatchSetValues(weightKg: 82.5, repetitions: 6);

    final results = await Future.wait([
      commands.run(
        workout.workoutId,
        () => commands.complete(workout.workoutId, 's2', values),
      ),
      commands.run(
        workout.workoutId,
        () => commands.complete(workout.workoutId, 's3', values),
      ),
    ]);

    expect(results, [SetCommandOutcome.recorded, SetCommandOutcome.recorded]);
    final all = await sets();
    expect(all.map((set) => set.weightKg), [80, 82.5, 82.5]);
  });

  group('Trainingsscreen öffnet oder schließt währenddessen', () {
    late WorkoutViewModel screen;
    late WorkoutScreenLink link;
    var closed = false;

    setUp(() {
      closed = false;
      screen = WorkoutViewModel(
        repository: harness.repository,
        activeWorkout: active,
        workoutId: workout.workoutId,
      );
      link = WorkoutScreenLink(
        workoutId: workout.workoutId,
        applyPreviousValues: screen.applyPreviousValues,
        applySetValues: screen.applySetValues,
        finish: () async {},
      );
    });

    void close() {
      if (closed) return;
      closed = true;
      active.detachScreen(link);
      screen.dispose();
    }

    Future<void> open() async {
      addTearDown(close);
      await screen.loadForScreen(() => active.attachScreen(link));
    }

    /// Nächste Eingabe im Screen; er speichert dabei das ganze Training.
    Future<void> editFirstSet() async {
      await screen.setWeight('bench', 's1', 85);
      final all = await sets();
      expect(all[0].weightKg, 85);
      expect((all[1].weightKg, all[1].repetitions), (80, 8));
      expect(platform.finished, [('c1', true)]);
    }

    test('Befehl nach Beginn des Ladens wartet auf den Screen', () async {
      await activate();

      final opening = open();
      await send(command());
      await opening;

      await editFirstSet();
    });

    test('Screen nach Beginn des Befehls liest den neuen Stand', () async {
      await activate();

      platform.send(command());
      // Bis das kurzlebige ViewModel läuft, aber vor dem Ende des Befehls.
      while (!platform.log.contains('take')) {
        await Future<void>.delayed(Duration.zero);
      }
      await open();
      for (var i = 0; i < 5; i++) {
        await pumpEventQueue();
      }

      await editFirstSet();
    });

    test('Screen lädt sichtbar, solange der Befehl läuft', () async {
      await activate();
      final edit = Completer<void>();
      final running = active.editWithoutScreen(
        workout.workoutId,
        () => edit.future,
      );

      final opening = open();
      await pumpEventQueue();
      expect((screen.isLoading, screen.workout), (true, null));

      edit.complete();
      await running;
      await opening;
      expect(screen.isLoading, isFalse);
      expect(active.screenFor(workout.workoutId), same(link));
    });

    test('Screen übernimmt Befehle, bevor der Katalog da ist', () async {
      catalog.hang = true;
      await activate();

      unawaited(open());
      await send(command());

      expect(active.screenFor(workout.workoutId), same(link));
      await editFirstSet();
    });

    test('Eingabe kurz vor dem Schließen bleibt erhalten', () async {
      await activate();
      await open();

      // Der Screen schließt, bevor seine letzte Eingabe gespeichert ist.
      unawaited(screen.setWeight('bench', 's1', 85));
      close();
      await send(command());

      final all = await sets();
      expect(all[0].weightKg, 85);
      expect((all[1].weightKg, all[1].repetitions), (80, 8));
      expect(platform.finished, [('c1', true)]);
      expect(active.active!.exercises.single.sets, all);
    });

    test('erfasst der Screen den Satz beim Schließen, ändert der Befehl '
        'ihn nicht', () async {
      await activate();
      await open();

      unawaited(
        screen.applySetValues('bench', 's2', (
          weightKg: 90,
          repetitions: 5,
          durationSeconds: null,
          distanceMeters: null,
        )),
      );
      close();
      await send(command());

      final second = (await sets())[1];
      expect((second.weightKg, second.repetitions), (90, 5));
      expect(platform.finished, [('c1', true)]);
    });

    test('scheitert das Laden, läuft der Befehl ohne Screen', () async {
      await activate();

      final opening = active.openScreen(
        workout.workoutId,
        () async => throw StateError('kaputt'),
      );
      await Future.wait([
        expectLater(opening, throwsStateError),
        send(command()),
      ]);

      expect((await sets())[1].weightKg, 80);
      expect(platform.finished, [('c1', true)]);
    });
  });
}
