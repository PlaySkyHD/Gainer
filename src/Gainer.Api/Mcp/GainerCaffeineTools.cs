using System.ComponentModel;
using Gainer.Core.Nutrition;
using Gainer.Core.Profile;
using ModelContextProtocol.Server;

namespace Gainer.Api.Mcp;

/// <summary>The estimated caffeine curve of a day, computed like the app.</summary>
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

    [McpServerTool(Name = "get_caffeine", Title = "Koffein", ReadOnly = true, Idempotent = true, OpenWorld = false,
        UseStructuredContent = true)]
    [Description("Estimated caffeine of one local day, computed like the app's caffeine curve: the day's total in mg " +
        "(entries with a caffeine value only), the amount left at the usual bedtime, the amount left at every full " +
        "hour from 00:00 to the end of the curve (24:00, or one hour after a bedtime past midnight; caffeine of the " +
        "evening before counts), the caffeine settings in effect (half-life, bedtime, tolerance; set_profile changes " +
        "them) and hints: exceedsToleranceAtBedtime (rounded amount at bedtime above the tolerance; equal is not above), " +
        "overDailyLimit (day total above the 400 mg BfR/EFSA guideline for healthy adults) and the note. hasCaffeine is " +
        "false when neither the day nor the day before holds caffeine. Always pass on the note: it is an estimate, not a " +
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
        IReadOnlyList<NutritionDaySnapshot> days = await nutrition.GetDaysAsync(day.AddDays(-1), day, cancellationToken);
        CaffeineSettingsValues? stored = (await profiles.GetAsync(cancellationToken))?.Values.Caffeine;
        CaffeineCurve curve = CaffeineCurve.Create(
            Intakes(days, day), Intakes(days, day.AddDays(-1)), CaffeineSettings.Effective(stored));
        return new CaffeineResult(
            day,
            curve.Visible,
            curve.DailyTotalMilligrams,
            curve.BedtimeMilligrams,
            curve.Hourly().Select(Point).ToList(),
            CaffeineSettingsResult.From(stored),
            new CaffeineHintsResult(curve.OverTolerance, curve.OverDailyLimit, EstimateNote));
    }

    private static IEnumerable<CaffeineIntake> Intakes(IReadOnlyList<NutritionDaySnapshot> days, DateOnly day) =>
        days.Where(item => item.LocalDate == day)
            .SelectMany(item => item.Entries)
            .Select(entry => new CaffeineIntake(
                entry.LocalTime ?? NutritionMealTimes.Default(entry.Meal), entry.Totals.CaffeineMilligrams));

    private static CaffeineHourResult Point(CaffeineCurvePoint point) => new(
        NutritionMealTimes.Format(TimeOnly.FromTimeSpan(TimeSpan.FromMinutes(point.Minute % MinutesPerDay))),
        point.Minute >= MinutesPerDay,
        point.Milligrams);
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
