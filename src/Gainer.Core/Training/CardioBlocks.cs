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
/// position is the order of the list. Cardio blocks are no plan entries and never become sets.
/// </summary>
public sealed record TrainingPlanCardioBlockValues(
    Guid CardioBlockId,
    string Placement,
    string Kind,
    string ActivityType,
    int TargetMinutes,
    string? Intensity);

/// <summary>
/// A cardio block copied into a workout. <paramref name="Completed"/> is the manual mark; a matching cardio session
/// on the workout's day also completes it (<see cref="CardioBlockCompletion"/>) without being stored.
/// </summary>
public sealed record WorkoutCardioBlockValues(
    Guid CardioBlockId,
    string Placement,
    string Kind,
    string ActivityType,
    int TargetMinutes,
    string? Intensity,
    bool Completed);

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
    }
}

/// <summary>
/// Decides whether a workout's cardio block is done. A cardio session of the same activity that starts on the local
/// day the workout started completes it, whether recorded in Gainer or imported from Apple Health; otherwise the
/// manual mark does. Shared with the app through <c>contracts/fixtures/cardio-block-completion.v1.json</c>.
/// </summary>
public static class CardioBlockCompletion
{
    public const string Manual = "manual";
    public const string CardioSession = "cardioSession";

    /// <summary>
    /// <see cref="CardioSession"/> when a matching session exists, else <see cref="Manual"/> when marked by hand,
    /// else null (open).
    /// </summary>
    public static string? DoneBy(
        WorkoutCardioBlockValues block,
        DateOnly workoutDay,
        IEnumerable<(string ActivityType, DateOnly Day)> sessions)
    {
        ArgumentNullException.ThrowIfNull(block);
        ArgumentNullException.ThrowIfNull(sessions);
        if (sessions.Any(session => session.Day == workoutDay &&
            string.Equals(session.ActivityType, block.ActivityType, StringComparison.Ordinal)))
        {
            return CardioSession;
        }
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
}
