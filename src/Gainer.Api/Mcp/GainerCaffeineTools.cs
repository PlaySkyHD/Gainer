using System.ComponentModel;
using Gainer.Core.Nutrition;
using Gainer.Core.Profile;
using ModelContextProtocol.Server;

namespace Gainer.Api.Mcp;

/// <summary>The estimated caffeine curve of a day and over several days, computed like the app.</summary>
[McpServerToolType]
public sealed class GainerCaffeineTools(
    INutritionQueries nutrition,
    IUserProfileQueries profiles,
    TimeProvider timeProvider)
{
    /// <summary>The note the app shows under every caffeine curve.</summary>
    public const string EstimateNote = "Schätzung. Wie schnell Koffein abgebaut wird, ist sehr individuell " +
        "(etwa 1,5 bis 9,5 Stunden Halbwertszeit). Keine medizinische Aussage.";

    private const int MinutesPerDay = 1440;
    private const int MinutesPerHour = 60;
    private const int DefaultTimelineDays = 7;
    private const int MaximumTimelineDays = 31;

    /// <summary>Days before the first read minute whose caffeine still counts (the 7-day window).</summary>
    private const int WindowDays = 7;

    [McpServerTool(Name = "get_caffeine", Title = "Koffein", ReadOnly = true, Idempotent = true, OpenWorld = false,
        UseStructuredContent = true)]
    [Description("Estimated caffeine of one local day, computed like the app's caffeine curve: the day's total in mg " +
        "(entries with a caffeine value only, also entries later than now), the amount left at the usual bedtime, the " +
        "amount left at every full hour from 00:00 to the end of the curve (24:00, or one hour after a bedtime past " +
        "midnight; caffeine of the 7 days before counts), the caffeine settings in effect (half-life, bedtime, " +
        "tolerance; set_profile changes them) and hints: exceedsToleranceAtBedtime (rounded amount at bedtime above the " +
        "tolerance; equal is not above), overDailyLimit (day total above the 400 mg BfR/EFSA guideline for healthy " +
        "adults) and the note. For today, hours after now assume no further caffeine: entries logged for later count " +
        "only once their time has come. A future day includes its planned entries. hasCaffeine is false when the day " +
        "holds no caffeine and nothing is left at its 00:00. For several days or when caffeine was back at zero use " +
        "get_caffeine_timeline. Always pass on the note: it is an estimate, not a " +
        "medical statement. On sleep, caffeine changes on average (meta-analysis Gardiner et al. 2023, Sleep Medicine " +
        "Reviews 69:101764): total sleep time -45 min, sleep efficiency -7 %, sleep onset latency +9 min, wake after " +
        "sleep onset +12 min, light sleep (N1) +6.1 min, deep sleep (N3/N4) -11.4 min; coffee (107 mg) at least 8.8 h " +
        "and a pre-workout (217.5 mg) at least 13.2 h before bed showed no shorter sleep. Call these study averages, " +
        "never the user's personal effect, and never state personal minutes of lost sleep: the study has no per-mg " +
        "dose response. Defaults to today.")]
    public async Task<CaffeineResult> GetCaffeine(
        [Description("Local day (YYYY-MM-DD); default today.")] DateOnly? date = null,
        CancellationToken cancellationToken = default)
    {
        DateOnly day = date ?? McpDates.Today(timeProvider);
        (CaffeineTimeline timeline, CaffeineSettingsValues? stored) =
            await TimelineAsync(day, day, cancellationToken);
        CaffeineCurve curve = timeline.Day(day);
        return new CaffeineResult(
            day,
            curve.Visible,
            curve.DailyTotalMilligrams,
            curve.BedtimeMilligrams,
            curve.Hourly().Select(Point).ToList(),
            CaffeineSettingsResult.From(stored),
            new CaffeineHintsResult(curve.OverTolerance, curve.OverDailyLimit, EstimateNote));
    }

    [McpServerTool(Name = "get_caffeine_timeline", Title = "Koffeinverlauf", ReadOnly = true, Idempotent = true,
        OpenWorld = false, UseStructuredContent = true)]
    [Description("Estimated caffeine over several local days, computed like the app's swipeable caffeine curve. " +
        "hours: every full hour from 00:00 of from to 23:00 of through with milligrams, the amount left without " +
        "further caffeine (logged entries up to now; caffeine of the 7 days before from counts), and " +
        "withPlannedMilligrams, the amount including entries already logged for later than now (planned, e.g. from a " +
        "day template); withPlannedMilligrams is set only for hours after now and only when such planned entries lie " +
        "in the range, otherwise omitted. A rounded 0 means the caffeine is back at zero. days: per day the total in " +
        "mg, the amount left at bedtime, exceedsToleranceAtBedtime and overDailyLimit (400 mg guideline) as get_caffeine " +
        "computes them (today without further caffeine, future days with their planned entries). summary: figures over " +
        "[S, E) with S = max(00:00 of from, 00:00 of the user's first day with caffeine) and E = min(00:00 after " +
        "through, now), from logged entries up to now only (never planned ones): averageLevelMilligrams (average " +
        "amount in the body over the interval), nightsOverTolerance of nightsCounted (days from S whose bedtime has " +
        "passed, rounded amount at bedtime above the tolerance; equal is not above), daysNeverZero of daysCounted " +
        "(completed days whose rounded amount never reached 0 mg), averageDailyTotalMilligrams (average total of the " +
        "daysWithCaffeine days with caffeine; null when there are none); summary is missing when the range lies " +
        "entirely before the first caffeine day or in the future. These are estimates from logged entries, not a " +
        "personal forecast or a medical assessment; never call amounts too much or unhealthy. Also the settings in " +
        "effect and the note. Always pass on the note: it is an estimate, not a medical statement; never state " +
        "personal minutes of lost sleep. Defaults to the last 7 days through today; at most 31 days; through may lie " +
        "in the future.")]
    public async Task<CaffeineTimelineResult> GetCaffeineTimeline(
        [Description("First local day (YYYY-MM-DD); default 6 days before through.")] DateOnly? from = null,
        [Description("Last local day (YYYY-MM-DD); default today; may lie in the future.")] DateOnly? through = null,
        CancellationToken cancellationToken = default)
    {
        (DateOnly start, DateOnly end) =
            McpDates.Range(timeProvider, from, through, DefaultTimelineDays, MaximumTimelineDays);
        (CaffeineTimeline timeline, CaffeineSettingsValues? stored) =
            await TimelineAsync(start, end, cancellationToken);
        long first = CaffeineTimeline.MinuteOf(start);
        long last = CaffeineTimeline.MinuteOf(end, new TimeOnly(23, 0));
        bool planned = timeline.HasPlannedThrough(last);
        var hours = new List<CaffeineTimelineHourResult>();
        for (long minute = first; minute <= last; minute += MinutesPerHour)
        {
            hours.Add(Hour(timeline, minute, planned && minute > timeline.NowMinute));
        }

        DateOnly? firstCaffeine = await nutrition.GetFirstCaffeineDateAsync(cancellationToken);
        CaffeineMetrics? metrics = CaffeineMetrics.Compute(timeline, start, end, firstCaffeine);

        var days = new List<CaffeineTimelineDayResult>();
        bool hasCaffeine = false;
        for (DateOnly day = start; day <= end; day = day.AddDays(1))
        {
            CaffeineCurve curve = timeline.Day(day);
            hasCaffeine |= curve.Visible;
            days.Add(new CaffeineTimelineDayResult(
                day, curve.DailyTotalMilligrams, curve.BedtimeMilligrams, curve.OverTolerance, curve.OverDailyLimit));
        }

        return new CaffeineTimelineResult(
            start,
            end,
            hasCaffeine,
            hours,
            days,
            metrics is null ? null : CaffeineTimelineSummaryResult.From(metrics),
            CaffeineSettingsResult.From(stored),
            EstimateNote);
    }

    /// <summary>
    /// The timeline over <paramref name="from"/> through <paramref name="through"/>: entries of the 7 days before count,
    /// and the day after covers a bedtime past midnight. Only the signed-in user's days and settings are read.
    /// </summary>
    private async Task<(CaffeineTimeline Timeline, CaffeineSettingsValues? Stored)> TimelineAsync(
        DateOnly from,
        DateOnly through,
        CancellationToken cancellationToken)
    {
        IReadOnlyList<NutritionDaySnapshot> days =
            await nutrition.GetDaysAsync(from.AddDays(-WindowDays), through.AddDays(1), cancellationToken);
        CaffeineSettingsValues? stored = (await profiles.GetAsync(cancellationToken))?.Values.Caffeine;
        DateTime local = TimeZoneInfo.ConvertTime(timeProvider.GetUtcNow(), McpDates.TimeZone).DateTime;
        long now = CaffeineTimeline.MinuteOf(DateOnly.FromDateTime(local), new TimeOnly(local.Hour, local.Minute));
        return (CaffeineTimeline.Create(Intakes(days), CaffeineSettings.Effective(stored), now), stored);
    }

    private static IEnumerable<CaffeineIntake> Intakes(IReadOnlyList<NutritionDaySnapshot> days) =>
        days.SelectMany(day => day.Entries.Select(entry => new CaffeineIntake(
            day.LocalDate,
            entry.LocalTime ?? NutritionMealTimes.Default(entry.Meal),
            entry.Totals.CaffeineMilligrams)));

    private static CaffeineHourResult Point(CaffeineCurvePoint point) => new(
        NutritionMealTimes.Format(TimeOnly.FromTimeSpan(TimeSpan.FromMinutes(point.Minute % MinutesPerDay))),
        point.Minute >= MinutesPerDay,
        point.Milligrams);

    private static CaffeineTimelineHourResult Hour(CaffeineTimeline timeline, long minute, bool withPlanned) => new(
        DateOnly.FromDayNumber((int)(minute / MinutesPerDay)),
        NutritionMealTimes.Format(TimeOnly.FromTimeSpan(TimeSpan.FromMinutes(minute % MinutesPerDay))),
        CaffeineTimeline.Round(timeline.MainAt(minute)),
        withPlanned ? CaffeineTimeline.Round(timeline.WithPlannedAt(minute)) : null);
}

/// <summary>
/// The caffeine of a day. <paramref name="Hours"/> are full hours from 00:00; <c>nextDay</c> marks hours after midnight.
/// Amounts are estimates in whole mg.
/// </summary>
public sealed record CaffeineResult(
    DateOnly Date,
    bool HasCaffeine,
    int DailyTotalMilligrams,
    int BedtimeMilligrams,
    IReadOnlyList<CaffeineHourResult> Hours,
    CaffeineSettingsResult Settings,
    CaffeineHintsResult Hints);

/// <summary>
/// The hints the app shows with the curve. <paramref name="ExceedsToleranceAtBedtime"/> drives the app's sleep sentence
/// (above or not above the tolerance); <paramref name="Note"/> belongs to every answer.
/// </summary>
public sealed record CaffeineHintsResult(bool ExceedsToleranceAtBedtime, bool OverDailyLimit, string Note);

/// <summary>The rounded amount left at a full hour (local time "HH:mm"), on the next day when after midnight.</summary>
public sealed record CaffeineHourResult(string Time, bool NextDay, int Milligrams);

/// <summary>
/// The caffeine from <paramref name="From"/> through <paramref name="Through"/>. Amounts are estimates in whole mg;
/// <paramref name="Note"/> belongs to every answer.
/// </summary>
public sealed record CaffeineTimelineResult(
    DateOnly From,
    DateOnly Through,
    bool HasCaffeine,
    IReadOnlyList<CaffeineTimelineHourResult> Hours,
    IReadOnlyList<CaffeineTimelineDayResult> Days,
    CaffeineTimelineSummaryResult? Summary,
    CaffeineSettingsResult Settings,
    string Note);

/// <summary>
/// Figures over the range up to now from logged entries only, as the app shows them under the week and month curve.
/// <paramref name="AverageDailyTotalMilligrams"/> is null without a day with caffeine.
/// </summary>
public sealed record CaffeineTimelineSummaryResult(
    int AverageLevelMilligrams,
    int NightsOverTolerance,
    int NightsCounted,
    int DaysNeverZero,
    int DaysCounted,
    int? AverageDailyTotalMilligrams,
    int DaysWithCaffeine)
{
    /// <summary>The result of computed figures.</summary>
    public static CaffeineTimelineSummaryResult From(CaffeineMetrics metrics)
    {
        ArgumentNullException.ThrowIfNull(metrics);
        return new CaffeineTimelineSummaryResult(
            metrics.AverageLevelMilligrams,
            metrics.NightsOverTolerance,
            metrics.NightsCounted,
            metrics.DaysNeverZero,
            metrics.DaysCounted,
            metrics.AverageDailyTotalMilligrams,
            metrics.DaysWithCaffeine);
    }
}

/// <summary>
/// The rounded amount at a full hour (local "HH:mm") without further caffeine and, after now when planned entries lie in
/// the range, including them.
/// </summary>
public sealed record CaffeineTimelineHourResult(DateOnly Date, string Time, int Milligrams, int? WithPlannedMilligrams);

/// <summary>The values of one day as get_caffeine computes them.</summary>
public sealed record CaffeineTimelineDayResult(
    DateOnly Date,
    int DailyTotalMilligrams,
    int BedtimeMilligrams,
    bool ExceedsToleranceAtBedtime,
    bool OverDailyLimit);
