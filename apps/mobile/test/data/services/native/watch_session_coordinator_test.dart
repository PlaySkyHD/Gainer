import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/health/health_authorization.dart';
import 'package:gainer_mobile/data/services/native/watch_session_coordinator.dart';
import 'package:gainer_mobile/data/services/platform/watch_platform.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_zones.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';

import '../../../support/fake_health_platform.dart';
import '../../../support/fake_watch_platform.dart';
import '../../../ui/cardio/cardio_test_support.dart';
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

  setUp(() async {
    watch = FakeWatchPlatform();
    access = FakeHealthPlatform();
    cardio = await CardioHarness.create(watch: watch);
    training = await TrainingHarness.create(now: cardio.now);
    active = ActiveWorkoutController(training.repository);
    openedCardio = 0;
    openedWorkouts.clear();
    coordinator = WatchSessionCoordinator(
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
          targetText: '80 kg × 8',
        ),
      );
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

      active.holdPendingSet(workout.workoutId, null);
      await flush();

      expect(watch.last?.set?.setLabel, 'Satz 2 von 3');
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
