namespace Gainer.Core.Nutrition;

/// <summary>A stored nutrition day; <paramref name="Totals"/> is null when it has no entries.</summary>
public sealed record NutritionAverageDayInput(DateOnly Date, NutritionTotals? Totals, NutritionDayKind? DayKind);

/// <summary>
/// The kcal of a target version and of its separate rest-day target, if any; protein likewise for the week review
/// (the averages read only kcal).
/// </summary>
public sealed record NutritionAverageTargetInput(
    DateOnly EffectiveFrom,
    DateOnly? EffectiveUntil,
    decimal Kilocalories,
    decimal? RestDayKilocalories,
    decimal? ProteinGrams = null,
    decimal? RestDayProteinGrams = null)
{
    /// <summary>Whether the version adds the activity adjustment to its kcal target.</summary>
    public bool ActivityAdjustment { get; init; }
}

/// <summary>Maps stored target versions to the inputs of the averages and the week review.</summary>
public static class NutritionAverageTargets
{
    public static NutritionAverageTargetInput Of(NutritionTargetVersionDraft version)
    {
        ArgumentNullException.ThrowIfNull(version);
        return new NutritionAverageTargetInput(
            version.EffectiveFrom,
            version.EffectiveUntil,
            version.Kilocalories,
            version.RestDay?.Kilocalories,
            version.ProteinGrams,
            version.RestDay?.ProteinGrams)
        {
            ActivityAdjustment = version.ActivityAdjustment ?? false,
        };
    }
}

/// <summary>One calendar day of the window; the target is set only for logged days.</summary>
public sealed record NutritionAverageDay(DateOnly Date, decimal? Kilocalories, decimal? TargetKilocalories, bool WithinTarget);

public sealed record NutritionAveragesSnapshot(
    int WindowDays,
    DateOnly From,
    DateOnly Through,
    bool IncludesToday,
    int LoggedDays,
    decimal? AverageKilocalories,
    decimal? AverageProteinGrams,
    decimal? AverageCarbohydrateGrams,
    decimal? AverageFatGrams,
    decimal? AverageFiberGrams,
    decimal? AverageSaltGrams,
    decimal? AverageTargetKilocalories,
    int DaysWithinTarget,
    int DaysWithTarget,
    IReadOnlyList<NutritionAverageDay> Days);

/// <summary>
/// Port of the app's nutrition averages (<c>NutritionAverages.compute</c> in nutrition_averages.dart); the rules are in
/// contracts/fixtures/nutrition-averages.json. The target of a day follows <see cref="DayTarget"/>: a day without a
/// chosen day kind takes the automatic kind of the training schedule projection. A version with the activity
/// adjustment adds it from <c>activeEnergyKcal</c>; <c>days</c> then also holds the 29 days before the window for their
/// chosen day kinds.
/// </summary>
public static class NutritionAverages
{
    public static NutritionAveragesSnapshot Compute(
        IReadOnlyCollection<NutritionAverageDayInput> days,
        IReadOnlyCollection<NutritionAverageTargetInput> targets,
        DateOnly today,
        int windowDays,
        Func<DateOnly, NutritionDayKind> automaticDayKind,
        IReadOnlyDictionary<DateOnly, int>? activeEnergyKcal = null)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(windowDays, 1);
        ArgumentNullException.ThrowIfNull(automaticDayKind);
        Dictionary<DateOnly, NutritionAverageDayInput> byDate = days
            .GroupBy(day => day.Date)
            .ToDictionary(group => group.Key, group => group.Last());
        ActivityAdjustmentDays activity = AdjustmentDays(targets, byDate.Values, automaticDayKind, activeEnergyKcal);
        bool includesToday = byDate.GetValueOrDefault(today)?.Totals is not null;
        DateOnly through = includesToday ? today : today.AddDays(-1);
        DateOnly from = through.AddDays(1 - windowDays);

        var window = new List<NutritionAverageDay>();
        var logged = new List<NutritionTotals>();
        var targetsOfLoggedDays = new List<decimal>();
        for (DateOnly date = from; date <= through; date = date.AddDays(1))
        {
            NutritionAverageDayInput? day = byDate.GetValueOrDefault(date);
            if (day?.Totals is not { } totals)
            {
                window.Add(new NutritionAverageDay(date, null, null, false));
                continue;
            }

            logged.Add(totals);
            decimal? target = TargetOn(targets, date, day.DayKind, () => automaticDayKind(date)) is { } baseTarget
                ? activity.On(date).ApplyToKilocalories(baseTarget)
                : null;
            if (target is { } value) targetsOfLoggedDays.Add(value);
            window.Add(new NutritionAverageDay(date, totals.Kilocalories, target, IsWithin(totals.Kilocalories, target)));
        }

        return new NutritionAveragesSnapshot(
            windowDays,
            from,
            through,
            includesToday,
            logged.Count,
            Average(logged.Select(item => (decimal?)item.Kilocalories)),
            Average(logged.Select(item => item.ProteinGrams)),
            Average(logged.Select(item => item.CarbohydrateGrams)),
            Average(logged.Select(item => item.FatGrams)),
            Average(logged.Select(item => item.FiberGrams)),
            Average(logged.Select(item => item.SaltGrams)),
            Average(targetsOfLoggedDays.Select(item => (decimal?)item)),
            window.Count(item => item.WithinTarget),
            targetsOfLoggedDays.Count,
            window);
    }

    /// <summary>The kcal target on a day: rest-day kcal when the version has one and the day counts as rest day.</summary>
    public static decimal? TargetOn(
        IEnumerable<NutritionAverageTargetInput> targets,
        DateOnly date,
        NutritionDayKind? chosenKind,
        Func<NutritionDayKind> automaticKind)
    {
        NutritionAverageTargetInput? version = VersionOn(targets, date);
        if (version is null) return null;
        return IsRestDay(version, chosenKind, automaticKind) && version.RestDayKilocalories is { } rest
            ? rest
            : version.Kilocalories;
    }

    /// <summary>The protein target on a day, chosen like <see cref="TargetOn"/>; null without a protein target.</summary>
    public static decimal? ProteinTargetOn(
        IEnumerable<NutritionAverageTargetInput> targets,
        DateOnly date,
        NutritionDayKind? chosenKind,
        Func<NutritionDayKind> automaticKind)
    {
        NutritionAverageTargetInput? version = VersionOn(targets, date);
        if (version is null) return null;
        decimal? protein = IsRestDay(version, chosenKind, automaticKind) && version.RestDayKilocalories is not null
            ? version.RestDayProteinGrams
            : version.ProteinGrams;
        return protein is > 0 ? protein : null;
    }

    /// <summary>
    /// The activity adjustment of <paramref name="targets"/> with the chosen day kinds of <paramref name="days"/>; without
    /// <paramref name="activeEnergyKcal"/> every switched-on version finds no data.
    /// </summary>
    public static ActivityAdjustmentDays AdjustmentDays(
        IReadOnlyCollection<NutritionAverageTargetInput> targets,
        IEnumerable<NutritionAverageDayInput> days,
        Func<DateOnly, NutritionDayKind> automaticDayKind,
        IReadOnlyDictionary<DateOnly, int>? activeEnergyKcal)
    {
        ArgumentNullException.ThrowIfNull(days);
        Dictionary<DateOnly, NutritionDayKind> chosen = [];
        foreach (NutritionAverageDayInput day in days)
        {
            if (day.DayKind is { } kind) chosen[day.Date] = kind;
        }
        return new ActivityAdjustmentDays(
            date => VersionOn(targets, date) is { } version
                ? new ActivityAdjustmentVersion(version.ActivityAdjustment, version.RestDayKilocalories is not null)
                : null,
            chosen,
            automaticDayKind,
            activeEnergyKcal ?? new Dictionary<DateOnly, int>());
    }

    private static NutritionAverageTargetInput? VersionOn(IEnumerable<NutritionAverageTargetInput> targets, DateOnly date) =>
        targets
            .Where(item => item.EffectiveFrom <= date && (item.EffectiveUntil is null || item.EffectiveUntil >= date))
            .OrderBy(item => item.EffectiveFrom)
            .LastOrDefault();

    private static bool IsRestDay(
        NutritionAverageTargetInput version,
        NutritionDayKind? chosenKind,
        Func<NutritionDayKind> automaticKind) =>
        DayTarget.KindOn(version.RestDayKilocalories is not null, chosenKind, automaticKind) == NutritionDayKind.Rest;

    /// <summary>Within ±10 % of the day's target, inclusive.</summary>
    internal static bool IsWithin(decimal kilocalories, decimal? target) =>
        target is { } value && Math.Abs(kilocalories - value) <= value * 0.10m;

    private static decimal? Average(IEnumerable<decimal?> values)
    {
        decimal[] present = values.OfType<decimal>().ToArray();
        return present.Length == 0 ? null : present.Sum() / present.Length;
    }
}
