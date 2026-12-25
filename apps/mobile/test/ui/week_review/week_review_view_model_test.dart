import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/insights/week_review.dart';
import 'package:gainer_mobile/domain/models/training/training_break.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/domain/models/training/week_streak.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/features/week_review/week_review_view_model.dart';

import 'week_review_test_support.dart';

void main() {
  Future<WeekReviewViewModel> loaded(
    FakeWeekReviewSource source,
    DateTime now,
  ) async {
    final model = WeekReviewViewModel(source: source, clock: () => now);
    await model.load();
    return model;
  }

  test('Montag: Karte der Vorwoche für heute', () async {
    final model = await loaded(
      FakeWeekReviewSource(waterOn(['2026-11-25'])),
      mondayMorning(),
    );

    expect(model.previousWeekStart, LocalDay(2026, 11, 23));
    expect(model.showCard, isTrue);
    expect(model.showCardOn(LocalDay(2026, 11, 30)), isTrue);
  });

  test('Sonntag: noch dieselbe Vorwoche', () async {
    final model = await loaded(
      FakeWeekReviewSource(waterOn(['2026-11-25'])),
      DateTime(2026, 12, 6, 22),
    );

    expect(model.previousWeekStart, LocalDay(2026, 11, 23));
    expect(model.showCardOn(LocalDay(2026, 12, 6)), isTrue);
  });

  test('anderer Tag als heute zeigt keine Karte', () async {
    final model = await loaded(
      FakeWeekReviewSource(waterOn(['2026-11-25'])),
      mondayMorning(),
    );

    expect(model.showCardOn(LocalDay(2026, 11, 29)), isFalse);
    expect(model.showCardOn(LocalDay(2026, 12, 1)), isFalse);
  });

  test('Vorwoche ohne Daten zeigt keine Karte, die Statistik schon', () async {
    final model = await loaded(
      FakeWeekReviewSource(waterOn(['2026-11-18'])),
      mondayMorning(),
    );

    expect(model.previousWeek!.hasData, isFalse);
    expect(model.showCard, isFalse);
    expect(model.hasWeeks, isTrue);
    expect(model.firstWeek, LocalDay(2026, 11, 16));
  });

  test('nur Daten der laufenden Woche: keine Woche erreichbar', () async {
    final model = await loaded(
      FakeWeekReviewSource(waterOn(['2026-11-30'])),
      mondayMorning(),
    );

    expect(model.hasWeeks, isFalse);
    expect(model.showCard, isFalse);
  });

  test('ohne Daten keine Woche', () async {
    final model = await loaded(
      FakeWeekReviewSource(waterOn([])),
      mondayMorning(),
    );

    expect(model.firstWeek, isNull);
    expect(model.hasWeeks, isFalse);
  });

  test('nach × oder Öffnen fehlt die Karte in dieser Woche', () async {
    final source = FakeWeekReviewSource(waterOn(['2026-11-25']));
    final model = await loaded(source, mondayMorning());

    await model.markSeen();

    expect(model.showCard, isFalse);
    expect(source.seenWeek, LocalDay(2026, 11, 23));
    final later = await loaded(source, DateTime(2026, 12, 3, 9));
    expect(later.showCard, isFalse);
  });

  test('Wochenwechsel: ab Montag erscheint die neue Woche', () async {
    final source = FakeWeekReviewSource(
      waterOn(['2026-11-25', '2026-12-02']),
      seenWeek: LocalDay(2026, 11, 23),
    );

    final sunday = await loaded(source, DateTime(2026, 12, 6, 20));
    expect(sunday.showCard, isFalse);

    final monday = await loaded(source, DateTime(2026, 12, 7, 7));
    expect(monday.previousWeekStart, LocalDay(2026, 11, 30));
    expect(monday.showCard, isTrue);
  });

  test('jede Woche hat ihr Wochenziel und die Serie bis zu ihr', () async {
    final monday = LocalDay(2026, 11, 23);
    Workout workout(LocalDay day) => Workout(
      workoutId: '$day',
      title: 'Push',
      startedAtUtc: day.toDateTime().add(const Duration(hours: 10)).toUtc(),
      endedAtUtc: day.toDateTime().add(const Duration(hours: 11)).toUtc(),
      previousValueSource: PreviousValueSource.exercise,
    );
    // Ziel 1 bis zur Woche ab 16.11., danach 2; in der letzten Woche ein
    // Trainingstag und ein Pausentag.
    final workouts = [
      for (final back in [0, 7, 14]) workout(monday.addDays(-back)),
    ];
    final today = LocalDay(2026, 11, 30);
    final model = await loaded(
      FakeWeekReviewSource(
        WeekReviewInput(
          weekStart: today,
          workouts: workouts,
          projection: TrainingScheduleProjection(
            schedule:
                TrainingSchedule.create(
                  scheduleId: 'schedule',
                  mode: TrainingScheduleMode.sequence,
                  slots: const [TrainingScheduleSlot(planId: 'Push')],
                  today: today,
                  weeklyGoal: 2,
                ).withContinuity(
                  ScheduleContinuity(
                    breaks: [
                      TrainingBreak(
                        from: monday.addDays(6),
                        through: monday.addDays(6),
                      ),
                    ],
                    goalHistory: [
                      WeeklyGoalPeriod(
                        throughWeek: monday.addDays(-7),
                        goal: 1,
                      ),
                    ],
                  ),
                ),
            plans: const [],
            workouts: workouts,
            today: today,
          ),
        ),
      ),
      mondayMorning(),
    );

    expect(model.reviewOf(monday).training!.weeklyGoal, 2);
    expect(model.reviewOf(monday.addDays(-7)).training!.weeklyGoal, 1);
    expect(
      model.streakOf(monday),
      const WeekStreak(weeks: 2, goal: 2, paused: true),
    );
    expect(
      model.streakOf(monday.addDays(-14)),
      const WeekStreak(weeks: 1, goal: 1, paused: false),
    );
  });

  test('Zeitraum deutsch, auch über den Monat', () {
    final today = LocalDay(2026, 12, 6);
    expect(
      formatWeekRange(LocalDay(2026, 11, 23), today: today),
      '23.–29. November',
    );
    expect(
      formatWeekRange(LocalDay(2026, 10, 26), today: today),
      '26. Okt.–1. Nov.',
    );
    expect(
      formatWeekRange(LocalDay(2025, 12, 29), today: today),
      '29. Dez.–4. Jan.',
    );
    expect(
      formatWeekRange(LocalDay(2025, 11, 24), today: today),
      '24.–30. November 2025',
    );
    expect(
      spokenWeekRange(LocalDay(2026, 10, 26), today: today),
      '26. Oktober bis 1. November',
    );
  });
}
