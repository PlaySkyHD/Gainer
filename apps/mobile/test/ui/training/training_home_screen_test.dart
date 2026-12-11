import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/local/local_mutation.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/training_home_screen.dart';
import 'package:gainer_mobile/ui/features/training/workout_screen.dart';

import 'training_plans_test_support.dart';

import 'training_test_support.dart';

Finder _inDialog(String label) => find.descendant(
  of: find.byType(GainerStackedDialog<bool>),
  matching: find.text(label),
);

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

  Future<void> pumpHome(WidgetTester tester) async {
    await tester.pumpWidget(
      trainingTestApp(
        home: TrainingHomeScreen(
          repository: harness.repository,
          activeWorkout: activeWorkout,
        ),
      ),
    );
    await settle(tester);
  }

  testWidgets('Löschen per Wischen oder rotem Minus erst nach Bestätigung', (
    tester,
  ) async {
    await tester.runAsync(
      () => harness.seedWorkout(
        title: 'Legs 2',
        start: DateTime(2026, 10, 15, 18).toUtc(),
        end: DateTime(2026, 10, 15, 19).toUtc(),
      ),
    );
    await pumpHome(tester);

    await tester.drag(find.text('Legs 2'), const Offset(-500, 0));
    await settle(tester);
    expect(_inDialog('Löschen'), findsOneWidget);
    expect(find.text('Legs 2'), findsOneWidget);

    await tester.tap(_inDialog('Abbrechen'));
    await settle(tester);
    expect(find.text('Legs 2'), findsOneWidget);

    // Im Bearbeiten-Modus fragt das rote Minus ebenso nach.
    await tester.tap(find.text('Bearbeiten'));
    await settle(tester);
    await tester.tap(find.byIcon(CupertinoIcons.minus_circle_fill));
    await settle(tester);
    await tester.tap(_inDialog('Löschen'));
    await settle(tester);
    expect(find.text('Legs 2'), findsNothing);
    expect(find.text('Noch keine Trainings'), findsOneWidget);
    final remaining = await tester.runAsync(harness.repository.readDiary);
    expect(remaining, isEmpty);
  });

  testWidgets(
    '+ bei aktivem Training bietet Fortsetzen statt zweitem Training',
    (tester) async {
      await tester.runAsync(() async {
        await harness.seedWorkout(
          title: 'Push',
          start: DateTime(2026, 10, 17, 8).toUtc(),
        );
        await activeWorkout.load();
      });
      await pumpHome(tester);

      await tester.tap(find.byIcon(CupertinoIcons.add));
      await settle(tester);
      expect(find.text('Aktives Training fortsetzen'), findsOneWidget);
      await tester.tap(_inDialog('Aktives Training fortsetzen'));
      await settle(tester);

      expect(find.text('Beenden'), findsOneWidget);
      final diary = await tester.runAsync(harness.repository.readDiary);
      expect(diary, hasLength(1));
    },
  );

  testWidgets('leerer Zustand bietet Training starten', (tester) async {
    await pumpHome(tester);

    expect(find.text('Noch keine Trainings'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('training-start-empty')));
    await settle(tester);

    expect(find.text('Beenden'), findsOneWidget);
    final active = await tester.runAsync(harness.repository.readActiveWorkout);
    expect(active?.title, 'Training');
  });

  testWidgets('Kontextmenü des laufenden Trainings bietet kein Wiederholen', (
    tester,
  ) async {
    await tester.runAsync(
      () => harness.seedWorkout(
        title: 'Läuft',
        start: DateTime(2026, 10, 15, 18).toUtc(),
      ),
    );
    await pumpHome(tester);

    await tester.longPress(find.text('Läuft'));
    await settle(tester);

    expect(find.text('Als Trainingsplan speichern'), findsOneWidget);
    expect(find.text('Wiederholen'), findsNothing);
  });

  testWidgets('Kontextmenü Wiederholen öffnet das Wiederholen-Sheet', (
    tester,
  ) async {
    await tester.runAsync(
      () => harness.seedWorkout(
        title: 'Legs 2',
        start: DateTime(2026, 10, 15, 18).toUtc(),
        end: DateTime(2026, 10, 15, 19).toUtc(),
      ),
    );
    await pumpHome(tester);

    await tester.longPress(find.text('Legs 2'));
    await settle(tester);
    await tester.tap(find.text('Wiederholen'));
    await settle(tester);

    expect(find.text('Training wiederholen'), findsOneWidget);
    expect(find.text('Wiederholtes Training'), findsOneWidget);
  });

  testWidgets(
    'Kontextmenü Löschen fragt nach und speichert genau eine Mutation',
    (tester) async {
      await tester.runAsync(
        () => harness.seedWorkout(
          title: 'Legs 2',
          start: DateTime(2026, 10, 15, 18).toUtc(),
          end: DateTime(2026, 10, 15, 19).toUtc(),
        ),
      );
      // Der Server kennt das Training bereits.
      await tester.runAsync(harness.markOutboxSent);
      await pumpHome(tester);
      final before = (await tester.runAsync(harness.store.readOutbox))!;

      await tester.longPress(find.text('Legs 2'));
      await settle(tester);
      await tester.tap(find.text('Löschen'));
      await settle(tester);
      expect(find.text('Legs 2'), findsOneWidget);
      await tester.tap(_inDialog('Löschen'));
      await settle(tester);

      expect(find.text('Legs 2'), findsNothing);
      final after = (await tester.runAsync(harness.store.readOutbox))!;
      expect(after, hasLength(before.length + 1));
      expect(after.last.operation, LocalMutationOperation.delete);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Kontextmenü Als Trainingsplan speichern legt einen Plan an', (
    tester,
  ) async {
    await tester.runAsync(
      () => harness.seedWorkout(
        title: 'Legs 2',
        start: DateTime(2026, 10, 15, 18).toUtc(),
        end: DateTime(2026, 10, 15, 19).toUtc(),
        blocks: [strengthBlock('Beinbeuger', 2, id: 'legs')],
      ),
    );
    await pumpHome(tester);

    await tester.longPress(find.text('Legs 2'));
    await settle(tester);
    await tester.tap(find.text('Als Trainingsplan speichern'));
    await settle(tester);
    expect(find.text('„Legs 2“ als Plan gespeichert'), findsOneWidget);
    await finishConfirmation(tester);

    final plans = await tester.runAsync(harness.repository.readPlans);
    expect(plans?.map((plan) => plan.name), ['Legs 2']);
  });

  group('Start aus den Plänen', () {
    Future<void> seedRotation(WidgetTester tester) async {
      await tester.runAsync(() async {
        final exercise = await seedExercise(harness, name: 'Bankdrücken');
        final push = await seedPlan(
          harness,
          name: 'Push',
          entries: [planEntry(harness, exerciseId: exercise.id)],
        );
        await harness.repository.schedule.saveRhythm(
          mode: TrainingScheduleMode.cycle,
          slots: [TrainingScheduleSlot(planId: push.planId)],
        );
      });
    }

    Future<void> openPlans(WidgetTester tester) async {
      usePhoneSize(tester);
      await seedRotation(tester);
      await pumpHome(tester);
      await tester.tap(find.text('Pläne'));
      await settle(tester);
    }

    testWidgets('öffnet das Training und zeigt es danach im Tagebuch', (
      tester,
    ) async {
      await openPlans(tester);

      await tester.tap(find.byKey(const ValueKey('training-today-start')));
      await settle(tester);
      expect(find.byType(WorkoutScreen), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Minimieren'));
      await settle(tester);
      await tester.tap(find.text('Tagebuch'));
      await settle(tester);

      expect(find.byType(WorkoutScreen), findsNothing);
      expect(find.text('Push'), findsOneWidget);
    });

    testWidgets('Doppeltipp öffnet ein Training ohne Rückfrage', (
      tester,
    ) async {
      await openPlans(tester);

      final start = find.byKey(const ValueKey('training-today-start'));
      await tester.tap(start);
      await tester.tap(start);
      await settle(tester);

      expect(find.byType(WorkoutScreen), findsOneWidget);
      expect(find.text('Aktives Training fortsetzen'), findsNothing);
      final diary = await tester.runAsync(harness.repository.readDiary);
      expect(diary, hasLength(1));
    });
  });

  group('Karte „Heute“ im Tagebuch', () {
    Finder todayStart() => find.byKey(const ValueKey('training-today-start'));

    Future<void> seedRhythm(WidgetTester tester) async {
      await tester.runAsync(() async {
        final push = await seedPlan(harness, name: 'Ganzkörper A');
        await harness.repository.schedule.saveRhythm(
          mode: TrainingScheduleMode.cycle,
          slots: [
            TrainingScheduleSlot(planId: push.planId),
            const TrainingScheduleSlot(),
          ],
        );
      });
    }

    testWidgets('steht über dem Tagebuch und startet den Plan', (tester) async {
      await tester.runAsync(
        () => harness.seedWorkout(
          title: 'Legs 2',
          start: DateTime(2026, 10, 15, 18).toUtc(),
          end: DateTime(2026, 10, 15, 19).toUtc(),
        ),
      );
      // Das Anlegen stellt die Uhr um; heute ist wieder Samstag.
      harness.now = DateTime.utc(2026, 10, 17, 9);
      await seedRhythm(tester);
      await pumpHome(tester);

      expect(findTodayPanel('Ganzkörper A'), findsOneWidget);
      expect(
        tester.getTopLeft(todayStart()).dy,
        lessThan(tester.getTopLeft(find.text('Legs 2')).dy),
      );

      await tester.tap(todayStart());
      await settle(tester);

      expect(find.text('Beenden'), findsOneWidget);
      final active = await tester.runAsync(
        harness.repository.readActiveWorkout,
      );
      expect(active?.title, 'Ganzkörper A');
    });

    testWidgets('bietet ein in „Pläne“ übersprungenes Training nicht mehr an', (
      tester,
    ) async {
      await seedRhythm(tester);
      await pumpHome(tester);
      expect(todayStart(), findsOneWidget);

      await tester.tap(find.text('Pläne'));
      await settle(tester);
      // Überspringen über die Tagesaktionen der Pläne-Ansicht.
      await tester.runAsync(() async {
        final projection = await harness.repository.schedule.readProjection();
        final today = projection.day(projection.today).trainings.single;
        await harness.repository.schedule.applyAction(
          today,
          const ScheduleAction.skip(),
        );
      });
      await tester.tap(find.text('Tagebuch'));
      await settle(tester);

      expect(todayStart(), findsNothing);
    });
  });
}
