using Gainer.Core.Nutrition;

namespace Gainer.Core.Training;

/// <summary>Reads training plans and their last workout from screenshots of another app. Nothing is stored.</summary>
public interface ITrainingScreenshotImporter
{
    Task<TrainingImportDraft> ImportAsync(
        IReadOnlyList<MealImageInput> images,
        CancellationToken cancellationToken = default);
}

/// <summary>
/// What the screenshots show. A missing or illegible value is <see langword="null"/>, never an estimate.
/// </summary>
/// <param name="UnassignedImages">Numbers of the images, starting at 1, that belong to no returned plan.</param>
/// <param name="RemainingToday">Imports the user can still start today.</param>
public sealed record TrainingImportDraft(
    IReadOnlyList<ImportedPlan> Plans,
    IReadOnlyList<int> UnassignedImages,
    int RemainingToday);

public sealed record ImportedPlan(
    string Name,
    DateOnly? LastWorkoutDate,
    IReadOnlyList<ImportedExercise> Exercises);

/// <param name="ExerciseId">The catalog exercise, or <see langword="null"/> if none matches.</param>
/// <param name="SupersetGroup">Neighbouring exercises with the same number form a superset.</param>
public sealed record ImportedExercise(
    string NameInImage,
    Guid? ExerciseId,
    int? SupersetGroup,
    int? PlannedSets,
    IReadOnlyList<ImportedSet> Sets);

/// <param name="Type">Set type as stored in workouts: <c>normal</c>, <c>warmup</c> or <c>dropset</c>.</param>
/// <param name="WeightUnit"><c>kg</c> or <c>lb</c>; the weight is not converted.</param>
public sealed record ImportedSet(
    string Type,
    decimal? Weight,
    string? WeightUnit,
    int? Repetitions,
    int? DurationSeconds);

public static class TrainingImportLimits
{
    public const int MaximumImages = 10;
    public const int MaximumPlans = 10;
}

public sealed class TrainingImportException(
    string code,
    string message,
    int statusCode = 400,
    Exception? innerException = null) : Exception(message, innerException)
{
    public string Code { get; } = code;
    public int StatusCode { get; } = statusCode;
}
