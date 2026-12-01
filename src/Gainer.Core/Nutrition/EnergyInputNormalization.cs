using Gainer.Core.BodyTracking;

namespace Gainer.Core.Nutrition;

/// <summary>
/// Checks an <see cref="EnergyCalculatorInput"/> and drops the values that mode and goal do not use, as well as the
/// sessions without a frequency. Values outside the limits are rejected, never clamped. All limits are inclusive
/// except the lower one of the weight; every comparison is false for NaN, so only finite numbers pass.
/// </summary>
internal static class EnergyInputNormalization
{
    private const int AdultAge = 18;
    private const double MinHeightCm = 100;
    private const double MaxHeightCm = 250;
    private const double MaxWeightKg = (double)BodyTrackingLimits.MaxWeightKg;
    private const double MinBodyFatPercent = 2;
    private const double MaxBodyFatPercent = 70;
    private const int MaxSessions = 16;
    internal const double MaxPerWeek = 21;
    private const int MinSessionMinutes = 5;
    internal const int MaxSessionMinutes = 180;

    /// <summary>
    /// Limits of an own pace in whole percent of the total expenditure. Gaining allows at most the fast step (+15 %);
    /// losing is also limited to 1 % of the body weight per week in <see cref="EnergyCalculator"/>.
    /// </summary>
    internal const int MaxCustomLossPercent = 40;
    internal const int MaxCustomGainPercent = 15;

    /// <summary>Order of the checks: missing values, invalid values, age.</summary>
    public static EnergyDerivationInputs Normalize(EnergyCalculatorInput input)
    {
        Require(EnergyCalculationErrors.MissingInput, MissingFields(input));
        Require(EnergyCalculationErrors.InvalidInput, InvalidFields(input));
        int age = AgeInYears(input.BirthDate!.Value, input.OnDate!.Value);
        if (age < AdultAge) throw new EnergyCalculationException(EnergyCalculationErrors.AgeBelow18);

        bool detailed = input.Mode == EnergyMode.Detailed;
        return new EnergyDerivationInputs
        {
            Sex = input.Sex!.Value,
            AgeYears = age,
            HeightCm = input.HeightCm!.Value,
            WeightKg = input.WeightKg!.Value,
            BodyFatPercent = input.BodyFatPercent,
            Mode = input.Mode!.Value,
            DailyActivityLevel = detailed ? input.DailyActivityLevel : null,
            PalLevel = detailed ? null : input.PalLevel,
            Sessions = detailed ? [.. input.Sessions.Where(session => session.PerWeek > 0)] : [],
            Goal = input.Goal!.Value,
            Rate = input.Goal == EnergyGoal.Maintain ? null : input.Rate,
            CustomRatePercent = input.Goal == EnergyGoal.Maintain ? null : input.CustomRatePercent,
            ProteinGPerKg = input.ProteinGPerKg,
        };
    }

    /// <summary>Full years; the year counts from the birthday on.</summary>
    private static int AgeInYears(DateOnly birthDate, DateOnly onDate)
    {
        bool beforeBirthday = (onDate.Month, onDate.Day).CompareTo((birthDate.Month, birthDate.Day)) < 0;
        return onDate.Year - birthDate.Year - (beforeBirthday ? 1 : 0);
    }

    private static string[] MissingFields(EnergyCalculatorInput input) => Matching(
        ("sex", input.Sex is null),
        ("birthDate", input.BirthDate is null),
        ("onDate", input.OnDate is null),
        ("heightCm", input.HeightCm is null),
        ("weightKg", input.WeightKg is null),
        ("mode", input.Mode is null),
        ("palLevel", input.Mode == EnergyMode.Quick && input.PalLevel is null),
        ("dailyActivityLevel", input.Mode == EnergyMode.Detailed && input.DailyActivityLevel is null),
        ("goal", input.Goal is null),
        ("rate", input.Goal is EnergyGoal.Lose or EnergyGoal.Gain
            && input.Rate is null && input.CustomRatePercent is null));

    // The comparisons are negated so that NaN counts as invalid. Enum values only count where the mode or goal uses
    // them, like the missing-value checks.
    private static string[] InvalidFields(EnergyCalculatorInput input) => Matching(
        ("sex", IsUndefined(input.Sex)),
        ("mode", IsUndefined(input.Mode)),
        ("palLevel", input.Mode == EnergyMode.Quick && IsUndefined(input.PalLevel)),
        ("dailyActivityLevel", input.Mode == EnergyMode.Detailed && IsUndefined(input.DailyActivityLevel)),
        ("goal", IsUndefined(input.Goal)),
        ("rate", input.Goal is EnergyGoal.Lose or EnergyGoal.Gain && IsUndefined(input.Rate)),
        ("birthDate", input.BirthDate > input.OnDate),
        ("heightCm", !(input.HeightCm is >= MinHeightCm and <= MaxHeightCm)),
        ("weightKg", !(input.WeightKg is > 0 and <= MaxWeightKg)),
        ("bodyFatPercent",
            input.BodyFatPercent is { } bodyFat && !(bodyFat is >= MinBodyFatPercent and <= MaxBodyFatPercent)),
        ("sessions", input.Mode == EnergyMode.Detailed && !AreValid(input.Sessions)),
        ("customRatePercent", !IsValidCustomRate(input)),
        ("proteinGPerKg", !(input.ProteinGPerKg is >= 1.6 and <= 2.2)));

    /// <summary>An own pace only without a rate and within the limits of its direction; ignored to maintain.</summary>
    private static bool IsValidCustomRate(EnergyCalculatorInput input)
    {
        if (input.CustomRatePercent is not { } percent || input.Goal is not (EnergyGoal.Lose or EnergyGoal.Gain))
        {
            return true;
        }

        int max = input.Goal == EnergyGoal.Lose ? MaxCustomLossPercent : MaxCustomGainPercent;
        return input.Rate is null && percent is >= 1 && percent <= max;
    }

    private static bool IsUndefined<TEnum>(TEnum? value)
        where TEnum : struct, Enum => value is { } defined && !Enum.IsDefined(defined);

    /// <summary>
    /// Sessions without a frequency count towards the maximum and must be valid too. A JSON caller can send a null
    /// list, null entries or a session without a kind; all of them are invalid, not a crash.
    /// </summary>
    private static bool AreValid(IReadOnlyList<EnergySession?>? sessions) =>
        sessions is not null
        && sessions.Count <= MaxSessions
        && sessions.All(session => session is not null && IsValid(session));

    private static bool IsValid(EnergySession session) =>
        session.Kind is not null
        && EnergyActivityKinds.Met.ContainsKey(session.Kind)
        && Enum.IsDefined(session.Intensity)
        && session.PerWeek is >= 0 and <= MaxPerWeek
        && HasAtMostTwoDecimals(session.PerWeek)
        && session.Minutes is >= MinSessionMinutes and <= MaxSessionMinutes;

    /// <summary>
    /// Allows the binary error of two decimals (1.15 · 100 is not exactly 115). The tolerance is relative, so only an
    /// exact 0 counts as 0.
    /// </summary>
    private static bool HasAtMostTwoDecimals(double value)
    {
        double hundredths = value * 100;
        double whole = Math.Round(hundredths, MidpointRounding.AwayFromZero);
        return Math.Abs(hundredths - whole) <= 1e-12 * whole;
    }

    private static string[] Matching(params (string Field, bool Applies)[] checks) =>
        [.. checks.Where(check => check.Applies).Select(check => check.Field)];

    private static void Require(string code, string[] fields)
    {
        if (fields.Length > 0) throw new EnergyCalculationException(code, fields);
    }
}
