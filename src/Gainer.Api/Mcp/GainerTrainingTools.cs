using System.ComponentModel;
using Gainer.Core.Insights;
using Gainer.Core.Training;
using ModelContextProtocol;
using ModelContextProtocol.Server;

namespace Gainer.Api.Mcp;

/// <summary>Training plans and the summary of one completed workout.</summary>
[McpServerToolType]
public sealed class GainerTrainingTools(
    ITrainingPlanQueries plans,
    IWorkoutSummaryQueries summaries,
    IWorkoutHistoryQueries workoutHistory)
{
    [McpServerTool(Name = "list_training_plans", Title = "Trainingspläne", ReadOnly = true, Idempotent = true,
        OpenWorld = false, UseStructuredContent = true)]
    [Description("The user's training plans in their order: name, notes, archived flag and the entries in order " +
        "(exercise ID and name, warm-up sets, working sets, superset ID shared by entries trained together, notes, " +
        "and the entry ID that save_training_plan keeps) and the cardio blocks in order, separate from the entries " +
        "(placement before or after the strength part, kind warmup, cooldown or standalone, activity type with its " +
        "German name, target minutes, optional intensity note, optional target, and the cardio block ID that save_training_plan " +
        "keeps). A target is a heart rate zone 1 to 5, a bpm range or an interval template by templateId from " +
        "list_cardio_templates; null without one. " +
        "Cardio blocks are no sets and never count in sets, volume or records.")]
    public async Task<TrainingPlansResult> ListTrainingPlans(
        [Description("Include archived plans.")] bool includeArchived = false,
        CancellationToken cancellationToken = default) =>
        new((await plans.ListAsync(includeArchived, cancellationToken)).Select(Plan).ToList());

    [McpServerTool(Name = "get_training_plan", Title = "Trainingsplan", ReadOnly = true, Idempotent = true,
        OpenWorld = false, UseStructuredContent = true)]
    [Description("One training plan, archived or not, with the same fields as list_training_plans.")]
    public async Task<TrainingPlanResult> GetTrainingPlan(
        [Description("ID of the plan from list_training_plans or list_workouts.")] Guid planId,
        CancellationToken cancellationToken = default) =>
        Plan(await plans.GetAsync(planId, cancellationToken)
            ?? throw new McpException("The training plan was not found."));

    [McpServerTool(Name = "get_workout_summary", Title = "Trainingszusammenfassung", ReadOnly = true,
        Idempotent = true, OpenWorld = false, UseStructuredContent = true)]
    [Description("Summary of one completed workout as on the app's summary screen: duration, counted sets " +
        "(warm-ups and sets without repetitions, or without weight for weighted exercises, do not count; exercises " +
        "measured in time count with a duration, carries with weight and distance or duration), total " +
        "repetitions, volume in kg × repetitions, best set per exercise (highest estimated one-rep max, Epley) " +
        "with previousBest from the last earlier workout that has a counted set of the exercise (missing the first " +
        "time), weightChangeKg, repetitionsChange (now minus before) and trend Up, Down or Same by one-rep max, then " +
        "weight, then repetitions (changes and trend missing when the body weight is known in only one of the two), " +
        "personal records first set in this workout, and the counters the app shows: all completed workouts and those " +
        "in this workout's Monday-to-Sunday week (local days, Europe/Berlin). Weights are effective weights in kg " +
        "including the body weight share. " +
        "Record values: MaxWeight and EstimatedOneRepMax in kg, Volume in kg × repetitions, MaxRepetitions as count, " +
        "MaxLoad in kg, MaxDuration in seconds, MaxDistance in metres. bestTimedSets holds the best set of exercises measured in " +
        "time or carries (heaviest, then farthest, then longest), which have no repetitions, volume or one-rep max: " +
        "loadKg without body weight, durationSeconds, distanceMeters, previousBest of the last workout measured the " +
        "same way, the changes and trend (missing when only one of the two has a distance). " +
        "Heart rate (only with a series recorded by the phone, else null and an empty list): averageHeartRateBpm, " +
        "maxHeartRateBpm, heartRateRecovery60AverageBpm and per exercise the means of the set values start, peak, rise " +
        "and recovery 60 s after the set, each over the sets that have it; get_workout explains the windows and lists " +
        "them per set. " + GainerMcpTools.WorkoutEnergyDescription)]
    public async Task<WorkoutSummaryToolResult> GetWorkoutSummary(
        [Description("ID of the workout from list_workouts.")] Guid workoutId,
        CancellationToken cancellationToken = default)
    {
        WorkoutSummarySnapshot data = await summaries.WorkoutSummaryAsync(workoutId, McpDates.TimeZone, cancellationToken)
            ?? throw new McpException("The completed workout was not found.");
        TrainingSummary summary = data.Summary;
        WorkoutSnapshot? workout = await workoutHistory.GetAsync(workoutId, cancellationToken);
        WorkoutHeartRateAnalysis? heartRate = workout is null
            ? null
            : WorkoutHeartRate.Analyze(workout.StartedAtUtc, workout.HeartRate, workout.Exercises);
        Dictionary<Guid, ExerciseComparison> comparisons = summary.Comparisons.ToDictionary(item => item.ExerciseId);
        return new WorkoutSummaryToolResult(
            data.WorkoutId,
            data.Title,
            data.StartedAtUtc,
            data.EndedAtUtc,
            (int)Math.Round(summary.Duration.TotalMinutes, MidpointRounding.AwayFromZero),
            summary.SetCount,
            summary.TotalRepetitions,
            TrainingStatistics.RoundForOutput(summary.VolumeKg),
            summary.BestSets
                .GroupBy(best => best.ExerciseId)
                .Select(group => TrainingStatistics.BestOf(group)!)
                .Select(best => BestSet(
                    best, data.ExerciseNames.GetValueOrDefault(best.ExerciseId), comparisons.GetValueOrDefault(best.ExerciseId)))
                .ToList(),
            summary.NewRecords
                .Select(record => new WorkoutRecordResult(
                    record.ExerciseId,
                    data.ExerciseNames.GetValueOrDefault(record.ExerciseId),
                    record.Kind,
                    TrainingStatistics.RoundForOutput(record.Value)))
                .ToList(),
            data.Counts.Total,
            data.Counts.ThisWeek,
            data.BodyweightMissing,
            heartRate?.AverageBpm,
            heartRate?.MaximumBpm,
            heartRate?.AverageRecovery60Bpm,
            ExerciseHeartRates(workout, heartRate),
            workout?.EnergyKcal,
            workout?.EnergyMethod,
            summary.TimedComparisons
                .Select(item => TimedBest(item, data.ExerciseNames.GetValueOrDefault(item.ExerciseId)))
                .ToList());
    }

    private static WorkoutBestSetResult BestSet(BestSet best, string? exerciseName, ExerciseComparison? comparison) => new(
        best.ExerciseId,
        exerciseName,
        TrainingStatistics.RoundForOutput(best.EffectiveWeightKg),
        best.Repetitions,
        TrainingStatistics.RoundForOutput(best.EstimatedOneRepMaxKg),
        comparison?.Previous is { } previous
            ? new WorkoutPreviousBestResult(
                previous.WorkoutId,
                previous.StartedAtUtc,
                previous.Best.WeightKg,
                previous.Best.Repetitions,
                previous.Best.EstimatedOneRepMaxKg)
            : null,
        comparison?.WeightChangeKg,
        comparison?.RepetitionsChange,
        comparison?.Trend);

    private static WorkoutBestTimedSetResult TimedBest(TimedComparison comparison, string? exerciseName) => new(
        comparison.ExerciseId,
        exerciseName,
        comparison.Best.LoadKg,
        comparison.Best.DurationSeconds,
        comparison.Best.DistanceMeters,
        comparison.Previous is { } previous
            ? new WorkoutPreviousTimedBestResult(
                previous.WorkoutId,
                previous.StartedAtUtc,
                previous.Best.LoadKg,
                previous.Best.DurationSeconds,
                previous.Best.DistanceMeters)
            : null,
        comparison.LoadChangeKg,
        comparison.DurationChangeSeconds,
        comparison.DistanceChangeMeters,
        comparison.Trend);

    /// <summary>Means per exercise that has at least one set value; empty without a series.</summary>
    private static List<WorkoutExerciseHeartRateResult> ExerciseHeartRates(
        WorkoutSnapshot? workout,
        WorkoutHeartRateAnalysis? heartRate)
    {
        if (workout is null || heartRate is null) return [];
        return workout.Exercises
            .Select(exercise => (exercise, values: heartRate.ForExercise(exercise.WorkoutExerciseId)))
            .Where(item => item.values is { } values && (values.AverageStartBpm ?? values.AveragePeakBpm
                ?? values.AverageRiseBpm ?? values.AverageRecovery60Bpm) is not null)
            .Select(item => new WorkoutExerciseHeartRateResult(
                item.exercise.WorkoutExerciseId,
                item.exercise.SourceExerciseId,
                item.exercise.ExerciseNameSnapshot,
                item.values!.AverageStartBpm,
                item.values.AveragePeakBpm,
                item.values.AverageRiseBpm,
                item.values.AverageRecovery60Bpm))
            .ToList();
    }

    internal static TrainingPlanResult Plan(TrainingPlanDetail detail) => new(
        detail.Plan.PlanId,
        detail.Plan.Name,
        detail.Plan.Notes,
        detail.Plan.IsArchived,
        detail.Plan.Entries
            .Select(entry => new TrainingPlanEntryResult(
                entry.ExerciseId,
                detail.ExerciseNames.GetValueOrDefault(entry.ExerciseId),
                entry.WarmupSets,
                entry.WorkingSets,
                entry.SupersetId,
                entry.Notes,
                entry.EntryId,
                entry.RepetitionTarget?.Low,
                entry.RepetitionTarget?.High))
            .ToList(),
        detail.Plan.CardioBlocks
            .Select(block => new TrainingPlanCardioBlockResult(
                block.CardioBlockId,
                block.Placement,
                block.Kind,
                block.ActivityType,
                CardioActivityTypes.Label(block.ActivityType),
                block.TargetMinutes,
                block.Intensity,
                block.Target))
            .ToList());
}

public sealed record TrainingPlansResult(IReadOnlyList<TrainingPlanResult> Plans);

public sealed record TrainingPlanResult(
    Guid PlanId,
    string Name,
    string? Notes,
    bool Archived,
    IReadOnlyList<TrainingPlanEntryResult> Entries,
    IReadOnlyList<TrainingPlanCardioBlockResult> CardioBlocks);

/// <summary>A cardio block of a plan, e.g. 5 minutes easy on the Elliptical (Crosstrainer) before the strength part.</summary>
public sealed record TrainingPlanCardioBlockResult(
    Guid CardioBlockId,
    string Placement,
    string Kind,
    string ActivityType,
    string ActivityName,
    int TargetMinutes,
    string? Intensity,
    CardioBlockTarget? Target = null);

public sealed record TrainingPlanEntryResult(
    Guid ExerciseId,
    string? ExerciseName,
    int WarmupSets,
    int WorkingSets,
    Guid? SupersetId,
    string? Notes,
    Guid? EntryId = null,
    int? TargetRepetitionsLow = null,
    int? TargetRepetitionsHigh = null);

public sealed record WorkoutSummaryToolResult(
    Guid WorkoutId,
    string Title,
    DateTime StartedAtUtc,
    DateTime EndedAtUtc,
    int DurationMinutes,
    int CountedSets,
    int TotalRepetitions,
    decimal VolumeKgRepetitions,
    IReadOnlyList<WorkoutBestSetResult> BestSets,
    IReadOnlyList<WorkoutRecordResult> NewRecords,
    int WorkoutNumberOverall,
    int WorkoutNumberThisWeek,
    bool BodyweightMissingForSomeSets,
    int? AverageHeartRateBpm = null,
    int? MaxHeartRateBpm = null,
    int? HeartRateRecovery60AverageBpm = null,
    IReadOnlyList<WorkoutExerciseHeartRateResult>? ExerciseHeartRates = null,
    decimal? EnergyKcal = null,
    string? EnergyMethod = null,
    IReadOnlyList<WorkoutBestTimedSetResult>? BestTimedSets = null);

/// <summary>Heart rate means of one exercise in a workout, each over the sets that have the value.</summary>
public sealed record WorkoutExerciseHeartRateResult(
    Guid WorkoutExerciseId,
    Guid ExerciseId,
    string ExerciseName,
    int? AverageStartHeartRateBpm,
    int? AveragePeakHeartRateBpm,
    int? AverageHeartRateRiseBpm,
    int? AverageHeartRateRecovery60Bpm);

public sealed record WorkoutBestSetResult(
    Guid ExerciseId,
    string? ExerciseName,
    decimal WeightKg,
    int Repetitions,
    decimal EstimatedOneRepMaxKg,
    WorkoutPreviousBestResult? PreviousBest = null,
    decimal? WeightChangeKg = null,
    int? RepetitionsChange = null,
    ComparisonTrend? Trend = null);

/// <summary>Best set of the last earlier workout that has a counted set of the exercise.</summary>
public sealed record WorkoutPreviousBestResult(
    Guid WorkoutId,
    DateTime StartedAtUtc,
    decimal WeightKg,
    int Repetitions,
    decimal EstimatedOneRepMaxKg);

/// <summary>Best set of an exercise measured in time or carries, with the last time it was measured the same way.</summary>
public sealed record WorkoutBestTimedSetResult(
    Guid ExerciseId,
    string? ExerciseName,
    decimal? LoadKg,
    int? DurationSeconds,
    int? DistanceMeters,
    WorkoutPreviousTimedBestResult? PreviousBest,
    decimal? LoadChangeKg,
    int? DurationChangeSeconds,
    int? DistanceChangeMeters,
    ComparisonTrend? Trend);

public sealed record WorkoutPreviousTimedBestResult(
    Guid WorkoutId,
    DateTime StartedAtUtc,
    decimal? LoadKg,
    int? DurationSeconds,
    int? DistanceMeters);

public sealed record WorkoutRecordResult(Guid ExerciseId, string? ExerciseName, RecordKind Kind, decimal Value);
