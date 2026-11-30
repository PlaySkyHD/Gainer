using Gainer.Core.Insights;

namespace Gainer.Core.Training;

/// <summary>
/// Catalog search. <see cref="OnlyWithoutMuscles"/> keeps only the user's own exercises without primary and
/// secondary muscles. <see cref="Region"/> keeps exercises of one body region or without any primary muscle
/// (<see cref="ExerciseRegionFilter"/>), and <see cref="Muscle"/> those with that muscle as primary or secondary
/// muscle.
/// </summary>
public sealed record ExerciseCatalogFilter(
    string? Search = null,
    string? TargetMuscle = null,
    string? MuscleGroup = null,
    string? Equipment = null,
    int Offset = 0,
    int Limit = 50,
    bool IncludeArchived = false,
    bool OnlyWithoutMuscles = false,
    ExerciseRegionFilter? Region = null,
    string? Muscle = null);

/// <summary>
/// Region selector of the catalog search: exercises with a primary muscle in one body region
/// (<see cref="InRegion"/>), or exercises without any primary muscle (<see cref="WithoutPrimaryMuscles"/>).
/// </summary>
public abstract record ExerciseRegionFilter
{
    /// <summary>Key that selects exercises without primary muscles instead of a region.</summary>
    public const string WithoutPrimaryMusclesKey = "none";

    private ExerciseRegionFilter()
    {
    }

    /// <summary>Exercises with a primary muscle in <paramref name="Region"/>.</summary>
    public sealed record InRegion(MuscleRegion Region) : ExerciseRegionFilter;

    /// <summary>Exercises without any primary muscle.</summary>
    public sealed record WithoutPrimaryMuscles : ExerciseRegionFilter
    {
        public static WithoutPrimaryMuscles Instance { get; } = new();
    }

    /// <summary>
    /// The selector for a region key or <see cref="WithoutPrimaryMusclesKey"/>, ignoring case and surrounding
    /// whitespace; null when the key is unknown.
    /// </summary>
    public static ExerciseRegionFilter? Parse(string key)
    {
        ArgumentNullException.ThrowIfNull(key);
        string trimmed = key.Trim();
        if (string.Equals(trimmed, WithoutPrimaryMusclesKey, StringComparison.OrdinalIgnoreCase))
        {
            return WithoutPrimaryMuscles.Instance;
        }
        return MuscleRegions.FindIgnoringCase(trimmed) is { } region ? new InRegion(region) : null;
    }
}

public sealed record ExerciseCatalogItem(
    Guid Id,
    string Name,
    string? Description,
    string? TargetMuscle,
    string? MuscleGroup,
    string? Equipment,
    bool IsCustom,
    string? CatalogVersion,
    long Version,
    ExerciseType ExerciseType,
    string? Notes,
    decimal? BodyweightFactor,
    decimal? WeightFactor,
    IReadOnlyList<string> PrimaryMuscles,
    IReadOnlyList<string> SecondaryMuscles,
    string? EnglishName = null);

public sealed record ExerciseCatalogPage(
    IReadOnlyList<ExerciseCatalogItem> Items,
    int Offset,
    int Limit,
    int Total);

public interface IExerciseCatalogQueries
{
    Task<ExerciseCatalogPage> SearchAsync(
        ExerciseCatalogFilter filter,
        CancellationToken cancellationToken = default);

    /// <summary>
    /// Resolves each selector by ID or name against the user's catalog (base and own exercises, archived included) with
    /// <see cref="ExerciseNameResolver"/>; one lookup per selector, in order.
    /// </summary>
    Task<IReadOnlyList<ExerciseLookup>> LookupAsync(
        IReadOnlyList<ExerciseSelector> selectors,
        CancellationToken cancellationToken = default);
}
