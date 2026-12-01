namespace Gainer.Core.Training;

/// <summary>Filter of the mobility catalog; all parts are optional and combine with AND.</summary>
public sealed record MobilityCatalogFilter(
    string? Search = null,
    MobilityExerciseKind? Kind = null,
    string? Region = null);

public sealed record MobilityCatalogItem(
    Guid Id,
    string Name,
    string? EnglishName,
    string Instructions,
    MobilityExerciseKind Kind,
    IReadOnlyList<string> Regions,
    string Equipment,
    bool PerSide,
    int DefaultDurationSeconds,
    string CatalogVersion);

public interface IMobilityCatalogQueries
{
    /// <summary>All matching entries ordered by name; the catalog is small and has no paging.</summary>
    Task<IReadOnlyList<MobilityCatalogItem>> ListAsync(
        MobilityCatalogFilter filter,
        CancellationToken cancellationToken = default);
}
