namespace Gainer.Core.Nutrition;

/// <summary>
/// Figures on the caffeine level over a period (add-caffeine-metrics), computed like the app and checked against
/// <c>contracts/fixtures/caffeine-metrics.json</c>. Only doses up to now count (never planned ones), over [S, E) with
/// S = max(start of the period, 00:00 of the first day with caffeine) and E = min(end of the period, now); so the
/// amount equals the main line.
/// </summary>
/// <param name="AverageLevel">The unrounded average amount over [S, E) in mg.</param>
/// <param name="NightsOverTolerance">Nights whose rounded amount at bedtime is above the tolerance (equal is not).</param>
/// <param name="NightsCounted">Period days from S whose bedtime has passed.</param>
/// <param name="DaysNeverZero">Completed days whose rounded amount stays above 0 mg at every minute.</param>
/// <param name="DaysCounted">Completed period days from S.</param>
/// <param name="AverageDailyTotalMilligrams">Average total of the days with caffeine in whole mg; null without such days.</param>
/// <param name="DaysWithCaffeine">Days in [S, E) with at least one counted entry.</param>
public sealed record CaffeineMetrics(
    double AverageLevel,
    int NightsOverTolerance,
    int NightsCounted,
    int DaysNeverZero,
    int DaysCounted,
    int? AverageDailyTotalMilligrams,
    int DaysWithCaffeine)
{
    private const int MinutesPerDay = CaffeineTimeline.MinutesPerDay;
    private const int MinutesPerHour = 60;

    /// <summary>Bedtimes before this minute (12:00) lie after midnight.</summary>
    private const int NoonMinute = 720;

    /// <summary>The average amount in whole mg, halves away from zero.</summary>
    public int AverageLevelMilligrams => CaffeineTimeline.Round(AverageLevel);

    /// <summary>
    /// The figures of the period <paramref name="firstDay"/> through <paramref name="lastDay"/>; null when there never was
    /// caffeine (<paramref name="firstCaffeineDay"/> null) or the interval is empty. The timeline must hold the doses of
    /// the 7 days before S through now.
    /// </summary>
    public static CaffeineMetrics? Compute(
        CaffeineTimeline timeline,
        DateOnly firstDay,
        DateOnly lastDay,
        DateOnly? firstCaffeineDay)
    {
        ArgumentNullException.ThrowIfNull(timeline);
        if (firstCaffeineDay is not { } firstCaffeine)
        {
            return null;
        }

        long now = timeline.NowMinute;
        long start = CaffeineTimeline.MinuteOf(firstDay > firstCaffeine ? firstDay : firstCaffeine);
        long end = Math.Min(CaffeineTimeline.MinuteOf(lastDay.AddDays(1)), now);
        if (end <= start)
        {
            return null;
        }

        long endDay = lastDay.DayNumber + 1L;
        (int nightsOver, int nightsCounted) = Nights(timeline, start, endDay);
        (int daysOver, int daysCounted) = DaysNeverZeroCount(timeline, start, endDay);
        decimal[] totals = DailyTotals(timeline, start, end);
        return new CaffeineMetrics(
            Integral(timeline, start, end) / (end - start),
            nightsOver,
            nightsCounted,
            daysOver,
            daysCounted,
            totals.Length == 0 ? null : AverageTotal(totals),
            totals.Length);
    }

    /// <summary>∫ A(t) dt over [start, end), exact per dose within the window.</summary>
    private static double Integral(CaffeineTimeline timeline, long start, long end)
    {
        double halfLife = timeline.HalfLifeMinutes;
        double total = 0;
        foreach ((long minute, double milligrams) in timeline.Doses)
        {
            if (minute > timeline.NowMinute)
            {
                continue;
            }

            long a = Math.Max(minute, start);
            long b = Math.Min(minute + CaffeineTimeline.WindowMinutes, end);
            if (b <= a)
            {
                continue;
            }

            total += milligrams * (halfLife / Math.Log(2)) *
                (Math.Pow(0.5, (a - minute) / halfLife) - Math.Pow(0.5, (b - minute) / halfLife));
        }

        return total;
    }

    private static (int Over, int Counted) Nights(CaffeineTimeline timeline, long start, long endDay)
    {
        TimeOnly bedtime = timeline.Settings.Bedtime;
        int offset = (bedtime.Hour * MinutesPerHour) + bedtime.Minute;
        if (offset < NoonMinute)
        {
            offset += MinutesPerDay;
        }

        int over = 0;
        int counted = 0;
        for (long day = start / MinutesPerDay; day < endDay; day++)
        {
            long minute = (day * MinutesPerDay) + offset;
            if (minute > timeline.NowMinute)
            {
                break;
            }

            counted++;
            if (CaffeineTimeline.Round(timeline.MainAt(minute)) > timeline.Settings.ToleranceMilligrams)
            {
                over++;
            }
        }

        return (over, counted);
    }

    /// <summary>
    /// Completed period days from S and those whose rounded amount stays above 0 mg. Between two events (a dose, a dose
    /// leaving the window) the line falls, so its minimum lies at 23:59 or at the minute before an event.
    /// </summary>
    private static (int Over, int Counted) DaysNeverZeroCount(CaffeineTimeline timeline, long start, long endDay)
    {
        long[] events = timeline.Doses
            .Where(dose => dose.Minute <= timeline.NowMinute)
            .SelectMany(dose => new[] { dose.Minute, dose.Minute + CaffeineTimeline.WindowMinutes + 1 })
            .Distinct()
            .ToArray();
        int over = 0;
        int counted = 0;
        for (long day = start / MinutesPerDay; day < endDay; day++)
        {
            long dayStart = day * MinutesPerDay;
            long dayEnd = dayStart + MinutesPerDay;
            if (dayEnd > timeline.NowMinute)
            {
                break;
            }

            counted++;
            IEnumerable<long> candidates = events
                .Where(minute => minute > dayStart && minute < dayEnd)
                .Select(minute => minute - 1)
                .Append(dayEnd - 1);
            if (candidates.All(minute => CaffeineTimeline.Round(timeline.MainAt(minute)) > 0))
            {
                over++;
            }
        }

        return (over, counted);
    }

    /// <summary>The mean of the day totals, first to hundredths, then to whole mg, as the app rounds it.</summary>
    private static int AverageTotal(decimal[] totals)
    {
        decimal hundredths = decimal.Round(totals.Sum() / totals.Length, 2, MidpointRounding.AwayFromZero);
        return (int)decimal.Round(hundredths, 0, MidpointRounding.AwayFromZero);
    }

    /// <summary>Exact totals per day of the counted entries in [start, end).</summary>
    private static decimal[] DailyTotals(CaffeineTimeline timeline, long start, long end) => timeline.Intakes
        .Select(item => (Minute: CaffeineTimeline.MinuteOf(item.Date, item.Time), Milligrams: item.Milligrams!.Value))
        .Where(item => item.Minute <= timeline.NowMinute && item.Minute >= start && item.Minute < end)
        .GroupBy(item => item.Minute / MinutesPerDay)
        .Select(group => group.Sum(item => item.Milligrams))
        .ToArray();
}
