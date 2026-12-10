namespace Gainer.Core.Training;

/// <summary>
/// The Apple Health import rule (<c>HealthWorkoutImport.isSameActivity</c> in the app): two sessions are the same
/// activity when they share at least half of the shorter one, measured from start to end on the wall clock.
/// </summary>
public static class CardioSessionOverlap
{
    /// <summary>Shared time of two periods; never negative.</summary>
    public static TimeSpan Shared(DateTime aStart, DateTime aEnd, DateTime bStart, DateTime bEnd)
    {
        DateTime start = aStart > bStart ? aStart : bStart;
        DateTime end = aEnd < bEnd ? aEnd : bEnd;
        return end > start ? end - start : TimeSpan.Zero;
    }

    public static bool IsSameActivity(DateTime aStart, DateTime aEnd, DateTime bStart, DateTime bEnd)
    {
        TimeSpan shared = Shared(aStart, aEnd, bStart, bEnd);
        if (shared <= TimeSpan.Zero)
        {
            return false;
        }
        TimeSpan aDuration = aEnd - aStart;
        TimeSpan bDuration = bEnd - bStart;
        TimeSpan shorter = aDuration < bDuration ? aDuration : bDuration;
        return shared.Ticks * 2 >= shorter.Ticks;
    }
}
