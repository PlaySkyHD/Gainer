using System.Text.Json;
using System.Text.Json.Serialization;

namespace Gainer.Core.Nutrition;

[JsonConverter(typeof(EnergyEnumConverter<EnergySex>))]
public enum EnergySex { Male, Female }

/// <summary>Quick: one activity factor including sport. Detailed: daily activity and sport apart.</summary>
[JsonConverter(typeof(EnergyEnumConverter<EnergyMode>))]
public enum EnergyMode { Quick, Detailed }

/// <summary>Activity factor of the quick mode, sport included.</summary>
[JsonConverter(typeof(EnergyEnumConverter<EnergyPalLevel>))]
public enum EnergyPalLevel { Sedentary, Light, Moderate, Very, Extreme }

/// <summary>Daily activity without sport (detailed mode).</summary>
[JsonConverter(typeof(EnergyEnumConverter<EnergyDailyActivityLevel>))]
public enum EnergyDailyActivityLevel { Sedentary, Light, Active, VeryActive }

[JsonConverter(typeof(EnergyEnumConverter<EnergyIntensity>))]
public enum EnergyIntensity { Light, Moderate, High }

[JsonConverter(typeof(EnergyEnumConverter<EnergyGoal>))]
public enum EnergyGoal { Lose, Maintain, Gain }

[JsonConverter(typeof(EnergyEnumConverter<EnergyRate>))]
public enum EnergyRate { Slow, Moderate, Fast }

/// <summary>Writes the enums as the camelCase strings of the app.</summary>
internal sealed class EnergyEnumConverter<TEnum>()
    : JsonStringEnumConverter<TEnum>(JsonNamingPolicy.CamelCase, allowIntegerValues: false)
    where TEnum : struct, Enum;

/// <summary>A recurring training session; <paramref name="Kind"/> is one of <see cref="EnergyActivityKinds"/>.</summary>
public sealed record EnergySession(string Kind, double PerWeek, int Minutes, EnergyIntensity Intensity);

/// <summary>
/// Input of <see cref="EnergyCalculator.Calculate"/>. Values that the chosen mode and goal do not need are ignored.
/// </summary>
public sealed record EnergyCalculatorInput
{
    public EnergySex? Sex { get; init; }
    public DateOnly? BirthDate { get; init; }

    /// <summary>The day on which the age counts.</summary>
    public DateOnly? OnDate { get; init; }
    public double? HeightCm { get; init; }
    public double? WeightKg { get; init; }
    public double? BodyFatPercent { get; init; }
    public EnergyMode? Mode { get; init; }
    public EnergyPalLevel? PalLevel { get; init; }
    public EnergyDailyActivityLevel? DailyActivityLevel { get; init; }
    public IReadOnlyList<EnergySession> Sessions { get; init; } = [];
    public EnergyGoal? Goal { get; init; }
    public EnergyRate? Rate { get; init; }

    /// <summary>
    /// Own pace instead of <see cref="Rate"/>: deficit or surplus in whole percent of the total expenditure, as an
    /// amount; the direction comes from <see cref="Goal"/>.
    /// </summary>
    public int? CustomRatePercent { get; init; }
    public double ProteinGPerKg { get; init; } = 2.0;
}

// The declaration order of the following properties is the JSON field order, the same as in the app.

/// <summary>Traceable result of the energy calculator.</summary>
public sealed record EnergyDerivation
{
    public required string AlgorithmVersion { get; init; }
    public required EnergyDerivationInputs Inputs { get; init; }
    public required EnergyDerivationResults Results { get; init; }
    public required IReadOnlyList<string> Warnings { get; init; }
    public required IReadOnlyList<string> Sources { get; init; }
}

/// <summary>The inputs that went into the calculation; unused ones are null or empty.</summary>
public sealed record EnergyDerivationInputs
{
    public required EnergySex Sex { get; init; }
    public required int AgeYears { get; init; }
    public required double HeightCm { get; init; }
    public required double WeightKg { get; init; }
    public required double? BodyFatPercent { get; init; }
    public required EnergyMode Mode { get; init; }
    public required EnergyDailyActivityLevel? DailyActivityLevel { get; init; }
    public required EnergyPalLevel? PalLevel { get; init; }
    public required IReadOnlyList<EnergySession> Sessions { get; init; }
    public required EnergyGoal Goal { get; init; }

    /// <summary>Null when the goal is to maintain or with an own pace.</summary>
    public required EnergyRate? Rate { get; init; }

    /// <summary>
    /// Own pace in percent of the total expenditure (amount); otherwise null and left out of the JSON, so derivations
    /// with <see cref="Rate"/> stay unchanged.
    /// </summary>
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public int? CustomRatePercent { get; init; }
    public required double ProteinGPerKg { get; init; }
}

/// <summary>Estimates by other formulas; they do not change the result.</summary>
public sealed record EnergyComparisons
{
    public required int HarrisBenedictKcal { get; init; }

    /// <summary>Null without body fat.</summary>
    public required int? KatchMcArdleKcal { get; init; }
}

/// <summary>
/// Rounded kcal and grams. The quick mode has no rest day: its single target is in <see cref="TrainingDayKcal"/> and
/// <see cref="TrainingDayCarbsG"/>, and the rest-day and sport values are null.
/// </summary>
public sealed record EnergyDerivationResults
{
    public required int BmrKcal { get; init; }
    public required EnergyComparisons Comparisons { get; init; }

    /// <summary>PAL in the quick mode, base factor of the daily activity in the detailed mode.</summary>
    public required double Factor { get; init; }
    public required int? RestTdeeKcal { get; init; }
    public required int? SportKcalPerDay { get; init; }

    /// <summary>Net kcal of a typical session.</summary>
    public required int? SessionNetKcal { get; init; }
    public required int TdeeKcal { get; init; }

    /// <summary>The pure formula value; stays unchanged when <see cref="TdeeKcal"/> is later blended.</summary>
    public required int FormulaTdeeKcal { get; init; }
    public required string TdeeSource { get; init; }

    /// <summary>Signed: negative to lose, positive to gain, 0 to maintain.</summary>
    public required int RatePercent { get; init; }
    public required int AdjustmentKcal { get; init; }
    public required int? RestDayKcal { get; init; }
    public required int TrainingDayKcal { get; init; }
    public required int ProteinG { get; init; }
    public required int FatG { get; init; }
    public required int? RestDayCarbsG { get; init; }
    public required int TrainingDayCarbsG { get; init; }
}

public static class EnergyCalculationErrors
{
    public const string MissingInput = "missingInput";
    public const string InvalidInput = "invalidInput";
    public const string AgeBelow18 = "ageBelow18";
    public const string MacrosExceedEnergy = "macrosExceedEnergy";

    /// <summary>
    /// An own pace to lose would exceed 1 % of the body weight per week;
    /// <see cref="EnergyCalculationException.MaxCustomRatePercent"/> names the highest allowed one.
    /// </summary>
    public const string RateAboveLimit = "rateAboveLimit";
}

/// <summary>Warnings never prevent a result.</summary>
public static class EnergyWarnings
{
    public const string FastRate = "fastRate";
    public const string CutAboveOnePercentPerWeek = "cutAboveOnePercentPerWeek";
    public const string GainAboveHalfPercentPerWeek = "gainAboveHalfPercentPerWeek";
}

/// <summary>No result; <see cref="Code"/> is one of <see cref="EnergyCalculationErrors"/>.</summary>
public sealed class EnergyCalculationException(
    string code,
    IReadOnlyList<string>? fields = null,
    int? maxCustomRatePercent = null)
    : Exception($"The energy calculation failed: {code}.")
{
    public string Code { get; } = code;

    /// <summary>Names of the missing or invalid inputs, otherwise empty.</summary>
    public IReadOnlyList<string> Fields { get; } = fields ?? [];

    /// <summary>
    /// Only with <see cref="EnergyCalculationErrors.RateAboveLimit"/>: the highest own pace within the limit, 0 when
    /// none fits.
    /// </summary>
    public int? MaxCustomRatePercent { get; } = maxCustomRatePercent;
}
