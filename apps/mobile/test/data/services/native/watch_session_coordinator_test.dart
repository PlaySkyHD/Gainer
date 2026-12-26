import 'dart:async';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/health/health_authorization.dart';
import 'package:gainer_mobile/data/repositories/training/workout_watch_metrics_drafts.dart';
import 'package:gainer_mobile/data/services/native/watch_session_coordinator.dart';
import 'package:gainer_mobile/data/services/platform/watch_platform.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_zones.dart';
import 'package:gainer_mobile/domain/models/timer/rest_timer_state.dart';
import 'package:gainer_mobile/domain/models/training/watch_metrics.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/workout_view_model.dart';
import 'package:gainer_mobile/ui/features/training/workout_watch_energy_recorder.dart';

import '../../../support/fake_health_platform.dart';
import '../../../support/fake_watch_platform.dart';
import '../../../ui/cardio/cardio_test_support.dart';
import '../../../ui/training/rest_timer_test_support.dart';
import '../../../ui/training/training_test_support.dart';

const _zones = [
  CardioZone(number: 1, lowBpm: 95, highBpm: 114),
  CardioZone(number: 2, lowBpm: 114, highBpm: 133),
  CardioZone(number: 3, lowBpm: 133, highBpm: 152),
  CardioZone(number: 4, lowBpm: 152, highBpm: 171),
  CardioZone(number: 5, lowBpm: 171, highBpm: 190),
];

WorkoutBlock _bench(List<LoggedSet> sets) => WorkoutBlock(
  workoutExerciseId: 'bench-${sets.first.setId}',
  sourceExerciseId: 'source-bench',
  exerciseNameSnapshot: 'Bankdrücken',
  exerciseTypeSnapshot: ExerciseKind.strength,
  sets: sets,
);

WorkoutBlock _squat(List<LoggedSet> sets) => WorkoutBlock(
  workoutExerciseId: 'squat-${sets.first.setId}',
  sourceExerciseId: 'source-squat',
  exerciseNameSnapshot: 'Kniebeuge',
  exerciseTypeSnapshot: ExerciseKind.strength,
  sets: sets,
);

WorkoutBlock _pullUps(List<LoggedSet> sets) => WorkoutBlock(
  workoutExerciseId: 'pull-${sets.first.setId}',
  sourceExerciseId: 'source-pull',
  exerciseNameSnapshot: 'Klimmzüge',
  exerciseTypeSnapshot: ExerciseKind.bodyweightOnly,
  sets: sets,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Cardio und Training haben je eine eigene In-Memory-Datenbank.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late CardioHarness cardio;
  late TrainingHarness training;
  late ActiveWorkoutController active;
  late FakeWatchPlatform watch;
  late FakeHealthPlatform access;
  late WatchSessionCoordinator coordinator;
  var openedCardio = 0;
  final openedWorkouts = <String>[];

  WatchSessionCoordinator coordinatorFor(ActiveWorkoutController active) =>
      WatchSessionCoordinator(
        platform: watch,
        cardio: cardio.controller,
        activeWorkout: active,
        training: training.repository,
        heartRate: cardio.platform,
        authorization: HealthAuthorization(platform: access),
        readZones: () async => _zones,
        isSessionActive: () => true,
        open: (cardio: () => openedCardio++, workout: openedWorkouts.add),
        clock: () => cardio.now,
      );

  /// Ersetzt Training-Controller und Coordinator, etwa durch einen mit
  /// Pausentimer.
  Future<void> replaceActive(ActiveWorkoutController next) async {
    await coordinator.dispose();
    active.dispose();
    active = next;
    coordinator = coordinatorFor(next);
  }

  setUp(() async {
    watch = FakeWatchPlatform();
    access = FakeHealthPlatform();
    cardio = await CardioHarness.create(watch: watch);
    training = await TrainingHarness.create(now: cardio.now);
    active = ActiveWorkoutController(training.repository);
    openedCardio = 0;
    openedWorkouts.clear();
    coordinator = coordinatorFor(active);
  });

  tearDown(() async {
    await coordinator.dispose();
    active.dispose();
    await cardio.dispose();
    await training.dispose();
  });

  /// Lässt Abgleiche, Plattformaufrufe und Befehle ablaufen.
  Future<void> flush() async {
    for (var i = 0; i < 4; i++) {
      await coordinator.settle();
      await pumpEventQueue();
    }
  }

  /// Wählt die Uhr als gemerkte Pulsquelle, wie nach „Apple Watch“ im Sheet.
  Future<void> useWatchAsSource() async {
    cardio.platform
      ..sensorId = appleWatchSensorId
      ..sensorName = appleWatchSensorName;
    await cardio.controller.refreshStatus();
  }

  group('Cardio', () {
    test('spiegelt die Einheit mit Zonen und startet die Watch-App, wenn '
        'die Uhr die Pulsquelle ist', () async {
      await useWatchAsSource();
      final draft = await cardio.controller.start();
      coordinator.activate();
      await flush();

      final state = watch.last!;
      expect(state.kind, WatchSessionKind.cardio);
      expect(state.sessionId, draft.sessionId);
      expect(state.title, draft.activityType.label);
      expect(state.startedAtUtc, draft.startedAtUtc);
      expect(state.zones, hasLength(5));
      expect(
        state.zones.first,
        const WatchZone(number: 1, lowerBpm: 95, upperBpm: 114),
      );
      expect(watch.starts, [
        (WatchWorkoutKind.cardio, draft.activityType.wireName),
      ]);
    });

    test('mit Gurt startet die Watch-App nicht', () async {
      final draft = await cardio.controller.start();
      coordinator.activate();
      await flush();

      expect(watch.last?.sessionId, draft.sessionId);
      expect(watch.starts, isEmpty);
    });

    test('trägt Energie und Distanz der Uhr gerundet (#821)', () async {
      final draft = await cardio.controller.start();
      coordinator.activate();
      await flush();
      expect(watch.last?.activeEnergyKcal, isNull);
      expect(watch.last?.distanceMeters, isNull);

      final at = draft.startedAtUtc.add(const Duration(minutes: 20));
      cardio.now = at;
      cardio.platform.watchMetrics = WatchMetricsReading(
        sessionId: draft.sessionId,
        atUtc: at,
        activeEnergyKcal: 211.6,
        distanceMeters: 3421.4,
      );
      await cardio.controller.poll();
      await flush();

      expect(watch.last?.activeEnergyKcal, 212);
      expect(watch.last?.distanceMeters, 3421);
    });

    test('sendet einen unveränderten Zustand nicht erneut', () async {
      await cardio.controller.start();
      coordinator.activate();
      await flush();
      final sent = watch.states.length;

      await cardio.controller.refreshStatus();
      await flush();

      expect(watch.states, hasLength(sent));
    });

    test('Beenden ab 60 s speichert ohne Nachfrage', () async {
      await useWatchAsSource();
      final draft = await cardio.controller.start();
      coordinator.activate();
      await flush();
      cardio.now = cardio.now.add(const Duration(seconds: 90));

      watch.send(
        WatchCommand(type: WatchCommandType.end, sessionId: draft.sessionId),
      );
      await flush();

      expect(cardio.controller.isRunning, isFalse);
      final saved = await cardio.repository.readSessions();
      expect(saved.single.sessionId, draft.sessionId);
      expect(openedCardio, 0);
      expect(watch.last?.kind, isNot(WatchSessionKind.cardio));
    });

    test('Beenden unter 60 s fragt auf dem iPhone', () async {
      final draft = await cardio.controller.start();
      coordinator.activate();
      await flush();
      cardio.now = cardio.now.add(const Duration(seconds: 30));

      watch.send(
        WatchCommand(type: WatchCommandType.end, sessionId: draft.sessionId),
      );
      await flush();

      expect(cardio.controller.isRunning, isTrue);
      expect(openedCardio, 1);
      expect(cardio.controller.takeFinishRequest(), isTrue);
      expect(cardio.controller.takeFinishRequest(), isFalse);
      expect(await cardio.repository.readSessions(), isEmpty);
    });

    test('Beenden mit fremder Session-ID ändert nichts', () async {
      await cardio.controller.start();
      coordinator.activate();
      await flush();
      cardio.now = cardio.now.add(const Duration(minutes: 5));

      watch.send(
        const WatchCommand(type: WatchCommandType.end, sessionId: 'other'),
      );
      await flush();

      expect(cardio.controller.isRunning, isTrue);
      expect(openedCardio, 0);
      expect(cardio.controller.takeFinishRequest(), isFalse);
    });

    test('Pause und Fortsetzen von der Uhr wirken wie auf dem iPhone und '
        'spiegeln den Pausenzustand', () async {
      await useWatchAsSource();
      final draft = await cardio.controller.start();
      coordinator.activate();
      await flush();
      cardio.now = cardio.now.add(const Duration(minutes: 10));

      watch.send(
        WatchCommand(type: WatchCommandType.pause, sessionId: draft.sessionId),
      );
      await flush();

      expect(cardio.controller.isPaused, isTrue);
      final pausedAt = draft.startedAtUtc.add(const Duration(minutes: 10));
      expect(watch.last?.pausedAtUtc, pausedAt);
      expect(watch.last?.pausedSeconds, 0);

      cardio.now = cardio.now.add(const Duration(minutes: 2));
      watch.send(
        WatchCommand(type: WatchCommandType.resume, sessionId: draft.sessionId),
      );
      await flush();

      expect(cardio.controller.isPaused, isFalse);
      expect(cardio.controller.elapsed, const Duration(minutes: 10));
      expect(watch.last?.pausedAtUtc, isNull);
      expect(watch.last?.pausedSeconds, 120);
    });

    test('Pause mit fremder Session-ID ändert nichts', () async {
      await cardio.controller.start();
      coordinator.activate();
      await flush();
      cardio.now = cardio.now.add(const Duration(minutes: 5));

      watch.send(
        const WatchCommand(type: WatchCommandType.pause, sessionId: 'other'),
      );
      await flush();

      expect(cardio.controller.isPaused, isFalse);
      expect(watch.last?.pausedAtUtc, isNull);
    });

    test('Abmelden setzt die Uhr auf leer', () async {
      await cardio.controller.start();
      coordinator.activate();
      await flush();

      await coordinator.dispose();

      expect(watch.last, WatchState.idle);
    });
  });

  group('Training', () {
    /// Vortraining mit 80 kg × 8 und aktuelles Training mit [sets].
    Future<Workout> seedStrength(List<LoggedSet> sets) async {
      await training.seedWorkout(
        title: 'Push A',
        start: DateTime.utc(2026, 10, 10, 8),
        end: DateTime.utc(2026, 10, 10, 9),
        blocks: [
          _bench(const [
            LoggedSet(setId: 'old-1', weightKg: 80, repetitions: 8),
            LoggedSet(setId: 'old-2', weightKg: 80, repetitions: 8),
            LoggedSet(setId: 'old-3', weightKg: 80, repetitions: 8),
          ]),
        ],
      );
      final workout = await training.seedWorkout(
        title: 'Push B',
        start: DateTime.utc(2026, 10, 18, 9),
        blocks: [_bench(sets)],
      );
      await active.load();
      return workout;
    }

    Future<Workout> readActive() async =>
        (await training.repository.readActiveWorkout())!;

    const emptySets = [
      LoggedSet(setId: 's1'),
      LoggedSet(setId: 's2'),
      LoggedSet(setId: 's3'),
    ];

    test('nach dem Zusammenführen bleiben die Vorwerte (#1208)', () async {
      await seedStrength(emptySets);
      coordinator.activate();
      await flush();
      expect(watch.last?.set?.input?.weightKg, 80);

      await training.moveExercise('source-bench', 'source-squat');
      await active.load();
      await flush();

      expect(watch.last?.set?.input?.weightKg, 80);
    });

    test('zeigt Übung, Satz und Ziel aus den Vorwerten', () async {
      final workout = await seedStrength(emptySets);
      coordinator.activate();
      await flush();

      final state = watch.last!;
      expect(state.kind, WatchSessionKind.strength);
      expect(state.sessionId, workout.workoutId);
      expect(state.title, 'Push B');
      expect(
        state.set,
        const WatchSetState(
          exerciseName: 'Bankdrücken',
          setLabel: 'Satz 1 von 3',
          setId: 's1',
          canComplete: true,
          position: 1,
          count: 3,
          done: [false, false, false],
          targetText: '80 kg × 8',
          input: WatchSetInput(
            exerciseKind: ExerciseKind.strength,
            weightUnit: WeightUnit.kg,
            weightKg: 80,
            repetitions: 8,
            previousText: '80 × 8',
          ),
        ),
      );
      expect(state.hasSets, isTrue);
      expect(state.allSetsDone, isFalse);
      expect(state.activeEnergyKcal, isNull);
      // Die gemerkte Quelle ist ein Gurt: kein Start der Watch-App.
      expect(watch.starts, isEmpty);
    });

    test('startet die Watch-App, wenn die Uhr die Pulsquelle ist', () async {
      cardio.platform.sensorId = appleWatchSensorId;
      await seedStrength(emptySets);
      coordinator.activate();
      await flush();

      expect(watch.starts, [(WatchWorkoutKind.strength, null)]);
    });

    test('Satz erledigt hakt den nächsten Satz mit den Vorwerten ab', () async {
      final workout = await seedStrength(emptySets);
      coordinator.activate();
      await flush();

      watch.send(
        WatchCommand(
          type: WatchCommandType.completeSet,
          sessionId: workout.workoutId,
          setId: 's1',
        ),
      );
      await flush();

      final sets = (await readActive()).exercises.single.sets;
      expect(sets[0].weightKg, 80);
      expect(sets[0].repetitions, 8);
      expect(sets[1].weightKg, isNull);
      expect(watch.last?.set?.setLabel, 'Satz 2 von 3');
    });

    test('mit Vorschlag auf dem iPhone übernimmt die Uhr die Werte vom '
        'letzten Mal, die sie zeigt (#897)', () async {
      // Zwei weitere frühere Einheiten: genug Daten für den Vorschlag
      // „Wiederholungen steigern“ (80 kg × 9) auf dem iPhone.
      for (final day in [26, 3]) {
        final start = day == 26
            ? DateTime.utc(2026, 9, day, 8)
            : DateTime.utc(2026, 10, day, 8);
        await training.seedWorkout(
          title: 'Push A',
          start: start,
          end: start.add(const Duration(hours: 1)),
          blocks: [
            _bench([
              for (var i = 0; i < 3; i++)
                LoggedSet(setId: 'p$day-$i', weightKg: 80, repetitions: 8),
            ]),
          ],
        );
      }
      final workout = await seedStrength(emptySets);
      coordinator.activate();
      await flush();
      expect(watch.last?.set?.targetText, '80 kg × 8');

      watch.send(
        WatchCommand(
          type: WatchCommandType.completeSet,
          sessionId: workout.workoutId,
          setId: 's1',
        ),
      );
      await flush();

      final first = (await readActive()).exercises.single.sets.first;
      expect((first.weightKg, first.repetitions), (80, 8));
    });

    test('Satz mit laufender Eingabe auf dem iPhone bleibt auf der Uhr, bis '
        'sie abgeschlossen ist (#816)', () async {
      final workout = await seedStrength(const [
        LoggedSet(setId: 's1', weightKg: 80, repetitions: 12),
        LoggedSet(setId: 's2'),
        LoggedSet(setId: 's3'),
      ]);
      active.holdPendingSet(workout.workoutId, 's1');
      coordinator.activate();
      await flush();

      expect(watch.last?.set?.setLabel, 'Satz 1 von 3');
      expect(watch.last?.set?.setId, 's1');
      expect(watch.last?.set?.canComplete, isTrue);
      // Punkte und offener Satz folgen derselben laufenden Eingabe (#821).
      expect(watch.last?.set?.done, [false, false, false]);
      expect(watch.last?.set?.position, 1);

      active.holdPendingSet(workout.workoutId, null);
      await flush();

      expect(watch.last?.set?.setLabel, 'Satz 2 von 3');
      expect(watch.last?.set?.done, [true, false, false]);
    });

    test('Satz erledigt für einen anderen als den nächsten Satz wird '
        'verworfen', () async {
      final workout = await seedStrength(emptySets);
      coordinator.activate();
      await flush();

      for (final command in [
        WatchCommand(
          type: WatchCommandType.completeSet,
          sessionId: workout.workoutId,
          setId: 's2',
        ),
        const WatchCommand(
          type: WatchCommandType.completeSet,
          sessionId: 'other',
          setId: 's1',
        ),
      ]) {
        watch.send(command);
      }
      await flush();

      final sets = (await readActive()).exercises.single.sets;
      expect(sets.every((set) => set.weightKg == null), isTrue);
    });

    test('ohne Vorwert bietet die Uhr „Satz erledigt“ nicht an', () async {
      final workout = await training.seedWorkout(
        title: 'Push B',
        start: DateTime.utc(2026, 10, 18, 9),
        blocks: [_bench(emptySets)],
      );
      await active.load();
      coordinator.activate();
      await flush();

      expect(watch.last?.set?.canComplete, isFalse);
      expect(watch.last?.set?.targetText, isNull);

      watch.send(
        WatchCommand(
          type: WatchCommandType.completeSet,
          sessionId: workout.workoutId,
          setId: 's1',
        ),
      );
      await flush();
      expect((await readActive()).exercises.single.sets[0].weightKg, isNull);
    });

    test('Beenden ohne Fehlwerte beendet das Training', () async {
      final workout = await seedStrength(const [
        LoggedSet(setId: 's1', weightKg: 80, repetitions: 8),
      ]);
      coordinator.activate();
      await flush();
      training.now = training.now.add(const Duration(minutes: 40));

      watch.send(
        WatchCommand(type: WatchCommandType.end, sessionId: workout.workoutId),
      );
      await flush();

      expect(await training.repository.readActiveWorkout(), isNull);
      expect(active.active, isNull);
      expect(openedWorkouts, isEmpty);
      expect(watch.last, WatchState.idle);
    });

    test(
      'Beenden mit Fehlwerten öffnet das Training für die Rückfrage',
      () async {
        final workout = await seedStrength(emptySets);
        coordinator.activate();
        await flush();

        watch.send(
          WatchCommand(
            type: WatchCommandType.end,
            sessionId: workout.workoutId,
          ),
        );
        await flush();

        expect(await training.repository.readActiveWorkout(), isNotNull);
        expect(openedWorkouts, [workout.workoutId]);
        expect(active.takeFinishRequest(workout.workoutId), isTrue);
      },
    );

    test('Beenden mit offenem Trainingsscreen fragt dort erst, wenn die '
        'Shell ihn nach vorn geholt hat', () async {
      final workout = await seedStrength(const [
        LoggedSet(setId: 's1', weightKg: 80, repetitions: 8),
      ]);
      var finishes = 0;
      active.attachScreen(
        WorkoutScreenLink(
          workoutId: workout.workoutId,
          applyPreviousValues: (_, _) async => true,
          applySetValues: (_, _, _, {onlyEmpty = false}) async => true,
          finish: () async => finishes++,
        ),
      );
      coordinator.activate();
      await flush();

      watch.send(
        WatchCommand(type: WatchCommandType.end, sessionId: workout.workoutId),
      );
      await flush();

      // Nicht direkt: Das Nach-vorn-Holen schlösse den Dialog wieder.
      expect(finishes, 0);
      expect(openedWorkouts, [workout.workoutId]);
      expect(await training.repository.readActiveWorkout(), isNotNull);

      active.deliverFinishRequest(workout.workoutId);
      expect(finishes, 1);
      active.deliverFinishRequest(workout.workoutId);
      expect(finishes, 1);
    });

    test('Satzpunkte folgen dem Abhaken am iPhone (#821)', () async {
      final workout = await seedStrength(const [
        LoggedSet(setId: 's1', weightKg: 80, repetitions: 8),
        LoggedSet(setId: 's2', weightKg: 80, repetitions: 8),
        LoggedSet(setId: 's3'),
        LoggedSet(setId: 's4'),
      ]);
      coordinator.activate();
      await flush();

      expect(watch.last?.set?.position, 3);
      expect(watch.last?.set?.count, 4);
      expect(watch.last?.set?.done, [true, true, false, false]);
      expect(watch.last?.set?.nextIsNewExercise, isFalse);

      final block = workout.exercises.single;
      await training.repository.saveWorkout(
        workout.copyWith(
          exercises: [
            block.copyWith(
              sets: [
                ...block.sets.take(2),
                block.sets[2].copyWith(
                  weightKg: () => 80,
                  repetitions: () => 8,
                ),
                block.sets[3],
              ],
            ),
          ],
        ),
      );
      await active.load();
      await flush();

      expect(watch.last?.set?.position, 4);
      expect(watch.last?.set?.done, [true, true, true, false]);
      expect(watch.last?.set?.setLabel, 'Satz 4 von 4');
    });

    test('ein Aufwärmsatz ist als solcher markiert', () async {
      await seedStrength(const [
        LoggedSet(setId: 'w1', setType: SetType.warmup),
        LoggedSet(setId: 's1'),
      ]);
      coordinator.activate();
      await flush();

      expect(watch.last?.set?.isWarmup, isTrue);
      expect(watch.last?.set?.setId, 'w1');
    });

    test(
      'nach der letzten Bankdrücken-Serie kommt die nächste Übung',
      () async {
        await training.seedWorkout(
          title: 'Beine',
          start: DateTime.utc(2026, 10, 10, 8),
          end: DateTime.utc(2026, 10, 10, 9),
          blocks: [
            _squat(const [
              LoggedSet(setId: 'old-q1', weightKg: 100, repetitions: 5),
            ]),
          ],
        );
        await training.seedWorkout(
          title: 'Ganzkörper',
          start: DateTime.utc(2026, 10, 18, 9),
          blocks: [
            _bench(const [
              LoggedSet(setId: 'b1', weightKg: 80, repetitions: 8),
            ]),
            _squat(const [LoggedSet(setId: 'q1')]),
          ],
        );
        await active.load();
        coordinator.activate();
        await flush();

        final set = watch.last!.set!;
        expect(set.exerciseName, 'Kniebeuge');
        expect(set.targetText, '100 kg × 5');
        expect(set.nextIsNewExercise, isTrue);
        expect(set.done, [false]);

        // Läuft die Eingabe des Bankdrücken-Satzes noch, ist er der offene
        // Satz und kein Übungswechsel.
        final workout = (await training.repository.readActiveWorkout())!;
        active.holdPendingSet(workout.workoutId, 'b1');
        await flush();

        expect(watch.last?.set?.exerciseName, 'Bankdrücken');
        expect(watch.last?.set?.nextIsNewExercise, isFalse);
        expect(watch.last?.set?.done, [false]);
      },
    );

    test('alle Sätze erledigt und leeres Training', () async {
      await seedStrength(const [
        LoggedSet(setId: 's1', weightKg: 80, repetitions: 8),
      ]);
      coordinator.activate();
      await flush();

      expect(watch.last?.set, isNull);
      expect(watch.last?.hasSets, isTrue);
      expect(watch.last?.allSetsDone, isTrue);

      final workout = (await training.repository.readActiveWorkout())!;
      await training.repository.saveWorkout(workout.copyWith(exercises: []));
      await active.load();
      await flush();

      expect(watch.last?.kind, WatchSessionKind.strength);
      expect(watch.last?.set, isNull);
      expect(watch.last?.hasSets, isFalse);
      expect(watch.last?.allSetsDone, isFalse);
    });

    test('zeigt die gezählte Uhrenergie gerundet und höchstens alle 10 s '
        'neu', () async {
      final workout = await seedStrength(emptySets);
      await replaceActive(
        ActiveWorkoutController(
          training.repository,
          watchEnergyRecorders: WorkoutWatchEnergyRecorderFactory(
            platform: cardio.platform,
            drafts: WorkoutWatchMetricsDrafts(training.store),
            autoPoll: false,
            clock: () => training.now,
          ),
        ),
      );
      await active.load();
      coordinator.activate();
      await flush();
      expect(watch.last?.activeEnergyKcal, isNull);

      Future<void> watchReports(int minutes, double kcal) async {
        final at = workout.startedAtUtc.add(Duration(minutes: minutes));
        training.now = at;
        cardio.platform.watchMetrics = WatchMetricsReading(
          sessionId: workout.workoutId,
          atUtc: at,
          activeEnergyKcal: kcal,
        );
        await active.watchEnergyForFinish(workout.workoutId);
        await flush();
      }

      cardio.now = cardio.now.add(const Duration(seconds: 30));
      await watchReports(20, 164.4);
      expect(watch.last?.activeEnergyKcal, 164);

      cardio.now = cardio.now.add(const Duration(seconds: 4));
      await watchReports(21, 166.2);
      expect(watch.last?.activeEnergyKcal, 164);

      cardio.now = cardio.now.add(const Duration(seconds: 6));
      coordinator.resync();
      await flush();
      expect(watch.last?.activeEnergyKcal, 166);
    });

    group('Pausentimer von der Uhr', () {
      late RestTimerFixture timers;

      setUp(() async {
        timers = RestTimerFixture();
        await replaceActive(activeWorkoutWithTimers(training, timers));
      });

      Future<Workout> startRest() async {
        final workout = await seedStrength(emptySets);
        coordinator.activate();
        await flush();
        await active.restTimer!.start();
        await flush();
        return workout;
      }

      WatchCommand adjust(String sessionId, int delta) => WatchCommand(
        type: WatchCommandType.adjustRest,
        sessionId: sessionId,
        deltaSeconds: delta,
      );

      test('„+15 s“ verlängert die laufende Pause', () async {
        final workout = await startRest();
        final before = active.restTimer!.remainingSeconds;
        final endsAt = watch.last!.rest!.endsAtUtc!;

        watch.send(adjust(workout.workoutId, 15));
        await flush();

        expect(active.restTimer!.remainingSeconds, before + 15);
        expect(
          watch.last?.rest?.endsAtUtc,
          endsAt.add(const Duration(seconds: 15)),
        );
      });

      test('„Pause beenden“ beendet den Timer wie ✕', () async {
        final workout = await startRest();
        expect(watch.last?.rest, isNotNull);

        watch.send(
          WatchCommand(
            type: WatchCommandType.endRest,
            sessionId: workout.workoutId,
          ),
        );
        await flush();

        expect(active.restTimer!.phase, RestTimerPhase.ready);
        expect(watch.last?.rest, isNull);
        expect(watch.last?.set?.canComplete, isTrue);
      });

      test('„−15 s“ kürzt einen angehaltenen Timer', () async {
        final workout = await startRest();
        await active.restTimer!.stop();
        await flush();
        final paused = watch.last!.rest!.pausedRemainingSeconds!;

        watch.send(adjust(workout.workoutId, -15));
        await flush();

        expect(active.restTimer!.phase, RestTimerPhase.paused);
        expect(watch.last?.rest?.pausedRemainingSeconds, paused - 15);
      });

      test('Befehle der Uhr warten auf „Beenden“ (#1208)', () async {
        final workout = await startRest();
        final running = active.restTimer!.state;
        final finishing = Completer<void>();
        final finished = active.editWithoutScreen(
          workout.workoutId,
          () => finishing.future,
        );

        watch.send(adjust(workout.workoutId, 15));
        watch.send(
          WatchCommand(
            type: WatchCommandType.endRest,
            sessionId: workout.workoutId,
          ),
        );
        await flush();
        expect(active.restTimer!.state, running);

        finishing.complete();
        await finished;
        await flush();
        expect(active.restTimer!.phase, RestTimerPhase.ready);
      });

      test('fremde Session-ID, falsche Verschiebung oder kein laufender '
          'Timer ändern nichts', () async {
        final workout = await startRest();
        final running = active.restTimer!.state;

        watch.send(adjust('other', 15));
        watch.send(adjust(workout.workoutId, 60));
        watch.send(
          const WatchCommand(
            type: WatchCommandType.endRest,
            sessionId: 'other',
          ),
        );
        await flush();
        expect(active.restTimer!.state, running);

        await active.restTimer!.close();
        await flush();
        final ready = active.restTimer!.state;
        watch.send(adjust(workout.workoutId, 15));
        await flush();
        expect(active.restTimer!.state, ready);
      });
    });

    group('Kronen-Eingabe (#832)', () {
      /// „Satz erledigt“ der Uhr mit Werten.
      WatchCommand complete(
        Workout workout,
        String setId, {
        double? weightKg,
        int? repetitions,
        DateTime? editedAt,
      }) => WatchCommand(
        type: WatchCommandType.completeSet,
        sessionId: workout.workoutId,
        setId: setId,
        values: WatchSetValues(
          weightKg: weightKg,
          repetitions: repetitions,
          editedAtUtc: editedAt,
        ),
      );

      /// Ändert einen Satz wie eine Eingabe am iPhone zur Zeit [at].
      Future<void> editOnPhone(
        String setId, {
        required DateTime at,
        double? weightKg,
        int? repetitions,
      }) async {
        cardio.now = at;
        final workout = await readActive();
        await training.repository.saveWorkout(
          workout.copyWith(
            exercises: [
              for (final block in workout.exercises)
                block.copyWith(
                  sets: [
                    for (final set in block.sets)
                      if (set.setId == setId)
                        set.copyWith(
                          weightKg: () => weightKg ?? set.weightKg,
                          repetitions: () => repetitions ?? set.repetitions,
                        )
                      else
                        set,
                  ],
                ),
            ],
          ),
        );
        await active.load();
        await flush();
      }

      Future<LoggedSet> setById(String setId) async => (await readActive())
          .exercises
          .expand((block) => block.sets)
          .singleWhere((set) => set.setId == setId);

      Future<void> send(WatchCommand command) async {
        watch.send(command);
        await flush();
      }

      test('ohne Drehung trägt „Satz erledigt“ die Startwerte ein', () async {
        final workout = await seedStrength(emptySets);
        coordinator.activate();
        await flush();

        await send(complete(workout, 's1', weightKg: 80, repetitions: 8));

        final set = await setById('s1');
        expect((set.weightKg, set.repetitions), (80, 8));
        expect(watch.last?.set?.setId, 's2');
      });

      test('eine Wiederholung weniger, RIR und Notiz bleiben', () async {
        final workout = await seedStrength(const [
          LoggedSet(setId: 's1', rir: 2, notes: 'eng gegriffen'),
          LoggedSet(setId: 's2'),
        ]);
        coordinator.activate();
        await flush();

        await send(
          complete(
            workout,
            's1',
            weightKg: 80,
            repetitions: 7,
            editedAt: cardio.now,
          ),
        );

        final set = await setById('s1');
        expect((set.weightKg, set.repetitions), (80, 7));
        expect((set.rir, set.notes), (2, 'eng gegriffen'));
        expect(set.completedAtUtc, isNotNull);
      });

      test('ohne Vorwert bleiben die Felder leer, 40 × 10 von der Uhr gilt '
          'genau', () async {
        final workout = await training.seedWorkout(
          title: 'Rücken',
          start: DateTime.utc(2026, 10, 18, 9),
          blocks: [_bench(emptySets)],
        );
        await active.load();
        coordinator.activate();
        await flush();

        final input = watch.last!.set!.input!;
        expect(input.weightKg, isNull);
        expect(input.repetitions, isNull);
        expect(input.previousText, isNull);
        expect(watch.last?.set?.canComplete, isFalse);

        await send(
          complete(
            workout,
            's1',
            weightKg: 40,
            repetitions: 10,
            editedAt: cardio.now,
          ),
        );
        final set = await setById('s1');
        expect((set.weightKg, set.repetitions), (40, 10));
      });

      test('Startwerte: Wert am iPhone, dann Vorwert, dann letzter erfasster '
          'Satz desselben Satztyps', () async {
        await training.seedWorkout(
          title: 'Rücken',
          start: DateTime.utc(2026, 10, 18, 9),
          blocks: [
            _bench(const [
              LoggedSet(
                setId: 'w1',
                setType: SetType.warmup,
                weightKg: 40,
                repetitions: 10,
              ),
              LoggedSet(setId: 's1'),
            ]),
          ],
        );
        await active.load();
        coordinator.activate();
        await flush();
        // Ein Aufwärmsatz belegt den Arbeitssatz nicht vor.
        expect(watch.last?.set?.input?.weightKg, isNull);

        final workout = await readActive();
        final block = workout.exercises.single;
        await training.repository.saveWorkout(
          workout.copyWith(
            exercises: [
              block.copyWith(
                sets: [
                  ...block.sets,
                  const LoggedSet(setId: 's2'),
                ],
              ),
            ],
          ),
        );
        await active.load();
        await editOnPhone('s1', at: cardio.now, weightKg: 60, repetitions: 8);
        expect(watch.last?.set?.setId, 's2');
        var input = watch.last!.set!.input!;
        expect((input.weightKg, input.repetitions), (60, 8));
        expect(input.previousText, isNull);

        await editOnPhone('s2', at: cardio.now, repetitions: 10);
        input = watch.last!.set!.input!;
        expect((input.weightKg, input.repetitions), (60, 10));

        // Ohne Drehen trägt „Satz erledigt“ die Startwerte ein.
        await send(complete(workout, 's2', weightKg: 60, repetitions: 10));
        final set = await setById('s2');
        expect((set.weightKg, set.repetitions), (60, 10));
      });

      test(
        'Übungsart und Einheit gehen mit, ohne Gewicht kein Startgewicht',
        () async {
          await training.seedWorkout(
            title: 'Klimmzüge',
            start: DateTime.utc(2026, 10, 10, 8),
            end: DateTime.utc(2026, 10, 10, 9),
            blocks: [
              _pullUps(const [
                LoggedSet(setId: 'old-p1', weightKg: 5, repetitions: 10),
              ]),
            ],
          );
          await training.seedWorkout(
            title: 'Rücken',
            start: DateTime.utc(2026, 10, 18, 9),
            blocks: [
              _pullUps(const [LoggedSet(setId: 'p1')]),
            ],
          );
          training.repository.preferences.weightUnit.value = WeightUnit.lbs;
          await active.load();
          coordinator.activate();
          await flush();

          final input = watch.last!.set!.input!;
          expect(input.exerciseKind, ExerciseKind.bodyweightOnly);
          expect(input.weightUnit, WeightUnit.lbs);
          expect(input.weightKg, isNull);
          expect(input.repetitions, 10);
          expect(input.previousText, '10 Wdh.');

          // Ein Gewicht der Uhr zählt bei Übungen ohne Gewicht nicht.
          final workout = await readActive();
          await send(
            complete(
              workout,
              'p1',
              weightKg: 20,
              repetitions: 9,
              editedAt: cardio.now,
            ),
          );
          final set = await setById('p1');
          expect((set.weightKg, set.repetitions), (null, 9));
        },
      );

      test('ein Pfund-Konto speichert 176 lbs genau', () async {
        final workout = await seedStrength(emptySets);
        training.repository.preferences.weightUnit.value = WeightUnit.lbs;
        coordinator.activate();
        await flush();
        expect(watch.last?.set?.input?.weightUnit, WeightUnit.lbs);

        await send(
          complete(
            workout,
            's1',
            weightKg: 176 / poundsPerKilogram,
            repetitions: 8,
            editedAt: cardio.now,
          ),
        );
        final set = await setById('s1');
        expect(formatWeight(set.weightKg!, WeightUnit.lbs), '176');
      });

      test('ungültige Werte verwerfen den ganzen Befehl', () async {
        final workout = await seedStrength(emptySets);
        coordinator.activate();
        await flush();

        for (final (weightKg, repetitions) in [
          (80.0, 0),
          (80.0, 10001),
          (80.0, null),
          (-0.5, 8),
          (10000.5, 8),
          (double.nan, 8),
          (double.infinity, 8),
        ]) {
          await send(
            complete(
              workout,
              's1',
              weightKg: weightKg,
              repetitions: repetitions,
              editedAt: cardio.now,
            ),
          );
        }
        final set = await setById('s1');
        expect((set.weightKg, set.repetitions), (null, null));
        expect(watch.last?.set?.setId, 's1');
      });

      test('eine iPhone-Änderung nach der Drehung gilt, die Uhr füllt nur '
          'leere Felder', () async {
        final workout = await seedStrength(emptySets);
        coordinator.activate();
        await flush();
        final turned = cardio.now;
        final changed = turned.add(const Duration(seconds: 5));

        await editOnPhone('s1', at: changed, repetitions: 10);
        expect(watch.last?.set?.input?.valuesChangedAtUtc, changed.toUtc());
        expect(watch.last?.set?.input?.repetitions, 10);

        await send(
          complete(
            workout,
            's1',
            weightKg: 82.5,
            repetitions: 7,
            editedAt: turned,
          ),
        );
        final set = await setById('s1');
        expect((set.weightKg, set.repetitions), (82.5, 10));
      });

      test('eine Drehung nach der iPhone-Änderung gilt, gleiche Zeit gilt '
          'für das iPhone', () async {
        final workout = await seedStrength(emptySets);
        coordinator.activate();
        await flush();
        final changed = cardio.now.add(const Duration(seconds: 5));
        await editOnPhone('s1', at: changed, weightKg: 70, repetitions: 10);
        // s1 ist jetzt erfasst; s2 bekommt die iPhone-Änderung.
        await editOnPhone('s2', at: changed, repetitions: 12);

        await send(
          complete(
            workout,
            's2',
            weightKg: 82.5,
            repetitions: 7,
            editedAt: changed,
          ),
        );
        // Gleiche Zeit: Die iPhone-Wiederholungen bleiben, nur das leere
        // Gewicht kommt von der Uhr.
        var set = await setById('s2');
        expect((set.weightKg, set.repetitions), (82.5, 12));

        await editOnPhone('s3', at: changed, repetitions: 12);
        await send(
          complete(
            workout,
            's3',
            weightKg: 82.5,
            repetitions: 7,
            editedAt: changed.add(const Duration(seconds: 1)),
          ),
        );
        set = await setById('s3');
        expect((set.weightKg, set.repetitions), (82.5, 7));
      });

      test('ein erfasster Satz übernimmt nur eine neuere Drehung, seine '
          'Satzzeit bleibt', () async {
        final recordedAt = DateTime.utc(2026, 10, 18, 9, 5);
        final workout = await seedStrength([
          LoggedSet(
            setId: 's1',
            weightKg: 80,
            repetitions: 8,
            completedAtUtc: recordedAt,
          ),
          const LoggedSet(setId: 's2'),
        ]);
        coordinator.activate();
        await flush();
        final changed = cardio.now.add(const Duration(seconds: 5));
        await editOnPhone('s1', at: changed, repetitions: 9);

        for (final editedAt in [null, changed]) {
          await send(
            complete(
              workout,
              's1',
              weightKg: 80,
              repetitions: 6,
              editedAt: editedAt,
            ),
          );
          expect((await setById('s1')).repetitions, 9);
        }

        await send(
          complete(
            workout,
            's1',
            weightKg: 80,
            repetitions: 6,
            editedAt: changed.add(const Duration(seconds: 1)),
          ),
        );
        final set = await setById('s1');
        expect((set.weightKg, set.repetitions), (80, 6));
        expect(set.completedAtUtc, recordedAt);
        expect(watch.last?.set?.setId, 's2');
      });

      test('fremde Session und ein Satz, der weder offen noch erfasst ist, '
          'ändern nichts', () async {
        final workout = await seedStrength(emptySets);
        coordinator.activate();
        await flush();

        await send(complete(workout, 's3', weightKg: 80, repetitions: 8));
        watch.send(
          const WatchCommand(
            type: WatchCommandType.completeSet,
            sessionId: 'other',
            setId: 's1',
            values: WatchSetValues(weightKg: 80, repetitions: 8),
          ),
        );
        await flush();

        final sets = (await readActive()).exercises.single.sets;
        expect(sets.every((set) => set.repetitions == null), isTrue);
      });

      test('ein Satz mit laufender Eingabe am iPhone endet und speichert '
          'nach „Letzte Änderung gilt“ (#816)', () async {
        final workout = await seedStrength(emptySets);
        final model = WorkoutViewModel(
          repository: training.repository,
          activeWorkout: active,
          workoutId: workout.workoutId,
        );
        addTearDown(model.dispose);
        await model.load();
        active.attachScreen(
          WorkoutScreenLink(
            workoutId: workout.workoutId,
            applyPreviousValues: model.applyPreviousValues,
            applySetValues: model.applySetValues,
            finish: () async {},
          ),
        );
        coordinator.activate();
        await flush();

        final typed = cardio.now.add(const Duration(seconds: 5));
        cardio.now = typed;
        final blockId = workout.exercises.single.workoutExerciseId;
        await model.setWeight(blockId, 's1', 80, typing: true);
        await model.setRepetitions(blockId, 's1', 12, typing: true);
        await flush();
        expect(active.pendingSetId, 's1');
        expect(watch.last?.set?.setId, 's1');
        expect(watch.last?.set?.input?.valuesChangedAtUtc, typed.toUtc());
        expect(watch.last?.set?.input?.repetitions, 12);

        await send(
          complete(
            workout,
            's1',
            weightKg: 80,
            repetitions: 7,
            editedAt: typed.subtract(const Duration(seconds: 1)),
          ),
        );

        final set = await setById('s1');
        expect((set.weightKg, set.repetitions), (80, 12));
        expect(active.pendingSetId, isNull);
        expect(watch.last?.set?.setId, 's2');
      });

      test(
        'mit offenem Trainingsscreen speichert der Screen die Werte',
        () async {
          final workout = await seedStrength(emptySets);
          final calls = <(String, String, double?, int?, bool)>[];
          active.attachScreen(
            WorkoutScreenLink(
              workoutId: workout.workoutId,
              applyPreviousValues: (_, _) async => true,
              applySetValues:
                  (blockId, setId, values, {onlyEmpty = false}) async {
                    calls.add((
                      blockId,
                      setId,
                      values.weightKg,
                      values.repetitions,
                      onlyEmpty,
                    ));
                    return true;
                  },
              finish: () async {},
            ),
          );
          coordinator.activate();
          await flush();

          await send(
            complete(
              workout,
              's1',
              weightKg: 80,
              repetitions: 7,
              editedAt: cardio.now,
            ),
          );
          expect(calls, [('bench-s1', 's1', 80.0, 7, false)]);
        },
      );
    });

    test('Cardio hat Vorrang vor dem Training', () async {
      await seedStrength(emptySets);
      final draft = await cardio.controller.start();
      coordinator.activate();
      await flush();

      expect(watch.last?.kind, WatchSessionKind.cardio);
      expect(watch.last?.sessionId, draft.sessionId);
    });
  });

  group('Ruhemessung', () {
    test('meldet die Messung an und startet die Watch-App', () async {
      coordinator.activate();
      await flush();

      await coordinator.beginMeasurement('hrv-1');
      await flush();

      expect(access.healthAuthorizationRequests, 1);
      expect(watch.last?.kind, WatchSessionKind.measurement);
      expect(watch.last?.sessionId, 'hrv-1');
      expect(watch.starts, [(WatchWorkoutKind.measurement, null)]);

      coordinator.endMeasurement('hrv-1');
      await flush();
      expect(watch.last, WatchState.idle);
    });

    test('fragt beim nächsten Start nicht erneut', () async {
      coordinator.activate();
      await flush();
      await coordinator.beginMeasurement('hrv-1');
      await flush();
      coordinator.endMeasurement('hrv-1');
      await flush();

      await coordinator.beginMeasurement('hrv-2');
      await flush();

      expect(access.healthAuthorizationRequests, 1);
      expect(watch.last?.sessionId, 'hrv-2');
    });

    test('eine gescheiterte Anfrage hält die Messung nicht auf', () async {
      access.healthAuthorizationError = StateError('sheet');
      coordinator.activate();
      await flush();

      await coordinator.beginMeasurement('hrv-1');
      await flush();

      expect(watch.last?.kind, WatchSessionKind.measurement);
      expect(watch.last?.sessionId, 'hrv-1');
    });

    test('liest SDNN der letzten 24 Stunden gerundet und begrenzt', () async {
      final at = cardio.now;
      expect(await coordinator.readRecentSdnnMs(), isNull);
      expect(watch.hrvSince, at.subtract(const Duration(hours: 24)));

      for (final (value, expected) in [
        (47.6, 48),
        (0.2, 1),
        (412.0, 300),
        (double.nan, null),
      ]) {
        watch.hrv = HeartRateVariabilityReading(sdnnMs: value, endedAtUtc: at);
        expect(await coordinator.readRecentSdnnMs(), expected);
      }
    });
  });
}
