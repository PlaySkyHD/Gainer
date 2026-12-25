using System.Text.Json;
using Gainer.Core.Insights;
using Gainer.Core.Training;
using ModelContextProtocol;

namespace Gainer.Api.Mcp;

/// <summary>
/// The cardio blocks of a workout in log_workout and update_workout. They come from the plan; the tools only tick them
/// off by hand or take the tick back, as the app does.
/// </summary>
internal static class WorkoutCardioBlocks
{
    private const string CompletedField = "completedCardioBlockIds";

    /// <summary>
    /// The plan's blocks as a workout started from the plan takes them, with new IDs; the plan blocks named in
    /// <paramref name="completed"/> are ticked off. Without a plan there are no blocks and nothing to tick off.
    /// </summary>
    internal static IReadOnlyList<WorkoutCardioBlockValues> FromPlan(TrainingPlanSnapshot? plan, IReadOnlyList<Guid>? completed)
    {
        if (plan is null)
        {
            return completed is null
                ? []
                : throw new McpException(
                    $"{CompletedField} needs a plan (planId or planName); get_training_plan shows its cardio block IDs.");
        }

        HashSet<Guid> ticked = [.. completed ?? []];
        List<Guid> unknown = [.. ticked.Except(plan.CardioBlocks.Select(block => block.CardioBlockId))];
        if (unknown.Count > 0)
        {
            throw new McpException(
                $"{CompletedField}: The plan has no cardio block with ID {unknown[0]:D}; get_training_plan shows them.");
        }

        return [.. plan.CardioBlocks.Select(block => new WorkoutCardioBlockValues(
            Guid.NewGuid(), block.Placement, block.Kind, block.ActivityType, block.TargetMinutes, block.Intensity,
            ticked.Contains(block.CardioBlockId), block.Target, block.CardioBlockId))];
    }

    /// <summary>
    /// The stored blocks with the manual ticks of the call; blocks not named stay. A block done by a cardio session
    /// stays done as in the app: taking its tick back is a tool error, ticking it off changes nothing.
    /// </summary>
    internal static IReadOnlyList<WorkoutCardioBlockValues> Tick(
        IReadOnlyList<CardioBlockCheckInput> inputs,
        WorkoutSnapshot workout,
        IReadOnlyList<CardioBlockSession> cardioSessions)
    {
        IReadOnlyDictionary<Guid, Guid> completed = Completed(workout, cardioSessions);
        Dictionary<Guid, WorkoutCardioBlockValues> stored = workout.CardioBlocks.ToDictionary(block => block.CardioBlockId);
        var ticks = new Dictionary<Guid, bool>();
        for (int index = 0; index < inputs.Count; index++)
        {
            string at = $"cardioBlocks[{index}]";
            CardioBlockCheckInput input = inputs[index] ?? throw new McpException($"{at} is missing.");
            if (!stored.TryGetValue(input.CardioBlockId, out WorkoutCardioBlockValues? block) || ticks.ContainsKey(input.CardioBlockId))
            {
                throw new McpException(
                    $"{at}: The workout has no cardio block with this ID, or it appears twice; get_workout shows them.");
            }

            bool bySession = completed.TryGetValue(block.CardioBlockId, out Guid sessionId);
            if (bySession && !input.Completed)
            {
                DateOnly day = cardioSessions.First(session => session.SessionId == sessionId).Day;
                throw new McpException($"{Label(block)} ist erledigt durch die Cardio-Einheit vom {McpWrites.Date(day)}; " +
                    "der Haken lässt sich wie in der App nicht zurücknehmen. Nichts geändert.");
            }

            ticks[block.CardioBlockId] = bySession ? block.Completed : input.Completed;
        }

        return [.. workout.CardioBlocks.Select(block =>
            ticks.TryGetValue(block.CardioBlockId, out bool ticked) ? block with { Completed = ticked } : block)];
    }

    /// <summary>The cardio session that completes each done block, by block ID.</summary>
    internal static IReadOnlyDictionary<Guid, Guid> Completed(
        WorkoutSnapshot workout, IReadOnlyList<CardioBlockSession> cardioSessions) =>
        CardioBlockCompletion.SessionsByBlock(
            workout.CardioBlocks, LocalDays.DateOf(workout.StartedAtUtc, McpDates.TimeZone), cardioSessions);

    /// <summary>The manual ticks by block, for the binding of a confirmation and the unchanged check.</summary>
    internal static string Describe(IReadOnlyList<WorkoutCardioBlockValues> blocks) =>
        JsonSerializer.Serialize(blocks.Select(block => new object[] { block.CardioBlockId, block.Completed }));

    /// <summary>Blocks in German for a result, e.g. „; Cardio: Crosstrainer 5 min vorher (Aufwärmen, erledigt)“; empty without blocks.</summary>
    internal static string Summary(WorkoutSnapshot workout, IReadOnlyList<CardioBlockSession> cardioSessions)
    {
        if (workout.CardioBlocks.Count == 0) return string.Empty;
        IReadOnlyDictionary<Guid, Guid> completed = Completed(workout, cardioSessions);
        return "; Cardio: " + string.Join(", ", workout.CardioBlocks.Select(block =>
            Label(block, CardioBlockCompletion.DoneBy(block, completed) is not null)));
    }

    /// <summary>Changed ticks in German, e.g. „Cardio Rudergerät 10 min danach (Cool-down) abhaken“.</summary>
    internal static IEnumerable<string> Changes(
        IReadOnlyList<WorkoutCardioBlockValues> stored,
        IReadOnlyList<WorkoutCardioBlockValues> after)
    {
        Dictionary<Guid, bool> before = stored.ToDictionary(block => block.CardioBlockId, block => block.Completed);
        return after
            .Where(block => before.TryGetValue(block.CardioBlockId, out bool completed) && completed != block.Completed)
            .Select(block => $"Cardio {Label(block)} {(block.Completed ? "abhaken" : "Haken zurücknehmen")}");
    }

    /// <summary>
    /// A block as the plan summary and the app's row name it, e.g. „Crosstrainer 5 min vorher (Aufwärmen, locker)“,
    /// so blocks that differ only in kind or intensity stay apart.
    /// </summary>
    private static string Label(WorkoutCardioBlockValues block, bool done = false)
    {
        string intensity = block.Intensity is null ? string.Empty : $", {block.Intensity}";
        return $"{CardioActivityTypes.Label(block.ActivityType)} {block.TargetMinutes} min " +
            $"{CardioBlockPlacements.Label(block.Placement)} ({CardioBlockKinds.Label(block.Kind)}{intensity}{(done ? ", erledigt" : string.Empty)})";
    }
}
