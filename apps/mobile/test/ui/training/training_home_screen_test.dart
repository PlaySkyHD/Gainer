import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/local/local_mutation.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/training_home_screen.dart';
import 'package:gainer_mobile/ui/features/training/workout_screen.dart';

import '../core/kennung_finder.dart';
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

  testWidgets('Monatsgruppen und Trainingszeile', (tester) async {
    await tester.runAsync(() async {
      await harness.seedWorkout(
        title: 'Push',
        start: DateTime(2026, 10, 2, 7).toUtc(),
        end: DateTime(2026, 10, 2, 8).toUtc(),
      );
      await harness.seedWorkout(
        title: 'Ganzkörper',
        start: DateTime(2026, 9, 28, 17).toUtc(),
        end: DateTime(2026, 9, 28, 18).toUtc(),
      );
      await harness.seedWorkout(
        title: 'Legs 2',
        start: DateTime(2026, 10, 15, 18).toUtc(),
        end: DateTime(2026, 10, 15, 20, 9).toUtc(),
        blocks: [
          strengthBlock('Beinbeuger', 2, id: 'a'),
          strengthBlock('Beinstrecker', 3, id: 'b'),
        ],
      );
    });
    await pumpHome(tester);

    expect(findKennung('Oktober 2026'), findsOneWidget);
    expect(find.text('2 Trainings'), findsOneWidget);
    expect(findKennung('September 2026'), findsOneWidget);
    expect(find.text('1 Training'), findsOneWidget);
    expect(find.text('Do'), findsOneWidget);
    expect(find.text('15'), findsOneWidget);
    expect(find.text('Legs 2'), findsOneWidget);
    expect(find.text('2 h 9 min'), findsOneWidget);
    expect(find.text('2 Sätze · Beinbeuger'), findsOneWidget);
    expect(find.text('3 Sätze · Beinstrecker'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Wischen zum Löschen erst nach Bestätigung', (tester) async {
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

    await tester.drag(find.text('Legs 2'), const Offset(-500, 0));
    await settle(tester);
    await tester.tap(_inDialog('Löschen'));
    await settle(tester);
    expect(find.text('Legs 2'), findsNothing);
    final remaining = await tester.runAsync(harness.repository.readDiary);
    expect(remaining, isEmpty);
  });

  testWidgets('Bearbeiten-Modus löscht per rotem Minus nach Bestätigung', (
    tester,
  ) async {
    await tester.runAsync(
      () => harness.seedWorkout(
        title: 'Push',
        start: DateTime(2026, 10, 14, 18).toUtc(),
        end: DateTime(2026, 10, 14, 19).toUtc(),
      ),
    );
    await pumpHome(tester);

    await tester.tap(find.text('Bearbeiten'));
    await settle(tester);
    await tester.tap(find.byIcon(CupertinoIcons.minus_circle_fill));
    await settle(tester);
    await tester.tap(_inDialog('Löschen'));
    await settle(tester);

    expect(find.text('Push'), findsNothing);
    expect(find.text('Noch keine Trainings'), findsOneWidget);
  });

  testWidgets('Leiste ist in allen Segmenten gleich, „Bearbeiten“ nur an '
      'einer Stelle und nur bei bearbeitbarem Inhalt', (tester) async {
    await tester.runAsync(() async {
      await harness.seedWorkout(
        title: 'Push',
        start: DateTime(2026, 10, 14, 18).toUtc(),
        end: DateTime(2026, 10, 14, 19).toUtc(),
      );
      await seedPlan(harness, name: 'Ganzkörper A');
    });
    await pumpHome(tester);
    // „+“ der Leiste; „Neuer Plan“ trägt ein eigenes Plus-Aktionssymbol.
    Finder add() => find.descendant(
      of: find.byWidgetPredicate(
        (widget) => widget is GainerToolbarButton || widget is GainerMenuButton,
      ),
      matching: find.byIcon(CupertinoIcons.add),
    );

    // Tagebuch: Bearbeiten links, Plus rechts.
    expect(find.text('Bearbeiten'), findsOneWidget);
    expect(find.byKey(const ValueKey('training-edit-toggle')), findsOneWidget);
    expect(add(), findsOneWidget);
    final editLeft = tester.getTopLeft(find.text('Bearbeiten'));
    final addRight = tester.getTopLeft(add());

    // Pläne: dieselben Knöpfe an derselben Stelle, kein zweites Bearbeiten
    // über der Liste.
    await tester.tap(find.text('Pläne'));
    await settle(tester);
    expect(find.text('Bearbeiten'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('training-plans-edit-toggle')),
      findsOneWidget,
    );
    expect(tester.getTopLeft(find.text('Bearbeiten')), editLeft);
    expect(tester.getTopLeft(add()), addRight);
    await tester.tap(find.text('Bearbeiten'));
    await settle(tester);
    expect(find.byIcon(CupertinoIcons.archivebox), findsOneWidget);
    expect(find.text('Fertig'), findsOneWidget);
    await tester.tap(find.text('Fertig'));
    await settle(tester);
    expect(find.byIcon(CupertinoIcons.archivebox), findsNothing);

    // Statistik: nichts zu bearbeiten, Plus bleibt an seinem Platz.
    await tester.tap(find.text('Statistik'));
    await settle(tester);
    expect(find.text('Bearbeiten'), findsNothing);
    expect(tester.getTopLeft(add()), addRight);
  });

  testWidgets('+ startet ein leeres Training', (tester) async {
    await pumpHome(tester);

    await tester.tap(find.byIcon(CupertinoIcons.add));
    await settle(tester);

    expect(find.text('Beenden'), findsOneWidget);
    final active = await tester.runAsync(harness.repository.readActiveWorkout);
    expect(active?.title, 'Training');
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
  });

  testWidgets('Pläne und Statistik zeigen eigene Segmente', (tester) async {
    await pumpHome(tester);

    await tester.tap(find.text('Pläne'));
    await settle(tester);
    expect(find.text('Noch keine Trainings'), findsNothing);
    // „Neuer Plan“ steht als letzte Zeile der Planliste.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('training-plans-new')),
        matching: find.text('Neuer Plan'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Statistik'));
    await settle(tester);
    expect(find.text('Noch keine Statistik'), findsOneWidget);
  });

  testWidgets('langes Drücken öffnet das Kontextmenü des Trainings', (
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

    expect(find.text('Wiederholen'), findsOneWidget);
    expect(find.text('Als Trainingsplan speichern'), findsOneWidget);
    expect(find.text('Löschen'), findsOneWidget);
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

  testWidgets(
    'Löschen eines noch nicht gesendeten Trainings lässt keinen Eintrag zurück',
    (tester) async {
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
      await tester.tap(find.text('Löschen'));
      await settle(tester);
      await tester.tap(_inDialog('Löschen'));
      await settle(tester);

      expect(find.text('Legs 2'), findsNothing);
      expect(await tester.runAsync(harness.store.readOutbox), isEmpty);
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

    Future<String> seedRhythm(
      WidgetTester tester, {
      int todaySlotIndex = 0,
    }) async {
      final planId = await tester.runAsync(() async {
        final push = await seedPlan(harness, name: 'Ganzkörper A');
        await harness.repository.schedule.saveRhythm(
          mode: TrainingScheduleMode.cycle,
          slots: [
            TrainingScheduleSlot(planId: push.planId),
            const TrainingScheduleSlot(),
          ],
          todaySlotIndex: todaySlotIndex,
        );
        return push.planId;
      });
      return planId!;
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

      expect(
        find.descendant(
          of: find.byKey(const ValueKey('training-today-card')),
          matching: find.text('Heute: Ganzkörper A'),
        ),
        findsOneWidget,
      );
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

    testWidgets('fehlt am Ruhetag', (tester) async {
      await seedRhythm(tester, todaySlotIndex: 1);
      await pumpHome(tester);
      expect(find.byKey(const ValueKey('training-today-card')), findsNothing);
    });

    testWidgets('verschwindet nach dem Beenden', (tester) async {
      final planId = await seedRhythm(tester);
      await pumpHome(tester);
      expect(todayStart(), findsOneWidget);

      final workout = await tester.runAsync(
        () => harness.repository.startFromPlan(planId),
      );
      await tester.runAsync(activeWorkout.load);
      await settle(tester);
      // Läuft ein Training, zeigt die Minileiste es; die Karte fehlt.
      expect(find.byKey(const ValueKey('training-today-card')), findsNothing);

      harness.now = harness.now.add(const Duration(hours: 1));
      await tester.runAsync(
        () => harness.repository.finishWorkout(workout!.workoutId),
      );
      await tester.runAsync(activeWorkout.load);
      await settle(tester);

      expect(find.byKey(const ValueKey('training-today-card')), findsNothing);
      expect(find.text('Ganzkörper A'), findsOneWidget);
    });
  });
}
