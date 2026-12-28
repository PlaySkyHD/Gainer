import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/training_plan_model.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/plan_editor_screen.dart';
import 'package:gainer_mobile/ui/features/training/plan_entry_editor_sheet.dart';
import 'package:gainer_mobile/ui/features/training/workout_summary_screen.dart';

import 'rest_timer_test_support.dart';
import 'training_plans_test_support.dart';
import 'training_test_support.dart';
import 'workout_flow_test_support.dart';

// Wiederholungsziel eines Planeintrags (#1349): Sheet, Planeditor, laufendes
// Training und Zusammenfassung.

GainerStepperButton _key(WidgetTester tester, String label) =>
    tester.widget<GainerStepperButton>(
      find.byWidgetPredicate(
        (widget) =>
            widget is GainerStepperButton && widget.semanticLabel == label,
      ),
    );

Finder get _target => find.byKey(const ValueKey('plan-target'));
Finder get _hint => find.byKey(const ValueKey('suggestion-hint'));

String? _labelOf(WidgetTester tester, Finder finder) =>
    tester.widget<Semantics>(finder).properties.label;

void main() {
  group('Sheet', () {
    late List<PlanEntryEdit?> results;

    Future<void> open(
      WidgetTester tester, {
      RepetitionRange? target,
      ExerciseKind kind = ExerciseKind.strength,
      double textScale = 1,
      Size? size,
    }) async {
      usePhoneSize(tester);
      if (size != null) tester.view.physicalSize = size;
      if (size != null) tester.view.devicePixelRatio = 1;
      results = [];
      await tester.pumpWidget(
        trainingTestApp(
          textScale: textScale,
          home: Builder(
            builder: (context) => Center(
              child: CupertinoButton(
                onPressed: () async => results.add(
                  await showPlanEntryEditor(
                    context,
                    entry: PlanEntry(
                      entryId: 'e',
                      exerciseId: 'x',
                      repetitionTarget: target,
                    ),
                    exerciseName: 'Bankdrücken',
                    exerciseKind: kind,
                  ),
                ),
                child: const Text('Öffnen'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Öffnen'));
      await tester.pumpAndSettle();
    }

    Future<void> tapInSheet(WidgetTester tester, Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<RepetitionRange?> done(WidgetTester tester) async {
      await tapInSheet(tester, find.text('Fertig'));
      return results.single!.entry!.repetitionTarget;
    }

    testWidgets('beginnt aus, schlägt 6–12 vor und merkt sich die Werte', (
      tester,
    ) async {
      await open(tester);
      expect(find.text('Von'), findsNothing);

      await tapInSheet(tester, find.byType(GainerSwitch));
      expect(
        find.text(
          'Schaffst du in allen Arbeitssätzen 12, schlägt Gainer beim '
          'nächsten Mal mehr Gewicht vor.',
        ),
        findsOneWidget,
      );
      await tapInSheet(tester, find.bySemanticsLabel('Von erhöhen'));
      await tapInSheet(tester, find.bySemanticsLabel('Bis verringern'));
      expect(find.textContaining('Arbeitssätzen 11'), findsOneWidget);

      await tapInSheet(tester, find.byType(GainerSwitch));
      expect(find.text('Von'), findsNothing);
      await tapInSheet(tester, find.byType(GainerSwitch));
      expect(await done(tester), (low: 7, high: 11));
    });

    testWidgets('Ausschalten entfernt das Ziel', (tester) async {
      await open(tester, target: (low: 8, high: 10));
      await tapInSheet(tester, find.byType(GainerSwitch));
      expect(await done(tester), isNull);
    });

    testWidgets('Tasten ohne Wirkung sind aus: 1, „Von“ bis „Bis“, 100', (
      tester,
    ) async {
      await open(tester, target: (low: 1, high: 1));
      expect(_key(tester, 'Von verringern').onStep, isNull);
      expect(_key(tester, 'Von erhöhen').onStep, isNull);
      expect(_key(tester, 'Bis verringern').onStep, isNull);
      expect(_key(tester, 'Bis erhöhen').onStep, isNotNull);

      await tapInSheet(tester, find.bySemanticsLabel('Bis erhöhen'));
      expect(_key(tester, 'Von erhöhen').onStep, isNotNull);
    });

    testWidgets('„Bis“ endet bei 100', (tester) async {
      await open(tester, target: (low: 99, high: 100));
      expect(_key(tester, 'Bis erhöhen').onStep, isNull);
      expect(_key(tester, 'Bis verringern').onStep, isNotNull);
    });

    testWidgets('eine Änderung am Ziel fragt vor dem Schließen nach', (
      tester,
    ) async {
      await open(tester, target: (low: 8, high: 10));
      await tapInSheet(tester, find.bySemanticsLabel('Bis erhöhen'));
      await tapInSheet(tester, find.bySemanticsLabel('Schließen'));
      expect(find.text('Änderungen verwerfen?'), findsOneWidget);
      await tester.tap(find.text('Verwerfen'));
      await tester.pumpAndSettle();
      expect(results.single, isNull);
    });

    testWidgets('VoiceOver liest Schalter und Beschriftung zusammen', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await open(tester, target: (low: 8, high: 10));
      expect(
        tester.getSemantics(find.bySemanticsLabel('Wiederholungsziel')),
        isSemantics(
          label: 'Wiederholungsziel',
          hasToggledState: true,
          isToggled: true,
          hasTapAction: true,
        ),
      );
      semantics.dispose();
    });

    for (final kind in [ExerciseKind.bodyweightOnly, ExerciseKind.assisted]) {
      testWidgets('${kind.name}: kein Versprechen von mehr Gewicht', (
        tester,
      ) async {
        await open(tester, target: (low: 8, high: 10), kind: kind);
        expect(
          find.text('Gainer richtet seine Vorschläge nach diesem Bereich.'),
          findsOneWidget,
        );
        expect(find.textContaining('mehr Gewicht'), findsNothing);
      });
    }

    for (final kind in [
      ExerciseKind.duration,
      ExerciseKind.durationLoaded,
      ExerciseKind.carry,
    ]) {
      testWidgets('${kind.name}: kein Ziel, ein gespeichertes bleibt', (
        tester,
      ) async {
        await open(tester, target: (low: 8, high: 10), kind: kind);
        expect(find.text('Wiederholungsziel'), findsNothing);
        expect(find.text('Von'), findsNothing);
        expect(await done(tester), (low: 8, high: 10));
      });
    }

    for (final scale in [1.0, 1.49, 1.5, 2.0]) {
      testWidgets('kein Überlauf auf 320 pt bei Textgröße $scale', (
        tester,
      ) async {
        await open(
          tester,
          target: (low: 99, high: 100),
          textScale: scale,
          size: const Size(320, 568),
        );
        expect(tester.takeException(), isNull);
        final label = tester.getRect(find.text('Von'));
        final minus = tester.getRect(
          find.byWidgetPredicate(
            (widget) =>
                widget is GainerStepperButton &&
                widget.semanticLabel == 'Von verringern',
          ),
        );
        if (scale >= 1.5) {
          expect(label.bottom, lessThanOrEqualTo(minus.top));
        } else {
          expect(label.right, lessThanOrEqualTo(minus.left));
        }
      });
    }
  });

  late TrainingHarness harness;
  late ActiveWorkoutController active;
  late FakeTrainingRestSettings settings;

  Future<void> create(WidgetTester tester) async {
    harness = (await tester.runAsync(TrainingHarness.create))!;
    addTearDown(() => tester.runAsync(harness.dispose));
    settings = FakeTrainingRestSettings();
    active = ActiveWorkoutController(
      harness.repository,
      restSettings: settings,
    );
    addTearDown(active.dispose);
  }

  /// Plan [name] mit der Übung [exerciseId] und dem Ziel [target].
  Future<TrainingPlanModel> plan(
    String name,
    String exerciseId, {
    RepetitionRange? target,
    int workingSets = 3,
  }) => seedPlan(
    harness,
    name: name,
    entries: [
      planEntry(
        harness,
        exerciseId: exerciseId,
        warmupSets: workingSets == 0 ? 1 : 0,
        workingSets: workingSets,
      ).copyWith(repetitionTarget: () => target),
    ],
  );

  /// Beendetes Training aus [plan] (oder frei) mit drei gleichen Sätzen.
  Future<void> finished(
    String exerciseId,
    DateTime start,
    double kg,
    int reps, {
    TrainingPlanModel? from,
  }) async {
    harness.now = start;
    final started = from == null
        ? await harness.repository.startEmpty(title: 'Frei')
        : await harness.repository.startFromPlan(from.planId);
    await harness.repository.saveWorkout(
      started.copyWith(
        exercises: [
          WorkoutBlock(
            workoutExerciseId: 'b-${start.day}',
            sourceExerciseId: exerciseId,
            exerciseNameSnapshot: 'Bankdrücken',
            exerciseTypeSnapshot: ExerciseKind.strength,
            sets: [
              for (var i = 0; i < 3; i++)
                LoggedSet(
                  setId: 's-${start.day}-$i',
                  weightKg: kg,
                  repetitions: reps,
                ),
            ],
          ),
        ],
      ),
    );
    harness.now = start.add(const Duration(hours: 1));
    await harness.repository.finishWorkout(started.workoutId);
  }

  testWidgets('Planeditor nennt das Ziel, nicht bei Übungen auf Zeit', (
    tester,
  ) async {
    await create(tester);
    final stored = await tester.runAsync(() async {
      final bench = await seedExercise(harness, name: 'Bankdrücken');
      final plank = await seedExercise(
        harness,
        name: 'Plank',
        kind: ExerciseKind.duration,
      );
      return seedPlan(
        harness,
        name: 'Push',
        entries: [
          for (final (id, target) in [
            (bench.id, (low: 8, high: 10)),
            (bench.id, (low: 8, high: 8)),
            (plank.id, (low: 6, high: 12)),
          ])
            planEntry(
              harness,
              exerciseId: id,
            ).copyWith(repetitionTarget: () => target),
        ],
      );
    });
    usePhoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        home: PlanEditorScreen(
          repository: harness.repository,
          activeWorkout: active,
          planId: stored!.planId,
        ),
      ),
    );
    await settle(tester);

    expect(find.text('3 Sätze · Ziel 8–10 Wdh.'), findsOneWidget);
    expect(find.text('3 Sätze · Ziel 8 Wdh.'), findsOneWidget);
    expect(find.textContaining('6–12'), findsNothing);
    expect(
      find.bySemanticsLabel(RegExp('3 Sätze, Ziel 8 bis 10 Wiederholungen')),
      findsOneWidget,
    );
  });

  /// Drei Einheiten Bankdrücken aus „Push“; danach läuft ein Training daraus.
  Future<TrainingPlanModel> startFromPush(
    WidgetTester tester, {
    RepetitionRange target = (low: 8, high: 10),
    int workingSets = 3,
    bool otherPlan = false,
    bool archived = false,
  }) async {
    await create(tester);
    final push = await tester.runAsync(() async {
      final bench = await seedExercise(harness, name: 'Bankdrücken');
      final push = await plan(
        'Push',
        bench.id,
        target: target,
        workingSets: workingSets,
      );
      final heavy = otherPlan ? await plan('Schwer', bench.id) : null;
      for (final day in [3, 8, 13]) {
        await finished(
          bench.id,
          DateTime.utc(2026, 10, day, 8),
          80,
          10,
          from: heavy ?? push,
        );
      }
      harness.now = DateTime.utc(2026, 10, 17, 8);
      final workout = await harness.repository.startFromPlan(push.planId);
      if (archived) await harness.repository.archivePlan(push.planId);
      await active.load();
      harness.now = DateTime.utc(2026, 10, 17, 9);
      return (push, workout.workoutId);
    });
    await pumpWorkoutFromHost(tester, harness, active, push!.$2);
    return push.$1;
  }

  testWidgets('Training zeigt das Ziel, der Vorschlag folgt ihm', (
    tester,
  ) async {
    await startFromPush(tester);

    expect(find.text('Ziel 3 × 8–10'), findsOneWidget);
    expect(_labelOf(tester, _target), 'Ziel 3 mal 8 bis 10 Wiederholungen');
    // 80 kg × 10 ist im Bereich 6–12 nur „steigern“, hier das obere Ende.
    expect(
      _labelOf(tester, _hint),
      'Vorschlag: 82,5 Kilogramm mal 8. Oberes Ende von 8–10 Wdh. in allen '
      'Sätzen erreicht.',
    );
    expect(
      tester.getRect(_target).bottom,
      lessThanOrEqualTo(tester.getRect(_hint).top),
    );
  });

  testWidgets('gleiche Grenzen und kein Arbeitssatz im Plan', (tester) async {
    await startFromPush(tester, target: (low: 8, high: 8), workingSets: 0);

    expect(find.text('Ziel 8 Wdh.'), findsOneWidget);
    expect(_labelOf(tester, _target), 'Ziel 8 Wiederholungen');
    expect(_labelOf(tester, _hint), contains('Oberes Ende von 8 Wdh. in'));
  });

  testWidgets('ohne Einheit aus dem Plan kein Vorschlag, das Ziel bleibt', (
    tester,
  ) async {
    await startFromPush(tester, otherPlan: true);

    expect(find.text('Ziel 3 × 8–10'), findsOneWidget);
    expect(_hint, findsNothing);
    // Die Felder zeigen die Werte vom letzten Mal, keinen Vorschlag.
    expect(
      tester
          .widget<CupertinoTextField>(find.byType(CupertinoTextField).first)
          .placeholder,
      '80',
    );
  });

  testWidgets('archivierter Plan und abgeschaltete Vorschläge: Ziel bleibt', (
    tester,
  ) async {
    await startFromPush(tester, archived: true);
    await tester.runAsync(
      () => settings.save(suggestionsAsPreviousValues: false),
    );
    await settle(tester);

    expect(_hint, findsNothing);
    expect(find.text('Ziel 3 × 8–10'), findsOneWidget);
  });

  testWidgets('nach dem erneuten Öffnen gilt der geänderte Plan, Sätze '
      'bleiben', (tester) async {
    final push = await startFromPush(tester);
    await tester.runAsync(
      () => harness.repository.updatePlan(
        push.copyWith(
          entries: [
            push.entries.single.copyWith(
              workingSets: 5,
              repetitionTarget: () => (low: 5, high: 7),
            ),
          ],
        ),
      ),
    );
    final id = active.active!.workoutId;
    await tester.pumpWidget(const SizedBox());
    await pumpWorkoutFromHost(tester, harness, active, id);

    expect(find.text('Ziel 5 × 5–7'), findsOneWidget);
    expect(
      (await storedWorkout(tester, harness, id))!.exercises.single.sets,
      hasLength(3),
    );
  });

  Future<void> pumpSummary(WidgetTester tester, {required bool other}) async {
    await create(tester);
    final id = await tester.runAsync(() async {
      final bench = await seedExercise(harness, name: 'Bankdrücken');
      final push = await plan('Push', bench.id, target: (low: 8, high: 10));
      final heavy = other ? await plan('Schwer', bench.id) : push;
      for (final day in [3, 8]) {
        await finished(
          bench.id,
          DateTime.utc(2026, 10, day, 8),
          85,
          8,
          from: heavy,
        );
      }
      await finished(
        bench.id,
        DateTime.utc(2026, 10, 13, 8),
        80,
        10,
        from: push,
      );
      final diary = await harness.repository.readDiary();
      return diary
          .singleWhere((workout) => workout.startedAtUtc.day == 13)
          .workoutId;
    });
    usePhoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        home: WorkoutSummaryScreen(
          repository: harness.repository,
          workoutId: id!,
        ),
      ),
    );
    await settle(tester);
  }

  testWidgets('Zusammenfassung rechnet mit dem Ziel des Plans', (tester) async {
    await pumpSummary(tester, other: true);

    final outlook = find.byKey(const ValueKey('summary-outlook'));
    await scrollIntoView(tester, outlook);
    expect(
      find.descendant(of: outlook, matching: find.textContaining('82,5')),
      findsOneWidget,
    );
  });

  testWidgets('Überschreiben durch ein Training behält das Ziel', (
    tester,
  ) async {
    await startFromPush(tester);
    final id = active.active!.workoutId;
    await tester.runAsync(() async {
      final repository = harness.repository;
      final created = await repository.saveWorkoutAsPlan(id);
      final overwritten = (await repository.readPlans()).firstWhere(
        (plan) => plan.planId != created.planId,
      );
      expect(overwritten.entries.single.repetitionTarget, (low: 8, high: 10));
      final saved = await repository.saveWorkoutAsPlan(
        id,
        overwriteExisting: true,
      );
      expect(saved.planId, overwritten.planId);
      expect(saved.entries.single.repetitionTarget, (low: 8, high: 10));
      expect(created.entries.single.repetitionTarget, isNull);
      final copy = await repository.duplicatePlan(saved.planId);
      expect(copy.entries.single.repetitionTarget, (low: 8, high: 10));
    });
  });
}
