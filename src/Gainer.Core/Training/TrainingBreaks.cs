namespace Gainer.Core.Training;

/// <summary>
/// Rules of training breaks ("Pause"): neutral periods without a reason. Stored breaks are ascending and neither overlap
/// nor touch; the app has the same rules in <c>training_break.dart</c> (contracts/fixtures/week-streak.json).
/// </summary>
public static class TrainingBreaks
{
    public const int MaximumBreaks = 200;

    /// <summary>Longest break a user can enter; joined breaks may be longer.</summary>
    public const int MaximumDays = 366;

    /// <summary>How far before or after today a break may start when it is entered.</summary>
    public const int MaximumStartDistanceDays = 366;

    /// <summary>The break that contains <paramref name="date"/>; null outside every break.</summary>
    public static TrainingScheduleBreakValues? On(IReadOnlyList<TrainingScheduleBreakValues> breaks, DateOnly date)
    {
        ArgumentNullException.ThrowIfNull(breaks);
        return breaks.FirstOrDefault(item => item.From <= date && date <= item.Through);
    }

    /// <summary>True when a day of <paramref name="from"/> through <paramref name="through"/> lies in a break.</summary>
    public static bool Touches(IReadOnlyList<TrainingScheduleBreakValues> breaks, DateOnly from, DateOnly through)
    {
        ArgumentNullException.ThrowIfNull(breaks);
        return breaks.Any(item => item.From <= through && item.Through >= from);
    }

    /// <summary>Ascending breaks; overlapping and directly following ones become one.</summary>
    public static IReadOnlyList<TrainingScheduleBreakValues> Join(IEnumerable<TrainingScheduleBreakValues> breaks)
    {
        ArgumentNullException.ThrowIfNull(breaks);
        var joined = new List<TrainingScheduleBreakValues>();
        foreach (TrainingScheduleBreakValues item in breaks.OrderBy(item => item.From))
        {
            if (joined.Count > 0 && item.From.DayNumber <= joined[^1].Through.DayNumber + 1)
            {
                TrainingScheduleBreakValues last = joined[^1];
                joined[^1] = last with { Through = item.Through > last.Through ? item.Through : last.Through };
            }
            else
            {
                joined.Add(item);
            }
        }
        return joined;
    }
}
