import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/exercise_catalog_model.dart';
import 'package:gainer_mobile/domain/models/training/muscles.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/core/shell/mobile_tab_scaffold.dart';
import 'package:gainer_mobile/ui/core/view_models/mobile_shell_view_model.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/compact_training_bar.dart';
import 'package:gainer_mobile/ui/features/training/training_diary_section.dart';
import 'package:gainer_mobile/ui/features/training/training_home_screen.dart';
import 'package:gainer_mobile/ui/features/training/workout_screen.dart';

import 'training_test_support.dart';
import 'workout_flow_test_support.dart' as flow;

/// Shell-Ausschnitt: Trainings-Tab, ein zweiter Tab und die Trainingsleiste darüber.
Widget _shell(
  TrainingHarness harness,
  ActiveWorkoutController activeWorkout,
  MobileShellViewModel model,
) => MobileTabScaffold(
  model: model,
  compactTrainingBar: CompactTrainingBar(
    activeWorkout: activeWorkout,
    repository: harness.repository,
  ),
  tabBuilder: (context, area) => switch (area) {
    MobileArea.training => TrainingHomeScreen(
      repository: harness.repository,
      activeWorkout: activeWorkout,
    ),
    _ => const CupertinoPageScaffold(
      child: Center(child: Text('Kalender-Inhalt')),
    ),
  },
);

WorkoutBlock _bench(String id, List<LoggedSet> sets) => WorkoutBlock(
  workoutExerciseId: id,
  sourceExerciseId: 'bench',
  exerciseNameSnapshot: 'Bankdrücken',
  exerciseTypeSnapshot: ExerciseKind.strength,
  sets: sets,
);

/// Alle Zahlenfelder der Seite in Lesereihenfolge (Kg, Wdh.).
Finder _field(int index) => find.byType(CupertinoTextField).at(index);

EditableTextState _editable(WidgetTester tester, int index) =>
    tester.state<EditableTextState>(
      find.descendant(of: _field(index), matching: find.byType(EditableText)),
    );

String _text(WidgetTester tester, int index) =>
    _editable(tester, index).widget.controller.text;

bool _hasFocus(WidgetTester tester, int index) =>
    _editable(tester, index).widget.focusNode.hasFocus;

Finder _labelled(String label) => find.byWidgetPredicate(
  (widget) => widget is Semantics && widget.properties.label == label,
);

Finder _diaryRow(String title) => find.descendant(
  of: find.byType(TrainingDiarySection),
  matching: find.text(title),
);

void main() {
  late TrainingHarness harness;
  late ActiveWorkoutController activeWorkout;
  late MobileShellViewModel model;

  setUp(() async {
    harness = await TrainingHarness.create();
    activeWorkout = ActiveWorkoutController(harness.repository);
    model = MobileShellViewModel();
  });

  tearDown(() async {
    model.dispose();
    activeWorkout.dispose();
    await harness.dispose();
  });

  Future<void> pumpShell(WidgetTester tester) async {
    model.selectTab(MobileArea.training.index);
    await tester.pumpWidget(
      trainingTestApp(home: _shell(harness, activeWorkout, model)),
    );
    await settle(tester);
  }

  Future<void> startActiveWorkout(
    String title, {
    Duration ago = Duration.zero,
  }) => harness.seedWorkout(
    title: title,
    start: DateTime.now().toUtc().subtract(ago),
  );

  testWidgets('aktives Training zeigt Minimieren, Beenden und Menü', (
    tester,
  ) async {
    await tester.runAsync(() => startActiveWorkout('Push'));
    await tester.runAsync(activeWorkout.load);
    await pumpShell(tester);

    await tester.tap(_diaryRow('Push'));
    await settle(tester);

    expect(find.byIcon(CupertinoIcons.chevron_down), findsOneWidget);
    expect(find.text('Beenden'), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.checkmark), findsNothing);
    expect(find.byIcon(CupertinoIcons.timer), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.ellipsis), findsOneWidget);
  });

  testWidgets(
    'Hinweis bei ausgeschalteten Live-Aktivitäten öffnet die Einstellungen',
    (tester) async {
      var opened = 0;
      activeWorkout.liveActivitiesOff.value = true;
      activeWorkout.openLiveActivitySettings = () async => opened++;
      await tester.runAsync(() => startActiveWorkout('Push'));
      await tester.runAsync(activeWorkout.load);
      await pumpShell(tester);

      await tester.tap(_diaryRow('Push'));
      await settle(tester);

      expect(find.text('Live-Aktivitäten sind aus'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('live-activities-enable')));
      await settle(tester);
      expect(opened, 1);

      activeWorkout.liveActivitiesOff.value = false;
      await settle(tester);
      expect(find.text('Live-Aktivitäten sind aus'), findsNothing);
    },
  );

  testWidgets('minimiert bleibt aktiv, Leiste erscheint in anderem Tab', (
    tester,
  ) async {
    await tester.runAsync(
      () => startActiveWorkout(
        'Push',
        ago: const Duration(minutes: 12, seconds: 34),
      ),
    );
    await tester.runAsync(activeWorkout.load);
    await pumpShell(tester);

    await tester.tap(_diaryRow('Push'));
    await settle(tester);
    await tester.tap(find.byIcon(CupertinoIcons.chevron_down));
    await settle(tester);

    expect(find.text('Beenden'), findsNothing);
    await tester.tap(find.text('Übersicht'));
    await settle(tester);

    expect(find.text('Kalender-Inhalt'), findsOneWidget);
    final bar = find.byKey(const ValueKey('compact-training-bar'));
    expect(bar, findsOneWidget);
    expect(
      find.descendant(of: bar, matching: find.text('Push')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: bar,
        matching: find.byWidgetPredicate(
          (widget) => widget is Text && (widget.data ?? '').startsWith('12:3'),
        ),
      ),
      findsOneWidget,
    );

    await tester.tap(bar);
    await settle(tester);
    expect(find.text('Beenden'), findsOneWidget);
  });

  testWidgets('Leiste ist nach Neustart wiederhergestellt', (tester) async {
    await tester.runAsync(() => startActiveWorkout('Push'));
    // Neuer Controller auf derselben Datenbank entspricht einem App-Neustart.
    final restarted = ActiveWorkoutController(harness.repository);
    addTearDown(restarted.dispose);
    await tester.runAsync(restarted.load);
    await tester.pumpWidget(
      trainingTestApp(
        home: CompactTrainingBar(
          activeWorkout: restarted,
          repository: harness.repository,
        ),
      ),
    );
    await settle(tester);

    expect(find.text('Push'), findsOneWidget);
  });

  testWidgets('historisches Training zeigt Schließen statt Beenden', (
    tester,
  ) async {
    await tester.runAsync(
      () => harness.seedWorkout(
        title: 'Legs 2',
        start: DateTime(2026, 10, 15, 18).toUtc(),
        end: DateTime(2026, 10, 15, 19).toUtc(),
      ),
    );
    await pumpShell(tester);

    await tester.tap(_diaryRow('Legs 2'));
    await settle(tester);

    // Rundes X wie bei jedem Sheet; ein gefüllter Haken läse sich wie eine
    // Bestätigung.
    expect(find.byIcon(CupertinoIcons.xmark), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.checkmark), findsNothing);
    expect(find.text('Beenden'), findsNothing);
    expect(find.byIcon(CupertinoIcons.chevron_down), findsNothing);
    // Titel und Datum stehen im Kopf.
    expect(find.text('Legs 2'), findsOneWidget);
    expect(find.text('Do., 15. Okt.'), findsOneWidget);

    await tester.tap(find.byIcon(CupertinoIcons.xmark));
    await settle(tester);
    expect(find.text('Beenden'), findsNothing);
    expect(find.text('Legs 2'), findsOneWidget);
  });

  testWidgets('Beenden schließt den Screen und entfernt die Leiste', (
    tester,
  ) async {
    await tester.runAsync(
      () => harness.seedWorkout(
        title: 'Push',
        start: DateTime.utc(2026, 10, 17, 8),
      ),
    );
    await tester.runAsync(activeWorkout.load);
    await pumpShell(tester);

    await tester.tap(_diaryRow('Push'));
    await settle(tester);
    harness.now = DateTime.utc(2026, 10, 17, 9);
    await tester.tap(find.text('Beenden'));
    await settle(tester);

    expect(find.text('Beenden'), findsNothing);
    expect(find.byKey(const ValueKey('compact-training-bar')), findsNothing);
    final active = await tester.runAsync(harness.repository.readActiveWorkout);
    expect(active, isNull);
    expect(tester.takeException(), isNull);
  });

  group('Satzerfassung im Gym', () {
    /// Früheres Training mit Bankdrücken 100 × 8 und 100 × 7 als Vorwerte.
    Future<void> seedPrevious(WidgetTester tester) => tester.runAsync(
      () => harness.seedWorkout(
        title: 'Push A',
        start: DateTime.utc(2026, 10, 10, 8),
        end: DateTime.utc(2026, 10, 10, 9),
        blocks: [
          _bench('old', const [
            LoggedSet(setId: 'o1', weightKg: 100, repetitions: 8),
            LoggedSet(setId: 'o2', weightKg: 100, repetitions: 7),
          ]),
        ],
      ),
    );

    Future<String> seedBench(WidgetTester tester, List<LoggedSet> sets) async {
      final workout = await tester.runAsync(
        () => harness.seedWorkout(
          title: 'Push',
          start: DateTime.utc(2026, 10, 17, 8),
          blocks: [_bench('b1', sets)],
        ),
      );
      await tester.runAsync(activeWorkout.load);
      harness.now = DateTime.utc(2026, 10, 17, 9);
      return workout!.workoutId;
    }

    Future<void> pumpWorkout(WidgetTester tester, String workoutId) async {
      tester.view.physicalSize = const Size(390, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        trainingTestApp(
          home: WorkoutScreen(
            repository: harness.repository,
            activeWorkout: activeWorkout,
            workoutId: workoutId,
          ),
        ),
      );
      await settle(tester);
      // Diese Tests arbeiten mit den Satzzeilen auch erledigter Übungen.
      await expandCompletedBlocks(tester);
    }

    Future<List<LoggedSet>> storedSets(
      WidgetTester tester,
      String workoutId,
    ) async {
      final workout = await tester.runAsync(
        () => harness.repository.readWorkout(workoutId),
      );
      return workout!.exercises.single.sets;
    }

    /// Tippt wie iOS eine Taste: Sie ersetzt die Auswahl bzw. steht am Cursor.
    Future<void> typeKey(WidgetTester tester, int index, String key) async {
      final value = _editable(tester, index).textEditingValue;
      tester.testTextInput.updateEditingValue(
        value.replaced(value.selection, key),
      );
      await settle(tester);
    }

    testWidgets(
      'Tipp auf ein gefülltes Feld markiert den Wert, „7“ ersetzt ihn',
      (tester) async {
        final id = await seedBench(tester, const [
          LoggedSet(setId: 's1', weightKg: 95, repetitions: 8),
        ]);
        await pumpWorkout(tester, id);

        await tester.tap(_field(1));
        await settle(tester);

        expect(
          _editable(tester, 1).textEditingValue.selection,
          const TextSelection(baseOffset: 0, extentOffset: 1),
        );
        await typeKey(tester, 1, '7');

        expect(_text(tester, 1), '7');
        expect((await storedSets(tester, id)).single.repetitions, 7);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets('„Weiter“ markiert den Inhalt des Zielfelds', (tester) async {
      final id = await seedBench(tester, const [
        LoggedSet(setId: 's1', weightKg: 100, repetitions: 8),
      ]);
      await pumpWorkout(tester, id);

      await tester.tap(_field(0));
      await settle(tester);
      _editable(tester, 0).widget.controller.selection =
          const TextSelection.collapsed(offset: 3);
      await settle(tester);
      await tester.tap(_labelled('Weiter'));
      await settle(tester);

      expect(_hasFocus(tester, 1), isTrue);
      expect(
        _editable(tester, 1).textEditingValue.selection,
        const TextSelection(baseOffset: 0, extentOffset: 1),
      );
    });

    testWidgets('Rückkehr in die App lässt Cursor und Auswahl, wie sie waren', (
      tester,
    ) async {
      final id = await seedBench(tester, const [
        LoggedSet(setId: 's1', weightKg: 102, repetitions: 8),
      ]);
      await pumpWorkout(tester, id);
      // Sichtbare Tastatur, sonst nimmt der Screen beim Zurückkehren den Fokus.
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetViewInsets);
      await tester.tap(_field(0));
      await settle(tester);
      _editable(tester, 0).widget.controller.selection =
          const TextSelection.collapsed(offset: 3);
      await settle(tester);

      final binding = tester.binding;
      binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settle(tester);

      expect(_hasFocus(tester, 0), isTrue);
      expect(
        _editable(tester, 0).textEditingValue.selection,
        const TextSelection.collapsed(offset: 3),
      );
    });

    testWidgets(
      'Statuskreis bei offenem leerem Feld übernimmt den Vorwert und schließt die Tastatur',
      (tester) async {
        await seedPrevious(tester);
        final id = await seedBench(tester, const [LoggedSet(setId: 's1')]);
        await pumpWorkout(tester, id);

        await tester.tap(_field(0));
        await settle(tester);
        expect(_hasFocus(tester, 0), isTrue);
        await tester.tap(_labelled('Satz 1, Vorwert übernehmen'));
        await settle(tester);

        expect(_hasFocus(tester, 0), isFalse);
        expect(_hasFocus(tester, 1), isFalse);
        var set = (await storedSets(tester, id)).single;
        expect(set.weightKg, 100);
        expect(set.repetitions, 8);

        // Auch nach weiteren Frames schreibt kein Feld seinen alten Stand
        // zurück.
        await settle(tester);
        set = (await storedSets(tester, id)).single;
        expect(set.weightKg, 100);
        expect(_text(tester, 0), '100');
        await finishConfirmation(tester);
      },
    );

    testWidgets('Haken öffnet einen Satz mit Vorwerten wieder', (tester) async {
      await seedPrevious(tester);
      final id = await seedBench(tester, const [
        LoggedSet(setId: 's1'),
        LoggedSet(setId: 's2'),
      ]);
      await pumpWorkout(tester, id);

      await tester.tap(_labelled('Satz 2, Vorwert übernehmen'));
      await settle(tester);
      expect((await storedSets(tester, id))[1].weightKg, 100);
      harness.now = harness.now.add(const Duration(seconds: 2));

      await tester.tap(_labelled('Satz 2, erfasst, wieder öffnen'));
      await settle(tester);

      final set = (await storedSets(tester, id))[1];
      expect(set.weightKg, isNull);
      expect(set.repetitions, isNull);
      // Die blassen Vorwerte stehen wieder da, der Satz ist offen.
      expect(_text(tester, 2), '');
      expect(find.text('7'), findsOneWidget);
      expect(_labelled('Satz 2, Vorwert übernehmen'), findsOneWidget);
      await finishConfirmation(tester);
    });

    testWidgets('Doppeltipp öffnet den Satz nicht sofort wieder', (
      tester,
    ) async {
      await seedPrevious(tester);
      final id = await seedBench(tester, const [LoggedSet(setId: 's1')]);
      await pumpWorkout(tester, id);

      await tester.tap(_labelled('Satz 1, Vorwert übernehmen'));
      await settle(tester);
      harness.now = harness.now.add(const Duration(milliseconds: 300));
      await tester.tap(_labelled('Satz 1, erfasst, wieder öffnen'));
      await settle(tester);

      final set = (await storedSets(tester, id)).single;
      expect(set.weightKg, 100);
      expect(set.repetitions, 8);
      await finishConfirmation(tester);
    });

    testWidgets('eigene Werte oder RIR: Haken ist nur Anzeige', (tester) async {
      await seedPrevious(tester);
      final id = await seedBench(tester, const [
        LoggedSet(setId: 's1', weightKg: 100, repetitions: 7),
        LoggedSet(setId: 's2', weightKg: 100, repetitions: 7, rir: 2),
      ]);
      await pumpWorkout(tester, id);

      expect(_labelled('Satz 1, erfasst, wieder öffnen'), findsNothing);
      expect(_labelled('Satz 2, erfasst, wieder öffnen'), findsNothing);
      expect(_labelled('Satz 1, erfasst'), findsOneWidget);
      expect(_labelled('Satz 2, erfasst'), findsOneWidget);
    });

    testWidgets('Wiederöffnen bei fokussiertem Feld des Satzes bleibt offen', (
      tester,
    ) async {
      await seedPrevious(tester);
      final id = await seedBench(tester, const [
        LoggedSet(setId: 's1', weightKg: 100, repetitions: 8),
      ]);
      await pumpWorkout(tester, id);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetViewInsets);

      await tester.tap(_field(0));
      await settle(tester);
      expect(_hasFocus(tester, 0), isTrue);
      await tester.tap(_labelled('Satz 1, erfasst, wieder öffnen'));
      await settle(tester);

      expect(_hasFocus(tester, 0), isFalse);
      final set = (await storedSets(tester, id)).single;
      expect(set.weightKg, isNull);
      expect(set.repetitions, isNull);
      expect(_text(tester, 0), '');
      await finishConfirmation(tester);
    });
  });

  group('Position beim Wiederöffnen', () {
    /// Sechs Übungen mit je fünf Sätzen; die ersten [complete] sind erfasst.
    List<WorkoutBlock> sixExercises({int complete = 0}) => [
      for (var b = 1; b <= 6; b++)
        WorkoutBlock(
          workoutExerciseId: 'block-$b',
          sourceExerciseId: 'source-$b',
          exerciseNameSnapshot: 'Übung $b',
          exerciseTypeSnapshot: ExerciseKind.strength,
          sets: [
            for (var s = 0; s < 5; s++)
              b <= complete
                  ? LoggedSet(setId: 'set-$b-$s', weightKg: 50, repetitions: 10)
                  : LoggedSet(setId: 'set-$b-$s'),
          ],
        ),
    ];

    double offset(WidgetTester tester) => tester
        .state<ScrollableState>(
          find
              .descendant(
                of: find.byType(WorkoutScreen),
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position
        .pixels;

    Future<void> reopen(WidgetTester tester) async {
      await tester.tap(find.text('Öffnen'));
      await settle(tester);
    }

    testWidgets('Wiederöffnen nach Minimieren behält die Position', (
      tester,
    ) async {
      final id = await flow.startActiveWorkout(
        tester,
        harness,
        activeWorkout,
        blocks: sixExercises(),
      );
      await flow.pumpWorkoutFromHost(tester, harness, activeWorkout, id);
      expect(find.text('Übung 5'), findsNothing);

      await tester.drag(
        find.byType(ListView),
        const Offset(0, -1500),
        warnIfMissed: false,
      );
      await settle(tester);
      final before = offset(tester);
      expect(before, greaterThan(1000));
      expect(find.text('Übung 5').hitTestable(), findsOneWidget);

      await tester.tap(_labelled('Minimieren'));
      await settle(tester);
      expect(find.byType(WorkoutScreen), findsNothing);
      await reopen(tester);

      expect(offset(tester), moreOrLessEquals(before, epsilon: 1));
      expect(find.text('Übung 5').hitTestable(), findsOneWidget);
    });

    testWidgets('Kaltstart mit erfassten Sätzen zeigt die erste offene Übung', (
      tester,
    ) async {
      final id = await flow.startActiveWorkout(
        tester,
        harness,
        activeWorkout,
        blocks: sixExercises(complete: 4),
      );
      await flow.pumpWorkoutFromHost(tester, harness, activeWorkout, id);

      expect(find.text('Übung 5').hitTestable(), findsOneWidget);
      // Die offene Übung steht oben im Bild, nicht erst am unteren Rand.
      final top = tester.getTopLeft(find.text('Übung 5')).dy;
      expect(top, lessThan(300));
      expect(find.text('Übung 1').hitTestable(), findsNothing);
    });

    testWidgets('frischer Start ohne erfassten Satz bleibt oben', (
      tester,
    ) async {
      final id = await flow.startActiveWorkout(
        tester,
        harness,
        activeWorkout,
        blocks: sixExercises(),
      );
      await flow.pumpWorkoutFromHost(tester, harness, activeWorkout, id);

      expect(offset(tester), 0);
      expect(find.text('Übung 1').hitTestable(), findsOneWidget);
    });

    testWidgets('beendetes Training vergisst die Position', (tester) async {
      final id = await flow.startActiveWorkout(
        tester,
        harness,
        activeWorkout,
        blocks: sixExercises(complete: 6),
      );
      activeWorkout.rememberScrollOffset(id, 800);
      expect(activeWorkout.scrollOffsetFor(id), 800);

      await tester.runAsync(() => harness.repository.finishWorkout(id));
      await tester.runAsync(activeWorkout.load);

      expect(activeWorkout.scrollOffsetFor(id), isNull);
      activeWorkout.rememberScrollOffset(id, 400);
      expect(activeWorkout.scrollOffsetFor(id), isNull);
    });
  });

  testWidgets('Ersetzen bietet trainierte Alternativen an und bestätigt', (
    tester,
  ) async {
    final (bench, dumbbell) = (await tester.runAsync(() async {
      Future<CatalogExercise> create(String name, String equipment) =>
          harness.repository.createCustomExercise(
            CatalogExercise(
              id: harness.repository.newId(),
              name: name,
              exerciseType: ExerciseKind.strength,
              primaryMuscles: const [Muscle.chest],
              equipment: equipment,
              isBase: false,
            ),
          );
      final bench = await create('Bankdrücken', 'Langhantel');
      final dumbbell = await create('Kurzhantel-Bankdrücken', 'Kurzhantel');
      WorkoutBlock block(CatalogExercise exercise, String id) => WorkoutBlock(
        workoutExerciseId: id,
        sourceExerciseId: exercise.id,
        exerciseNameSnapshot: exercise.name,
        exerciseTypeSnapshot: ExerciseKind.strength,
        sets: [LoggedSet(setId: '$id-s', weightKg: 30, repetitions: 10)],
      );
      await harness.seedWorkout(
        title: 'Push A',
        start: DateTime.utc(2026, 10, 10, 8),
        end: DateTime.utc(2026, 10, 10, 9),
        blocks: [block(bench, 'old-bench'), block(dumbbell, 'old-db')],
      );
      return (bench, dumbbell);
    }))!;
    final id = await flow.startActiveWorkout(
      tester,
      harness,
      activeWorkout,
      blocks: [
        WorkoutBlock(
          workoutExerciseId: 'b1',
          sourceExerciseId: bench.id,
          exerciseNameSnapshot: bench.name,
          exerciseTypeSnapshot: ExerciseKind.strength,
          sets: const [LoggedSet(setId: 's1')],
        ),
      ],
    );
    await flow.pumpWorkoutFromHost(tester, harness, activeWorkout, id);

    await tester.tap(_labelled('Übungsmenü'));
    await settle(tester);
    await tester.tap(find.text('Ersetzen'));
    await settle(tester);

    // Der Kopf nennt die ersetzte Übung.
    expect(find.text('Bankdrücken ersetzen'), findsOneWidget);
    expect(find.text('Alternativen'), findsOneWidget);
    expect(find.text('Brust · Kurzhantel'), findsOneWidget);
    await tester.tap(find.text('Kurzhantel-Bankdrücken'));
    await settle(tester);

    expect(find.text('Ersetzt durch Kurzhantel-Bankdrücken'), findsOneWidget);
    final stored = await flow.storedWorkout(tester, harness, id);
    expect(stored!.exercises.single.sourceExerciseId, dumbbell.id);
    await finishConfirmation(tester);
  });
}
