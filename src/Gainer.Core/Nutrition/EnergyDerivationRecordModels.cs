using System.Text.Json;
using System.Text.Json.Nodes;
using System.Text.Json.Serialization;
using Gainer.Core.BodyTracking;

namespace Gainer.Core.Nutrition;

/// <summary>
/// Where a value the user may override came from; <see cref="CheckIn"/> is only valid for the weight and the body fat.
/// <see cref="PreviousTarget"/>: taken from the derivation of the calculated target that applied before, because there
/// was no suggestion; only for the daily activity and PAL level.
/// </summary>
[JsonConverter(typeof(EnergyEnumConverter<EnergyValueOrigin>))]
public enum EnergyValueOrigin { CheckIn, Suggested, Manual, PreviousTarget }

/// <summary>The body goal as it was when the target was calculated.</summary>
public sealed record EnergyBodyGoalSnapshot(
    Guid Id,
    [property: JsonConverter(typeof(EnergyEnumConverter<BodyGoalKind>))] BodyGoalKind Kind,
    decimal StartWeightKg,
    decimal TargetWeightKg,
    DateOnly StartDate,
    DateOnly? TargetDate);

/// <summary>
/// Origins of the overridable inputs. <paramref name="Sessions"/> matches <c>inputs.sessions</c> of the derivation
/// entry by entry; the calculator drops sessions without a frequency, so their origins must be left out too. A value
/// the calculation did not use has no origin.
/// </summary>
public sealed record EnergyInputOrigins(
    EnergyValueOrigin WeightKg,
    EnergyValueOrigin? BodyFatPercent,
    EnergyValueOrigin? DailyActivityLevel,
    EnergyValueOrigin? PalLevel,
    IReadOnlyList<EnergyValueOrigin> Sessions);

/// <summary>Values of one day that the user changed; null means not changed.</summary>
public sealed record EnergyDayAdjustment(
    double? Kilocalories = null,
    double? ProteinG = null,
    double? CarbsG = null,
    double? FatG = null);

/// <summary>
/// The user's changes to the calculated targets. <paramref name="TrainingDay"/> is the main target, in the quick mode
/// the only one; there <paramref name="RestDay"/> must be null.
/// </summary>
public sealed record EnergyTargetAdjustment(EnergyDayAdjustment? TrainingDay = null, EnergyDayAdjustment? RestDay = null);

/// <summary>Kcal and grams of one day.</summary>
public sealed record EnergyDayValues(
    [property: JsonPropertyName("kcal")] double Kilocalories,
    double ProteinG,
    double CarbsG,
    double FatG);

/// <summary>The main target and, in the detailed mode, the rest-day target.</summary>
public sealed record EnergyAdoptedTargets(EnergyDayValues TrainingDay, EnergyDayValues? RestDay);

/// <summary>
/// The proposed targets (limited or calculated) and the ones the user adopted instead.
/// </summary>
public sealed record EnergyUserAdjustment(EnergyAdoptedTargets Original, EnergyAdoptedTargets Final);

/// <summary>
/// Limits a recalculation: when the new main target differs from the previous one by more than
/// <see cref="MaxChangeKcal"/>, the previous main target ± <see cref="MaxChangeKcal"/> applies. The same correction
/// applies to the rest-day target, and the macros follow the kcal as with a pure kcal change.
/// </summary>
/// <param name="PreviousKcal">The main target of the previous phase: the training day or the only target.</param>
public sealed record EnergyRecalculationLimit(double PreviousKcal)
{
    /// <summary>The largest change of the main target in a recalculation.</summary>
    public const int MaxChangeKcal = 200;
}

/// <summary>
/// An applied limit as the derivation stores it: the calculated (<paramref name="Original"/>) and the limited
/// (<paramref name="Final"/>) targets before the user changes anything.
/// </summary>
public sealed record EnergyAppliedLimit(
    int MaxChangeKcal,
    double PreviousKcal,
    double CorrectionKcal,
    EnergyAdoptedTargets Original,
    EnergyAdoptedTargets Final);

/// <summary>Input of <see cref="EnergyDerivationRecords.Create"/>.</summary>
public sealed record EnergyDerivationRecordRequest(
    EnergyDerivation Derivation,
    EnergyBodyGoalSnapshot BodyGoal,
    EnergyInputOrigins Origins,
    EnergyTargetAdjustment? Adjustment = null,
    EnergyRecalculationLimit? Limit = null);

// The declaration order of the following properties is the JSON field order, the same as in the app.

/// <summary>The derivation a calculated nutrition target phase stores, the same from the app and the assistant.</summary>
public sealed record EnergyDerivationRecord
{
    public required string AlgorithmVersion { get; init; }
    public required EnergyDerivationInputs Inputs { get; init; }

    /// <summary>The pure formula results; neither blending nor user changes touch them.</summary>
    public required EnergyDerivationResults FormulaResults { get; init; }

    /// <summary>
    /// The fields of the calculator results (blended ones with <see cref="Observed"/>, otherwise those of
    /// <see cref="FormulaResults"/>) with the adopted kcal and grams. <c>proteinG</c> and <c>fatG</c>
    /// belong to the main target; <c>restDayProteinG</c> and <c>restDayFatG</c> follow at the end and are null without
    /// a rest day. <c>formulaTdeeKcal</c> stays the formula value.
    /// </summary>
    public required JsonObject Results { get; init; }
    public required IReadOnlyList<string> Warnings { get; init; }
    public required IReadOnlyList<string> Sources { get; init; }

    /// <summary>Weekly weight change the calculated (blended) adjustment aims at; signed, 0 to maintain.</summary>
    public required double RateTargetKgPerWeek { get; init; }

    /// <summary>The observed total expenditure the results were blended with; left out without blending.</summary>
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public EnergyObservedBlend? Observed { get; init; }
    public required EnergyInputOrigins InputOrigins { get; init; }
    public required EnergyBodyGoalSnapshot BodyGoal { get; init; }

    /// <summary>The limit of a recalculation; left out when it did not apply.</summary>
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public EnergyAppliedLimit? RecalculationLimit { get; init; }

    /// <summary>Whether the user changed anything beyond the proposal; the limit alone does not count.</summary>
    public required bool AdjustedByUser { get; init; }

    /// <summary>Left out without a change by the user.</summary>
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public EnergyUserAdjustment? UserAdjustment { get; init; }
}

/// <summary>
/// What a target phase takes over: the derivation to store, the same adopted targets as values and the reason.
/// </summary>
public sealed record EnergyAdoption(EnergyDerivationRecord Record, EnergyAdoptedTargets Targets, string Reason)
{
    /// <summary>The derivation as the JSON object a target version stores.</summary>
    public JsonElement ToJson() => JsonSerializer.SerializeToElement(Record, EnergyCalculator.JsonOptions);
}
