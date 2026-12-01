import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/training/schedule_day_actions.dart';
import 'package:gainer_mobile/ui/features/training/training_today_card.dart';

import 'training_plans_test_support.dart';
import 'training_test_support.dart';

// Die Harness-Uhr steht auf Samstag, 17.10.2026, 9:00 UTC.

typedef _Report = (String plan, ScheduledTrainingChoice? choice);

void main() {
  late TrainingHarness harness;

  setUp(() async => harness = await TrainingHarness.create());
  tearDown(() => harness.dispose());

  Future<void> saveCycle(List<String?> planIds) =>
      harness.repository.schedule.saveRhythm(
        mode: TrainingScheduleMode.cycle,
        slots: [for (final id in planIds) TrainingScheduleSlot(planId: id)],
        todaySlotIndex: 0,
      );

  Future<List<_Report>> pumpCard(WidgetTester tester) async {
    final projection = await tester.runAsync(
      harness.repository.schedule.readProjection,
    );
    final reports = <_Report>[];
    usePhoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        home: CupertinoPageScaffold(
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: TrainingTodayCard(
                projection: projection!,
                onStart: (_) {},
                onSetup: () {},
                onActions: (training, {choice}) =>
                    reports.add((training.planName, choice)),
              ),
            ),
          ),
        ),
      ),
    );
    await settle(tester);
    return reports;
  }

  testWidgets('das Pull-down meldet Training und gewählte Aktion', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final push = await seedPlan(harness, name: 'Push');
      final pull = await seedPlan(harness, name: 'Pull');
      await saveCycle([push.planId, pull.planId, null]);
    });
    final reports = await pumpCard(tester);

    await tester.tap(find.byKey(const ValueKey('training-today-actions')));
    await settle(tester);
    await tester.tap(find.text('Überspringen'));
    await settle(tester);
    expect(reports, [('Push', ScheduledTrainingChoice.skip)]);

    // Langes Drücken wählt noch nichts: Der Aufrufer zeigt das Sheet.
    await tester.longPress(find.byKey(const ValueKey('training-today-card')));
    await settle(tester);
    expect(reports.last, ('Push', null));
  });

  testWidgets('der Knopf „…“ steht ruhig ohne Fläche im Kartenkopf', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final push = await seedPlan(harness, name: 'Push');
      await saveCycle([push.planId, null]);
    });
    await pumpCard(tester);
    final menu = tester.widget<GainerMenuButton>(find.byType(GainerMenuButton));
    expect(menu.plain, isTrue);
  });

  testWidgets('zwei Trainings heute: je Training ein Abschnitt mit Namen', (
    tester,
  ) async {
    // Gestern Push verpasst und heute nachgeholt, heute ohnehin Pull.
    harness.now = DateTime.utc(2026, 10, 16, 9);
    await tester.runAsync(() async {
      final push = await seedPlan(harness, name: 'Push');
      final pull = await seedPlan(harness, name: 'Pull');
      await saveCycle([push.planId, pull.planId]);
    });
    harness.now = DateTime.utc(2026, 10, 17, 9);
    await tester.runAsync(() async {
      final projection = await harness.repository.schedule.readProjection();
      final missed = projection
          .day(projection.today.addDays(-1))
          .trainings
          .single;
      await harness.repository.schedule.applyAction(
        missed,
        const ScheduleAction.catchUpToday(),
      );
    });
    final reports = await pumpCard(tester);

    await tester.tap(find.byKey(const ValueKey('training-today-actions')));
    await settle(tester);
    // Überschriften statt „Pull: Überspringen“ in jedem Eintrag.
    expect(
      find.descendant(
        of: find.byType(CupertinoMenuAnchor),
        matching: find.textContaining(': '),
      ),
      findsNothing,
    );
    final pullTitle = find.descendant(
      of: find.byType(CupertinoMenuAnchor),
      matching: find.text('Pull'),
    );
    expect(pullTitle, findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(CupertinoMenuAnchor),
        matching: find.text('Push'),
      ),
      findsOneWidget,
    );
    // Beide Trainings lassen sich überspringen; gemeint ist der Eintrag
    // direkt unter der Überschrift „Pull“.
    final skips = find.text('Überspringen');
    expect(skips, findsNWidgets(2));
    final pullTop = tester.getRect(pullTitle).bottom;
    final below = [
      for (var i = 0; i < 2; i++)
        if (tester.getRect(skips.at(i)).top >= pullTop) skips.at(i),
    ]..sort((a, b) => tester.getRect(a).top.compareTo(tester.getRect(b).top));
    expect(below, isNotEmpty);

    await tester.tap(below.first);
    await settle(tester);
    expect(reports, [('Pull', ScheduledTrainingChoice.skip)]);
  });
}
