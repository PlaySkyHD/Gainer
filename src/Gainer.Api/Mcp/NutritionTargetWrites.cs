using Gainer.Core.Nutrition;
using ModelContextProtocol;

namespace Gainer.Api.Mcp;

/// <summary>
/// The refusal and the replacement text shared by set_nutrition_targets and apply_calculated_nutrition_targets, and
/// the version, confirmation and German texts of a calculated target.
/// </summary>
internal static class NutritionTargetWrites
{
    private const string CalculatedName = "Berechnet";

    /// <summary>
    /// Fails at once when a later target would have to be removed that the server keeps. <paramref name="advice"/> says
    /// what the tool offers instead, given the day that target starts.
    /// </summary>
    public static void RequireReplaceable(
        NutritionTargetScheduleSnapshot? current, DateOnly from, DateTime utcNow, Func<string, string> advice)
    {
        if (NutritionTargetPlacement.BlockingStart(current?.Versions ?? [], from, utcNow) is { } kept)
        {
            string day = McpWrites.Date(kept);
            throw new McpException($"The planned target from {day} can no longer be removed, so a target that starts " +
                $"earlier cannot be set now. {advice(day)}");
        }
    }

    /// <summary>set_nutrition_targets can start on another day.</summary>
    public static string LaterStartAdvice(string day) =>
        $"Use {day} or a later day as the start, or try again once that target has begun.";

    /// <summary>A calculated target has no start argument.</summary>
    public static string CalculatedAdvice(string day) =>
        $"A calculated target always starts today, so applying it works again from {day}, once that target has begun. " +
        "Do not save the calculated numbers as a manual target instead.";

    /// <summary>
    /// What a new version from <paramref name="from"/> does to the stored ones: it replaces the one of that day or ends
    /// the running one (<paramref name="endsRunning"/>), and removes the later ones.
    /// </summary>
    public static string ReplacedText(
        NutritionTargetScheduleSnapshot? schedule, DateOnly from, DateOnly today, string endsRunning)
    {
        IReadOnlyList<NutritionTargetVersionDraft> versions = schedule?.Versions ?? [];
        string current = string.Empty;
        if (versions.Any(item => item.EffectiveFrom == from))
        {
            string day = from == today ? "von heute" : $"ab {McpWrites.Date(from)}";
            current = $" Das Ziel {day} wird ersetzt.";
        }
        else if (versions.Any(item => item.EffectiveFrom < from && (item.EffectiveUntil is null || item.EffectiveUntil >= from)))
        {
            current = $" {endsRunning}";
        }

        string planned = string.Join(", ", versions
            .Where(item => item.EffectiveFrom > from)
            .OrderBy(item => item.EffectiveFrom)
            .Select(item => $"„{item.Name}“ ab {McpWrites.Date(item.EffectiveFrom)}"));
        return planned.Length == 0 ? current : $"{current} Dabei entfallen die geplanten Ziele {planned}.";
    }

    /// <summary>
    /// Whether the version in effect on <paramref name="today"/> has the activity adjustment on; a calculated target
    /// keeps it, as in the app.
    /// </summary>
    public static bool ActivityAdjustmentOn(NutritionTargetScheduleSnapshot? schedule, DateOnly today) =>
        VersionOn(schedule, today)?.ActivityAdjustment ?? false;

    /// <summary>The version in effect on <paramref name="day"/>, if any.</summary>
    public static NutritionTargetVersionDraft? VersionOn(NutritionTargetScheduleSnapshot? schedule, DateOnly day) =>
        (schedule?.Versions ?? [])
            .Where(item => item.EffectiveFrom <= day && (item.EffectiveUntil is null || item.EffectiveUntil >= day))
            .OrderByDescending(item => item.EffectiveFrom)
            .FirstOrDefault();

    /// <summary>
    /// As in the app's target editor: a calculated target saved again with the same values stays calculated with its
    /// name, reason, body goal and derivation; only the activity adjustment takes the requested value. Null when
    /// <paramref name="running"/> is not calculated or a value differs; the request then becomes a manual target.
    /// </summary>
    public static NutritionTargetVersionDraft? KeptCalculated(
        NutritionTargetVersionDraft? running,
        NutritionTargetVersionDraft requested)
    {
        if (running is not { Origin: NutritionTargetOrigin.Calculated } || !SameValues(running, requested))
        {
            return null;
        }

        return running with
        {
            TargetVersionId = requested.TargetVersionId,
            EffectiveFrom = requested.EffectiveFrom,
            EffectiveUntil = null,
            ActivityAdjustment = requested.ActivityAdjustment,
        };
    }

    /// <summary>
    /// Whether keeping the calculated target changes nothing: <paramref name="kept"/> has the activity adjustment of
    /// <paramref name="running"/>, which runs open-ended, and no target starts later. As in the app's editor nothing is
    /// written then, so the calculated target keeps its start.
    /// </summary>
    public static bool Unchanged(
        NutritionTargetScheduleSnapshot? schedule,
        NutritionTargetVersionDraft? running,
        NutritionTargetVersionDraft? kept) =>
        kept is not null
        && running is { EffectiveUntil: null }
        && running.ActivityAdjustment == kept.ActivityAdjustment
        && !(schedule?.Versions ?? []).Any(item => item.EffectiveFrom > kept.EffectiveFrom);

    private static bool SameValues(NutritionTargetVersionDraft running, NutritionTargetVersionDraft requested) =>
        running.Kilocalories == requested.Kilocalories &&
        running.ProteinGrams == requested.ProteinGrams &&
        running.CarbohydrateGrams == requested.CarbohydrateGrams &&
        running.FatGrams == requested.FatGrams &&
        running.SaltGrams == requested.SaltGrams &&
        running.FiberGrams == requested.FiberGrams &&
        SameRestDay(running.RestDay, requested.RestDay);

    private static bool SameRestDay(NutritionRestDayTargetDraft? running, NutritionRestDayTargetDraft? requested) =>
        (running, requested) switch
        {
            (null, null) => true,
            ({ } a, { } b) => a.Kilocalories == b.Kilocalories && a.ProteinGrams == b.ProteinGrams &&
                a.CarbohydrateGrams == b.CarbohydrateGrams && a.FatGrams == b.FatGrams,
            _ => false,
        };

    /// <summary>The calculated version as the app saves it: grams, without own salt and fiber targets.</summary>
    public static NutritionTargetVersionDraft CalculatedVersion(CalculatedTargetPlan plan)
    {
        EnergyAdoption adoption = plan.Adoption;
        NutritionTargetVersionDraft version = NutritionTargetVersionDraft.CreateInGrams(
            new NutritionTargetPhase(Guid.NewGuid(), CalculatedName, Category(plan), plan.Today),
            Macros(adoption.Targets.TrainingDay),
            new NutritionTargetOptions(
                NutritionTargetOrigin.Calculated,
                adoption.Record.AlgorithmVersion,
                adoption.Reason,
                BodyGoalId: plan.Goal.GoalId,
                Derivation: adoption.ToJson()));
        return adoption.Targets.RestDay is { } rest
            ? version with { RestDay = NutritionRestDayTargetDraft.Create(NutritionTargetInputMode.Grams, Macros(rest)) }
            : version;
    }

    /// <summary>
    /// Binds the confirmation to the day, the stored schedule and the whole derivation, so values that changed since
    /// the preview need a new confirmation.
    /// </summary>
    public static string Operation(NutritionTargetScheduleSnapshot? schedule, CalculatedTargetPlan plan) =>
        string.Join('|', plan.Today.DayNumber, schedule?.Version, plan.Adoption.ToJson().GetRawText());

    public static string Question(NutritionTargetScheduleSnapshot? schedule, CalculatedTargetPlan plan) =>
        $"Neues Kalorienziel ab heute: {TargetText(plan)} ({GoalText(plan)})." +
        $"{ReplacedText(schedule, plan.Today, plan.Today, "Das aktuelle Ziel endet gestern.")} Übernehmen?";

    /// <summary>E.g. „Trainingstag 3.138 kcal, Ruhetag 2.730 kcal“; the quick mode has one target.</summary>
    public static string TargetText(CalculatedTargetPlan plan)
    {
        EnergyAdoptedTargets targets = plan.Adoption.Targets;
        string training = Kilocalories(targets.TrainingDay);
        return targets.RestDay is { } rest ? $"Trainingstag {training}, Ruhetag {Kilocalories(rest)}" : training;
    }

    private static string GoalText(CalculatedTargetPlan plan)
    {
        int percent = plan.Adoption.Record.FormulaResults.RatePercent;
        return plan.Adoption.Record.Inputs.Goal switch
        {
            EnergyGoal.Gain => $"Aufbau, +{percent} %",
            EnergyGoal.Lose => $"Diät, −{-percent} %",
            _ => "Halten, ±0 %",
        };
    }

    private static NutritionGoalCategory Category(CalculatedTargetPlan plan) => plan.Adoption.Record.Inputs.Goal switch
    {
        EnergyGoal.Gain => NutritionGoalCategory.Bulk,
        EnergyGoal.Lose => NutritionGoalCategory.Cut,
        _ => NutritionGoalCategory.Maintenance,
    };

    private static string Kilocalories(EnergyDayValues day) => $"{McpWrites.Number((decimal)day.Kilocalories)} kcal";

    private static NutritionMacroTargets Macros(EnergyDayValues day) => new(
        (decimal)day.Kilocalories, (decimal)day.ProteinG, (decimal)day.CarbsG, (decimal)day.FatG);
}
