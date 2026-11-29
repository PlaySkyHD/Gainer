namespace Gainer.Core.Training;

/// <summary>
/// Catalog search. <see cref="OnlyWithoutMuscles"/> keeps only the user's own exercises without primary and
/// secondary muscles. <see cref="Region"/> keeps exercises with a primary muscle in that body region
/// (<see cref="MuscleRegions"/>), <see cref="WithoutPrimaryMuscles"/> those without any primary muscle, and
/// <see cref="Muscle"/> those with that muscle as primary or secondary muscle.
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
    MuscleRegion? Region = null,
    bool WithoutPrimaryMuscles = false,
    string? Muscle = null);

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
    IReadOnlyList<string> SecondaryMuscles);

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
}
