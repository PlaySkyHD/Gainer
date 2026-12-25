namespace Gainer.Core.Training;

/// <summary>What the streak of weeks with a reached weekly goal is computed from; all days are local days.</summary>
/// <param name="WeeklyGoal">Goal of every week after the last entry of <paramref name="GoalHistory"/>; null without one.</param>
/// <param name="GoalHistory">Earlier goals, ascending by the Monday of the last week they applied to.</param>
/// <param name="TrainingDays">Days with a finished strength workout.</param>
public sealed record WeekStreakInput(
    int? WeeklyGoal,
    IReadOnlyList<TrainingScheduleGoalPeriodValues> GoalHistory,
    IReadOnlyList<TrainingScheduleBreakValues> Breaks,
    IReadOnlySet<DateOnly> TrainingDays,
    DateOnly Today);

/// <summary>The streak up to and including a week.</summary>
/// <param name="Weeks">Weeks in a row that reached their goal; paused weeks and weeks without a goal do not count.</param>
/// <param name="Goal">Goal of the week itself; null without one.</param>
/// <param name="Paused">The week missed its goal and has a break day.</param>
public sealed record WeekStreakResult(int Weeks, int? Goal, bool Paused);

/// <summary>
/// Weeks (Monday to Sunday) in a row with a reached weekly goal, and the goal each week is measured by. The rules are in
/// contracts/fixtures/week-streak.json; the app has the same ones in <c>week_streak.dart</c>.
/// </summary>
public static class WeekStreak
{
    public const int MaximumGoalHistory = 520;
    private const int DaysPerWeek = 7;

    public static DateOnly MondayOf(DateOnly date) => date.AddDays(-(((int)date.DayOfWeek + 6) % DaysPerWeek));

    /// <summary>
    /// The goal that applied at the end of the week starting on <paramref name="week"/>. The very first entry without a goal
    /// marks when the first goal began; that goal also applies to the weeks before it.
    /// </summary>
    public static int? GoalOf(DateOnly week, int? weeklyGoal, IReadOnlyList<TrainingScheduleGoalPeriodValues> history)
    {
        ArgumentNullException.ThrowIfNull(history);
        TrainingScheduleGoalPeriodValues? period = history.FirstOrDefault(
            item => item.ThroughWeek >= week && (item.Goal is not null || item != history[0]));
        return period is null ? weeklyGoal : period.Goal;
    }

    /// <summary>
    /// The history after the goal changes from <paramref name="previous"/> to <paramref name="next"/> in the week of
    /// <paramref name="today"/>: the change applies from this week on.
    /// </summary>
    public static IReadOnlyList<TrainingScheduleGoalPeriodValues> AfterGoalChange(
        IReadOnlyList<TrainingScheduleGoalPeriodValues> history,
        int? previous,
        int? next,
        DateOnly today)
    {
        ArgumentNullException.ThrowIfNull(history);
        if (previous == next) return history;
        DateOnly lastWeek = MondayOf(today).AddDays(-DaysPerWeek);
        if (history.Count > 0 && history[^1].ThroughWeek >= lastWeek)
        {
            // The goal already changed this week; going back to the goal before leaves no trace.
            return history[^1].Goal == next ? history.Take(history.Count - 1).ToArray() : history;
        }

        return history.Append(new TrainingScheduleGoalPeriodValues(lastWeek, previous)).TakeLast(MaximumGoalHistory).ToArray();
    }

    /// <summary>The streak up to and including the week starting on <paramref name="week"/>.</summary>
    public static WeekStreakResult Through(WeekStreakInput input, DateOnly week)
    {
        ArgumentNullException.ThrowIfNull(input);
        int? goal = GoalOf(week, input.WeeklyGoal, input.GoalHistory);
        bool paused = goal is { } days && DaysIn(input, week) < days && IsBreakWeek(input, week);
        return new WeekStreakResult(Count(input, week), goal, paused);
    }

    private static int Count(WeekStreakInput input, DateOnly week)
    {
        if (input.TrainingDays.Count == 0) return 0;
        DateOnly first = MondayOf(input.TrainingDays.Min());
        int count = 0;
        for (DateOnly current = week; current >= first; current = current.AddDays(-DaysPerWeek))
        {
            if (GoalOf(current, input.WeeklyGoal, input.GoalHistory) is not { } goal) continue;
            if (DaysIn(input, current) >= goal) count++;
            else if (current < MondayOf(input.Today) && !IsBreakWeek(input, current)) break;
        }
        return count;
    }

    private static int DaysIn(WeekStreakInput input, DateOnly week) =>
        Enumerable.Range(0, DaysPerWeek).Count(offset => input.TrainingDays.Contains(week.AddDays(offset)));

    private static bool IsBreakWeek(WeekStreakInput input, DateOnly week) =>
        TrainingBreaks.Touches(input.Breaks, week, week.AddDays(DaysPerWeek - 1));
}
