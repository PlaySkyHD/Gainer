using Gainer.Core.Training;

namespace Gainer.Core.Insights;

/// <summary>Figures of the app's statistics and muscle map, computed by the ports of the app's rules.</summary>
public interface ITrainingAnalysisQueries
{
    /// <summary>Trend tiles of a period ending <paramref name="today"/> (local day in <paramref name="timeZone"/>).</summary>
    Task<TrainingTrendsSnapshot> TrendsAsync(
        TrendPeriod period,
        bool includeWarmups,
        DateOnly today,
        TimeZoneInfo timeZone,
        CancellationToken cancellationToken = default);

    /// <summary>
    /// Training analysis (progress status, fatigue signals and recommendation per exercise) of a bounded period
    /// ending <paramref name="today"/> (local day in <paramref name="timeZone"/>). <paramref name="planId"/> chooses the
    /// plan whose repetition targets apply; null for an unknown or foreign plan.
    /// </summary>
    Task<TrainingAnalysisSnapshot?> AnalysisAsync(
        TrendPeriod period,
        DateOnly today,
        TimeZoneInfo timeZone,
        Guid? planId = null,
        CancellationToken cancellationToken = default);

    /// <summary>
    /// Context of one exercise (catalog or own, archived included) for the training analysis of a bounded period:
    /// active plans using it, the last <paramref name="sessions"/> sessions, its analysis and its share of the weekly
    /// sets of its muscles. The exercise is resolved by <see cref="ExerciseNameResolver"/> against the catalog read in
    /// the same transaction; without a match the context is null and the lookup names the candidates.
    /// </summary>
    Task<ExerciseContextLookup> ExerciseContextAsync(
        ExerciseSelector exercise,
        TrendPeriod period,
        int sessions,
        DateOnly today,
        TimeZoneInfo timeZone,
        CancellationToken cancellationToken = default);

    /// <summary>
    /// Up to <paramref name="limit"/> alternatives of an exercise ranked by muscle overlap. Null for an unknown or
    /// foreign exercise.
    /// </summary>
    Task<ExerciseAlternativesSnapshot?> ExerciseAlternativesAsync(
        Guid exerciseId,
        int limit,
        CancellationToken cancellationToken = default);

    /// <summary>Minutes trained per local day of the last twelve months, from strength workouts and cardio sessions.</summary>
    Task<TrainingHeatmapSnapshot> HeatmapAsync(
        DateOnly today,
        TimeZoneInfo timeZone,
        CancellationToken cancellationToken = default);

    /// <summary>
    /// Planned working sets per muscle: of one plan, or of all plans that are not archived without
    /// <paramref name="planId"/>. Null for an unknown or foreign plan.
    /// </summary>
    Task<MuscleVolumeSnapshot?> PlannedMuscleVolumeAsync(Guid? planId, CancellationToken cancellationToken = default);

    /// <summary>Recorded working sets per muscle of workouts started in [<paramref name="fromUtc"/>, <paramref name="toUtc"/>), per week.</summary>
    Task<MuscleVolumeSnapshot> TrainedMuscleVolumeAsync(
        DateTime fromUtc,
        DateTime toUtc,
        int weeks,
        CancellationToken cancellationToken = default);
}
