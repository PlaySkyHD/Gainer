namespace Gainer.Core.Insights;

/// <summary>
/// Recovery values that count for one local day. Sleep comes from the check-in, otherwise from Apple Health; resting
/// heart rate and HRV (SDNN) only from Apple Health, because the check-in does not say how its values were measured.
/// </summary>
public sealed record RecoveryDayValues(DateOnly Date, int? SleepMinutes, int? RestingHeartRateBpm, int? HrvSdnnMs)
{
    public bool SleepFromCheckIn { get; init; }
}

public enum RecoveryStatus
{
    NoValue,

    /// <summary>Fewer than <see cref="RecoveryBaseline.MinimumDays"/> earlier values.</summary>
    InsufficientData,
    WithinUsual,
    AboveAverage,
    BelowAverage,
}

/// <summary>
/// One value against the user's own average. <paramref name="Average"/> is rounded to whole units and
/// <paramref name="Difference"/> is the value minus that rounded average; both are null without enough days.
/// </summary>
public sealed record RecoveryComparison(int? Value, int? Average, int? Difference, int ObservedDays, RecoveryStatus Status);

/// <summary>The three comparisons of one day, deliberately without a common score.</summary>
public sealed record RecoveryAssessment(
    DateOnly Date,
    RecoveryComparison Sleep,
    RecoveryComparison RestingHeartRate,
    RecoveryComparison HrvSdnn)
{
    public bool SleepFromCheckIn { get; init; }

    /// <summary>Resting heart rate clearly above and HRV clearly below the own average on the same day.</summary>
    public bool HeartRateAndHrvWorse =>
        RestingHeartRate.Status == RecoveryStatus.AboveAverage && HrvSdnn.Status == RecoveryStatus.BelowAverage;
}

public interface IRecoveryQueries
{
    /// <summary>One assessment per day of the inclusive range, oldest first.</summary>
    Task<IReadOnlyList<RecoveryAssessment>> GetAssessmentsAsync(
        DateOnly from,
        DateOnly through,
        CancellationToken cancellationToken = default);
}

/// <summary>
/// Compares recovery values with the mean of the <see cref="WindowDays"/> days before; the app computes the same
/// (contracts/fixtures/recovery-baseline.json). A value stands out from one sample standard deviation (Kiviniemi et al.
/// 2007 and 2010) and a minimum distance on: 3 bpm (Quer et al. 2020), 10 % HRV, 30 minutes of sleep. Window, minimum
/// number of days and the last two distances are conservative Gainer heuristics. All decisions use whole numbers, so
/// both ports agree exactly.
/// </summary>
public static class RecoveryBaseline
{
    public const int WindowDays = 28;
    public const int MinimumDays = 14;
    private const int MinimumSleepDistanceMinutes = 30;
    private const int MinimumHeartRateDistanceBpm = 3;
    private const int MinimumHrvDistanceDivisor = 10;

    /// <summary>
    /// Values that count per day: the sleep of a check-in wins over Apple Health, days with only a check-in count too.
    /// </summary>
    public static IReadOnlyList<RecoveryDayValues> Days(
        IReadOnlyDictionary<DateOnly, int> checkInSleepMinutes,
        IEnumerable<RecoveryDayValues> fromAppleHealth)
    {
        ArgumentNullException.ThrowIfNull(checkInSleepMinutes);
        Dictionary<DateOnly, RecoveryDayValues> days = fromAppleHealth.ToDictionary(item => item.Date);
        foreach ((DateOnly date, int sleepMinutes) in checkInSleepMinutes)
        {
            RecoveryDayValues day = days.GetValueOrDefault(date) ?? new RecoveryDayValues(date, null, null, null);
            days[date] = day with { SleepMinutes = sleepMinutes, SleepFromCheckIn = true };
        }
        return [.. days.Values];
    }

    /// <summary>Assessment of <paramref name="day"/>; values outside the window before it do not count.</summary>
    public static RecoveryAssessment Assess(IEnumerable<RecoveryDayValues> days, DateOnly day)
    {
        ArgumentNullException.ThrowIfNull(days);
        RecoveryDayValues[] window = days.Where(item => item.Date >= day.AddDays(-WindowDays) && item.Date <= day).ToArray();
        RecoveryDayValues? current = Array.Find(window, item => item.Date == day);
        RecoveryDayValues[] before = Array.FindAll(window, item => item.Date < day);
        return new RecoveryAssessment(
            day,
            Compare(current?.SleepMinutes, before.Select(item => item.SleepMinutes),
                (distance, _, count) => distance >= MinimumSleepDistanceMinutes * count),
            Compare(current?.RestingHeartRateBpm, before.Select(item => item.RestingHeartRateBpm),
                (distance, _, count) => distance >= MinimumHeartRateDistanceBpm * count),
            Compare(current?.HrvSdnnMs, before.Select(item => item.HrvSdnnMs),
                (distance, sum, _) => MinimumHrvDistanceDivisor * distance >= sum))
        {
            SleepFromCheckIn = current is { SleepFromCheckIn: true },
        };
    }

    /// <param name="value">The value of the day.</param>
    /// <param name="earlier">Values of the window before; missing ones do not count.</param>
    /// <param name="farEnough">Minimum distance from |n·x − sum|, the sum and n.</param>
    private static RecoveryComparison Compare(int? value, IEnumerable<int?> earlier, Func<long, long, long, bool> farEnough)
    {
        long[] values = earlier.OfType<int>().Select(item => (long)item).ToArray();
        long count = values.Length;
        if (count < MinimumDays)
        {
            return new RecoveryComparison(
                value, null, null, values.Length, value is null ? RecoveryStatus.NoValue : RecoveryStatus.InsufficientData);
        }

        long sum = values.Sum();
        int average = (int)((2 * sum + count) / (2 * count));
        if (value is not { } current) return new RecoveryComparison(null, average, null, values.Length, RecoveryStatus.NoValue);

        // distance = n·x − sum; one sample standard deviation: distance² · (n − 1) ≥ n · (n · squares − sum²).
        long distance = count * current - sum;
        long squares = values.Sum(item => item * item);
        bool standsOut = distance * distance * (count - 1) >= count * (count * squares - sum * sum)
            && farEnough(Math.Abs(distance), sum, count);
        RecoveryStatus direction = distance > 0 ? RecoveryStatus.AboveAverage : RecoveryStatus.BelowAverage;
        return new RecoveryComparison(
            current, average, current - average, values.Length, standsOut ? direction : RecoveryStatus.WithinUsual);
    }
}
