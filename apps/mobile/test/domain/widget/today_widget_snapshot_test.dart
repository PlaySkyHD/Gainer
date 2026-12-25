import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/training_break.dart';
import 'package:gainer_mobile/domain/models/training/training_plan_model.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/domain/models/training/week_streak.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/domain/models/widget/today_widget_snapshot.dart';

const _push = 'plan-push';
const _legs = 'plan-legs';

/// Donnerstag.
final _today = LocalDay(2026, 10, 22);

TrainingPlanModel _plan(String id, String name) => TrainingPlanModel(
  planId: id,
  name: name,
  previousValueSource: PreviousValueSource.exercise,
);

final _plans = [_plan(_push, 'Push'), _plan(_legs, 'Beine')];

TrainingSchedule _cycle(List<String?> slots) => TrainingSchedule.create(
  scheduleId: 'schedule',
  mode: TrainingScheduleMode.cycle,
  slots: [for (final id in slots) TrainingScheduleSlot(planId: id)],
  today: _today,
);

/// Reihenfolge Beine → Push, „als Nächstes“ aus den Trainings abgeleitet.
TrainingSchedule _sequence({int? weeklyGoal}) => TrainingSchedule.create(
  scheduleId: 'schedule',
  mode: TrainingScheduleMode.sequence,
  slots: const [
    TrainingScheduleSlot(planId: _legs),
    TrainingScheduleSlot(planId: _push),
  ],
  today: _today.addDays(-30),
  weeklyGoal: weeklyGoal,
);

Workout _workout({
  String title = 'Freies Training',
  String? planId,
  int hour = 10,
  bool running = false,
  LocalDay? date,
}) {
  final day = date ?? _today;
  final start = DateTime(day.year, day.month, day.day, hour).toUtc();
  return Workout(
    workoutId: '$title-$day-$hour',
    title: title,
    startedAtUtc: start,
    endedAtUtc: running ? null : start.add(const Duration(minutes: 50)),
    previousValueSource: PreviousValueSource.exercise,
    sourcePlanId: planId,
  );
}

TodayWidgetSnapshot _snapshot(
  TrainingSchedule? schedule, {
  List<Workout> workouts = const [],
  LocalDay? today,
}) => TodayWidgetSnapshot.of(
  projection: TrainingScheduleProjection(
    schedule: schedule,
    plans: _plans,
    workouts: workouts,
    today: today ?? _today,
  ),
  running: workouts.where((workout) => workout.isActive).firstOrNull,
  day: null,
  target: null,
);

List<String> _texts(TodayWidgetSnapshot snapshot) => [
  for (final day in snapshot.days) day.planText,
];

void main() {
  group('Plan-Text heute', () {
    test('offenes Training zeigt den Plan', () {
      expect(_texts(_snapshot(_cycle([_legs, null]))).first, 'Beine');
    });

    test('ein laufendes Training geht dem offenen vor', () {
      final snapshot = _snapshot(
        _cycle([_legs, null]),
        workouts: [_workout(running: true)],
      );
      expect(snapshot.days.first.planText, 'Freies Training');
    });

    test('nach dem Training steht das zuletzt beendete als erledigt', () {
      final snapshot = _snapshot(
        _cycle([_legs, null]),
        workouts: [
          _workout(title: 'Beine', planId: _legs, hour: 12),
          _workout(title: 'Früh', hour: 7),
        ],
      );
      expect(snapshot.days.first.planText, 'Beine · erledigt');
    });

    test('ein freies Training lässt den offenen Plan stehen', () {
      final snapshot = _snapshot(_cycle([_legs, null]), workouts: [_workout()]);
      expect(snapshot.days.first.planText, 'Beine');
    });

    test('ausgelassen und verschoben ist heute Ruhetag', () {
      final schedule = _cycle([_legs, null]);
      expect(_texts(_snapshot(schedule.skip(_today, _legs))).first, 'Ruhetag');
      final moved = _texts(
        _snapshot(schedule.moveSingle(_today, _legs, _today.addDays(1))),
      );
      expect(moved.take(2), ['Ruhetag', 'Beine']);
    });

    test('durch Verschieben freie Tage sind Ruhetage', () {
      final texts = _texts(
        _snapshot(_cycle([_legs, null]).shiftRhythm(_today, 2)),
      );
      expect(texts.take(3), ['Ruhetag', 'Ruhetag', 'Beine']);
    });

    test('Pause bis morgen in jedem Modus, außer nach einem Training', () {
      final pause = ScheduleContinuity(
        breaks: [TrainingBreak(from: _today, through: _today.addDays(1))],
      );
      final cycle = _cycle([_legs]).withContinuity(pause);
      expect(_texts(_snapshot(cycle)).take(3), ['Pause', 'Pause', 'Beine']);
      expect(_texts(_snapshot(_sequence().withContinuity(pause))).take(3), [
        'Pause',
        'Pause',
        'Als Nächstes: Beine',
      ]);
      expect(
        _texts(_snapshot(cycle, workouts: [_workout(planId: _legs)])).first,
        'Beine · erledigt',
      );
    });

    test('ohne Rhythmus gibt es keinen Plan', () {
      expect(_texts(_snapshot(null)), List.filled(7, 'Kein Plan'));
    });
  });

  test('die sechs Tage danach folgen dem Zyklus', () {
    expect(_texts(_snapshot(_cycle([_legs, null, _push]))), [
      'Beine',
      'Ruhetag',
      'Push',
      'Beine',
      'Ruhetag',
      'Push',
      'Beine',
    ]);
  });

  group('Reihenfolge', () {
    test('nennt an jedem Tag den nächsten Plan', () {
      expect(
        _texts(_snapshot(_sequence())),
        List.filled(7, 'Als Nächstes: Beine'),
      );
    });

    test('nach dem Training heute erledigt, danach der folgende Plan', () {
      final snapshot = _snapshot(
        _sequence(weeklyGoal: 4),
        workouts: [_workout(title: 'Beine', planId: _legs)],
      );
      expect(_texts(snapshot), [
        'Beine · erledigt',
        ...List.filled(6, 'Als Nächstes: Push'),
      ]);
      expect(snapshot.week, (done: 1, goal: 4));
    });

    test('ohne Wochenziel fehlt die Woche', () {
      expect(_snapshot(_sequence()).week, isNull);
    });
  });

  test('über die Zeitumstellung fehlt kein Tag und keiner ist doppelt', () {
    // In Europa endet die Sommerzeit am 25. Oktober 2026.
    final snapshot = _snapshot(null);
    expect(
      [for (final day in snapshot.days) day.localDate],
      [for (var day = 22; day <= 28; day++) '2026-10-$day'],
    );
  });
}
