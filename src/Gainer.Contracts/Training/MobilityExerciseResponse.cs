namespace Gainer.Contracts.Training;

public sealed record MobilityExerciseItemResponse(
    Guid Id,
    string Name,
    string? EnglishName,
    string Instructions,
    string Kind,
    IReadOnlyList<string> Regions,
    string Equipment,
    bool PerSide,
    int DefaultDurationSeconds,
    string CatalogVersion);

public sealed record MobilityExerciseCatalogResponse(IReadOnlyList<MobilityExerciseItemResponse> Items);
