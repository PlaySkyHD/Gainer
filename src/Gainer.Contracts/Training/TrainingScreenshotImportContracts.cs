namespace Gainer.Contracts.Training;

/// <summary>Draft read from screenshots; nothing is stored. Unknown values are <c>null</c>.</summary>
/// <param name="UnassignedImages">Numbers of the uploaded images, starting at 1, that belong to no plan.</param>
/// <param name="RemainingToday">Imports the user can still start today.</param>
public sealed record TrainingScreenshotImportResponse(
    IReadOnlyList<ImportedPlanResponse> Plans,
    IReadOnlyList<int> UnassignedImages,
    int RemainingToday);

public sealed record ImportedPlanResponse(
    string Name,
    DateOnly? LastWorkoutDate,
    IReadOnlyList<ImportedExerciseResponse> Exercises);

/// <param name="ExerciseId">Exercise of the base catalog, or <c>null</c> if none matches.</param>
/// <param name="SupersetGroup">Neighbouring exercises with the same number form a superset.</param>
public sealed record ImportedExerciseResponse(
    string NameInImage,
    Guid? ExerciseId,
    int? SupersetGroup,
    int? PlannedSets,
    IReadOnlyList<ImportedSetResponse> Sets);

/// <param name="Type"><c>normal</c>, <c>warmup</c> or <c>dropset</c>.</param>
/// <param name="WeightUnit"><c>kg</c> or <c>lb</c>, as shown in the image.</param>
public sealed record ImportedSetResponse(
    string Type,
    decimal? Weight,
    string? WeightUnit,
    int? Repetitions,
    int? DurationSeconds);
