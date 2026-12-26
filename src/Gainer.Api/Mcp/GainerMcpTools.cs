using System.ComponentModel;
using Gainer.Core.Insights;
using Gainer.Core.Training;
using ModelContextProtocol;
using ModelContextProtocol.Server;

namespace Gainer.Api.Mcp;

/// <summary>
/// Read-only tools for connected assistants. Every query runs in the request of the connector token,
/// so the user comes from the token and never from an argument; foreign IDs resolve to nothing.
/// </summary>
[McpServerToolType]
public sealed class GainerMcpTools(
    IInsightQueries insights,
    IWorkoutHistoryQueries workoutHistory,
    IExerciseCatalogQueries catalog,
    IExerciseResolver exercises,
    IMobilityCatalogQueries mobility,
    ICardioSessionQueries cardio,
    BodyGoalProgressReader goalProgress,
    TimeProvider timeProvider)
{
    private const int MaximumWorkouts = 50;
    private const int MaximumExercises = 50;
    private const int MaximumWorkoutDays = 366;

    /// <summary>Goal, body weight, body composition, nutrition and training of a period.</summary>
    [McpServerTool(Name = "get_overview", Title = "Überblick", ReadOnly = true, Idempotent = true, OpenWorld = false,
        UseStructuredContent = true)]
    [Description("Summary of the user's fitness data for a period of local days: active goal, body weight (latest, " +
        "average, average of the period's last 7 days, weekly trend and the daily weight series), body composition " +
        "(body fat in percent and lean body mass in kg: latest value with its day, change from the period's first to " +
        "its latest measurement, and the series of measured days; null without any measurement in the period), " +
        "average daily nutrition and strength training (workouts, workouts in the period's last 7 days, volume, best " +
        "set). Weights in kg, volume in kg × repetitions. Call twice with endDaysAgo to compare periods. " +
        "goal.progress is always as of today, whatever the period.")]
    public async Task<OverviewResult> GetOverview(
        [Description("Length of the period in days: 7, 30 or 90.")] int days = 30,
        [Description("How many days before today the period ends; 0 ends today.")] int endDaysAgo = 0,
        CancellationToken cancellationToken = default)
    {
        if (days is not (7 or 30 or 90))
        {
            throw new McpException("days must be 7, 30 or 90.");
        }

        if (endDaysAgo is < 0 or > 730)
        {
            throw new McpException("endDaysAgo must be between 0 and 730.");
        }

        DateOnly through = McpDates.Today(timeProvider).AddDays(-endDaysAgo);
        DashboardInsightSnapshot data = await insights.DashboardAsync(through, days, McpDates.TimeZone, cancellationToken);
        return new OverviewResult(
            data.From,
            data.Through,
            data.ActiveGoal is { } goal
                ? new GoalResult(
                    goal.Kind.ToString(),
                    goal.StartWeightKg,
                    goal.TargetWeightKg,
                    goal.TargetDate,
                    await goalProgress.ReadAsync(cancellationToken))
                : null,
            new WeightResult(
                data.LatestWeight?.WeightKg,
                data.LatestWeight?.Date,
                Round(data.Weight.AverageKg),
                Round(data.Weight.TrendKgPerWeek),
                data.Weight.ObservedDays,
                Round(data.SevenDayWeight.AverageKg),
                data.WeightSeries.Select(point => new WeightPointResult(point.Date, point.WeightKg)).ToList()),
            new NutritionResult(
                Round(data.Nutrition.CaloriesKcal.Value),
                Round(data.Nutrition.ProteinGrams.Value),
                Round(data.Nutrition.CarbohydrateGrams.Value),
                Round(data.Nutrition.FatGrams.Value),
                Round(data.Nutrition.FiberGrams?.Value),
                data.Nutrition.ObservedDays),
            new TrainingResult(
                data.Training.WorkoutCount,
                Round(data.Training.VolumeKgRepetitions),
                data.Training.BestSet is { } best
                    ? new BestSetResult(best.ExerciseId, best.EffectiveWeightKg, best.Repetitions, Round(best.EstimatedOneRepMaxKg))
                    : null,
                data.Training.BodyweightMissing,
                data.WorkoutsLast7Days),
            BodyComposition(data.BodyComposition));
    }

    private static BodyCompositionResult? BodyComposition(BodyCompositionInsights? value) => value is null
        ? null
        : new BodyCompositionResult(
            BodyCompositionValue(value.BodyFatPercent),
            BodyCompositionValue(value.LeanBodyMassKg),
            value.Series.Select(point => new BodyCompositionPointResult(
                point.Date, Round(point.BodyFatPercent), Round(point.LeanBodyMassKg))).ToList());

    private static BodyCompositionValueResult? BodyCompositionValue(BodyCompositionValue? value) => value is null
        ? null
        : new BodyCompositionValueResult(value.Date, Round(value.Latest), Round(value.ChangeInPeriod));

    /// <summary>Completed workouts, newest first.</summary>
    [McpServerTool(Name = "list_workouts", Title = "Trainings", ReadOnly = true, Idempotent = true, OpenWorld = false,
        UseStructuredContent = true)]
    [Description("Completed strength workouts, newest first, with title, start, end, number of completed sets and " +
        "the ID of the training plan the workout was started from (null without plan). Optionally limited to " +
        "workouts that started on the local days from through through (YYYY-MM-DD, Europe/Berlin); with only one " +
        "of them the range ends today or spans 30 days, at most 366 days. Use get_workout for exercises and sets " +
        "and get_workout_summary for totals and records. " + WorkoutEnergyDescription)]
    public async Task<WorkoutListResult> ListWorkouts(
        [Description("Number of workouts to skip.")] int offset = 0,
        [Description("Number of workouts to return, 1 to 50.")] int limit = 10,
        [Description("First local start day (YYYY-MM-DD); omit both dates for all workouts.")] DateOnly? from = null,
        [Description("Last local start day (YYYY-MM-DD); default today when from is set.")] DateOnly? through = null,
        CancellationToken cancellationToken = default)
    {
        if (offset < 0 || limit is < 1 or > MaximumWorkouts)
        {
            throw new McpException("offset must be at least 0 and limit between 1 and 50.");
        }

        WorkoutHistoryRange? range = null;
        if (from is not null || through is not null)
        {
            (DateOnly start, DateOnly end) = McpDates.Range(timeProvider, from, through, 30, MaximumWorkoutDays);
            range = new WorkoutHistoryRange(start, end, McpDates.TimeZone);
        }

        IReadOnlyList<WorkoutHistorySummary> items = await workoutHistory.ListAsync(range, offset, limit, cancellationToken);
        return new WorkoutListResult(items
            .Select(item => new WorkoutSummaryResult(
                item.WorkoutId, item.Title, item.StartedAtUtc, item.EndedAtUtc, item.CompletedSetCount, item.SourcePlanId,
                item.EnergyKcal, item.EnergyMethod))
            .ToList());
    }

    /// <summary>One workout with exercises and sets.</summary>
    [McpServerTool(Name = "get_workout", Title = "Training", ReadOnly = true, Idempotent = true, OpenWorld = false,
        UseStructuredContent = true)]
    [Description("One workout with its exercises and sets (set type, weight in kg, repetitions, reps in reserve; " +
        "instead of repetitions, timed exercises have a duration in seconds and carries a duration, a distance in " +
        "meters or both), the superset ID shared by exercises trained together and the WorkoutExerciseId that update_workout keeps. " +
        "EndedAtUtc is null while the phone records the workout. mobilityEntries is the block \"Dehnen & Mobilität\" " +
        "at the end of the workout in order: catalog entry (as in search_mobility_exercises) with name, duration in " +
        "seconds and perSide (then the duration applies to each side); mobilitySeconds is its total with per-side " +
        "entries counted twice. cardioBlocks are the cardio parts copied from the plan (placement before or after the " +
        "strength part, kind warmup, cooldown or standalone, activity, target minutes, intensity note, target as in " +
        "get_training_plan) with done and doneBy: cardioSession when a cardio session completes the block (then " +
        "cardioSessionId), else manual when the user ticked it off by hand (not a session with source manual). Each " +
        "session completes at most one block: one started from a block in the app exactly that block, any other one " +
        "of the same activity on the workout's local day (Europe/Berlin; recorded in Gainer, imported from Apple " +
        "Health or logged with log_cardio_session) the first free block, blocks not ticked off by hand first. " +
        "These entries and blocks are no sets and never count in sets, volume or records. " +
        WorkoutHeartRateDescription + " " + WorkoutEnergyDescription)]
    public async Task<WorkoutResult> GetWorkout(
        [Description("ID of the workout from list_workouts.")] Guid workoutId,
        CancellationToken cancellationToken = default)
    {
        WorkoutSnapshot? workout = await workoutHistory.GetAsync(workoutId, cancellationToken);
        if (workout is null || workout.DeletedAtUtc is not null)
        {
            throw new McpException("The workout was not found.");
        }

        return Workout(
            workout,
            await MobilityNamesAsync(mobility, workout, cancellationToken),
            await CardioSessionsAsync(cardio, workout, cancellationToken));
    }

    /// <summary>Cardio sessions that can complete blocks of the workout; no query without cardio blocks.</summary>
    internal static Task<IReadOnlyList<CardioBlockSession>> CardioSessionsAsync(
        ICardioSessionQueries cardio,
        WorkoutSnapshot workout,
        CancellationToken cancellationToken) =>
        CardioSessionsAsync(cardio, workout.StartedAtUtc, workout.CardioBlocks, cancellationToken);

    /// <summary>
    /// Like <see cref="CardioSessionsAsync(ICardioSessionQueries, WorkoutSnapshot, CancellationToken)"/> for a workout
    /// that starts at <paramref name="startedAtUtc"/> with <paramref name="blocks"/>, before it is saved.
    /// </summary>
    internal static async Task<IReadOnlyList<CardioBlockSession>> CardioSessionsAsync(
        ICardioSessionQueries cardio,
        DateTime startedAtUtc,
        IReadOnlyList<WorkoutCardioBlockValues> blocks,
        CancellationToken cancellationToken) =>
        blocks.Count == 0
            ? []
            : await cardio.BlockSessionsAsync(
                LocalDays.DateOf(startedAtUtc, McpDates.TimeZone),
                McpDates.TimeZone,
                [.. blocks.Select(block => block.CardioBlockId)],
                cancellationToken);

    /// <summary>German catalog names of the workout's mobility entries; no query without entries.</summary>
    internal static async Task<IReadOnlyDictionary<Guid, string>> MobilityNamesAsync(
        IMobilityCatalogQueries mobility,
        WorkoutSnapshot workout,
        CancellationToken cancellationToken)
    {
        if (workout.MobilityEntries.Count == 0) return new Dictionary<Guid, string>();
        IReadOnlyList<MobilityCatalogItem> items = await mobility.ListAsync(new MobilityCatalogFilter(), cancellationToken);
        return items.ToDictionary(item => item.Id, item => item.Name);
    }

    /// <summary>Heart rate part of the get_workout description.</summary>
    internal const string WorkoutHeartRateDescription =
        "Heart rate: with a series recorded by the phone (Apple Watch or strap), heartRateBpm holds one value per " +
        "sampleIntervalSeconds from the start (0 = no signal), heartRateSensorName names the source, " +
        "averageHeartRateBpm and maxHeartRateBpm summarize it and heartRateRecovery60AverageBpm is the mean recovery of " +
        "the sets; without a series these are null and heartRateBpm is empty. completedAtUtc is when a set was ticked " +
        "off in the active workout (null for older sets, sets completed after the end and sets logged by an assistant). " +
        "For a set ticked off at t: peakHeartRateBpm = highest value from t − 30 s to t + 15 s, startHeartRateBpm = " +
        "lowest value from t − 120 s (at the earliest 15 s after the previous set of any exercise) to t − 10 s, " +
        "heartRateRiseBpm = peak − start, heartRateRecovery60Bpm = peak minus the value at t + 60 s (positive when the " +
        "pulse fell), null when the next set followed within 60 s (heartRateNote shortRest); heartRateNote noData when " +
        "there is neither a start nor a peak. Recovery and rise depend on rest length and source; compare them only " +
        "within the same source.";

    /// <summary>How the tools describe the energy of a training unit (#820).</summary>
    internal const string WorkoutEnergyDescription =
        "energyKcal is the active energy of the unit above the resting metabolic rate, rounded to whole kcal; " +
        "energyMethod says where it comes from: manual (entered by the user), watch (Apple Watch), imported (Apple " +
        "Health), or an estimate from power, heartRate, speed or met (duration and body weight only). Estimates are " +
        "uncertain, met the most. Watch and exported energy is already part of the daily activity from Apple Health; " +
        "never add unit energy to it. Both are null without energy (no body weight on that day).";

    /// <summary>A workout as get_workout returns it.</summary>
    internal static WorkoutResult Workout(
        WorkoutSnapshot workout,
        IReadOnlyDictionary<Guid, string> mobilityNames,
        IReadOnlyList<CardioBlockSession> cardioSessions)
    {
        WorkoutHeartRateAnalysis? heartRate = WorkoutHeartRate.Analyze(workout.StartedAtUtc, workout.HeartRate, workout.Exercises);
        return new(
            workout.WorkoutId,
            workout.Title,
            workout.Notes,
            workout.StartedAtUtc,
            workout.EndedAtUtc,
            workout.Exercises
                .Select(exercise => new WorkoutExerciseResult(
                    exercise.SourceExerciseId,
                    exercise.ExerciseNameSnapshot,
                    exercise.ExerciseTypeSnapshot,
                    exercise.Notes,
                    exercise.Sets.Select(set => SetResult(set, heartRate?.ForSet(set.SetId))).ToList(),
                    exercise.WorkoutExerciseId,
                    exercise.SupersetId))
                .ToList(),
            workout.MobilityEntries
                .Select(entry => new WorkoutMobilityEntryResult(
                    entry.MobilityEntryId,
                    entry.MobilityExerciseId,
                    mobilityNames.GetValueOrDefault(entry.MobilityExerciseId, string.Empty),
                    entry.DurationSeconds,
                    entry.PerSide))
                .ToList(),
            workout.MobilityEntries.Sum(entry => entry.PerSide ? entry.DurationSeconds * 2 : entry.DurationSeconds),
            CardioBlocks(workout, cardioSessions),
            heartRate?.AverageBpm,
            heartRate?.MaximumBpm,
            heartRate?.AverageRecovery60Bpm,
            workout.HeartRate?.SensorName,
            heartRate is null ? null : workout.HeartRate!.SampleIntervalSeconds,
            heartRate is null ? [] : workout.HeartRate!.HeartRateBpm,
            workout.EnergyKcal,
            workout.EnergyMethod);
    }

    private static WorkoutSetResult SetResult(WorkoutSetValues set, WorkoutSetHeartRate? heartRate) =>
        new(
            set.SetType,
            set.WeightKg,
            set.Repetitions,
            set.Rir,
            set.Notes,
            set.CompletedAtUtc,
            heartRate?.StartBpm,
            heartRate?.PeakBpm,
            heartRate?.RiseBpm,
            heartRate?.Recovery60Bpm,
            HeartRateNote(heartRate?.Note),
            set.DurationSeconds,
            set.DistanceMeters);

    /// <summary>Wire name of a set's heart rate note; null without a note.</summary>
    internal static string? HeartRateNote(WorkoutSetHeartRateNote? note) => note switch
    {
        WorkoutSetHeartRateNote.ShortRest => "shortRest",
        WorkoutSetHeartRateNote.NoData => "noData",
        _ => null,
    };

    private static List<WorkoutCardioBlockResult> CardioBlocks(
        WorkoutSnapshot workout,
        IReadOnlyList<CardioBlockSession> cardioSessions)
    {
        IReadOnlyDictionary<Guid, Guid> completed = WorkoutCardioBlocks.Completed(workout, cardioSessions);
        return workout.CardioBlocks
            .Select(block =>
            {
                string? doneBy = CardioBlockCompletion.DoneBy(block, completed);
                return new WorkoutCardioBlockResult(
                    block.CardioBlockId,
                    block.Placement,
                    block.Kind,
                    block.ActivityType,
                    CardioActivityTypes.Label(block.ActivityType),
                    block.TargetMinutes,
                    block.Intensity,
                    doneBy is not null,
                    doneBy,
                    block.Target,
                    completed.TryGetValue(block.CardioBlockId, out Guid sessionId) ? sessionId : null);
            })
            .ToList();
    }

    /// <summary>Exercises of the catalog and the user's own ones.</summary>
    [McpServerTool(Name = "search_exercises", Title = "Übungen suchen", ReadOnly = true, Idempotent = true,
        OpenWorld = false, UseStructuredContent = true)]
    [Description("Searches the user's exercise catalog by German or English name (catalog exercises carry an " +
        "EnglishName, e.g. \"Barbell Back Squat\" for \"Kniebeugen (Langhantel)\") and returns IDs for get_exercise_progress, " +
        "with type, primary and secondary muscles and the body regions derived from the primary muscles " +
        "(chest, back, shoulders, arms, legs, core; an exercise is in every region of its primary muscles, an " +
        "empty list means no muscle assignment). Filters: a body region (or \"none\" for exercises without " +
        "primary muscles), a muscle, archived exercises and only the user's own custom exercises without any " +
        "muscles. The user's own exercises come first, then catalog exercises, each by name; narrow the query or filter " +
        "when the base catalog fills the limit. The result lists all regions once with label and muscles.")]
    public async Task<ExerciseListResult> SearchExercises(
        [Description("Words of the German or English exercise name, e.g. \"Kniebeuge\" or \"squats barbell\"; " +
            "every word must appear, a trailing plural s is optional; empty lists all.")] string? query = null,
        [Description("Number of exercises to return, 1 to 50.")] int limit = 20,
        [Description("Only exercises with a primary muscle in this body region: chest, back, shoulders, arms, " +
            "legs or core; \"none\" lists exercises without primary muscles.")] string? region = null,
        [Description("Only exercises with this muscle as primary or secondary muscle, e.g. \"triceps\" " +
            "(keys as in primaryMuscles).")] string? muscle = null,
        [Description("Include archived exercises.")] bool includeArchived = false,
        [Description("Only the user's own custom exercises without primary and secondary muscles.")]
        bool onlyWithoutMuscles = false,
        CancellationToken cancellationToken = default)
    {
        if (limit is < 1 or > MaximumExercises)
        {
            throw new McpException("limit must be between 1 and 50.");
        }

        ExerciseCatalogPage page = await catalog.SearchAsync(
            new ExerciseCatalogFilter(
                Search: string.IsNullOrWhiteSpace(query) ? null : query.Trim(),
                Limit: limit,
                IncludeArchived: includeArchived,
                OnlyWithoutMuscles: onlyWithoutMuscles,
                Region: RegionFilter(region),
                Muscle: MuscleFilter(muscle)),
            cancellationToken);
        return new ExerciseListResult(
            page.Items
                .Select(item => new ExerciseResult(
                    item.Id, item.Name, item.ExerciseType.ToString(), item.IsCustom,
                    MuscleRegions.OfPrimary(item.PrimaryMuscles),
                    item.PrimaryMuscles, item.SecondaryMuscles, item.EnglishName))
                .ToList(),
            MuscleRegions.All.Select(item => new MuscleRegionResult(item.Key, item.Label, item.Muscles)).ToList());
    }

    private static ExerciseRegionFilter? RegionFilter(string? region) =>
        string.IsNullOrWhiteSpace(region)
            ? null
            : ExerciseRegionFilter.Parse(region)
              ?? throw new McpException("region must be chest, back, shoulders, arms, legs, core or none.");

    private static string? MuscleFilter(string? muscle) =>
        string.IsNullOrWhiteSpace(muscle)
            ? null
            : MuscleKeys.Canonical(muscle.Trim()) ?? throw new McpException("The muscle is unknown.");

    /// <summary>Development of one exercise over time.</summary>
    [McpServerTool(Name = "get_exercise_progress", Title = "Übungsentwicklung", ReadOnly = true, Idempotent = true,
        OpenWorld = false, UseStructuredContent = true)]
    [Description("Development of one exercise: per workout the volume, max weight, max repetitions and estimated " +
        "one-rep max (Epley), plus current personal records. Exercises measured in time (Duration, DurationLoaded) or " +
        "carries (Carry) have maxLoadKg (entered weight without body weight), maxDurationSeconds and maxDistanceMeters " +
        "instead; a workout with only such sets has volume and maxRepetitions 0. An exercise that changed its type " +
        "keeps the values of both kinds; nothing is converted.")]
    public async Task<ExerciseProgressResult> GetExerciseProgress(
        [Description("ID of the exercise from search_exercises.")] Guid exerciseId,
        [Description("Window in days: 7, 30 or 90; omit for all time.")] int? days = null,
        CancellationToken cancellationToken = default)
    {
        if (days is not (null or 7 or 30 or 90))
        {
            throw new McpException("days must be 7, 30, 90 or omitted.");
        }

        // Archived exercises keep their history; foreign ones resolve to null.
        ExerciseCatalogItem exercise = await exercises.ResolveAsync(exerciseId, includeArchived: true, cancellationToken)
            ?? throw new McpException("The exercise was not found.");
        ExerciseProgressSnapshot data = await insights.ExerciseProgressAsync(
            exerciseId, days, timeProvider.GetUtcNow().UtcDateTime, McpDates.TimeZone, cancellationToken);
        return new ExerciseProgressResult(
            exercise.Id,
            exercise.Name,
            data.Points
                .Select(point => new ExerciseProgressPointResult(
                    point.WorkoutId,
                    point.CompletedAtUtc,
                    Round(point.VolumeKgRepetitions),
                    point.MaxWeightKg,
                    point.MaxRepetitions,
                    Round(point.EstimatedOneRepMaxKg),
                    point.BodyweightMissing,
                    Round(point.MaxLoadKg),
                    point.MaxDurationSeconds,
                    point.MaxDistanceMeters))
                .ToList(),
            new RecordsResult(
                Round(data.Records.Current(RecordKind.MaxWeight)?.Value),
                Round(data.Records.Current(RecordKind.EstimatedOneRepMax)?.Value),
                Round(data.Records.Current(RecordKind.Volume)?.Value),
                Round(data.Records.Current(RecordKind.MaxRepetitions)?.Value),
                Round(data.Records.Current(RecordKind.MaxLoad)?.Value),
                Round(data.Records.Current(RecordKind.MaxDuration)?.Value),
                Round(data.Records.Current(RecordKind.MaxDistance)?.Value)));
    }

    private static decimal Round(decimal value) => TrainingStatistics.RoundForOutput(value);

    private static decimal? Round(decimal? value) => value is { } present ? Round(present) : null;
}

public sealed record OverviewResult(
    DateOnly From,
    DateOnly Through,
    GoalResult? Goal,
    WeightResult Weight,
    NutritionResult Nutrition,
    TrainingResult Training,
    BodyCompositionResult? BodyComposition);

/// <summary>Body fat and lean body mass of the period; the series lists only days with a measurement.</summary>
public sealed record BodyCompositionResult(
    BodyCompositionValueResult? BodyFatPercent,
    BodyCompositionValueResult? LeanBodyMassKg,
    IReadOnlyList<BodyCompositionPointResult> Series);

public sealed record BodyCompositionValueResult(DateOnly Date, decimal Latest, decimal? ChangeInPeriod);

public sealed record BodyCompositionPointResult(DateOnly Date, decimal? BodyFatPercent, decimal? LeanBodyMassKg);

/// <summary>
/// The active goal. <see cref="Progress"/> is always as of today: in get_overview whatever the period, in set_body_goal
/// for the goal just saved.
/// </summary>
public sealed record GoalResult(
    string Kind,
    decimal StartWeightKg,
    decimal TargetWeightKg,
    DateOnly? TargetDate,
    BodyGoalProgressResult? Progress = null);

public sealed record WeightResult(
    decimal? LatestKg,
    DateOnly? LatestDate,
    decimal? AverageKg,
    decimal? TrendKgPerWeek,
    int DaysWithWeight,
    decimal? SevenDayAverageKg,
    IReadOnlyList<WeightPointResult> Series);

public sealed record WeightPointResult(DateOnly Date, decimal WeightKg);

public sealed record NutritionResult(
    decimal? CaloriesKcalPerDay,
    decimal? ProteinGramsPerDay,
    decimal? CarbohydrateGramsPerDay,
    decimal? FatGramsPerDay,
    decimal? FiberGramsPerDay,
    int DaysWithNutrition);

public sealed record TrainingResult(
    int Workouts,
    decimal VolumeKgRepetitions,
    BestSetResult? BestSet,
    bool BodyweightMissingForSomeSets,
    int WorkoutsLast7Days);

public sealed record BestSetResult(Guid ExerciseId, decimal WeightKg, int Repetitions, decimal EstimatedOneRepMaxKg);

public sealed record WorkoutListResult(IReadOnlyList<WorkoutSummaryResult> Workouts);

public sealed record WorkoutSummaryResult(
    Guid WorkoutId,
    string Title,
    DateTime StartedAtUtc,
    DateTime EndedAtUtc,
    int CompletedSets,
    Guid? SourcePlanId,
    decimal? EnergyKcal = null,
    string? EnergyMethod = null);

public sealed record WorkoutResult(
    Guid WorkoutId,
    string Title,
    string? Notes,
    DateTime StartedAtUtc,
    DateTime? EndedAtUtc,
    IReadOnlyList<WorkoutExerciseResult> Exercises,
    IReadOnlyList<WorkoutMobilityEntryResult> MobilityEntries,
    int MobilitySeconds,
    IReadOnlyList<WorkoutCardioBlockResult> CardioBlocks,
    int? AverageHeartRateBpm = null,
    int? MaxHeartRateBpm = null,
    int? HeartRateRecovery60AverageBpm = null,
    string? HeartRateSensorName = null,
    int? SampleIntervalSeconds = null,
    IReadOnlyList<int>? HeartRateBpm = null,
    decimal? EnergyKcal = null,
    string? EnergyMethod = null);

/// <summary>
/// A cardio block of a workout. Done with DoneBy cardioSession when the session CardioSessionId completes it, manual
/// when ticked off by hand; null when open.
/// </summary>
public sealed record WorkoutCardioBlockResult(
    Guid CardioBlockId,
    string Placement,
    string Kind,
    string ActivityType,
    string ActivityName,
    int TargetMinutes,
    string? Intensity,
    bool Done,
    string? DoneBy,
    CardioBlockTarget? Target = null,
    Guid? CardioSessionId = null);

/// <summary>One entry of the block "Dehnen &amp; Mobilität"; with PerSide the duration applies to each side.</summary>
public sealed record WorkoutMobilityEntryResult(
    Guid MobilityEntryId,
    Guid MobilityExerciseId,
    string Name,
    int DurationSeconds,
    bool PerSide);

public sealed record WorkoutExerciseResult(
    Guid ExerciseId,
    string Name,
    string Type,
    string? Notes,
    IReadOnlyList<WorkoutSetResult> Sets,
    Guid? WorkoutExerciseId = null,
    Guid? SupersetId = null);

/// <summary>One set; the heart rate values follow the windows in the get_workout description.</summary>
public sealed record WorkoutSetResult(
    string SetType,
    decimal? WeightKg,
    int? Repetitions,
    decimal? RepsInReserve,
    string? Notes,
    DateTime? CompletedAtUtc = null,
    int? StartHeartRateBpm = null,
    int? PeakHeartRateBpm = null,
    int? HeartRateRiseBpm = null,
    int? HeartRateRecovery60Bpm = null,
    string? HeartRateNote = null,
    int? DurationSeconds = null,
    int? DistanceMeters = null);

public sealed record ExerciseListResult(IReadOnlyList<ExerciseResult> Exercises, IReadOnlyList<MuscleRegionResult> Regions);

public sealed record MuscleRegionResult(string Region, string Label, IReadOnlyList<string> Muscles);

public sealed record ExerciseResult(
    Guid ExerciseId,
    string Name,
    string Type,
    bool IsCustom,
    IReadOnlyList<string> Regions,
    IReadOnlyList<string> PrimaryMuscles,
    IReadOnlyList<string> SecondaryMuscles,
    string? EnglishName = null);

public sealed record ExerciseProgressResult(
    Guid ExerciseId,
    string Name,
    IReadOnlyList<ExerciseProgressPointResult> Workouts,
    RecordsResult Records);

public sealed record ExerciseProgressPointResult(
    Guid WorkoutId,
    DateTime CompletedAtUtc,
    decimal VolumeKgRepetitions,
    decimal? MaxWeightKg,
    int MaxRepetitions,
    decimal? EstimatedOneRepMaxKg,
    bool BodyweightMissing,
    decimal? MaxLoadKg = null,
    int? MaxDurationSeconds = null,
    int? MaxDistanceMeters = null);

public sealed record RecordsResult(
    decimal? MaxWeightKg,
    decimal? EstimatedOneRepMaxKg,
    decimal? VolumeKgRepetitions,
    decimal? MaxRepetitions,
    decimal? MaxLoadKg = null,
    decimal? MaxDurationSeconds = null,
    decimal? MaxDistanceMeters = null);
