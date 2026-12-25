import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/reminders/reminder_plan.dart';
import 'package:gainer_mobile/domain/models/reminders/reminder_preferences.dart';
import 'package:gainer_mobile/domain/models/training/training_break.dart';
import 'package:gainer_mobile/domain/models/training/training_plan_model.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/domain/models/training/week_streak.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';

// Mittwoch, 21. Oktober 2026; am Sonntag darauf endet die Sommerzeit.
final _today = LocalDay(2026, 10, 21);
final _noon = DateTime(2026, 10, 21, 12);
final _monday = LocalDay(2026, 10, 19);

ReminderPreferences _on(Iterable<ReminderKind> kinds, {int? minute}) =>
    kinds.fold(
      ReminderPreferences.defaults,
      (preferences, kind) =>
          preferences.change(kind, enabled: true, minuteOfDay: minute),
    );

TrainingPlanModel _plan(String name) => TrainingPlanModel(
  planId: name,
  name: name,
  previousValueSource: PreviousValueSource.exercise,
);

/// Jeden Tag [plan], sofern nicht verschoben, übersprungen oder erledigt.
TrainingScheduleProjection _daily(
  String plan, {
  LocalDay? today,
  List<TrainingScheduleException> exceptions = const [],
  List<Workout> workouts = const [],
  List<TrainingBreak> breaks = const [],
}) => TrainingScheduleProjection(
  schedule: TrainingSchedule(
    scheduleId: 'schedule',
    mode: TrainingScheduleMode.weekly,
    validFrom: LocalDay(2026, 1, 1),
    slots: List.filled(7, TrainingScheduleSlot(planId: plan)),
    exceptions: exceptions,
  ).withContinuity(ScheduleContinuity(breaks: breaks)),
  plans: [_plan(plan)],
  workouts: workouts,
  today: today ?? _today,
);

ReminderPlan _planned(
  ReminderPreferences preferences, {
  ReminderFacts facts = const ReminderFacts(),
  DateTime? now,
}) => planReminders(preferences: preferences, facts: facts, now: now ?? _noon);

List<String> _ids(ReminderPlan plan) => [
  for (final reminder in plan.scheduled) reminder.id,
];

void main() {
  test('ohne Einstellung ist alles aus; ungültige Werte ergeben den Standard, '
      'gespeicherte bleiben', () {
    final defaults = ReminderPreferences.fromJson('kaputt');
    expect(defaults.anyEnabled, isFalse);
    expect(defaults[ReminderKind.training].minuteOfDay, 17 * 60);
    expect(defaults[ReminderKind.checkIn].minuteOfDay, 8 * 60);
    expect(defaults[ReminderKind.weekReview].minuteOfDay, 9 * 60);

    final broken = ReminderPreferences.fromJson({
      'training': {'enabled': true, 'minute': 1440},
      'checkIn': {'enabled': 'ja', 'minute': 5},
    });
    expect(broken[ReminderKind.training].enabled, isTrue);
    expect(broken[ReminderKind.training].minuteOfDay, 17 * 60);
    expect(broken[ReminderKind.checkIn].enabled, isFalse);
    expect(broken[ReminderKind.checkIn].minuteOfDay, 5);

    final changed = defaults.change(ReminderKind.checkIn, minuteOfDay: 431);
    expect(ReminderPreferences.fromJson(changed.toJson()), changed);
  });

  test('ausgeschaltet entsteht nichts, auch bei offenen Anlässen', () {
    final plan = _planned(
      ReminderPreferences.defaults,
      facts: ReminderFacts(
        projection: _daily('Beine'),
        openReviewWeeks: {_monday},
      ),
    );
    expect(plan.scheduled, isEmpty);
    expect(plan.keepDelivered, isEmpty);
  });

  test('alle drei: 14 Tage, eine Rückschau, keine Id doppelt', () {
    final plan = _planned(
      _on(ReminderKind.values, minute: 18 * 60),
      facts: ReminderFacts(
        projection: _daily('Beine'),
        openReviewWeeks: {_monday},
      ),
    );
    expect(plan.scheduled, hasLength(29));
    expect(_ids(plan).toSet(), hasLength(29));
    expect(_ids(plan).first, 'training.2026-10-21');
    expect(_ids(plan), contains('training.2026-11-03'));
    expect(_ids(plan), isNot(contains('training.2026-11-04')));
    expect(_ids(plan).last, 'week-review.2026-10-26');
    final training = plan.scheduled.first;
    expect(training.title, 'Heute steht Beine an');
    expect(training.body, 'Tippe, um dein Training zu öffnen.');
    expect(training.minuteOfDay, 18 * 60);
  });

  test('heute nur, solange die Uhrzeit noch kommt', () {
    final preferences = _on([ReminderKind.checkIn], minute: 12 * 60);
    expect(
      _ids(_planned(preferences, now: DateTime(2026, 10, 21, 11, 59))).first,
      'check-in.2026-10-21',
    );
    // Der Anlass bleibt offen: eine zugestellte Erinnerung bleibt stehen.
    final late = _planned(preferences);
    expect(_ids(late).first, 'check-in.2026-10-22');
    expect(late.scheduled, hasLength(13));
    expect(late.keepDelivered, {'check-in.2026-10-21'});
  });

  test('ein Check-in von heute entfernt nur die Erinnerung von heute', () {
    final plan = _planned(
      _on([ReminderKind.checkIn], minute: 18 * 60),
      facts: const ReminderFacts(checkInDays: {'2026-10-21'}),
    );
    expect(_ids(plan).first, 'check-in.2026-10-22');
    expect(plan.keepDelivered, isEmpty);
  });

  group('Training', () {
    final preferences = _on([ReminderKind.training]);

    test('begonnen, übersprungen oder verschoben erinnert heute nicht', () {
      final running = _planned(
        preferences,
        facts: ReminderFacts(projection: _daily('Beine'), workoutRunning: true),
      );
      expect(_ids(running).first, 'training.2026-10-22');
      expect(running.keepDelivered, isEmpty);

      final skipped = _planned(
        preferences,
        facts: ReminderFacts(
          projection: _daily(
            'Beine',
            exceptions: [
              TrainingScheduleException(date: _today, planId: 'Beine'),
            ],
          ),
        ),
      );
      expect(_ids(skipped).first, 'training.2026-10-22');

      final paused = _planned(
        preferences,
        facts: ReminderFacts(
          projection: _daily(
            'Beine',
            breaks: [TrainingBreak(from: _today, through: _today.addDays(2))],
          ),
        ),
      );
      expect(_ids(paused).first, 'training.2026-10-24');

      final moved = _planned(
        preferences,
        facts: ReminderFacts(
          projection: _daily(
            'Beine',
            exceptions: [
              TrainingScheduleException(
                date: _today,
                planId: 'Beine',
                movedToDate: _today.addDays(1),
              ),
            ],
          ),
        ),
      );
      expect(_ids(moved).first, 'training.2026-10-22');
      expect(moved.scheduled.first.title, 'Heute stehen 2 Trainings an');
    });

    test('beendet erinnert heute nicht', () {
      final start = DateTime(2026, 10, 21, 9).toUtc();
      final plan = _planned(
        preferences,
        facts: ReminderFacts(
          projection: _daily(
            'Beine',
            workouts: [
              Workout(
                workoutId: 'w',
                title: 'Beine',
                startedAtUtc: start,
                endedAtUtc: start.add(const Duration(hours: 1)),
                previousValueSource: PreviousValueSource.exercise,
                sourcePlanId: 'Beine',
              ),
            ],
          ),
        ),
      );
      expect(_ids(plan).first, 'training.2026-10-22');
      expect(plan.keepDelivered, isEmpty);
    });

    test('kürzt lange Plannamen, auch mit Emoji, auf 40 Zeichen', () {
      String title(String name) => _planned(
        preferences,
        facts: ReminderFacts(projection: _daily(name)),
      ).scheduled.first.title;

      expect(title('B' * 40), 'Heute steht ${'B' * 40} an');
      expect(title('B' * 41), 'Heute steht ${'B' * 39}… an');
      expect(title('🏋' * 41), 'Heute steht ${'🏋' * 39}… an');
    });

    test('Reihenfolge und fehlender Rhythmus haben keine Termine', () {
      expect(
        ReminderTrainingAvailability.of(null),
        ReminderTrainingAvailability.noSchedule,
      );
      final sequence = TrainingSchedule.create(
        scheduleId: 'schedule',
        mode: TrainingScheduleMode.sequence,
        slots: const [TrainingScheduleSlot(planId: 'Beine')],
        today: _today,
      );
      expect(
        ReminderTrainingAvailability.of(sequence),
        ReminderTrainingAvailability.sequence,
      );
      final plan = _planned(
        preferences,
        facts: ReminderFacts(
          projection: TrainingScheduleProjection(
            schedule: sequence,
            plans: [_plan('Beine')],
            workouts: const [],
            today: _today,
          ),
        ),
      );
      expect(plan.scheduled, isEmpty);
    });
  });

  group('Wochenrückschau', () {
    final preferences = _on([ReminderKind.weekReview]);
    final lastWeek = _monday.addDays(-7);

    test('plant nur den nächsten Montag und nur mit offener Rückschau', () {
      expect(_planned(preferences).scheduled, isEmpty);
      final plan = _planned(
        preferences,
        facts: ReminderFacts(openReviewWeeks: {_monday}),
      );
      expect(_ids(plan), ['week-review.2026-10-26']);
      expect(plan.scheduled.single.title, 'Deine Wochenrückschau ist da');
      expect(plan.keepDelivered, isEmpty);
    });

    test('am Montag vor 9 Uhr heute, danach der nächste Montag; die '
        'zugestellte bleibt bis zum Ansehen stehen', () {
      ReminderPlan at(DateTime now, Set<LocalDay> open) => _planned(
        preferences,
        facts: ReminderFacts(openReviewWeeks: open),
        now: now,
      );
      expect(_ids(at(DateTime(2026, 10, 19, 8, 59), {lastWeek})), [
        'week-review.2026-10-19',
      ]);
      final after = at(DateTime(2026, 10, 19, 9), {lastWeek, _monday});
      expect(_ids(after), ['week-review.2026-10-26']);
      expect(after.keepDelivered, {'week-review.2026-10-19'});
      final seen = at(DateTime(2026, 10, 20, 9), {_monday});
      expect(seen.keepDelivered, isEmpty);
    });
  });

  test('über die Zeitumstellung bleiben Tag und Uhrzeit gleich', () {
    final plan = _planned(
      _on([ReminderKind.checkIn], minute: 2 * 60 + 30),
      now: DateTime(2026, 10, 24, 23, 59),
    );
    expect(_ids(plan).take(3), [
      'check-in.2026-10-25',
      'check-in.2026-10-26',
      'check-in.2026-10-27',
    ]);
    expect(plan.scheduled.map((r) => r.minuteOfDay).toSet(), {150});
    expect(_ids(plan).toSet(), hasLength(13));
  });
}
