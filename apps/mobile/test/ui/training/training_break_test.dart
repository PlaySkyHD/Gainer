import 'package:clock/clock.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/training_break.dart';
import 'package:gainer_mobile/domain/models/training/training_plan_model.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/training_break_sheet.dart';
import 'package:gainer_mobile/ui/features/training/training_plans_section.dart';
import 'package:gainer_mobile/ui/features/training/training_schedule_sheet.dart';
import 'package:gainer_mobile/ui/features/training/training_today_card.dart';

import 'training_plans_test_support.dart';
import 'training_test_support.dart';

// Die Harness-Uhr steht auf Samstag, 17.10.2026, 9:00 UTC.
final _today = LocalDay(2026, 10, 17);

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

  TrainingBreak pause(int from, int through) => TrainingBreak(
    from: _today.addDays(from),
    through: _today.addDays(through),
  );

  /// Reihenfolge A, B mit Wochenziel 1 und je einem Training A in den
  /// letzten [weeks] Wochen; dran ist B.
  Future<List<TrainingPlanModel>> seedSequence({int weeks = 0}) async {
    final plans = [
      for (final name in ['A', 'B']) await seedPlan(harness, name: name),
    ];
    final now = harness.now;
    for (var back = weeks; back > 0; back--) {
      await seedFinishedFromPlan(
        harness,
        plans.first,
        now.subtract(Duration(days: 7 * back)),
      );
    }
    harness.now = now;
    await harness.repository.schedule.saveRhythm(
      mode: TrainingScheduleMode.sequence,
      slots: [
        for (final plan in plans) TrainingScheduleSlot(planId: plan.planId),
      ],
      weeklyGoal: 1,
    );
    return plans;
  }

  /// Jeden Tag Push.
  Future<TrainingPlanModel> seedDaily() async {
    final plan = await seedPlan(harness, name: 'Push');
    await harness.repository.schedule.saveRhythm(
      mode: TrainingScheduleMode.cycle,
      slots: [TrainingScheduleSlot(planId: plan.planId)],
    );
    return plan;
  }

  Future<void> addBreak(TrainingBreak value) =>
      harness.repository.schedule.saveBreak(value);

  Future<List<TrainingBreak>> stored(WidgetTester tester) async =>
      (await tester.runAsync(harness.repository.schedule.read))!
          .continuity
          .breaks;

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

  Future<void> tapKey(WidgetTester tester, String key) async {
    final finder = find.byKey(ValueKey(key));
    await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await settle(tester);
  }

  Future<void> scrollEditor(WidgetTester tester, Finder target, double delta) =>
      tester.scrollUntilVisible(
        target,
        delta,
        scrollable: find
            .descendant(
              of: find.byType(TrainingScheduleEditor),
              matching: find.byType(Scrollable),
            )
            .first,
      );

  /// Vom offenen Editor in die Liste der Pausen.
  Future<void> openBreaks(WidgetTester tester) async {
    await scrollEditor(
      tester,
      find.byKey(const ValueKey('schedule-breaks')),
      200,
    );
    await tapKey(tester, 'schedule-breaks');
  }

  Future<void> openList(WidgetTester tester) async {
    await tapKey(tester, 'training-plans-schedule');
    await openBreaks(tester);
  }

  Finder inCard(String text) => find.descendant(
    of: find.byKey(const ValueKey('training-today-card')),
    matching: find.text(text),
  );

  group('Heute-Karte', () {
    testWidgets('Serie ab zwei Wochen als eigenes VoiceOver-Element', (
      tester,
    ) async {
      await tester.runAsync(() => seedSequence(weeks: 2));
      await pumpSection(tester);

      expect(inCard('Diese Woche: 0 von 1 Trainingstag'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Wochenziel 2 Wochen in Folge erreicht'),
        findsOneWidget,
      );
    });

    testWidgets('eine einzelne Woche zeigt keine Serie', (tester) async {
      await tester.runAsync(() => seedSequence(weeks: 1));
      await pumpSection(tester);

      expect(inCard('Diese Woche: 0 von 1 Trainingstag'), findsOneWidget);
      expect(find.textContaining('in Folge'), findsNothing);
    });

    testWidgets('Pause aus dem Menü eintragen und wieder beenden', (
      tester,
    ) async {
      await tester.runAsync(() => seedSequence(weeks: 2));
      await pumpSection(tester);

      await tapKey(tester, 'training-today-actions');
      await tester.tap(find.text('Pause eintragen…'));
      await settle(tester);
      expect(find.text('7 Tage'), findsOneWidget);
      await tapKey(tester, 'training-break-save');

      expect(await stored(tester), [pause(0, 6)]);
      expect(inCard('Pause'), findsOneWidget);
      expect(inCard('Bis Fr., 23. Okt. · Danach: B'), findsOneWidget);
      expect(inCard('Wochenziel 2 Wochen in Folge erreicht'), findsOneWidget);
      expect(find.textContaining('Diese Woche'), findsNothing);
      expect(find.byKey(const ValueKey('training-today-start')), findsNothing);

      // Langes Drücken bietet dieselben Aktionen wie das Menü.
      await tester.longPress(find.byKey(const ValueKey('training-today-card')));
      await settle(tester);
      expect(find.text('Pause ändern…'), findsOneWidget);
      expect(find.text('Überspringen'), findsNothing);
      await tester.tap(find.text('Pause beenden'));
      await settle(tester);
      await finishConfirmation(tester);

      expect(await stored(tester), isEmpty);
      expect(findTodayPanel('B', kicker: 'Als Nächstes'), findsOneWidget);
    });

    testWidgets('geplante Tage nennen das nächste Training nach der Pause', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await seedDaily();
        await addBreak(pause(-1, 0));
      });
      await pumpSection(tester);

      expect(inCard('Bis heute · Nächstes: Push am So'), findsOneWidget);
    });

    testWidgets('nennt das nächste Training auch nach mehr als 60 Tagen', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await seedDaily();
        await addBreak(pause(0, 89));
      });
      await pumpSection(tester);

      expect(
        inCard('Bis Do., 14. Jan. 2027 · Nächstes: Push am Fr., 15. Jan. 2027'),
        findsOneWidget,
      );
    });

    testWidgets('trotz Pause trainiert gilt als erledigt', (tester) async {
      await tester.runAsync(() async {
        await seedDaily();
        final other = await seedPlan(harness, name: 'Arme');
        await addBreak(pause(-1, 6));
        await seedFinishedFromPlan(harness, other, harness.now);
      });
      await pumpSection(tester);

      expect(inCard('Heute erledigt: Arme'), findsOneWidget);
      expect(inCard('Pause'), findsNothing);
    });

    testWidgets('eine Pause trägt keine Hauptaktion', (tester) async {
      final projection = await tester.runAsync(() async {
        await seedDaily();
        await addBreak(pause(0, 0));
        return harness.repository.schedule.readProjection();
      });

      expect(
        TrainingTodayCard.showsMainAction(projection!, running: false),
        isFalse,
      );
    });
  });

  group('Pausen im Editor', () {
    testWidgets('gelten sofort, der ungesicherte Entwurf bleibt stehen', (
      tester,
    ) async {
      await tester.runAsync(seedDaily);
      await pumpSection(tester);
      await tapKey(tester, 'training-plans-schedule');
      await tapKey(tester, 'schedule-add-rest');
      await openBreaks(tester);
      expect(find.text('Noch keine Pause'), findsOneWidget);

      await tapKey(tester, 'training-breaks-add');
      await tapKey(tester, 'training-break-save');
      expect(find.text('17. Okt. – 23. Okt.'), findsOneWidget);
      expect(find.text('7 Tage · läuft'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Schließen').last);
      await settle(tester);
      expect(find.text('Bis Fr., 23. Okt.'), findsOneWidget);
      // Der ergänzte Ruhetag ist noch da und noch nicht gesichert.
      await scrollEditor(tester, find.text('Tag 2'), -200);
      await tester.tap(find.bySemanticsLabel('Schließen').last);
      await settle(tester);

      expect(inCard('Pause'), findsOneWidget);
      final schedule = await tester.runAsync(harness.repository.schedule.read);
      expect(schedule!.slots, hasLength(1));
    });

    testWidgets('die Vorschau zeigt Pausentage, auch im Entwurf', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await seedDaily();
        await addBreak(pause(1, 2));
      });
      await pumpSection(tester);
      await tapKey(tester, 'training-plans-schedule');
      final paused = find.descendant(
        of: find.byType(TrainingScheduleEditor),
        matching: find.text('Pause'),
      );
      await scrollEditor(tester, paused.first, 200);
      expect(paused, findsNWidgets(2));

      await tapKey(tester, 'schedule-add-rest');
      expect(paused, findsNWidgets(2));
    });

    testWidgets('neueste zuerst; Wischen löscht nach Rückfrage', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await seedDaily();
        await addBreak(pause(-20, -20));
        await addBreak(pause(10, 11));
      });
      await pumpSection(tester);
      await openList(tester);

      final planned = find.text('2 Tage · geplant');
      final past = find.text('1 Tag');
      expect(
        tester.getTopLeft(planned).dy,
        lessThan(tester.getTopLeft(past).dy),
      );
      await tester.drag(past, const Offset(-600, 0));
      await settle(tester);
      expect(find.text('Pause löschen?'), findsOneWidget);
      await tester.tap(find.text('Löschen').last);
      await settle(tester);

      expect(past, findsNothing);
      expect(await stored(tester), [pause(10, 11)]);
    });
  });

  group('Sheet einer Pause', () {
    Future<void> pumpSheet(
      WidgetTester tester, {
      TrainingBreak? existing,
      double textScale = 1,
    }) async {
      usePhoneSize(tester);
      await tester.pumpWidget(
        trainingTestApp(
          textScale: textScale,
          home: Builder(
            builder: (context) => CupertinoButton(
              onPressed: () => showTrainingBreakSheet(
                context,
                repository: harness.repository,
                existing: existing,
              ),
              child: const Text('Öffnen'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Öffnen'));
      await settle(tester);
    }

    GainerDateRow row(WidgetTester tester, String key) =>
        tester.widget<GainerDateRow>(find.byKey(ValueKey(key)));

    testWidgets('„Von“ nach „Bis“ rückt „Bis“ mit gleicher Dauer nach', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await seedDaily();
        await addBreak(pause(0, 6));
      });
      await pumpSheet(tester, existing: pause(0, 6));
      GainerPillButton save() =>
          tester.widget(find.byKey(const ValueKey('training-break-save')));
      expect(save().onPressed, isNull);

      row(tester, 'training-break-from').onChanged!(
        _today.addDays(9).toDateTime(),
      );
      await tester.pump();
      expect(
        row(tester, 'training-break-through').value,
        _today.addDays(15).toDateTime(),
      );
      expect(find.text('7 Tage'), findsOneWidget);

      // Früher beginnen lässt das Ende stehen; zu lang lässt sich nicht
      // sichern und sagt warum.
      row(tester, 'training-break-from').onChanged!(
        _today.addDays(-360).toDateTime(),
      );
      await tester.pump();
      expect(
        find.text('Eine Pause dauert höchstens 366 Tage.'),
        findsOneWidget,
      );
      expect(save().onPressed, isNull);
    });

    testWidgets('Fehler beim Sichern lässt den Zeitraum stehen', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await seedDaily();
        await addBreak(pause(0, 6));
      });
      await pumpSheet(tester, existing: pause(0, 6));
      row(tester, 'training-break-through').onChanged!(
        _today.addDays(2).toDateTime(),
      );
      // Währenddessen auf einem anderen Weg gelöscht.
      await tester.runAsync(
        () => harness.repository.schedule.deleteBreak(pause(0, 6)),
      );
      await tester.pump();
      await tapKey(tester, 'training-break-save');

      expect(
        find.text('Diese Pause hat sich inzwischen geändert.'),
        findsOneWidget,
      );
      expect(find.text('3 Tage'), findsOneWidget);
      expect(await stored(tester), isEmpty);
    });

    testWidgets('löschen nach Rückfrage', (tester) async {
      await tester.runAsync(() async {
        await seedDaily();
        await addBreak(pause(0, 6));
      });
      await pumpSheet(tester, existing: pause(0, 6));
      await tapKey(tester, 'training-break-delete');
      await tester.tap(find.text('Löschen').last);
      await settle(tester);

      expect(find.byType(TrainingBreakEditor), findsNothing);
      expect(await stored(tester), isEmpty);
    });

    testWidgets('Textgröße 2 läuft nirgends über', (tester) async {
      await tester.runAsync(() async {
        await seedSequence(weeks: 2);
        await addBreak(pause(0, 80));
      });
      await pumpSheet(tester, existing: pause(0, 80), textScale: 2);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await pumpSection(tester, textScale: 2);
      expect(inCard('Pause'), findsOneWidget);
      await openList(tester);
      expect(find.text('81 Tage · läuft'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets(
    'Pause: Karte, Liste und Sheet',
    (tester) => withClock(Clock.fixed(DateTime(2026, 10, 17, 11)), () async {
      await tester.runAsync(() async {
        await seedSequence(weeks: 6);
        await addBreak(pause(-60, -54));
        await addBreak(pause(-2, 6));
      });
      await pumpSection(tester);
      await expectLater(
        find.byType(CupertinoApp),
        matchesGoldenFile('goldens/training_break_card_light.png'),
      );

      await openList(tester);
      await expectLater(
        find.byType(CupertinoApp),
        matchesGoldenFile('goldens/training_break_list_light.png'),
      );

      await tester.tap(find.text('9 Tage · läuft'));
      await settle(tester);
      await expectLater(
        find.byType(CupertinoApp),
        matchesGoldenFile('goldens/training_break_edit_light.png'),
      );
    }),
    tags: ['golden'],
  );
}
