using Gainer.Core.Profile;

namespace Gainer.Core.Nutrition;

/// <summary>Caffeine of one entry at its local day and time; null when the entry has no caffeine value.</summary>
public sealed record CaffeineIntake(DateOnly Date, TimeOnly Time, decimal? Milligrams);

/// <summary>One point of the curve: the minute from 00:00 of the chosen day and the rounded amount left.</summary>
public sealed record CaffeineCurvePoint(int Minute, int Milligrams);

/// <summary>
/// Estimated caffeine left over several local days (add-caffeine-multi-day), computed like the app and checked against
/// <c>contracts/fixtures/caffeine-curve.json</c>. Minutes are absolute wall-clock minutes (calendar day × 1440 + minute
/// of the day, no daylight saving correction). At minute t every dose with t − 10080 ≤ tᵢ ≤ t counts (7 days,
/// inclusive): Amount(t) = Σ dᵢ · 0.5^((t − tᵢ) / 60 / h). The actual line counts every dose, the main line ("without
/// further caffeine") only doses up to now, the line with planned entries every dose again.
/// </summary>
public sealed class CaffeineTimeline
{
    /// <summary>Minutes of one calendar day.</summary>
    public const int MinutesPerDay = 1440;

    /// <summary>Doses older than this many minutes (7 days) no longer count.</summary>
    public const int WindowMinutes = 7 * MinutesPerDay;

    private const int MinutesPerHour = 60;

    private readonly (long Minute, double Milligrams)[] doses;
    private readonly CaffeineIntake[] intakes;
    private readonly double halfLifeMinutes;

    private CaffeineTimeline(CaffeineIntake[] intakes, EffectiveCaffeineSettings settings, long nowMinute)
    {
        this.intakes = intakes;
        doses = intakes.Select(item => (MinuteOf(item.Date, item.Time), (double)item.Milligrams!.Value)).ToArray();
        halfLifeMinutes = (double)settings.HalfLifeHours * MinutesPerHour;
        Settings = settings;
        NowMinute = nowMinute;
    }

    /// <summary>The settings the timeline and its days compute with.</summary>
    public EffectiveCaffeineSettings Settings { get; }

    /// <summary>The absolute minute of now; doses after it are planned.</summary>
    public long NowMinute { get; }

    /// <summary>Every counted dose as absolute minute and mg, in input order.</summary>
    internal IReadOnlyList<(long Minute, double Milligrams)> Doses => doses;

    /// <summary>Every intake with a caffeine value, in the same order as <see cref="Doses"/>.</summary>
    internal IReadOnlyList<CaffeineIntake> Intakes => intakes;

    /// <summary>The half-life in minutes.</summary>
    internal double HalfLifeMinutes => halfLifeMinutes;

    /// <summary>The calendar day of now.</summary>
    public DateOnly Today => DateOnly.FromDayNumber((int)(NowMinute / MinutesPerDay));

    /// <summary>
    /// Builds the timeline from entries of any days; entries without a caffeine value do not count. Pass the entries of
    /// the 7 days before the first minute you read, so the window is complete.
    /// </summary>
    public static CaffeineTimeline Create(
        IEnumerable<CaffeineIntake> intakes,
        EffectiveCaffeineSettings settings,
        long nowMinute)
    {
        ArgumentNullException.ThrowIfNull(intakes);
        ArgumentNullException.ThrowIfNull(settings);
        return new CaffeineTimeline(intakes.Where(item => item.Milligrams is not null).ToArray(), settings, nowMinute);
    }

    /// <summary>The absolute wall-clock minute of <paramref name="time"/> on <paramref name="date"/>.</summary>
    public static long MinuteOf(DateOnly date, TimeOnly time) =>
        ((long)date.DayNumber * MinutesPerDay) + (time.Hour * MinutesPerHour) + time.Minute;

    /// <summary>The absolute minute of 00:00 on <paramref name="date"/>.</summary>
    public static long MinuteOf(DateOnly date) => (long)date.DayNumber * MinutesPerDay;

    /// <summary>Rounds an amount to whole mg, halves away from zero, as every shown value.</summary>
    public static int Round(double milligrams) => (int)Math.Round(milligrams, MidpointRounding.AwayFromZero);

    /// <summary>The unrounded amount at <paramref name="minute"/> from every dose, logged or planned.</summary>
    public double ActualAt(long minute) => AmountAt(minute, long.MaxValue);

    /// <summary>The unrounded amount at <paramref name="minute"/> without further caffeine: only doses up to now count.</summary>
    public double MainAt(long minute) => AmountAt(minute, NowMinute);

    /// <summary>The unrounded amount at <paramref name="minute"/> including planned doses after now.</summary>
    public double WithPlannedAt(long minute) => ActualAt(minute);

    /// <summary>A planned dose (after now) lies at or before <paramref name="minute"/>.</summary>
    public bool HasPlannedThrough(long minute) => doses.Any(dose => dose.Minute > NowMinute && dose.Minute <= minute);

    /// <summary>
    /// The day line of <paramref name="date"/>: the main line up to today, the line with planned entries for a future day.
    /// </summary>
    public double DayLineAt(DateOnly date, long minute) => date > Today ? WithPlannedAt(minute) : MainAt(minute);

    /// <summary>The values of <paramref name="date"/> as the app shows them for the chosen day.</summary>
    public CaffeineCurve Day(DateOnly date) => new(this, date, intakes.Where(item => item.Date == date).ToArray());

    private double AmountAt(long minute, long latestDose) => doses
        .Where(dose => dose.Minute <= minute && dose.Minute <= latestDose && minute - dose.Minute <= WindowMinutes)
        .Sum(dose => dose.Milligrams * Math.Pow(0.5, (minute - dose.Minute) / halfLifeMinutes));
}

/// <summary>
/// The caffeine of one chosen local day (D4 of add-caffeine-tracking), read from a <see cref="CaffeineTimeline"/>.
/// Minutes count from 00:00 of the chosen day and pass 1440 for a bedtime after midnight. Amounts follow the day line:
/// the main line up to today, the line with planned entries for a future day; shown values round to whole mg, halves away
/// from zero.
/// </summary>
public sealed class CaffeineCurve
{
    private const int MinutesPerHour = 60;
    private const int DailyLimitMilligrams = 400;

    /// <summary>Bedtimes before this minute (12:00) lie after midnight.</summary>
    private const int NoonMinute = 720;

    private readonly CaffeineTimeline timeline;
    private readonly DateOnly date;
    private readonly long dayStart;

    internal CaffeineCurve(CaffeineTimeline timeline, DateOnly date, CaffeineIntake[] dayIntakes)
    {
        this.timeline = timeline;
        this.date = date;
        dayStart = CaffeineTimeline.MinuteOf(date);
        EffectiveCaffeineSettings settings = timeline.Settings;
        DailyTotalMilligrams = (int)decimal.Round(
            dayIntakes.Sum(item => item.Milligrams!.Value), 0, MidpointRounding.AwayFromZero);
        int bedtime = (settings.Bedtime.Hour * MinutesPerHour) + settings.Bedtime.Minute;
        BedtimeMinute = bedtime < NoonMinute ? bedtime + CaffeineTimeline.MinutesPerDay : bedtime;
        EndMinute = Math.Max(CaffeineTimeline.MinutesPerDay, BedtimeMinute + MinutesPerHour);
        BedtimeMilligrams = MilligramsAt(BedtimeMinute);
        OverTolerance = BedtimeMilligrams > settings.ToleranceMilligrams;
        Visible = dayIntakes.Length > 0 || MilligramsAt(0) > 0;
    }

    /// <summary>
    /// Caffeine of the chosen day only, also entries after now, rounded to whole mg like the app shows it; entries without
    /// a value do not count.
    /// </summary>
    public int DailyTotalMilligrams { get; }

    /// <summary>The day holds an entry with caffeine, or the rounded amount at its 00:00 is above zero.</summary>
    public bool Visible { get; }

    /// <summary>Bedtime in minutes from 00:00 of the chosen day; after midnight it lies beyond 1440.</summary>
    public int BedtimeMinute { get; }

    /// <summary>Last minute of the curve: 24:00, or one hour after a bedtime past midnight.</summary>
    public int EndMinute { get; }

    /// <summary>Rounded amount of the day line at bedtime.</summary>
    public int BedtimeMilligrams { get; }

    /// <summary>The rounded amount at bedtime is above the tolerance.</summary>
    public bool OverTolerance { get; }

    /// <summary>The rounded day's total is above the 400 mg BfR/EFSA guideline for healthy adults.</summary>
    public bool OverDailyLimit => DailyTotalMilligrams > DailyLimitMilligrams;

    /// <summary>The unrounded amount of the day line at <paramref name="minute"/> from 00:00 of the chosen day.</summary>
    public double AmountAt(int minute) => timeline.DayLineAt(date, dayStart + minute);

    /// <summary>The amount of the day line at <paramref name="minute"/>, rounded to whole mg with halves away from zero.</summary>
    public int MilligramsAt(int minute) => CaffeineTimeline.Round(AmountAt(minute));

    /// <summary>The rounded amount at every full hour from 00:00 through <see cref="EndMinute"/>.</summary>
    public IReadOnlyList<CaffeineCurvePoint> Hourly() => Enumerable
        .Range(0, (EndMinute / MinutesPerHour) + 1)
        .Select(hour => new CaffeineCurvePoint(hour * MinutesPerHour, MilligramsAt(hour * MinutesPerHour)))
        .ToArray();
}
