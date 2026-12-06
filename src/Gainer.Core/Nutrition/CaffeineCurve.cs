using Gainer.Core.Profile;

namespace Gainer.Core.Nutrition;

/// <summary>Caffeine of one entry at its local time; null when the entry has no caffeine value.</summary>
public sealed record CaffeineIntake(TimeOnly Time, decimal? Milligrams);

/// <summary>One point of the curve: the minute from 00:00 of the chosen day and the rounded amount left.</summary>
public sealed record CaffeineCurvePoint(int Minute, int Milligrams);

/// <summary>
/// Estimated caffeine left over a local day (D4 of add-caffeine-tracking), computed like the app and checked against
/// <c>contracts/fixtures/caffeine-curve.json</c>. Minutes count from 00:00 of the chosen day; entries of the day before
/// count with their minute − 1440 (wall clock, no daylight saving correction). Amount(t) = Σ dᵢ · 0.5^((t − tᵢ) / 60 / h)
/// over entries with caffeine and tᵢ ≤ t; shown values round to whole mg, halves away from zero.
/// </summary>
public sealed class CaffeineCurve
{
    private const int MinutesPerDay = 1440;
    private const int MinutesPerHour = 60;
    private const int DailyLimitMilligrams = 400;

    /// <summary>Bedtimes before this minute (12:00) lie after midnight.</summary>
    private const int NoonMinute = 720;

    private readonly (int Minute, double Milligrams)[] doses;
    private readonly double halfLifeMinutes;

    private CaffeineCurve(
        (int Minute, double Milligrams)[] doses,
        double halfLifeMinutes,
        decimal dailyTotalMilligrams,
        int bedtimeMinute,
        int toleranceMilligrams)
    {
        this.doses = doses;
        this.halfLifeMinutes = halfLifeMinutes;
        DailyTotalMilligrams = (int)decimal.Round(dailyTotalMilligrams, 0, MidpointRounding.AwayFromZero);
        BedtimeMinute = bedtimeMinute;
        EndMinute = Math.Max(MinutesPerDay, bedtimeMinute + MinutesPerHour);
        BedtimeMilligrams = MilligramsAt(bedtimeMinute);
        OverTolerance = BedtimeMilligrams > toleranceMilligrams;
    }

    /// <summary>
    /// Caffeine of the chosen day only, rounded to whole mg like the app shows it; entries without a value do not count.
    /// </summary>
    public int DailyTotalMilligrams { get; }

    /// <summary>The day or the day before holds at least one entry with caffeine.</summary>
    public bool Visible => doses.Length > 0;

    /// <summary>Bedtime in minutes from 00:00 of the chosen day; after midnight it lies beyond 1440.</summary>
    public int BedtimeMinute { get; }

    /// <summary>Last minute of the curve: 24:00, or one hour after a bedtime past midnight.</summary>
    public int EndMinute { get; }

    /// <summary>Rounded amount left at bedtime.</summary>
    public int BedtimeMilligrams { get; }

    /// <summary>The rounded amount at bedtime is above the tolerance.</summary>
    public bool OverTolerance { get; }

    /// <summary>The rounded day's total is above the 400 mg BfR/EFSA guideline for healthy adults.</summary>
    public bool OverDailyLimit => DailyTotalMilligrams > DailyLimitMilligrams;

    public static CaffeineCurve Create(
        IEnumerable<CaffeineIntake> day,
        IEnumerable<CaffeineIntake> previousDay,
        EffectiveCaffeineSettings settings)
    {
        ArgumentNullException.ThrowIfNull(day);
        ArgumentNullException.ThrowIfNull(previousDay);
        ArgumentNullException.ThrowIfNull(settings);
        CaffeineIntake[] today = day.Where(item => item.Milligrams is not null).ToArray();
        (int Minute, double Milligrams)[] doses = previousDay
            .Where(item => item.Milligrams is not null)
            .Select(item => (Minute(item.Time) - MinutesPerDay, (double)item.Milligrams!.Value))
            .Concat(today.Select(item => (Minute(item.Time), (double)item.Milligrams!.Value)))
            .ToArray();
        int bedtime = Minute(settings.Bedtime);
        return new CaffeineCurve(
            doses,
            (double)settings.HalfLifeHours * MinutesPerHour,
            today.Sum(item => item.Milligrams!.Value),
            bedtime < NoonMinute ? bedtime + MinutesPerDay : bedtime,
            settings.ToleranceMilligrams);
    }

    /// <summary>The unrounded amount left at <paramref name="minute"/>.</summary>
    public double AmountAt(int minute) => doses
        .Where(dose => dose.Minute <= minute)
        .Sum(dose => dose.Milligrams * Math.Pow(0.5, (minute - dose.Minute) / halfLifeMinutes));

    /// <summary>The amount left at <paramref name="minute"/>, rounded to whole mg with halves away from zero.</summary>
    public int MilligramsAt(int minute) => (int)Math.Round(AmountAt(minute), MidpointRounding.AwayFromZero);

    /// <summary>The rounded amount at every full hour from 00:00 through <see cref="EndMinute"/>.</summary>
    public IReadOnlyList<CaffeineCurvePoint> Hourly() => Enumerable
        .Range(0, (EndMinute / MinutesPerHour) + 1)
        .Select(hour => new CaffeineCurvePoint(hour * MinutesPerHour, MilligramsAt(hour * MinutesPerHour)))
        .ToArray();

    private static int Minute(TimeOnly time) => (time.Hour * MinutesPerHour) + time.Minute;
}
