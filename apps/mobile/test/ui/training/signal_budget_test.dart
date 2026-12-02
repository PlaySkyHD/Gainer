import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/timer/rest_timer_state.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/compact_training_bar.dart';
import 'package:gainer_mobile/ui/features/training/rest_timer_bar.dart';
import 'package:gainer_mobile/ui/features/training/rest_timer_sheet.dart';
import 'package:gainer_mobile/ui/features/training/training_home_screen.dart';
import 'package:gainer_mobile/ui/features/training/workout_screen.dart';
import 'package:gainer_mobile/ui/features/training/workout_summary_screen.dart';

import '../core/signal_budget.dart';
import 'rest_timer_test_support.dart';
import 'training_test_support.dart';

/// Übung mit [sets] Sätzen; die ersten [done] sind mit 75 kg × 8 erfasst.
WorkoutBlock _bench({required int sets, required int done}) => WorkoutBlock(
  workoutExerciseId: 'bench',
  sourceExerciseId: 'bench-source',
  exerciseNameSnapshot: 'Bankdrücken',
  exerciseTypeSnapshot: ExerciseKind.strength,
  sets: [
    for (var i = 0; i < sets; i++)
      i < done
          ? LoggedSet(setId: 'bench-$i', weightKg: 75, repetitions: 8)
          : LoggedSet(setId: 'bench-$i'),
  ],
);

/// Signal-Zählung im Training (Spec 1, 9.3, 12.1 Punkt 4): höchstens vier
/// Signalgruppen und eine Signaltaste. Die erledigten Haken einer Übung
/// zählen als eine Gruppe.
void main() {
  late TrainingHarness harness;
  late RestTimerFixture fixture;
  late ActiveWorkoutController active;

  setUp(() async {
    harness = await TrainingHarness.create();
    fixture = RestTimerFixture();
    active = activeWorkoutWithTimers(harness, fixture);
  });

  tearDown(() async {
    active.dispose();
    fixture.disposeControllers();
    await harness.dispose();
  });

  Future<String> seed(List<WorkoutBlock> blocks) async {
    final workout = await harness.seedWorkout(
      title: 'Ganzkörper A',
      start: DateTime.utc(2026, 10, 17, 8),
      blocks: blocks,
    );
    await active.load();
    return workout.workoutId;
  }

  /// Hoch genug, dass alle fünf Satzzeilen und die Pausenleiste im Bild
  /// liegen.
  Future<void> pump(WidgetTester tester, String workoutId) async {
    tester.view.physicalSize = const Size(393, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      trainingTestApp(
        home: WorkoutScreen(
          repository: harness.repository,
          activeWorkout: active,
          workoutId: workoutId,
        ),
      ),
    );
    await settle(tester);
  }

  testWidgets('frisch gestartet: nur die Satznummer, keine Signaltaste', (
    tester,
  ) async {
    final id = await tester.runAsync(() => seed([_bench(sets: 3, done: 0)]));
    await pump(tester, id!);

    final budget = countSignalSurfaces(tester);
    expect(budget.running, 1, reason: '$budget');
    expect(budget.keys, 0, reason: '„Pause starten“ ist noch tonal');
    expectSignalBudget(tester);
  });

  testWidgets('nach einem Satz: Haken, Satznummer und „Pause starten“', (
    tester,
  ) async {
    final id = await tester.runAsync(() => seed([_bench(sets: 3, done: 2)]));
    // Ein Satz ist seit der letzten Pause erfasst: „Pause starten“ ist die
    // Signaltaste.
    active.rememberRestSuggested(id!, true);
    await pump(tester, id);

    final budget = countSignalSurfaces(tester);
    expect(budget.groups, 3, reason: '$budget');
    expect(budget.keys, 1, reason: '$budget');
    expectSignalBudget(tester);
  });

  testWidgets('5 Sätze, 4 erledigt, mit Pause: 3 Gruppen, keine Taste', (
    tester,
  ) async {
    final id = await tester.runAsync(() => seed([_bench(sets: 5, done: 4)]));
    await pump(tester, id!);
    await tester.runAsync(() => active.restTimer!.startShortcut(180));
    await settle(tester);
    expect(find.byType(RestTimerBar), findsOneWidget);

    // Alle vier Haken sind sichtbar und zählen als eine Gruppe.
    final checks = find.byWidgetPredicate(
      (widget) => widget is GainerSignalSurface && widget.group == 'sets-bench',
    );
    expect(checks, findsNWidgets(4));
    final budget = countSignalSurfaces(tester);
    expect(budget.groups, 3, reason: '$budget');
    expect(budget.progress, 1, reason: 'Pausenbalken');
    expect(budget.running, 2, reason: 'Haken und Satznummer');
    expect(budget.keys, 0, reason: 'Während der Pause keine Signaltaste');
    expectSignalBudget(tester);
  });

  testWidgets('Trainings-Tab: Tagebuch ohne Signalfläche', (tester) async {
    await tester.runAsync(
      () => harness.seedWorkout(
        title: 'Ganzkörper A',
        start: DateTime.utc(2026, 10, 16, 8),
        end: DateTime.utc(2026, 10, 16, 9),
        blocks: [_bench(sets: 3, done: 3)],
      ),
    );
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      trainingTestApp(
        home: TrainingHomeScreen(
          repository: harness.repository,
          activeWorkout: active,
        ),
      ),
    );
    await settle(tester);

    final budget = countSignalSurfaces(tester);
    expect(budget.groups, 0, reason: '$budget');
    expectSignalBudget(tester);
  });

  testWidgets('Zusammenfassung: höchstens eine Signaltaste', (tester) async {
    final workout = await tester.runAsync(
      () => harness.seedWorkout(
        title: 'Ganzkörper A',
        start: DateTime.utc(2026, 10, 17, 8),
        end: DateTime.utc(2026, 10, 17, 9),
        blocks: [_bench(sets: 3, done: 3)],
      ),
    );
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      trainingTestApp(
        home: WorkoutSummaryScreen(
          repository: harness.repository,
          workoutId: workout!.workoutId,
        ),
      ),
    );
    await settle(tester);

    expectSignalBudget(tester);
  });

  testWidgets('minimiertes Training: kein Signal, „Pause starten“ fehlt', (
    tester,
  ) async {
    await tester.runAsync(() => seed([_bench(sets: 3, done: 1)]));
    await tester.pumpWidget(
      trainingTestApp(
        home: CupertinoPageScaffold(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: CompactTrainingBar(
              activeWorkout: active,
              repository: harness.repository,
              clock: () => DateTime.utc(2026, 10, 17, 8, 12, 5),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expectSignalBudget(tester);
  });

  testWidgets('Pausentimer-Sheet bereit: ▶ Start ist die Signaltaste', (
    tester,
  ) {
    return runRestTimerTest((timers) async {
      final controller = timers.controllerFor();
      await controller.load();
      await tester.pumpWidget(
        trainingTestApp(
          home: Align(
            alignment: Alignment.bottomCenter,
            child: RestTimerSheet(controller: controller),
          ),
        ),
      );
      expect(controller.phase, RestTimerPhase.ready);
      final budget = countSignalSurfaces(tester);
      expect(budget.keys, 1, reason: '$budget');
      expect(budget.progress, 1, reason: 'Segmentskala');
      expectSignalBudget(tester);

      await controller.start();
      await tester.pump();
      expect(countSignalSurfaces(tester).keys, 0, reason: 'Anhalten neutral');
    });
  });
}
