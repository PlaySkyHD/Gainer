using System.Text.Json;
using Gainer.Core.Training;
using ModelContextProtocol;

namespace Gainer.Api.Mcp;

/// <summary>Turns the cardio block arguments of save_training_plan into plan values and describes them.</summary>
internal static class PlanCardioBlocks
{
    /// <summary>
    /// The blocks after the call in the given order: a kept block (by ID) keeps every omitted field, a new block needs
    /// an activity and a target duration.
    /// </summary>
    internal static IReadOnlyList<TrainingPlanCardioBlockValues> Resolve(
        IReadOnlyList<PlanCardioBlockInput> inputs,
        IReadOnlyList<TrainingPlanCardioBlockValues> stored)
    {
        if (inputs.Count > CardioBlockValidation.MaximumBlocks)
        {
            throw new McpException($"A plan has at most {CardioBlockValidation.MaximumBlocks} cardio blocks.");
        }

        Dictionary<Guid, TrainingPlanCardioBlockValues> kept = stored.ToDictionary(block => block.CardioBlockId);
        var seen = new HashSet<Guid>();
        var result = new List<TrainingPlanCardioBlockValues>(inputs.Count);
        for (int index = 0; index < inputs.Count; index++)
        {
            string at = $"cardioBlocks[{index}]";
            PlanCardioBlockInput input = inputs[index] ?? throw new McpException($"{at} is missing.");
            TrainingPlanCardioBlockValues? previous = null;
            if (input.CardioBlockId is { } id && (!kept.TryGetValue(id, out previous) || !seen.Add(id)))
            {
                throw new McpException(
                    $"{at}: The plan has no cardio block with this ID, or it appears twice; get_training_plan shows them.");
            }

            result.Add(Block(input, previous, at));
        }

        return result;
    }

    /// <summary>Blocks in German, e.g. „Crosstrainer 5 min vorher (Aufwärmen, locker)“.</summary>
    internal static string Summary(IReadOnlyList<TrainingPlanCardioBlockValues> blocks) =>
        blocks.Count == 0
            ? "kein Cardio"
            : string.Join(", ", blocks.Select(block =>
            {
                string intensity = block.Intensity is null ? string.Empty : $", {block.Intensity}";
                return $"{CardioActivityTypes.Label(block.ActivityType)} {block.TargetMinutes} min " +
                    $"{CardioBlockPlacements.Label(block.Placement)} ({CardioBlockKinds.Label(block.Kind)}{intensity})";
            }));

    /// <summary>
    /// Everything that is saved, with generated IDs as tokens. JSON keeps the free-text intensity apart from the other
    /// fields, so no text can make two different block lists look alike in a confirmation.
    /// </summary>
    internal static string Describe(IReadOnlyList<TrainingPlanCardioBlockValues> blocks, StableIds ids) =>
        JsonSerializer.Serialize(blocks.Select(block => new object?[]
        {
            ids.Of(block.CardioBlockId), block.Placement, block.Kind, block.ActivityType, block.TargetMinutes,
            block.Intensity?.Trim(),
        }));

    private static TrainingPlanCardioBlockValues Block(PlanCardioBlockInput input, TrainingPlanCardioBlockValues? previous, string at)
    {
        string? placement = input.Placement is null ? previous?.Placement : Parse(input.Placement, CardioBlockPlacements.Known, $"{at}.placement must be before or after.");
        string? kind = input.Kind is null ? previous?.Kind : Parse(input.Kind, CardioBlockKinds.Known, $"{at}.kind must be warmup, cooldown or standalone.");
        placement ??= kind == CardioBlockKinds.Cooldown ? CardioBlockPlacements.After : CardioBlockPlacements.Before;
        kind ??= placement == CardioBlockPlacements.After ? CardioBlockKinds.Cooldown : CardioBlockKinds.Warmup;

        string activity = input.Activity is null
            ? previous?.ActivityType ?? throw new McpException($"{at}: a new cardio block needs an activity.")
            : Activity(input.Activity, at);
        int minutes = input.TargetMinutes ?? previous?.TargetMinutes
            ?? throw new McpException($"{at}: a new cardio block needs targetMinutes.");
        if (minutes is < CardioBlockValidation.MinimumTargetMinutes or > CardioBlockValidation.MaximumTargetMinutes)
        {
            throw new McpException($"{at}.targetMinutes must be between 1 and 180.");
        }

        string? intensity = TrainingWrites.Text(input.Intensity, previous?.Intensity);
        if (intensity?.Length > CardioBlockValidation.MaximumIntensityLength)
        {
            throw new McpException($"{at}.intensity has at most 200 characters.");
        }

        return new TrainingPlanCardioBlockValues(
            previous?.CardioBlockId ?? Guid.NewGuid(), placement, kind, activity, minutes, intensity);
    }

    private static string Parse(string argument, IReadOnlyList<string> known, string error) =>
        known.FirstOrDefault(value => string.Equals(value, argument.Trim(), StringComparison.OrdinalIgnoreCase))
        ?? throw new McpException(error);

    /// <summary>Wire name or German name of a known activity, in any case.</summary>
    private static string Activity(string argument, string at)
    {
        string value = argument.Trim();
        return CardioActivityTypes.Known.FirstOrDefault(type =>
                string.Equals(type, value, StringComparison.OrdinalIgnoreCase) ||
                string.Equals(CardioActivityTypes.Label(type), value, StringComparison.OrdinalIgnoreCase))
            ?? throw new McpException($"{at}.activity is unknown; use one of {string.Join(", ", CardioActivityTypes.Known)}.");
    }
}
