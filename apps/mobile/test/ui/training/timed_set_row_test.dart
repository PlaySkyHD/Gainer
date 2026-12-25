import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/timer/rest_timer_state.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/set_row.dart';
import 'package:gainer_mobile/ui/features/training/workout_screen.dart';

import 'contrast_test_support.dart';
import 'rest_timer_test_support.dart';
import 'training_test_support.dart';
import 'workout_flow_test_support.dart';

/// Satzzeile für Übungen auf Zeit und Strecke (#1189).
LoggedSet _set(String id, {double? kg, int? seconds, int? meters}) =>
    LoggedSet.withValues(
      setId: id,
      values: (
        weightKg: kg,
        repetitions: null,
        durationSeconds: seconds,
        distanceMeters: meters,
      ),
    );

WorkoutBlock _plank(String id, List<LoggedSet> sets) => WorkoutBlock(
  workoutExerciseId: id,
  sourceExerciseId: 'plank',
  exerciseNameSnapshot: 'Unterarmstütz',
  exerciseTypeSnapshot: ExerciseKind.duration,
  sets: sets,
);

WorkoutBlock _walk(String id, List<LoggedSet> sets) => WorkoutBlock(
  workoutExerciseId: id,
  sourceExerciseId: 'walk',
  exerciseNameSnapshot: 'Farmer’s Walk',
  exerciseTypeSnapshot: ExerciseKind.carry,
  sets: sets,
);

/// Eingabefeld mit diesem VoiceOver-Namen; die Kopfzeile trägt ihn auch, ist
/// für VoiceOver aber ausgeblendet.
Finder _input(String label) => find.descendant(
  of: labelled(label),
  matching: find.byType(CupertinoTextField),
);

void main() {
  late TrainingHarness harness;
  late ActiveWorkoutController active;

  setUp(() async {
    harness = await TrainingHarness.create();
    active = ActiveWorkoutController(harness.repository);
  });

  tearDown(() async {
    active.dispose();
    await harness.dispose();
  });

  Future<void> seedPrevious(WidgetTester tester) => tester.runAsync(
    () => harness.seedWorkout(
      title: 'Rumpf',
      start: DateTime.utc(2026, 10, 10, 8),
      end: DateTime.utc(2026, 10, 10, 9),
      blocks: [
        _plank('old-plank', [_set('o1', seconds: 60)]),
        _walk('old-walk', [_set('o2', kg: 32, meters: 40)]),
      ],
    ),
  );

  Future<String> open(WidgetTester tester, List<WorkoutBlock> blocks) async {
    final id = await startActiveWorkout(
      tester,
      harness,
      active,
      blocks: blocks,
    );
    await pumpWorkoutFromHost(tester, harness, active, id);
    return id;
  }

  Future<LoggedSet> storedSet(WidgetTester tester, String id) async =>
      (await storedWorkout(tester, harness, id))!.exercises.single.sets.first;

  testWidgets('Haltezeit: nur Sekunden, Vorwert, tippen und abhaken', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await seedPrevious(tester);
    final id = await open(tester, [
      _plank('b1', const [LoggedSet(setId: 's1')]),
    ]);

    expect(find.byType(CupertinoTextField), findsOneWidget);
    expect(_input('Sekunden'), findsOneWidget);
    expect(find.text('zuletzt 1:00 min'), findsOneWidget);
    final field = tester.widget<CupertinoTextField>(
      find.byType(CupertinoTextField),
    );
    expect(field.placeholder, '60');

    await tester.enterText(find.byType(CupertinoTextField), '4,5');
    await leaveSetField(tester);
    expect(find.text('1 bis 7200'), findsOneWidget);
    expect((await storedSet(tester, id)).durationSeconds, isNull);

    await tester.enterText(find.byType(CupertinoTextField), '45');
    await leaveSetField(tester);
    final stored = await storedSet(tester, id);
    expect(stored.values, _set('s1', seconds: 45).values);
    expect(stored.completedAtUtc, isNotNull);
    await finishConfirmation(tester);
    semantics.dispose();
  });

  testWidgets('Tragen: der Haken übernimmt Gewicht und Strecke', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await seedPrevious(tester);
    final id = await open(tester, [
      _walk('b1', const [LoggedSet(setId: 's1')]),
    ]);

    expect(find.byType(CupertinoTextField), findsNWidgets(3));
    expect(_input('Meter'), findsOneWidget);
    expect(_input('Sekunden'), findsOneWidget);
    expect(find.text('zuletzt 32 kg · 40 m'), findsOneWidget);

    await tester.tap(labelled('Satz 1, Vorwert übernehmen'));
    await settle(tester);
    expect(
      (await storedSet(tester, id)).values,
      _set('s1', kg: 32, meters: 40).values,
    );
    await finishConfirmation(tester);
    semantics.dispose();
  });

  testWidgets('Stoppuhr schreibt erst beim Übernehmen', (tester) async {
    await seedPrevious(tester);
    final id = await open(tester, [
      _plank('b1', const [LoggedSet(setId: 's1')]),
    ]);

    await tester.tap(find.byKey(const ValueKey('set-stopwatch-s1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Ziel 1:00 min'), findsOneWidget);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 1100)),
    );
    await tester.pump(const Duration(milliseconds: 250));
    expect((await storedSet(tester, id)).durationSeconds, isNull);

    await tester.tap(find.text('Anhalten'));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('set-stopwatch-apply')));
    await settle(tester);
    expect((await storedSet(tester, id)).durationSeconds, greaterThan(0));
    await finishConfirmation(tester);
  });

  testWidgets('Stoppuhr beendet eine laufende Pause', (tester) async {
    final fixture = RestTimerFixture();
    final timed = activeWorkoutWithTimers(harness, fixture);
    addTearDown(() {
      fixture.disposeControllers();
      timed.dispose();
    });
    final id = await startActiveWorkout(
      tester,
      harness,
      timed,
      blocks: [
        _plank('b1', const [LoggedSet(setId: 's1')]),
      ],
    );
    await pumpWorkoutFromHost(tester, harness, timed, id);
    await tester.runAsync(timed.restTimer!.start);
    await tester.pump();
    expect(timed.restTimer!.phase, RestTimerPhase.running);

    await tester.tap(find.byKey(const ValueKey('set-stopwatch-s1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byKey(const ValueKey('set-stopwatch-apply')), findsOneWidget);
    expect(timed.restTimer!.phase, RestTimerPhase.ready);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('VoiceOver nennt das Gewichtsfeld beim Namen', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester, [
      _walk('b1', const [LoggedSet(setId: 's1')]),
    ]);

    expect(_input('Gewicht in Kilogramm'), findsOneWidget);
    expect(_input('Meter'), findsOneWidget);
    expect(_input('Sekunden'), findsOneWidget);
    semantics.dispose();
  });

  for (final scale in [1.3, 1.5, 2.0]) {
    testWidgets('drei Felder auf 320 pt bei Textgröße $scale', (tester) async {
      final focus = {for (final field in SetField.values) field: FocusNode()};
      addTearDown(() {
        for (final node in focus.values) {
          node.dispose();
        }
      });
      await tester.pumpWidget(
        inPalette(
          brightness: Brightness.light,
          highContrast: false,
          Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: SizedBox(
                width: 288,
                child: SetRow(
                  loggedSet: _set(
                    's1',
                    kg: 102.5,
                    meters: 10000,
                    seconds: 7200,
                  ),
                  previous: _set('p1', kg: 102.5, meters: 10000),
                  label: '1',
                  kind: ExerciseKind.carry,
                  unit: WeightUnit.kg,
                  showRir: true,
                  current: true,
                  focusOf: (field) => focus[field]!,
                  onChanged: (_, _) {},
                  onStopwatch: () {},
                  status: SetStatusActions(applyPrevious: () {}),
                  onNotesTap: () {},
                  menuSections: const [],
                ),
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Stoppuhr'), findsOneWidget);
      // RIR gehört zu Wiederholungen und fehlt hier auch mit Einstellung.
      expect(find.byType(CupertinoTextField), findsNWidgets(3));
    });
  }

  testWidgets('Übungskarten auf Zeit und mit Strecke', (tester) async {
    await seedPrevious(tester);
    final id = await startActiveWorkout(
      tester,
      harness,
      active,
      blocks: [
        _plank('b1', [_set('s1', seconds: 60), const LoggedSet(setId: 's2')]),
        _walk('b2', const [LoggedSet(setId: 's3'), LoggedSet(setId: 's4')]),
      ],
    );
    tester.view
      ..physicalSize = const Size(393, 852)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      trainingTestApp(
        home: WorkoutScreen(
          repository: harness.repository,
          activeWorkout: active,
          workoutId: id,
        ),
      ),
    );
    await settle(tester);

    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(WorkoutScreen),
      matchesGoldenFile('goldens/workout_timed_blocks_light.png'),
    );
  }, tags: ['golden']);
}
