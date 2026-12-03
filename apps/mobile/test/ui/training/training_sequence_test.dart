import 'package:flutter/cupertino.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/training/training_schedule_repository.dart';
import 'package:gainer_mobile/domain/models/training/training_plan_model.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/training_plans_section.dart';
import 'package:gainer_mobile/ui/features/training/training_schedule_sheet.dart';
import 'package:gainer_mobile/ui/features/training/training_today_card.dart';

import 'training_plans_test_support.dart';
import 'training_test_support.dart';

// Die Harness-Uhr steht auf Samstag, 17.10.2026, 9:00 UTC.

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

  Future<void> pumpSection(WidgetTester tester, {double textScale = 1}) async {
    usePhoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        textScale: textScale,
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

  Future<List<TrainingPlanModel>> seedPlans(List<String> names) async => [
    for (final name in names) await seedPlan(harness, name: name),
  ];

  Future<List<TrainingPlanModel>> seedSequence({
    List<String> names = const ['A', 'B', 'C'],
    int? weeklyGoal,
  }) async {
    final plans = await seedPlans(names);
    await harness.repository.schedule.saveRhythm(
      mode: TrainingScheduleMode.sequence,
      slots: [
        for (final plan in plans) TrainingScheduleSlot(planId: plan.planId),
      ],
      weeklyGoal: weeklyGoal,
    );
    return plans;
  }

  Future<void> openEditor(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('training-plans-schedule')));
    await settle(tester);
  }

  Finder saveButton() => find.byKey(const ValueKey('schedule-save'));

  bool saveEnabled(WidgetTester tester) =>
      tester.widget<GainerPillButton>(saveButton()).onPressed != null;

  Future<TrainingSchedule?> readSchedule(WidgetTester tester) =>
      tester.runAsync(harness.repository.schedule.read).then((s) => s);

  Finder inEditor(Finder finder) => find.descendant(
    of: find.byType(TrainingScheduleEditor),
    matching: finder,
  );

  Finder editorList() => find
      .ancestor(
        of: find.text('Reihenfolge').first,
        matching: find.byType(Scrollable),
      )
      .first;

  /// Jetzt-Panel „Als Nächstes“ der Heute-Karte im Trainings-Tab mit [name]
  /// als Titel; die Planliste darunter nennt dieselben Namen.
  Finder nextPanel(String name) => findTodayPanel(name, kicker: 'Als Nächstes');

  /// Titel des Jetzt-Panels „Als Nächstes“, etwa für langes Drücken.
  Finder nextTitle(String name) =>
      find.descendant(of: nextPanel(name), matching: find.text(name));

  group('Heute-Karte in der Reihenfolge', () {
    testWidgets('Als Nächstes mit Starten startet den Plan', (tester) async {
      await tester.runAsync(() async {
        final plans = await seedSequence();
        await seedFinishedFromPlan(
          harness,
          plans[0],
          DateTime.utc(2026, 10, 16, 16),
        );
        harness.now = DateTime.utc(2026, 10, 17, 9);
      });
      await pumpSection(tester);

      expect(nextPanel('B'), findsOneWidget);
      expect(find.text('Ruhetag'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('training-today-start')));
      await settle(tester);
      final active = await tester.runAsync(
        harness.repository.readActiveWorkout,
      );
      expect(active?.title, 'B');
    });

    testWidgets('Heute erledigt nennt den nächsten Plan, ohne Taste', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final plans = await seedSequence();
        await seedFinishedFromPlan(
          harness,
          plans[1],
          DateTime.utc(2026, 10, 17, 6),
        );
      });
      await pumpSection(tester);

      expect(find.text('Heute erledigt: B · Als Nächstes: C'), findsOneWidget);
      expect(find.byKey(const ValueKey('training-today-start')), findsNothing);
    });

    testWidgets('Kein aktiver Plan: Rhythmus bearbeiten öffnet den Editor', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final plans = await seedSequence(names: ['A']);
        await harness.repository.archivePlan(plans.single.planId);
      });
      await pumpSection(tester);

      expect(find.text('Kein aktiver Plan im Rhythmus'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('training-today-edit-schedule')),
      );
      await settle(tester);
      expect(find.byType(TrainingScheduleEditor), findsOneWidget);
    });

    testWidgets('Wochenziel: Zeile mit identischem VoiceOver-Text', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.runAsync(() async {
        final plans = await seedSequence(weeklyGoal: 3);
        // Donnerstag und zweimal Freitag: zwei Trainingstage.
        await seedFinishedFromPlan(
          harness,
          plans[0],
          DateTime.utc(2026, 10, 15, 16),
        );
        await seedFinishedFromPlan(
          harness,
          plans[1],
          DateTime.utc(2026, 10, 16, 6),
        );
        await seedFinishedFromPlan(
          harness,
          plans[2],
          DateTime.utc(2026, 10, 16, 16),
        );
        harness.now = DateTime.utc(2026, 10, 17, 9);
      });
      await pumpSection(tester);

      expect(nextPanel('A'), findsOneWidget);
      expect(find.text('Diese Woche: 2 von 3 Trainingstagen'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Diese Woche: 2 von 3 Trainingstagen'),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('Ohne Wochenziel keine Zeile', (tester) async {
      await tester.runAsync(seedSequence);
      await pumpSection(tester);
      expect(nextPanel('A'), findsOneWidget);
      expect(find.textContaining('Diese Woche'), findsNothing);
    });

    testWidgets('Menü: Überspringen mit „Danach“ und Als Nächstes festlegen', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final plans = await seedSequence();
        await seedFinishedFromPlan(
          harness,
          plans[0],
          DateTime.utc(2026, 10, 16, 16),
        );
        harness.now = DateTime.utc(2026, 10, 17, 9);
      });
      await pumpSection(tester);
      expect(nextPanel('B'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('training-today-actions')));
      await settle(tester);
      expect(find.text('Überspringen'), findsOneWidget);
      expect(find.text('Danach: C'), findsOneWidget);
      expect(find.text('Als Nächstes festlegen'), findsOneWidget);
      expect(find.textContaining('Verschieben'), findsNothing);
      expect(find.textContaining('nachholen'), findsNothing);
      // A, B, C im Untermenü, Haken nur bei B.
      expect(find.byType(CupertinoMenuItem), findsNWidgets(4));
      expect(find.byIcon(CupertinoIcons.checkmark), findsOneWidget);
      final bRow = find.ancestor(
        of: find.byIcon(CupertinoIcons.checkmark),
        matching: find.byType(CupertinoMenuItem),
      );
      expect(
        find.descendant(of: bRow, matching: find.text('B')),
        findsOneWidget,
      );

      await tester.tap(find.text('Überspringen'));
      await settle(tester);
      expect(nextPanel('C'), findsOneWidget);
      expect(find.byType(CupertinoMenuItem), findsNothing);

      await tester.tap(find.byKey(const ValueKey('training-today-actions')));
      await settle(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(CupertinoMenuItem),
          matching: find.text('A'),
        ),
      );
      await settle(tester);
      expect(nextPanel('A'), findsOneWidget);

      final schedule = await readSchedule(tester);
      expect(schedule!.validFrom, LocalDay(2026, 10, 17));
      final outbox = await tester.runAsync(
        () => harness.store.readOutbox(
          aggregateType: trainingScheduleAggregateType,
        ),
      );
      expect(outbox, hasLength(1));
    });

    testWidgets('Langes Drücken öffnet das Kontext-Sheet der Reihenfolge', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final plans = await seedSequence();
        await seedFinishedFromPlan(
          harness,
          plans[0],
          DateTime.utc(2026, 10, 16, 16),
        );
        harness.now = DateTime.utc(2026, 10, 17, 9);
      });
      await pumpSection(tester);
      expect(nextPanel('B'), findsOneWidget);

      await tester.longPress(nextTitle('B'));
      await settle(tester);
      expect(find.text('Überspringen'), findsOneWidget);
      expect(find.text('Danach: C'), findsOneWidget);
      expect(find.text('Als Nächstes festlegen…'), findsOneWidget);
      expect(find.textContaining('Verschieben'), findsNothing);

      await tester.tap(find.text('Überspringen'));
      await settle(tester);
      expect(nextPanel('C'), findsOneWidget);

      await tester.longPress(nextTitle('C'));
      await settle(tester);
      await tester.tap(find.text('Als Nächstes festlegen…'));
      await settle(tester);
      expect(find.text('Als Nächstes festlegen'), findsOneWidget);
      expect(find.text('Ist gerade als Nächstes dran.'), findsOneWidget);
      await tester.tap(find.text('A').last);
      await settle(tester);
      expect(nextPanel('A'), findsOneWidget);
    });

    testWidgets('VoiceOver-Aktion „Tagesaktionen“ öffnet das Kontext-Sheet', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.runAsync(seedSequence);
      await pumpSection(tester);
      expect(nextPanel('A'), findsOneWidget);

      final node = tester.getSemantics(
        find
            .ancestor(
              of: nextPanel('A'),
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is Semantics &&
                    (widget.properties.customSemanticsActions?.keys.any(
                          (action) => action.label == 'Tagesaktionen',
                        ) ??
                        false),
              ),
            )
            .first,
      );
      final id = node.getSemanticsData().customSemanticsActionIds!.firstWhere(
        (id) => CustomSemanticsAction.getAction(id)!.label == 'Tagesaktionen',
      );
      node.owner!.performAction(node.id, SemanticsAction.customAction, id);
      await settle(tester);
      expect(find.text('Überspringen'), findsOneWidget);
      expect(find.text('Danach: C'), findsNothing);
      expect(find.text('Danach: B'), findsOneWidget);
      expect(find.text('Als Nächstes festlegen…'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('Panel der Übersicht: Planname groß und Training starten', (
      tester,
    ) async {
      final projection = await tester.runAsync(() async {
        await seedSequence(weeklyGoal: 2);
        return harness.repository.schedule.readProjection();
      });
      String? started;
      usePhoneSize(tester);
      await tester.pumpWidget(
        trainingTestApp(
          home: GainerScaffold(
            title: 'Übersicht',
            children: [
              TrainingTodayCard(
                projection: projection!,
                layout: TrainingTodayLayout.panel,
                onStart: (planId) => started = planId,
                onSetup: () {},
                onActions: (_, {choice}) {},
                onSequenceAction: (_) {},
              ),
            ],
          ),
        ),
      );
      await settle(tester);

      // Wie jedes Training von heute mit dem Kicker „Heute · Training“.
      expect(findTodayPanel('A', kicker: 'Heute · Training'), findsOneWidget);
      expect(find.text('Diese Woche: 0 von 2 Trainingstagen'), findsOneWidget);
      expect(
        TrainingTodayCard.showsMainAction(projection, running: false),
        isTrue,
      );
      await tester.tap(find.text('Training starten'));
      expect(started, projection.sequencePlans.first);
    });
  });

  for (final scale in [1.3, 1.5, 2.0]) {
    testWidgets('Karte „Als Nächstes“ bei Textgröße $scale', (tester) async {
      await tester.runAsync(() => seedSequence(weeklyGoal: 3));
      await pumpSection(tester, textScale: scale);
      expect(tester.takeException(), isNull);
      expect(find.textContaining('Diese Woche'), findsOneWidget);
      expect(find.byKey(const ValueKey('training-today-actions')), findsOne);
      expect(find.byKey(const ValueKey('training-today-start')), findsOne);
    });

    testWidgets('Karte „Heute erledigt“ bei Textgröße $scale', (tester) async {
      await tester.runAsync(() async {
        final plans = await seedSequence(weeklyGoal: 3);
        await seedFinishedFromPlan(
          harness,
          plans[0],
          DateTime.utc(2026, 10, 17, 6),
        );
      });
      await pumpSection(tester, textScale: scale);
      expect(find.text('Heute erledigt: A · Als Nächstes: B'), findsOneWidget);
      expect(find.byKey(const ValueKey('training-today-actions')), findsOne);
      expect(tester.takeException(), isNull);
    });
  }

  group('Rhythmus-Editor Reihenfolge', () {
    testWidgets('Segment Reihenfolge, Hinweis und Sichern', (tester) async {
      await tester.runAsync(() => seedPlans(['A', 'B', 'C']));
      await pumpSection(tester);
      await openEditor(tester);

      expect(find.text('Zyklus'), findsOneWidget);
      expect(find.text('Feste Tage'), findsOneWidget);
      await tester.tap(find.text('Reihenfolge').first);
      await settle(tester);
      expect(
        find.text(
          'Ohne feste Tage: Gainer zeigt nur, was als Nächstes dran ist.',
        ),
        findsOneWidget,
      );
      expect(find.text('Nächste 14 Tage'), findsNothing);
      expect(inEditor(find.text('Position 1')), findsOneWidget);
      expect(saveEnabled(tester), isTrue);

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('schedule-weekly-goal')),
        200,
        scrollable: editorList(),
      );
      expect(find.text('Aus'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('schedule-weekly-goal')));
      await settle(tester);
      await tester.tap(find.text('3 Trainingstage pro Woche'));
      await settle(tester);

      await tester.tap(saveButton());
      await settle(tester);
      final schedule = await readSchedule(tester);
      expect(schedule!.mode, TrainingScheduleMode.sequence);
      expect(schedule.slots, hasLength(3));
      expect(schedule.weeklyGoal, 3);
      expect(schedule.nextPlanId, isNull);
      expect(nextPanel('A'), findsOneWidget);
    });

    testWidgets('Plan entfernen, erneut hinzufügen, doppelt nicht wählbar', (
      tester,
    ) async {
      await tester.runAsync(() => seedPlans(['A', 'B']));
      await pumpSection(tester);
      await openEditor(tester);
      await tester.tap(find.text('Reihenfolge').first);
      await settle(tester);

      final addButton = find.byKey(const ValueKey('schedule-add-plan'));
      // Alle Pläne stehen schon in der Liste: nichts mehr hinzuzufügen.
      expect(tester.widget<GainerPillButton>(addButton).onPressed, isNull);

      final aRow = find.ancestor(
        of: inEditor(find.text('A')).first,
        matching: find.byType(Dismissible),
      );
      await tester.drag(aRow, const Offset(-600, 0));
      await settle(tester);
      expect(inEditor(find.text('A')), findsNothing);

      await tester.tap(addButton);
      await settle(tester);
      // Nur A steht zur Wahl, B ist schon in der Liste.
      final sheet = find.byWidgetPredicate((w) => w is GainerActionSheet);
      expect(
        find.descendant(of: sheet, matching: find.text('B')),
        findsNothing,
      );
      await tester.tap(find.descendant(of: sheet, matching: find.text('A')));
      await settle(tester);

      await tester.tap(saveButton());
      await settle(tester);
      final schedule = await readSchedule(tester);
      final plans = await tester.runAsync(harness.repository.readPlans);
      final names = {for (final p in plans!) p.planId: p.name};
      expect([for (final s in schedule!.slots) names[s.planId]], ['B', 'A']);
    });

    testWidgets('Ohne Plan ist Sichern deaktiviert', (tester) async {
      await tester.runAsync(() => seedPlans(['A']));
      await pumpSection(tester);
      await openEditor(tester);
      await tester.tap(find.text('Reihenfolge').first);
      await settle(tester);

      final aRow = find.ancestor(
        of: inEditor(find.text('A')).first,
        matching: find.byType(Dismissible),
      );
      await tester.drag(aRow, const Offset(-600, 0));
      await settle(tester);
      expect(saveEnabled(tester), isFalse);
      expect(find.text('Eine Reihenfolge hat 1 bis 28 Pläne.'), findsOneWidget);
    });

    testWidgets('VoiceOver: Nach oben, Nach unten und Entfernen', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.runAsync(() => seedPlans(['A', 'B', 'C']));
      await pumpSection(tester);
      await openEditor(tester);
      await tester.tap(find.text('Reihenfolge').first);
      await settle(tester);

      List<String> actionsOf(String name) {
        final data = tester
            .getSemantics(inEditor(find.text(name)).first)
            .parent!
            .getSemanticsData();
        return [
          for (final id in data.customSemanticsActionIds ?? const <int>[])
            CustomSemanticsAction.getAction(id)!.label!,
        ]..sort();
      }

      expect(actionsOf('A'), ['Entfernen', 'Nach unten']);
      expect(actionsOf('B'), ['Entfernen', 'Nach oben', 'Nach unten']);
      expect(actionsOf('C'), ['Entfernen', 'Nach oben']);

      // Die Zeile liegt im Container von GainerSwipeToDelete mit den Aktionen.
      final node = tester.getSemantics(inEditor(find.text('C')).first).parent!;
      final up = node.getSemanticsData().customSemanticsActionIds!.firstWhere(
        (id) => CustomSemanticsAction.getAction(id)!.label == 'Nach oben',
      );
      node.owner!.performAction(node.id, SemanticsAction.customAction, up);
      await settle(tester);
      await tester.tap(saveButton());
      await settle(tester);

      final schedule = await readSchedule(tester);
      final plans = await tester.runAsync(harness.repository.readPlans);
      final names = {for (final p in plans!) p.planId: p.name};
      expect(
        [for (final s in schedule!.slots) names[s.planId]],
        ['A', 'C', 'B'],
      );
      semantics.dispose();
    });

    testWidgets('Ziehen am Griff ordnet die Pläne um', (tester) async {
      await tester.runAsync(() => seedPlans(['A', 'B', 'C']));
      await pumpSection(tester);
      await openEditor(tester);
      await tester.tap(find.text('Reihenfolge').first);
      await settle(tester);

      final handles = inEditor(find.byType(ReorderableDragStartListener));
      expect(handles, findsNWidgets(3));
      final rowHeight =
          tester.getCenter(handles.at(1)).dy -
          tester.getCenter(handles.at(0)).dy;
      final gesture = await tester.startGesture(
        tester.getCenter(handles.first),
      );
      await tester.pump();
      for (var step = 0; step < 10; step++) {
        await gesture.moveBy(Offset(0, rowHeight * 0.2));
        await tester.pump();
      }
      await gesture.up();
      await settle(tester);

      expect(
        tester.getTopLeft(inEditor(find.text('B')).first).dy,
        lessThan(tester.getTopLeft(inEditor(find.text('A')).first).dy),
      );
      await tester.tap(saveButton());
      await settle(tester);

      final schedule = await readSchedule(tester);
      final plans = await tester.runAsync(harness.repository.readPlans);
      final names = {for (final p in plans!) p.planId: p.name};
      expect(
        [for (final s in schedule!.slots) names[s.planId]],
        ['B', 'C', 'A'],
      );
    });

    testWidgets('Als Nächstes wählen speichert eine Festlegung', (
      tester,
    ) async {
      await tester.runAsync(seedSequence);
      await pumpSection(tester);
      await openEditor(tester);

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('schedule-sequence-next')),
        200,
        scrollable: editorList(),
      );
      await tester.tap(find.byKey(const ValueKey('schedule-sequence-next')));
      await settle(tester);
      await tester.tap(find.text('C').last);
      await settle(tester);
      await tester.tap(saveButton());
      await settle(tester);

      final schedule = await readSchedule(tester);
      expect(schedule!.nextPlanId, isNotNull);
      expect(nextPanel('C'), findsOneWidget);
    });

    for (final scale in [1.3, 1.5, 2.0]) {
      testWidgets('Textgröße $scale läuft nicht über', (tester) async {
        await tester.runAsync(() => seedSequence(weeklyGoal: 3));
        await pumpSection(tester, textScale: scale);
        expect(tester.takeException(), isNull);
        await openEditor(tester);
        expect(tester.takeException(), isNull);
        expect(find.text('Reihenfolge'), findsWidgets);

        for (final key in [
          'schedule-sequence-hint',
          'schedule-add-plan',
          'schedule-sequence-next',
          'schedule-weekly-goal',
        ]) {
          final row = find.byKey(ValueKey(key));
          await tester.scrollUntilVisible(row, 200, scrollable: editorList());
          expect(row, findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      });
    }
  });
}
