import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/training_plan_model.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/training_home_screen.dart';
import 'package:gainer_mobile/ui/features/training/training_plans_section.dart';
import 'package:gainer_mobile/ui/features/training/training_today_card.dart';

import '../core/kennung_finder.dart';
import '../core/real_fonts.dart';
import 'training_plans_test_support.dart';
import 'training_test_support.dart';

/// Pläne und Trainings-Tab nach R5 (E #6, #8): die Kennung „ALS NÄCHSTES“ am
/// Plan, der laut Rhythmus dran ist, und die Übungen des heutigen Plans für
/// die Heute-Karte.
void main() {
  late TrainingHarness harness;
  late ActiveWorkoutController activeWorkout;

  setUp(() async {
    harness = await TrainingHarness.create();
    activeWorkout = ActiveWorkoutController(harness.repository);
  });

  tearDown(() async {
    activeWorkout.dispose();
    await harness.dispose();
  });

  /// Push (Kniebeuge, Bankdrücken, noch einmal Kniebeuge und eine
  /// unbekannte Übung) und Pull im Zyklus Push · Pull ab heute.
  Future<({TrainingPlanModel push, TrainingPlanModel pull})> seedRhythm(
    WidgetTester tester, {
    bool restToday = false,
  }) async {
    final plans = await tester.runAsync(() async {
      final squat = await seedExercise(harness, name: 'Kniebeuge');
      final bench = await seedExercise(harness, name: 'Bankdrücken');
      final push = await seedPlan(
        harness,
        name: 'Push',
        entries: [
          planEntry(harness, exerciseId: squat.id),
          planEntry(harness, exerciseId: bench.id),
          planEntry(harness, exerciseId: squat.id),
          planEntry(harness, exerciseId: 'unbekannt'),
        ],
      );
      final pull = await seedPlan(harness, name: 'Pull');
      await harness.repository.schedule.saveRhythm(
        mode: TrainingScheduleMode.cycle,
        slots: [
          if (restToday) const TrainingScheduleSlot.rest(),
          TrainingScheduleSlot(planId: pull.planId),
          TrainingScheduleSlot(planId: push.planId),
        ],
      );
      return (push: push, pull: pull);
    });
    return plans!;
  }

  Future<void> pumpPlans(WidgetTester tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        home: GainerScaffold(
          title: 'Training',
          children: [
            TrainingPlansSection(
              repository: harness.repository,
              activeWorkout: activeWorkout,
            ),
          ],
        ),
      ),
    );
    await settle(tester);
  }

  /// Zeile des Plans [name] in der Planliste.
  Finder planRow(String name) => find.ancestor(
    of: find.text(name),
    matching: find.byWidgetPredicate(
      (widget) =>
          widget is GainerListRow &&
          widget.title == name &&
          widget.subtitle != null,
    ),
  );

  testWidgets('am Ruhetag trägt der nächste geplante Plan die Kennung', (
    tester,
  ) async {
    await seedRhythm(tester, restToday: true);
    await pumpPlans(tester);

    expect(
      find.descendant(
        of: planRow('Pull'),
        matching: findKennung('Als Nächstes'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Heute-Karte der Pläne bekommt die Übungen des Plans', (
    tester,
  ) async {
    final plans = await seedRhythm(tester);
    await pumpPlans(tester);

    final card = tester.widget<TrainingTodayCard>(
      find.byType(TrainingTodayCard),
    );
    expect(card.exerciseNamesOf, isNotNull);
    // Planreihenfolge, ohne Doppelte; unbekannte Übungen fehlen.
    expect(card.exerciseNamesOf!(plans.push.planId), [
      'Kniebeuge',
      'Bankdrücken',
    ]);
    expect(card.exerciseNamesOf!(plans.pull.planId), isEmpty);
    expect(card.exerciseNamesOf!('fehlt'), isEmpty);
  });

  testWidgets('Heute-Karte im Tagebuch bekommt die Übungen des Plans', (
    tester,
  ) async {
    final plans = await tester.runAsync(() async {
      final squat = await seedExercise(harness, name: 'Kniebeuge');
      final push = await seedPlan(
        harness,
        name: 'Push',
        entries: [planEntry(harness, exerciseId: squat.id)],
      );
      await harness.repository.schedule.saveRhythm(
        mode: TrainingScheduleMode.cycle,
        slots: [TrainingScheduleSlot(planId: push.planId)],
      );
      return push;
    });
    usePhoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        home: TrainingHomeScreen(
          repository: harness.repository,
          activeWorkout: activeWorkout,
        ),
      ),
    );
    await settle(tester);

    final card = tester.widget<TrainingTodayCard>(
      find.byType(TrainingTodayCard),
    );
    expect(card.exerciseNamesOf!(plans!.planId), ['Kniebeuge']);
    // Die Zeile steht sichtbar im Jetzt-Panel unter dem Plannamen.
    expect(
      find.descendant(
        of: findTodayPanel('Push'),
        matching: find.text('Kniebeuge'),
      ),
      findsOneWidget,
    );
  });

  group('Überlauf auf 320 pt mit echten Schriften', () {
    setUpAll(loadGainerFonts);

    for (final scale in [1.4, 2.0]) {
      testWidgets('Planliste mit „Als Nächstes“ bei $scale', (tester) async {
        await tester.runAsync(() async {
          final long = await seedPlan(
            harness,
            name: 'Oberkörper schwer mit Zusatz',
          );
          await seedPlan(harness, name: 'Unterkörper');
          await harness.repository.schedule.saveRhythm(
            mode: TrainingScheduleMode.cycle,
            slots: [TrainingScheduleSlot(planId: long.planId)],
          );
        });
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          trainingTestApp(
            textScale: scale,
            home: GainerScaffold(
              title: 'Training',
              children: [
                TrainingPlansSection(
                  repository: harness.repository,
                  activeWorkout: activeWorkout,
                ),
              ],
            ),
          ),
        );
        await settle(tester);

        final list = find
            .descendant(
              of: find.byType(GainerScaffold),
              matching: find.byType(Scrollable),
            )
            .first;
        for (final target in [
          find.text('Oberkörper schwer mit Zusatz').last,
          find.text('Unterkörper'),
          find.byKey(const ValueKey('training-plans-new')),
        ]) {
          await tester.scrollUntilVisible(target, 80, scrollable: list);
          expect(target, findsOneWidget);
        }
        // Unter 1,5 als Kennung rechts, ab 1,5 im Untertitel.
        if (scale < 1.5) {
          expect(findKennung('Als Nächstes'), findsWidgets);
        } else {
          expect(find.textContaining('Als Nächstes · '), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      });
    }
  });
}
