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
        IReadOnlyList<TrainingPlanCardioBlockValues> stored,
        IReadOnlyList<CardioTemplateSnapshot> templates)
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

            result.Add(WithTarget(Block(input, previous, at), input.Target, templates, at));
        }

        return result;
    }

    /// <summary>Blocks in German, e.g. „Crosstrainer 5 min vorher (Aufwärmen, Zone 2, locker)“.</summary>
    internal static string Summary(
        IReadOnlyList<TrainingPlanCardioBlockValues> blocks, IReadOnlyList<CardioTemplateSnapshot> templates) =>
        blocks.Count == 0
            ? "kein Cardio"
            : string.Join(", ", blocks.Select(block =>
            {
                string intensity = block.Intensity is null ? string.Empty : $", {block.Intensity}";
                return $"{CardioActivityTypes.Label(block.ActivityType)} {block.TargetMinutes} min " +
                    $"{CardioBlockPlacements.Label(block.Placement)} ({CardioBlockKinds.Label(block.Kind)}{Target(block.Target, templates)}{intensity})";
            }));

    /// <summary>
    /// Everything that is saved, with generated IDs as tokens. JSON keeps the free-text intensity apart from the other
    /// fields, so no text can make two different block lists look alike in a confirmation.
    /// </summary>
    internal static string Describe(IReadOnlyList<TrainingPlanCardioBlockValues> blocks, StableIds ids) =>
        JsonSerializer.Serialize(blocks.Select(block => new object?[]
        {
            ids.Of(block.CardioBlockId), block.Placement, block.Kind, block.ActivityType, block.TargetMinutes,
            block.Intensity?.Trim(), block.Target?.OrNull(),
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
            previous?.CardioBlockId ?? Guid.NewGuid(), placement, kind, activity, minutes, intensity, previous?.Target);
    }

    /// <summary>
    /// The block with the target of the call; without one it keeps its target. A template must be a built-in or own one
    /// and sets the target duration, as in the app.
    /// </summary>
    private static TrainingPlanCardioBlockValues WithTarget(
        TrainingPlanCardioBlockValues block,
        CardioBlockTargetInput? input,
        IReadOnlyList<CardioTemplateSnapshot> templates,
        string at)
    {
        if (input is not null) block = block with { Target = ParseTarget(input, at) };
        if (block.Target?.TemplateId is not { } templateId) return block;
        if (Template(templateId, templates) is not { } template)
        {
            // A kept block may name a template that is gone meanwhile; only a new choice must exist.
            if (input is null) return block;
            throw new McpException($"{at}.target: no cardio template with this ID; list_cardio_templates shows them.");
        }
        int minutes = (int)Math.Ceiling(template.Phases.Sum(phase => phase.DurationSeconds) / 60m);
        return block with
        {
            TargetMinutes = Math.Clamp(minutes, CardioBlockValidation.MinimumTargetMinutes, CardioBlockValidation.MaximumTargetMinutes),
        };
    }

    private static CardioBlockTarget ParseTarget(CardioBlockTargetInput input, string at)
    {
        var target = new CardioBlockTarget(input.Type?.Trim().ToLowerInvariant() ?? string.Empty)
        {
            Zone = input.Zone,
            LowBpm = input.LowBpm,
            HighBpm = input.HighBpm,
            TemplateId = input.TemplateId?.Trim().ToLowerInvariant(),
        };
        return target.IsValid()
            ? target
            : throw new McpException($"{at}.target must be none, zone with zone 1 to 5, bpm with 40 <= lowBpm < highBpm <= 230 or " +
                "template with templateId, without values of another type.");
    }

    private static (string Name, IReadOnlyList<CardioTemplatePhase> Phases)? Template(
        string templateId, IReadOnlyList<CardioTemplateSnapshot> templates)
    {
        foreach ((string id, string name, IReadOnlyList<CardioTemplatePhase> phases) in CardioTemplateBuiltIns.All)
        {
            if (string.Equals(id, templateId, StringComparison.OrdinalIgnoreCase)) return (name, phases);
        }
        CardioTemplateSnapshot? own = Guid.TryParse(templateId, out Guid ownId)
            ? templates.FirstOrDefault(template => template.TemplateId == ownId)
            : null;
        return own is null ? null : (own.Name, own.Phases);
    }

    /// <summary>The target for a summary with a leading comma, e.g. „, Zone 2“; empty without target.</summary>
    private static string Target(CardioBlockTarget? target, IReadOnlyList<CardioTemplateSnapshot> templates) => target?.Type switch
    {
        CardioBlockTargetTypes.Zone => $", Zone {target.Zone}",
        CardioBlockTargetTypes.Bpm => $", {target.LowBpm}–{target.HighBpm} bpm",
        CardioBlockTargetTypes.Template => $", Vorlage „{Template(target.TemplateId!, templates)?.Name ?? "gelöscht"}“",
        _ => string.Empty,
    };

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
