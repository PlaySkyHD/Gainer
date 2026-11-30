namespace Gainer.Core.Nutrition;

/// <summary>Checks an <see cref="EnergyCalculatorInput"/> and drops the values that mode and goal do not use.</summary>
internal static class EnergyInputNormalization
{
    private const int AdultAge = 18;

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
            Sessions = detailed ? [.. input.Sessions] : [],
            Goal = input.Goal!.Value,
            Rate = input.Goal == EnergyGoal.Maintain ? null : input.Rate,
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
        ("rate", input.Goal is EnergyGoal.Lose or EnergyGoal.Gain && input.Rate is null));

    // The comparisons are negated so that NaN counts as invalid.
    private static string[] InvalidFields(EnergyCalculatorInput input) => Matching(
        ("heightCm", !(input.HeightCm is > 0 and <= 1000)),
        ("weightKg", !(input.WeightKg is > 0 and <= 1000)),
        ("bodyFatPercent", input.BodyFatPercent is { } bodyFat && !(bodyFat is > 0 and < 100)),
        ("sessions", input.Mode == EnergyMode.Detailed && !input.Sessions.All(IsValid)),
        ("proteinGPerKg", !(input.ProteinGPerKg is >= 1.6 and <= 2.2)));

    private static bool IsValid(EnergySession session) =>
        EnergyActivityKinds.Met.ContainsKey(session.Kind)
        && session.PerWeek is >= 0 and <= 100
        && session.Minutes is >= 0 and <= 1440;

    private static string[] Matching(params (string Field, bool Applies)[] checks) =>
        [.. checks.Where(check => check.Applies).Select(check => check.Field)];

    private static void Require(string code, string[] fields)
    {
        if (fields.Length > 0) throw new EnergyCalculationException(code, fields);
    }
}
