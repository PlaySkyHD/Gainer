using Gainer.Core.Sync;

namespace Gainer.Core.Training;

/// <summary>Requested muscles of one own exercise, found by its name.</summary>
public sealed record ExerciseMuscleChange(
    string? Name,
    IReadOnlyList<string>? Primary,
    IReadOnlyList<string>? Secondary);

/// <summary>Primary and secondary muscle keys of an exercise.</summary>
public sealed record MuscleAssignment(IReadOnlyList<string> Primary, IReadOnlyList<string> Secondary)
{
    public bool SameAs(MuscleAssignment other)
    {
        ArgumentNullException.ThrowIfNull(other);
        return Primary.SequenceEqual(other.Primary, StringComparer.Ordinal)
            && Secondary.SequenceEqual(other.Secondary, StringComparer.Ordinal);
    }
}

/// <summary>An own, non-archived exercise that a correction can match.</summary>
public sealed record ExerciseMuscleCandidate(Guid ExerciseId, string Name, long Version, MuscleAssignment Muscles);

public enum ExerciseMuscleCorrectionStatus
{
    /// <summary>Exactly one exercise matched and its muscles differ.</summary>
    Matched,

    /// <summary>Exactly one exercise matched and already has these muscles.</summary>
    Unchanged,

    /// <summary>No own, non-archived exercise has this name.</summary>
    Unmatched,

    /// <summary>Several own, non-archived exercises share this name.</summary>
    Ambiguous,

    /// <summary>The request itself is invalid.</summary>
    Invalid,

    /// <summary>The regular update rejected the matched exercise, for example because a stored value fails validation.</summary>
    Rejected,
}

/// <summary>Outcome of one requested correction; old and new muscles are set once an exercise matched.</summary>
public sealed record ExerciseMuscleCorrectionItem(
    string Name,
    ExerciseMuscleCorrectionStatus Status,
    ExerciseMuscleCandidate? Exercise = null,
    MuscleAssignment? Requested = null,
    string? Error = null);

public sealed record ExerciseMuscleCorrectionPlan(IReadOnlyList<ExerciseMuscleCorrectionItem> Items)
{
    /// <summary>Invalid, ambiguous or rejected requests; such a plan is never applied.</summary>
    public bool HasErrors => Items.Any(item => item.Status is ExerciseMuscleCorrectionStatus.Invalid
        or ExerciseMuscleCorrectionStatus.Ambiguous or ExerciseMuscleCorrectionStatus.Rejected);

    public bool HasUnmatched => Items.Any(item => item.Status == ExerciseMuscleCorrectionStatus.Unmatched);

    /// <summary>All requests are valid and found an exercise: the plan can be applied as a whole.</summary>
    public bool CanApply => !HasErrors && !HasUnmatched;

    public IEnumerable<ExerciseMuscleCorrectionItem> Pending =>
        Items.Where(item => item.Status == ExerciseMuscleCorrectionStatus.Matched);
}

/// <summary>Result of a correction run; <paramref name="Revision"/> is the change-feed revision of an applied run.</summary>
public sealed record ExerciseMuscleCorrectionResult(ExerciseMuscleCorrectionPlan Plan, bool Applied, long? Revision);

/// <summary>The correction cannot run for this account, for example because no device ever registered.</summary>
public sealed class ExerciseMuscleCorrectionStateException(string message) : InvalidOperationException(message);

/// <summary>
/// Corrects the muscles of the current user's own exercises through the regular update path, so the change reaches
/// the change feed of every device. Without <c>apply</c> the run takes the same path and rolls back.
/// </summary>
public interface IExerciseMuscleCorrector
{
    Task<ExerciseMuscleCorrectionResult> CorrectAsync(
        IReadOnlyList<ExerciseMuscleChange> changes,
        bool apply,
        CancellationToken cancellationToken = default);
}

/// <summary>Matches requested corrections to own exercises by trimmed, case-insensitive name and validates the keys.</summary>
public static class ExerciseMuscleCorrectionPlanner
{
    /// <summary>One run is one change batch.</summary>
    public const int MaximumChanges = SyncChangeBatchLimits.MaximumChanges;

    public static ExerciseMuscleCorrectionPlan Plan(
        IReadOnlyList<ExerciseMuscleChange> changes,
        IReadOnlyList<ExerciseMuscleCandidate> candidates)
    {
        ArgumentNullException.ThrowIfNull(changes);
        ArgumentNullException.ThrowIfNull(candidates);
        if (changes.Count is < 1 or > MaximumChanges)
        {
            throw new ArgumentOutOfRangeException(
                nameof(changes),
                $"A correction needs between 1 and {MaximumChanges} changes.");
        }

        var requestedNames = changes
            .Select(change => Normalize(change?.Name))
            .Where(name => name.Length > 0)
            .GroupBy(name => name, StringComparer.OrdinalIgnoreCase)
            .Where(group => group.Count() > 1)
            .Select(group => group.Key)
            .ToHashSet(StringComparer.OrdinalIgnoreCase);
        return new ExerciseMuscleCorrectionPlan(changes
            .Select(change => PlanOne(change, candidates, requestedNames))
            .ToList());
    }

    private static ExerciseMuscleCorrectionItem PlanOne(
        ExerciseMuscleChange? change,
        IReadOnlyList<ExerciseMuscleCandidate> candidates,
        HashSet<string> repeatedNames)
    {
        string name = Normalize(change?.Name);
        string? error = Validate(change, name, repeatedNames);
        if (error is not null)
        {
            return new ExerciseMuscleCorrectionItem(name, ExerciseMuscleCorrectionStatus.Invalid, Error: error);
        }

        var requested = new MuscleAssignment([.. change!.Primary!], [.. change.Secondary!]);
        ExerciseMuscleCandidate[] matches = candidates
            .Where(candidate => string.Equals(Normalize(candidate.Name), name, StringComparison.OrdinalIgnoreCase))
            .ToArray();
        return matches switch
        {
            [] => new ExerciseMuscleCorrectionItem(name, ExerciseMuscleCorrectionStatus.Unmatched, Requested: requested),
            // A match reports the stored name, so the output shows which exercise the request hit.
            [ExerciseMuscleCandidate match] => new ExerciseMuscleCorrectionItem(
                Normalize(match.Name),
                match.Muscles.SameAs(requested)
                    ? ExerciseMuscleCorrectionStatus.Unchanged
                    : ExerciseMuscleCorrectionStatus.Matched,
                match,
                requested),
            _ => new ExerciseMuscleCorrectionItem(
                name,
                ExerciseMuscleCorrectionStatus.Ambiguous,
                Requested: requested,
                Error: $"{matches.Length} own exercises share this name."),
        };
    }

    private static string? Validate(ExerciseMuscleChange? change, string name, HashSet<string> repeatedNames)
    {
        if (name.Length == 0)
        {
            return "A name is required.";
        }
        if (repeatedNames.Contains(name))
        {
            return "The name is listed more than once.";
        }
        if (change!.Primary is null || change.Secondary is null)
        {
            return "Primary and secondary muscles are required; use an empty list for none.";
        }
        return MuscleKeys.Validate(change.Primary, change.Secondary);
    }

    private static string Normalize(string? name) => name?.Trim() ?? string.Empty;
}
