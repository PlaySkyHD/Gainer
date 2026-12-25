import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/exercise_catalog_model.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/features/training/training_analysis_screen.dart';

import '../training/training_plans_test_support.dart';
import '../training/training_test_support.dart';
import 'calendar_test_support.dart';

/// Erholungswerte aus Apple Health in der Übersicht: Kacheln von heute,
/// vergangene Tage ohne Check-in und die Karte „Heute wichtig“.
final _checkIn = find.byKey(const ValueKey('calendar-checkin-card'));
final _past = find.byKey(const ValueKey('calendar-recovery-card'));

Finder _in(Finder parent, String text) => find.descendant(
  of: parent,
  matching: find.textContaining(text, findRichText: true),
);

WorkoutBlock _twelveReps(CatalogExercise exercise, int day) => WorkoutBlock(
  workoutExerciseId: testId(700 + day),
  sourceExerciseId: exercise.id,
  exerciseNameSnapshot: exercise.name,
  exerciseTypeSnapshot: ExerciseKind.strength,
  sets: [
    for (var i = 0; i < 3; i++)
      LoggedSet(
        setId: testId(800 + day * 10 + i),
        weightKg: 80,
        repetitions: 12,
      ),
  ],
);

void main() {
  testWidgets('heute ohne Check-in als Kacheln, gestern als Karte', (
    tester,
  ) async {
    usePhoneSize(tester);
    final harness = await createCalendarHarness(tester);
    final yesterday = calendarToday.addDays(-1);
    await tester.runAsync(() async {
      await harness.recovery(calendarToday, sleep: 438, rate: 56, hrv: 51);
      await harness.recovery(yesterday, sleep: 400, rate: 57, hrv: 48);
    });
    await pumpCalendar(tester, harness);

    for (final tile in ['sleep', 'resting-heart-rate', 'hrv']) {
      expect(
        _in(find.byKey(ValueKey('calendar-tile-$tile')), 'aus Apple Health'),
        findsOneWidget,
      );
    }

    await tapDay(tester, yesterday);
    expect(_checkIn, findsNothing);
    expect(_in(_past, '6 h 40 min'), findsOneWidget);
    expect(_in(_past, '57 bpm'), findsOneWidget);
    expect(_in(_past, 'HRV (SDNN)'), findsOneWidget);
  });

  testWidgets('Werte des Check-ins gehen vor', (tester) async {
    usePhoneSize(tester);
    final harness = await createCalendarHarness(tester);
    await tester.runAsync(() async {
      await harness.checkIn(calendarToday, sleepMinutes: 420);
      await harness.recovery(calendarToday, sleep: 438, rate: 56);
    });
    await pumpCalendar(tester, harness, overview: fakeOverview());

    final sleep = find.byKey(const ValueKey('calendar-tile-sleep'));
    expect(sleep, findsOneWidget);
    expect(_in(sleep, 'aus Apple Health'), findsNothing);
    expect(
      _in(
        find.byKey(const ValueKey('calendar-tile-resting-heart-rate')),
        'aus Apple Health',
      ),
      findsOneWidget,
    );
  });

  testWidgets('Ruhepuls und HRV auffällig: Karte nennt Werte und öffnet die '
      'Analyse', (tester) async {
    usePhoneSize(tester);
    final harness = await createCalendarHarness(tester);
    await tester.runAsync(() async {
      final training = harness.training;
      final bench = await seedExercise(training, name: 'Bankdrücken');
      final push = await seedPlan(
        training,
        name: 'Push',
        entries: [planEntry(training, exerciseId: bench.id)],
      );
      // Oberes Ende des Bereichs zweimal erreicht: sonst „Gewicht erhöhen“.
      for (final day in [12, 15, 19]) {
        final start = DateTime.utc(2026, 10, day, 10);
        await training.seedWorkout(
          title: 'Push',
          start: start,
          end: start.add(const Duration(hours: 1)),
          blocks: [_twelveReps(bench, day)],
        );
      }
      await harness.cycle([push.planId]);
      for (var back = 1; back <= 14; back++) {
        await harness.recovery(
          calendarToday.addDays(-back),
          rate: back.isEven ? 55 : 57,
          hrv: back.isEven ? 48 : 56,
        );
      }
      await harness.recovery(calendarToday, rate: 62, hrv: 38);
    });
    await pumpCalendar(tester, harness);

    final card = find.byKey(const ValueKey('day-hint-card'));
    expect(_in(card, 'Ruhepuls 62 bpm (Schnitt 56)'), findsOneWidget);
    expect(_in(card, 'HRV 38 ms (Schnitt 52)'), findsOneWidget);
    expect(_in(card, 'Bankdrücken'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('day-hint-action')));
    await tester.pumpAndSettle();
    expect(find.byType(TrainingAnalysisScreen), findsOneWidget);
  });
}
