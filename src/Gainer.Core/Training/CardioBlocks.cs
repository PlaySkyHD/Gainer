using Gainer.Core.Security;

namespace Gainer.Core.Training;

/// <summary>Where a cardio block sits relative to the strength part; stored as the exact string values below.</summary>
public static class CardioBlockPlacements
{
    public const string Before = "before";
    public const string After = "after";

    public static IReadOnlyList<string> Known { get; } = [Before, After];

    public static bool IsKnown(string? value) => value is not null && Known.Contains(value, StringComparer.Ordinal);

    /// <summary>German label, e.g. "vorher".</summary>
    public static string Label(string placement) => placement == Before ? "vorher" : "danach";
}

/// <summary>Purpose of a cardio block; stored as the exact string values below.</summary>
public static class CardioBlockKinds
{
    public const string Warmup = "warmup";
    public const string Cooldown = "cooldown";
    public const string Standalone = "standalone";

    public static IReadOnlyList<string> Known { get; } = [Warmup, Cooldown, Standalone];

    public static bool IsKnown(string? value) => value is not null && Known.Contains(value, StringComparer.Ordinal);

    /// <summary>German label, e.g. "Aufwärmen".</summary>
    public static string Label(string kind) => kind switch
    {
        Warmup => "Aufwärmen",
        Cooldown => "Cool-down",
        _ => "Eigenständig",
    };
}

/// <summary>
/// One cardio block of a training plan, e.g. 5 minutes easy on the cross trainer before the strength part. The
/// position is the order of the list. Cardio blocks are no plan entries and never become sets. A save without
/// <paramref name="Target"/> (null, older apps) keeps the stored target.
/// </summary>
public sealed record TrainingPlanCardioBlockValues(
    Guid CardioBlockId,
    string Placement,
    string Kind,
    string ActivityType,
    int TargetMinutes,
    string? Intensity,
    CardioBlockTarget? Target = null);

/// <summary>
/// A cardio block copied into a workout. <paramref name="Completed"/> is the manual mark; a cardio session can also
/// complete it (<see cref="CardioBlockCompletion"/>) without being stored. <paramref name="PlanCardioBlockId"/> is the
/// plan block it was copied from. A save without <paramref name="Target"/> or <paramref name="PlanCardioBlockId"/>
/// (null, older apps) keeps the stored value.
/// </summary>
public sealed record WorkoutCardioBlockValues(
    Guid CardioBlockId,
    string Placement,
    string Kind,
    string ActivityType,
    int TargetMinutes,
    string? Intensity,
    bool Completed,
    CardioBlockTarget? Target = null,
    Guid? PlanCardioBlockId = null);

/// <summary>Bounds of cardio blocks, shared by plans and workouts.</summary>
public static class CardioBlockValidation
{
    public const int MaximumBlocks = 10;
    public const int MinimumTargetMinutes = 1;
    public const int MaximumTargetMinutes = 180;
    public const int MaximumIntensityLength = 200;

    /// <summary>Checks a block list under <paramref name="prefix"/>; null keeps the stored blocks and is not checked.</summary>
    public static void Validate<T>(
        IReadOnlyList<T>? blocks,
        Func<T, TrainingPlanCardioBlockValues> fields,
        string prefix,
        Dictionary<string, string> errors)
    {
        ArgumentNullException.ThrowIfNull(fields);
        ArgumentNullException.ThrowIfNull(errors);
        if (blocks is null) return;
        if (blocks.Count > MaximumBlocks)
        {
            errors[prefix] = $"At most {MaximumBlocks} cardio blocks are allowed.";
        }
        TrainingPlanCardioBlockValues[] values = blocks.Select(fields).ToArray();
        if (values.Any(item => item.CardioBlockId == Guid.Empty) ||
            values.Select(item => item.CardioBlockId).Distinct().Count() != values.Length)
        {
            errors[$"{prefix}.CardioBlockId"] = "Cardio block identifiers must be non-empty and unique.";
        }
        for (int index = 0; index < values.Length; index++)
        {
            ValidateBlock(values[index], $"{prefix}[{index}]", errors);
        }
    }

    /// <summary>Trims the intensity note; blank becomes null.</summary>
    public static string? NormalizeIntensity(string? intensity) =>
        string.IsNullOrWhiteSpace(intensity) ? null : intensity.Trim();

    private static void ValidateBlock(TrainingPlanCardioBlockValues block, string prefix, Dictionary<string, string> errors)
    {
        if (!CardioBlockPlacements.IsKnown(block.Placement))
        {
            errors[$"{prefix}.Placement"] = "Placement must be before or after.";
        }
        if (!CardioBlockKinds.IsKnown(block.Kind))
        {
            errors[$"{prefix}.Kind"] = "Kind must be warmup, cooldown or standalone.";
        }
        if (!CardioActivityTypes.IsKnown(block.ActivityType))
        {
            errors[$"{prefix}.ActivityType"] = "The cardio activity type is unknown.";
        }
        if (block.TargetMinutes is < MinimumTargetMinutes or > MaximumTargetMinutes)
        {
            errors[$"{prefix}.TargetMinutes"] = "Target duration must be between 1 and 180 minutes.";
        }
        if (block.Intensity?.Trim().Length > MaximumIntensityLength)
        {
            errors[$"{prefix}.Intensity"] = "The intensity note cannot exceed 200 characters.";
        }
        if (block.Target?.IsValid() == false)
        {
            errors[$"{prefix}.Target"] = "The target must be none, a zone 1 to 5, a range within 40 to 230 bpm or a template.";
        }
    }
}

/// <summary>A cardio session as the completion rule needs it; <paramref name="Day"/> is the local day of its start.</summary>
/// <param name="CardioBlockId">Block of a workout or plan the session was started from; null for any other session.</param>
public sealed record CardioBlockSession(
    Guid SessionId,
    string ActivityType,
    DateTime StartedAtUtc,
    DateOnly Day,
    Guid? CardioBlockId = null);

/// <summary>
/// Decides which cardio blocks of a workout are done. Each session completes at most one block: a session started from
/// a block exactly this one (or its copy when started from the plan on the workout's day), any other session of the
/// same activity on the local day the workout started the first free block. Shared with the app through
/// <c>contracts/fixtures/cardio-block-completion.v1.json</c>.
/// </summary>
public static class CardioBlockCompletion
{
    public const string Manual = "manual";
    public const string CardioSession = "cardioSession";

    /// <summary>
    /// The completing session by block ID, sessions in the order of start and ID. Unlinked sessions take blocks in list
    /// order, first those without a manual mark.
    /// </summary>
    public static IReadOnlyDictionary<Guid, Guid> SessionsByBlock(
        IReadOnlyList<WorkoutCardioBlockValues> blocks,
        DateOnly workoutDay,
        IEnumerable<CardioBlockSession> sessions)
    {
        ArgumentNullException.ThrowIfNull(blocks);
        ArgumentNullException.ThrowIfNull(sessions);
        var assigned = new Dictionary<Guid, Guid>();
        CardioBlockSession[] ordered = [.. sessions
            .OrderBy(session => session.StartedAtUtc)
            .ThenBy(session => session.SessionId.ToString(), StringComparer.Ordinal)];
        foreach (CardioBlockSession session in ordered)
        {
            if (session.CardioBlockId is not { } blockId) continue;
            WorkoutCardioBlockValues? linked = blocks.FirstOrDefault(block => block.CardioBlockId == blockId)
                ?? (session.Day == workoutDay ? blocks.FirstOrDefault(block => block.PlanCardioBlockId == blockId) : null);
            if (linked is not null) assigned.TryAdd(linked.CardioBlockId, session.SessionId);
        }

        foreach (CardioBlockSession session in ordered)
        {
            if (session.CardioBlockId is not null || session.Day != workoutDay) continue;
            WorkoutCardioBlockValues? free = blocks
                .Where(block => !assigned.ContainsKey(block.CardioBlockId) &&
                    string.Equals(block.ActivityType, session.ActivityType, StringComparison.Ordinal))
                .OrderBy(block => block.Completed)
                .FirstOrDefault();
            if (free is not null) assigned.Add(free.CardioBlockId, session.SessionId);
        }
        return assigned;
    }

    /// <summary>
    /// <see cref="CardioSession"/> when a session completes the block, else <see cref="Manual"/> when marked by hand, else
    /// null (open).
    /// </summary>
    public static string? DoneBy(WorkoutCardioBlockValues block, IReadOnlyDictionary<Guid, Guid> sessionsByBlock)
    {
        ArgumentNullException.ThrowIfNull(block);
        ArgumentNullException.ThrowIfNull(sessionsByBlock);
        if (sessionsByBlock.ContainsKey(block.CardioBlockId)) return CardioSession;
        return block.Completed ? Manual : null;
    }
}

/// <summary>One cardio block of a training plan; see <see cref="TrainingPlanCardioBlockValues"/>.</summary>
public sealed class TrainingPlanCardioBlock : UserOwnedEntity
{
    public Guid Id { get; init; }
    public Guid PlanId { get; init; }
    public int Position { get; set; }
    public string Placement { get; set; } = CardioBlockPlacements.Before;
    public string Kind { get; set; } = CardioBlockKinds.Warmup;
    public string ActivityType { get; set; } = CardioActivityTypes.Elliptical;
    public int TargetMinutes { get; set; }
    public string? Intensity { get; set; }

    /// <summary>Stored as jsonb; null without target.</summary>
    public CardioBlockTarget? Target { get; set; }
}

/// <summary>
/// One cardio block of a workout, copied from its plan. It is no <see cref="WorkoutSet"/>, so volume, statistics,
/// records, previous values and alternatives never see it.
/// </summary>
public sealed class WorkoutCardioBlock : UserOwnedEntity
{
    public Guid Id { get; init; }
    public Guid WorkoutId { get; init; }
    public int Position { get; set; }
    public string Placement { get; set; } = CardioBlockPlacements.Before;
    public string Kind { get; set; } = CardioBlockKinds.Warmup;
    public string ActivityType { get; set; } = CardioActivityTypes.Elliptical;
    public int TargetMinutes { get; set; }
    public string? Intensity { get; set; }

    /// <summary>Marked done by hand.</summary>
    public bool Completed { get; set; }

    /// <summary>Stored as jsonb; null without target.</summary>
    public CardioBlockTarget? Target { get; set; }

    /// <summary>Plan block this one was copied from; a weak reference, the plan may have changed since.</summary>
    public Guid? PlanCardioBlockId { get; set; }
}
