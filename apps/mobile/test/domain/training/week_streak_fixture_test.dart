import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/training_break.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/domain/models/training/week_streak.dart';

import '../../support/contract_fixture.dart';

/// Wochenserie, Zielwechsel und zusammengefasste Pausen wie auf dem Server
/// (`WeekStreakFixtureTests`).
void main() {
  List<Map<String, Object?>> maps(Object? value) => [
    for (final item in fixtureList(value)) item! as Map<String, Object?>,
  ];
  List<TrainingBreak> breaks(Object? value) => [
    for (final item in maps(value)) TrainingBreak.fromJson(item),
  ];
  List<WeeklyGoalPeriod> goals(Object? value) => [
    for (final item in maps(value)) WeeklyGoalPeriod.fromJson(item),
  ];
  LocalDay day(Object? value) => LocalDay.parse(value! as String);

  for (final item in loadFixtureCases('week-streak.json')) {
    test('Fall ${item['name']}', () {
      switch (item['kind']) {
        case 'streak':
          for (final expected in maps(item['expected'])) {
            expect(
              computeWeekStreak(
                week: day(expected['week']),
                today: day(item['today']),
                weeklyGoal: item['weeklyGoal'] as int?,
                continuity: ScheduleContinuity(
                  breaks: breaks(item['breaks']),
                  goalHistory: goals(item['goalHistory']),
                ),
                trainingDays: fixtureList(item['trainingDays'])
                    .map(day)
                    .toSet(),
              ),
              WeekStreak(
                weeks: expected['weeks']! as int,
                goal: expected['goal'] as int?,
                paused: expected['paused']! as bool,
              ),
              reason: '${expected['week']}',
            );
          }
        case 'goalChange':
          expect(
            ScheduleContinuity(goalHistory: goals(item['history']))
                .withGoalChange(
                  item['previous'] as int?,
                  item['next'] as int?,
                  day(item['today']),
                )
                .goalHistory,
            goals(item['expected']),
          );
        default:
          expect(
            joinTrainingBreaks(breaks(item['breaks'])),
            breaks(item['expected']),
          );
      }
    });
  }

  test('Der älteste Eintrag verlässt einen vollen Zielverlauf', () {
    final today = LocalDay(2026, 10, 21);
    final monday = weekStartOf(today);
    final full = [
      for (var index = maxWeeklyGoalHistory + 1; index > 1; index--)
        WeeklyGoalPeriod(throughWeek: monday.addDays(-7 * index), goal: 2),
    ];

    final changed = ScheduleContinuity(goalHistory: full)
        .withGoalChange(3, 4, today)
        .goalHistory;

    expect(changed, hasLength(maxWeeklyGoalHistory));
    expect(changed.first, full[1]);
    expect(changed.last.throughWeek, monday.addDays(-7));
  });
}
