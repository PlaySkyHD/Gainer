using Gainer.Core.Nutrition;

namespace Gainer.Core.Profile;

/// <summary>The stored caffeine settings of the profile; null means the default of <see cref="CaffeineSettings"/>.</summary>
public sealed record CaffeineSettingsValues(
    decimal? HalfLifeHours = null,
    TimeOnly? Bedtime = null,
    int? ToleranceMilligrams = null)
{
    /// <summary>The settings, or null when none is set, so an empty profile equals one without caffeine settings.</summary>
    public static CaffeineSettingsValues? From(decimal? halfLifeHours, TimeOnly? bedtime, int? toleranceMilligrams) =>
        halfLifeHours is null && bedtime is null && toleranceMilligrams is null
            ? null
            : new CaffeineSettingsValues(halfLifeHours, bedtime, toleranceMilligrams);
}

/// <summary>The caffeine settings in effect: the stored value or the default.</summary>
public sealed record EffectiveCaffeineSettings(decimal HalfLifeHours, TimeOnly Bedtime, int ToleranceMilligrams);

/// <summary>Limits and defaults of the caffeine settings; the app mirrors them.</summary>
public static class CaffeineSettings
{
    /// <summary>
    /// Default tolerance at bedtime. Own derivation, not a study value: Gardiner et al. 2023 (Sleep Med Rev
    /// 69:101764) name 8.8 h after 107 mg and 13.2 h after 217.5 mg as the last intake without less sleep; with a
    /// half-life of 5 h that leaves 31 to 35 mg.
    /// </summary>
    public const int DefaultToleranceMilligrams = 30;

    public static TimeOnly DefaultBedtime { get; } = new(23, 0);

    /// <summary>The values in effect; empty values take the defaults of 5 h, 23:00 and 30 mg.</summary>
    public static EffectiveCaffeineSettings Effective(CaffeineSettingsValues? values)
    {
        const decimal defaultHalfLifeHours = 5m;
        return new EffectiveCaffeineSettings(
            values?.HalfLifeHours ?? defaultHalfLifeHours,
            values?.Bedtime ?? DefaultBedtime,
            values?.ToleranceMilligrams ?? DefaultToleranceMilligrams);
    }

    /// <summary>
    /// Half-life 1.5 to 10 h in steps of 0.5 h, bedtime in whole minutes, tolerance 0 to 200 mg in steps of 5 mg; null
    /// is always valid.
    /// </summary>
    public static void Collect(CaffeineSettingsValues? values, IDictionary<string, string> errors)
    {
        ArgumentNullException.ThrowIfNull(errors);
        if (values is null) return;
        const decimal minimumHalfLifeHours = 1.5m;
        const decimal maximumHalfLifeHours = 10m;
        if (values.HalfLifeHours is { } halfLife &&
            (halfLife < minimumHalfLifeHours || halfLife > maximumHalfLifeHours || halfLife * 2 != decimal.Truncate(halfLife * 2)))
        {
            errors["caffeineHalfLifeHours"] = "The caffeine half-life must lie between 1.5 and 10 hours in steps of 0.5.";
        }
        if (values.Bedtime is { } bedtime && !NutritionMealTimes.IsWholeMinute(bedtime))
        {
            errors["caffeineBedtime"] = "The bedtime must be whole minutes.";
        }
        if (values.ToleranceMilligrams is { } tolerance &&
            (tolerance < 0 || tolerance > UserProfileLimits.MaxCaffeineToleranceMilligrams ||
             tolerance % UserProfileLimits.CaffeineToleranceStepMilligrams != 0))
        {
            errors["caffeineToleranceMilligrams"] = "The caffeine tolerance must lie between 0 and 200 mg in steps of 5.";
        }
    }
}
