import 'dart:async';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/health/health_authorization.dart';
import 'package:gainer_mobile/data/services/auth/mobile_auth_controller.dart'
    show AccountScope;
import 'package:gainer_mobile/data/services/native/watch_session_coordinator.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/data/services/platform/watch_platform.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/workout_screen.dart';

import '../../../integration_test/ui_design_fixture.dart'
    show UiDesignFixture, createUiDesignFixture;
import '../../support/fake_health_platform.dart';
import '../../support/fake_watch_platform.dart';
import '../cardio/cardio_test_support.dart'
    show CardioHarness, FakeHeartRate, phoneSize;
import 'training_test_support.dart';

const _askTitle = 'Training beenden?';

/// Grenze je Test mit Shell. Der Standard von 10 Minuten greift zu spät: Das
/// Limit von 12 Minuten für den ganzen CI-Job bricht vorher ab, ohne den
/// hängenden Test zu nennen (#1370).
const _shellTimeout = Timeout(Duration(minutes: 2));

WorkoutBlock _bench(List<LoggedSet> sets) => WorkoutBlock(
  workoutExerciseId: 'bench',
  sourceExerciseId: 'source-bench',
  exerciseNameSnapshot: 'Bankdrücken',
  exerciseTypeSnapshot: ExerciseKind.strength,
  sets: sets,
);

/// „Beenden“ der Apple Watch im echten Trainingsscreen unter der echten Shell:
/// Die Shell öffnet bzw. holt den Screen nach vorn, der Screen fragt nach
/// fehlenden Werten wie beim Tipp auf „Beenden“.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('Beenden von der Uhr mit Shell', () {
    late UiDesignFixture fixture;
    late FakeWatchPlatform watch;
    late WatchSessionCoordinator coordinator;
    late Workout workout;

    Future<void> setUpShell(
      WidgetTester tester, {
      bool holdDatabaseLock = false,
    }) async {
      phoneSize(tester);
      final created = await tester.runAsync(createUiDesignFixture);
      if (created == null) throw StateError('Fixture fehlt.');
      fixture = created;
      final account = fixture.account;
      workout = (await tester.runAsync(() async {
        final started = await account.training.startEmpty(title: 'Push B');
        final saved = await account.training.saveWorkout(
          started.copyWith(
            // Zeiten zählen in ganzen Sekunden: Endete das Training in der
            // Sekunde des Starts, lehnte die Prüfung das Beenden ab.
            startedAtUtc: started.startedAtUtc.subtract(
              const Duration(minutes: 5),
            ),
            exercises: [
              _bench(const [
                LoggedSet(setId: 's1', weightKg: 80, repetitions: 8),
                LoggedSet(setId: 's2'),
              ]),
            ],
          ),
        );
        await account.activeWorkout.load();
        return saved;
      }))!;
      watch = FakeWatchPlatform();
      coordinator = WatchSessionCoordinator(
        platform: watch,
        cardio: account.cardioSession,
        activeWorkout: account.activeWorkout,
        training: account.training,
        heartRate: FakeHeartRate(),
        authorization: HealthAuthorization(platform: FakeHealthPlatform()),
        readZones: () async => const [],
        isSessionActive: () => true,
        open: (
          cardio: fixture.controller.shell.requestOpenCardio,
          workout: fixture.controller.shell.requestOpenWorkout,
        ),
      );
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await _runWithFrames(
          tester,
          coordinator.dispose,
          'Der Koordinator endet.',
        );
        await _runWithFrames(
          tester,
          fixture.dispose,
          'Die Testdaten sind geschlossen.',
        );
      });
      await tester.pumpWidget(fixture.app(GainerTheme.light));
      await settle(tester);
      if (holdDatabaseLock) await _holdDatabaseLock(tester, account);
      coordinator.activate();
      await _runWithFrames(
        tester,
        coordinator.settle,
        'Der erste Abgleich mit der Uhr endet.',
      );
    }

    Future<void> openWorkout(WidgetTester tester) async {
      fixture.controller.shell.requestOpenWorkout(workout.workoutId);
      await settle(tester);
      expect(find.byType(WorkoutScreen), findsOneWidget);
    }

    /// „Beenden“ trifft von der Uhr ein und wird ausgeführt.
    Future<void> endFromWatch(WidgetTester tester) async {
      watch.queued.add(
        WatchCommand(type: WatchCommandType.end, sessionId: workout.workoutId),
      );
      await _runWithFrames(
        tester,
        coordinator.drainCommands,
        'Die Befehle der Uhr sind ausgeführt.',
      );
      await settle(tester);
    }

    testWidgets('erster Abgleich endet, während eine Datenbankoperation aus '
        'runAsync die Sperre hält', (tester) async {
      // Wartete `setUpShell` den ersten Abgleich mit `tester.runAsync` ab,
      // hing dieser Test bis zum Timeout von 10 Minuten (#917).
      await setUpShell(tester, holdDatabaseLock: true);

      expect(coordinator.sentState?.kind, WatchSessionKind.strength);
      expect(coordinator.sentState?.sessionId, workout.workoutId);
    }, timeout: _shellTimeout);

    testWidgets('Satz erledigt, während der Screen öffnet, übersteht die '
        'nächste Eingabe im Screen (#1188)', (tester) async {
      await setUpShell(tester);
      final active = fixture.account.activeWorkout;
      final blockId = workout.exercises.single.workoutExerciseId;

      watch.queued.add(
        WatchCommand(
          type: WatchCommandType.completeSet,
          sessionId: workout.workoutId,
          setId: 's2',
          values: const WatchSetValues(weightKg: 80, repetitions: 7),
        ),
      );
      // Der Befehl kommt im selben Frame, in dem der Screen zu laden beginnt.
      Future<void>? commands;
      void sendWhenOpening(Duration _) {
        if (find
            .byType(WorkoutScreen, skipOffstage: false)
            .evaluate()
            .isEmpty) {
          WidgetsBinding.instance.addPostFrameCallback(sendWhenOpening);
          return;
        }
        expect(active.screenFor(workout.workoutId), isNull);
        commands = coordinator.drainCommands();
      }

      WidgetsBinding.instance.addPostFrameCallback(sendWhenOpening);
      fixture.controller.shell.requestOpenWorkout(workout.workoutId);
      await settle(tester);
      expect(commands, isNotNull);
      await _runWithFrames(
        tester,
        () => commands!,
        'Die Befehle der Uhr sind ausgeführt.',
      );
      await settle(tester);

      final screen = active.screenFor(workout.workoutId)!;
      await _runWithFrames(
        tester,
        () => screen.applySetValues(blockId, 's1', (
          weightKg: 82.5,
          repetitions: 8,
          durationSeconds: null,
          distanceMeters: null,
        )),
        'Die Eingabe im Screen ist gespeichert.',
      );
      await settle(tester);

      final sets = active.active!.exercises.single.sets;
      expect(sets.map((set) => (set.weightKg, set.repetitions)), [
        (82.5, 8),
        (80, 7),
      ]);
      await finishConfirmation(tester);
    }, timeout: _shellTimeout);

    testWidgets('offener Screen mit Fehlwerten: die Rückfrage bleibt stehen '
        'und beendet', (tester) async {
      await setUpShell(tester);
      await openWorkout(tester);

      await endFromWatch(tester);
      expect(find.text(_askTitle), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(find.text(_askTitle), findsOneWidget);

      // Ein verfehlter Tipp scheitert sofort, statt nur zu warnen (#1113).
      final fatalBefore = WidgetController.hitTestWarningShouldBeFatal;
      WidgetController.hitTestWarningShouldBeFatal = true;
      addTearDown(
        () => WidgetController.hitTestWarningShouldBeFatal = fatalBefore,
      );
      final finish = find.text('Ohne Werte beenden');
      expect(finish, findsOneWidget);
      await tester.tap(finish);
      await tester.pump();
      final active = await _untilNoActiveWorkout(tester, fixture);
      expect(
        active,
        isNull,
        reason: 'Das Beenden von der Uhr ist gespeichert.',
      );
    }, timeout: _shellTimeout);

    testWidgets('geschlossener Screen mit Fehlwerten: der Screen öffnet sich '
        'und fragt; Weitertrainieren merkt kein Beenden vor', (tester) async {
      await setUpShell(tester);
      expect(find.byType(WorkoutScreen), findsNothing);

      await endFromWatch(tester);

      expect(find.byType(WorkoutScreen), findsOneWidget);
      expect(find.text(_askTitle), findsOneWidget);
      await tester.tap(find.text('Weitertrainieren'));
      await settle(tester);
      expect(find.text(_askTitle), findsNothing);
      Workout? active;
      await _runWithFrames(
        tester,
        () async => active = await fixture.account.training.readActiveWorkout(),
        'Das aktive Training ist gelesen.',
      );
      expect(active, isNotNull);

      fixture.controller.shell.requestOpenWorkout(workout.workoutId);
      await settle(tester);
      expect(find.text(_askTitle), findsNothing);
    }, timeout: _shellTimeout);

    testWidgets('Rückkehr aus dem Hintergrund über die Live Activity verliert '
        'die Rückfrage nicht', (tester) async {
      await setUpShell(tester);
      await openWorkout(tester);
      _moveLifecycle(tester, const [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]);
      await endFromWatch(tester);

      // Die Live Activity holt das Training nach vorn und schließt dabei
      // alles darüber, auch den Dialog.
      _moveLifecycle(tester, const [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]);
      fixture.controller.shell.requestOpenWorkout(workout.workoutId);
      await settle(tester);

      expect(find.byType(WorkoutScreen), findsOneWidget);
      expect(find.text(_askTitle), findsOneWidget);
    }, timeout: _shellTimeout);

    testWidgets('Schließen endet, während eine Transaktion aus der Fake-Zeit '
        'die Sperre hält', (tester) async {
      await setUpShell(tester);
      final database = fixture.account.database;
      // Der Timer läuft in echter Zeit, die Transaktion in der Fake-Zeit: Sie
      // kommt nur mit Frames weiter. Schlösse der Tear-down die Testdaten mit
      // `tester.runAsync`, hinge dieser Test bis zum Timeout (#1370).
      final real = Completer<void>();
      Zone.root.run(
        () => Timer(const Duration(milliseconds: 200), real.complete),
      );
      unawaited(
        database.transaction(() async {
          await real.future;
          await database.customSelect('SELECT 1').get();
        }),
      );
    }, timeout: _shellTimeout);
  });

  group('Puls im Kopf des laufenden Trainings', () {
    late TrainingHarness training;
    late CardioHarness cardio;
    late ActiveWorkoutController active;

    setUp(() async {
      training = await TrainingHarness.create(now: DateTime.now().toUtc());
      cardio = await CardioHarness.create(now: DateTime.now().toUtc());
      active = ActiveWorkoutController(training.repository)
        ..cardio = cardio.feature;
    });

    tearDown(() async {
      active.dispose();
      await cardio.dispose();
      await training.dispose();
    });

    Future<void> open(WidgetTester tester) async {
      phoneSize(tester);
      final workout = await tester.runAsync(() async {
        final started = await training.repository.startEmpty(title: 'Push B');
        await active.load();
        return started;
      });
      await tester.pumpWidget(
        trainingTestApp(
          home: WorkoutScreen(
            repository: training.repository,
            activeWorkout: active,
            workoutId: workout!.workoutId,
          ),
        ),
      );
      await settle(tester);
      await tester.pump(const Duration(seconds: 1));
    }

    testWidgets('zeigt den Puls der verbundenen Quelle', (tester) async {
      cardio.platform
        ..sensorId = appleWatchSensorId
        ..latestBpm = 128
        ..latestAt = DateTime.now().toUtc();
      await open(tester);

      expect(find.byKey(const ValueKey('workout-heart-rate')), findsOneWidget);
      expect(find.text('128 bpm'), findsOneWidget);
    });

    testWidgets('ohne verbundene Quelle zeigt der Kopf keinen Puls', (
      tester,
    ) async {
      cardio.platform
        ..connection = HeartRateConnectionState.idle
        ..latestBpm = 128
        ..latestAt = DateTime.now().toUtc();
      await open(tester);

      expect(find.byKey(const ValueKey('workout-heart-rate')), findsNothing);
      expect(find.textContaining('bpm'), findsNothing);
    });
  });
}

/// Führt [action] des Koordinators aus und wartet begrenzt, bis sie endet.
///
/// Die Arbeit des Koordinators läuft in der Fake-Zeit des Tests.
/// `tester.runAsync(action)` pumpt keine Frames und hängt bis zum
/// Test-Timeout von 10 Minuten, sobald eine Fortsetzung erst in echter Zeit
/// weiterläuft, etwa hinter der Sperre von Drift, während eine
/// Datenbankoperation aus `runAsync` sie hält (#917). Die Schleife wechselt
/// deshalb zwischen echter Zeit und Frames und scheitert nach höchstens
/// 50 Runden (5 Sekunden Fake-Zeit) mit [reason]. Ein Fehler von [action]
/// erscheint danach als Fehler des Tests.
Future<void> _runWithFrames(
  WidgetTester tester,
  Future<void> Function() action,
  String reason,
) async {
  var done = false;
  Object? error;
  StackTrace? stack;
  unawaited(
    Future<void>.sync(action)
        .then<void>(
          (_) {},
          onError: (Object e, StackTrace s) {
            error = e;
            stack = s;
          },
        )
        .whenComplete(() => done = true),
  );
  for (var i = 0; i < 50 && !done; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
  final failure = error;
  if (failure != null) Error.throwWithStackTrace(failure, stack!);
  expect(done, isTrue, reason: reason);
}

/// Wartet begrenzt, bis das Beenden gespeichert ist, und liefert dann `null`
/// als zuletzt gelesenes aktives Training.
///
/// Das Speichern nach der Dialogwahl schreibt in Drift und kommt nur in
/// echter Zeit weiter. Ein einzelnes [settle] reicht auf einem langsamen
/// Runner nicht (#1034). Die Schleife ruft deshalb höchstens 50-mal [settle]
/// auf, wartet je Runde zusätzlich 20 ms echt wie `_settleLogout` und liest
/// danach über [_runWithFrames]: Hält das Speichern aus der Fake-Zeit schon
/// die Sperre von Drift, hinge ein Lesen in `tester.runAsync` bis zum
/// Test-Timeout. Ist nach der letzten Runde noch ein Training aktiv, scheitert
/// der Test mit Rundenzahl, Sichtbarkeit der Rückfrage und `endedAtUtc`. So
/// unterscheidet ein roter Lauf einen Tipp ohne Wirkung von zu langsamem
/// Speichern (#1113).
Future<Workout?> _untilNoActiveWorkout(
  WidgetTester tester,
  UiDesignFixture fixture,
) async {
  const rounds = 50;
  Workout? active;
  for (var i = 0; i < rounds; i++) {
    await settle(tester);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await _runWithFrames(
      tester,
      () async => active = await fixture.account.training.readActiveWorkout(),
      'Das aktive Training ist gelesen.',
    );
    if (active == null) return null;
  }
  final askVisible = find.text(_askTitle).evaluate().isNotEmpty;
  fail(
    'Das Beenden von der Uhr ist gespeichert. Nach $rounds Runden ist das '
    'Training noch aktiv; Rückfrage „$_askTitle“ sichtbar: '
    '${askVisible ? 'ja' : 'nein'}; endedAtUtc: ${active?.endedAtUtc}.',
  );
}

/// Hält die Sperre von Drift 100 ms lang mit einer Transaktion in echter
/// Zeit, wie Arbeit, die ein `runAsync` anstößt und die darüber hinaus
/// läuft. Liest der Koordinator währenddessen in der Fake-Zeit, kommt sein
/// Abgleich erst mit echter Zeit und Frames weiter.
Future<void> _holdDatabaseLock(WidgetTester tester, AccountScope account) =>
    tester.runAsync(() async {
      unawaited(
        account.database.transaction(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        ),
      );
    });

/// Wechselt den App-Zustand schrittweise, wie iOS es meldet.
void _moveLifecycle(WidgetTester tester, List<AppLifecycleState> states) {
  for (final state in states) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
}
