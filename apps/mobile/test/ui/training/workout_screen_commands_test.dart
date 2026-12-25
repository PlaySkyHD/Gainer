import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/native/workout_set_commands.dart';
import 'package:gainer_mobile/data/services/platform/watch_platform.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/workout_screen.dart';

import 'training_test_support.dart';
import 'workout_flow_test_support.dart';

final _bench = WorkoutBlock(
  workoutExerciseId: 'bench',
  sourceExerciseId: 'source-bench',
  exerciseNameSnapshot: 'Bankdrücken',
  exerciseTypeSnapshot: ExerciseKind.strength,
  sets: const [
    LoggedSet(setId: 's1', weightKg: 80, repetitions: 8),
    LoggedSet(setId: 's2'),
  ],
);

/// „Satz erledigt“ von Uhr oder Live-Aktivität neben dem echten
/// Trainingsscreen (#1188): Jeder Weg, der den Screen neu lädt, meldet ihn an,
/// und seine nächste Eingabe überschreibt keinen Satz von außen.
void main() {
  late TrainingHarness harness;
  late ActiveWorkoutController active;
  late WorkoutSetCommands commands;

  setUp(() async {
    harness = await TrainingHarness.create();
    active = ActiveWorkoutController(harness.repository);
    commands = WorkoutSetCommands(
      training: harness.repository,
      activeWorkout: active,
    );
  });

  tearDown(() async {
    active.dispose();
    await harness.dispose();
  });

  Future<SetCommandOutcome> completeSecond(String id) => commands.run(
    id,
    () => commands.complete(
      id,
      's2',
      const WatchSetValues(weightKg: 82.5, repetitions: 6),
    ),
  );

  /// Eine Eingabe im Screen speichert das ganze Training; der Satz von außen
  /// steht danach noch da.
  Future<void> editInScreen(WidgetTester tester, String id) async {
    unawaited(
      active.screenFor(id)!.applySetValues('bench', 's1', (
        weightKg: 85,
        repetitions: 8,
        durationSeconds: null,
        distanceMeters: null,
      )),
    );
    await settle(tester);
    final stored = (await storedWorkout(tester, harness, id))!;
    expect(stored.endedAtUtc, isNull);
    expect(
      stored.exercises.single.sets.map((s) => (s.weightKg, s.repetitions)),
      [(85, 8), (82.5, 6)],
    );
  }

  testWidgets('nach „Erneut laden“ läuft ein Befehl über den Screen', (
    tester,
  ) async {
    final id = await startActiveWorkout(
      tester,
      harness,
      active,
      blocks: [_bench],
    );
    await tester.runAsync(
      () => harness.database.customStatement(
        'ALTER TABLE local_resources RENAME TO local_resources_away',
      ),
    );
    await pumpWorkoutFromHost(tester, harness, active, id);
    expect(active.screenFor(id), isNull);
    await tester.runAsync(
      () => harness.database.customStatement(
        'ALTER TABLE local_resources_away RENAME TO local_resources',
      ),
    );

    await tester.tap(find.text('Erneut laden'));
    await settle(tester);
    expect(active.screenFor(id), isNotNull);

    SetCommandOutcome? outcome;
    unawaited(completeSecond(id).then((value) => outcome = value));
    await settle(tester);
    expect(outcome, SetCommandOutcome.recorded);
    await editInScreen(tester, id);
  });

  testWidgets('ein Befehl direkt nach „Training fortsetzen“ bleibt erhalten', (
    tester,
  ) async {
    final id = await startActiveWorkout(
      tester,
      harness,
      active,
      blocks: [_bench],
    );
    await pumpWorkoutFromHost(tester, harness, active, id);
    await tester.tap(find.text('Beenden'));
    await settle(tester);
    await tester.tap(find.text('Ohne Werte beenden'));
    await settle(tester);
    expect(active.active, isNull);
    // Der Screen darunter zeigt noch den beendeten Stand.
    expect(find.byType(WorkoutScreen, skipOffstage: false), findsOneWidget);

    SetCommandOutcome? outcome;
    void send() {
      if (active.active == null) return;
      active.removeListener(send);
      unawaited(completeSecond(id).then((value) => outcome = value));
    }

    active.addListener(send);
    await tester.tap(find.text('Noch nicht fertig? Training fortsetzen'));
    await settle(tester);

    expect(outcome, SetCommandOutcome.recorded);
    expect(active.screenFor(id), isNotNull);
    await editInScreen(tester, id);
  });
}
