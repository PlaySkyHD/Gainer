using System.ComponentModel;
using Gainer.Core.BodyTracking;
using Gainer.Core.Insights;
using Gainer.Core.Training;
using ModelContextProtocol;
using ModelContextProtocol.Server;

namespace Gainer.Api.Mcp;

/// <summary>
/// Trend tiles, training heatmap and muscle map of the app's training statistics and the week review, computed as in
/// the app.
/// </summary>
[McpServerToolType]
public sealed class GainerStatisticsTools(
    ITrainingAnalysisQueries analysis,
    IWeekReviewQueries weekReviews,
    TimeProvider timeProvider)
{
    [McpServerTool(Name = "get_training_trends", Title = "Trainingsverlauf", ReadOnly = true, Idempotent = true,
        OpenWorld = false, UseStructuredContent = true)]
    [Description("The trend tiles of the app's training statistics for a period ending today (local days, " +
        "Europe/Berlin): completed workouts, workouts per week, average and total duration in minutes, volume in " +
        "kg × repetitions, counted sets, repetitions, repetitions per set (without timed and carry sets, which count " +
        "as sets but have no repetitions) and body weight in kg (latest check-in of the period). Buckets are " +
        "weeks from Monday for fourWeeks and threeMonths, calendar months for year and all; the last bucket " +
        "contains today. A bucket without data omits its averages (no zero). Sets and volume follow " +
        "get_workout_summary: warm-ups are excluded unless includeWarmups is true.")]
    public async Task<TrainingTrendsResult> GetTrainingTrends(
        [Description("fourWeeks (4 weeks from Monday), threeMonths (13 weeks), year (12 months) or all (from the " +
            "month of the first workout or check-in).")] string? period = "threeMonths",
        [Description("Count warm-up sets in sets, repetitions and volume.")] bool includeWarmups = false,
        CancellationToken cancellationToken = default)
    {
        TrendPeriod parsed = McpPeriods.Parse(period, allowAll: true);
        DateOnly today = McpDates.Today(timeProvider);
        TrainingTrendsSnapshot trends = await analysis.TrendsAsync(parsed, includeWarmups, today, McpDates.TimeZone, cancellationToken);
        return new TrainingTrendsResult(
            parsed,
            trends.Start,
            trends.Today,
            parsed is TrendPeriod.FourWeeks or TrendPeriod.ThreeMonths ? "week" : "month",
            trends.WorkoutCount,
            Round(trends.WorkoutsPerWeek),
            trends.AverageDuration is { } average ? Minutes(average) : null,
            Minutes(trends.TotalDuration),
            Round(trends.VolumeKg),
            trends.SetCount,
            trends.Repetitions,
            Round(trends.RepetitionsPerSet),
            trends.LatestBodyweightKg,
            trends.Buckets
                .Select((bucket, index) => new TrendBucketResult(
                    bucket.Start,
                    index + 1 < trends.Buckets.Count ? trends.Buckets[index + 1].Start.AddDays(-1) : trends.Today,
                    bucket.Workouts,
                    Round(bucket.TotalMinutes),
                    Round(bucket.AverageMinutes),
                    Round(bucket.VolumeKg),
                    bucket.Sets,
                    bucket.Repetitions,
                    Round(bucket.RepetitionsPerSet),
                    Round(bucket.BodyweightKg)))
                .ToList());
    }

    [McpServerTool(Name = "get_training_heatmap", Title = "Trainingstage", ReadOnly = true, Idempotent = true,
        OpenWorld = false, UseStructuredContent = true)]
    [Description("The training heatmap of the app's statistics: the twelve months up to today (from the day after " +
        "today one year ago, local days Europe/Berlin), minutes trained per day from completed strength workouts and " +
        "cardio sessions (a session counts fully for its local start day) and the intensity level 1 to 4 per training " +
        "day: 1 plus the number of quartile bounds (minutes of all training days) the day exceeds; when all training " +
        "days are equally long every one has level 4. Only training days are listed; all other days have level 0.")]
    public async Task<TrainingHeatmapResult> GetTrainingHeatmap(CancellationToken cancellationToken = default)
    {
        TrainingHeatmapSnapshot heatmap = await analysis.HeatmapAsync(McpDates.Today(timeProvider), McpDates.TimeZone, cancellationToken);
        return new TrainingHeatmapResult(
            heatmap.Start,
            heatmap.Today,
            heatmap.WeekCount,
            heatmap.Days.Count,
            heatmap.Days.Sum(day => day.Minutes),
            heatmap.Bounds.Select(bound => Math.Round((decimal)bound, 2, MidpointRounding.AwayFromZero)).ToList(),
            heatmap.Days.Select(day => new TrainingHeatmapDayResult(day.Date, day.Minutes, day.Level)).ToList());
    }

    [McpServerTool(Name = "get_muscle_volume", Title = "Muskelvolumen", ReadOnly = true, Idempotent = true,
        OpenWorld = false, UseStructuredContent = true)]
    [Description("The app's muscle map: working sets per muscle, where a primary muscle counts each set fully and a " +
        "secondary muscle half. planned counts the working sets of the entries of one plan or of all plans that are " +
        "not archived (an archived plan counts nothing, as in the app). trained counts recorded sets without warm-ups " +
        "of completed workouts that started in the last 7 days (week) or 28 days (fourWeeks, as average per week). " +
        "All 18 muscles are listed by sets, highest first, with level None (0), Low (below 4), Medium (below 10), " +
        "High (up to 20) or VeryHigh, and the contributing exercises. Exercises without any muscles are listed " +
        "separately. Values in results are PascalCase; inputs accept any case.")]
    public async Task<MuscleVolumeResult> GetMuscleVolume(
        [Description("planned (from training plans) or trained (from completed workouts).")] string source = "planned",
        [Description("Only for planned: ID of one plan from list_training_plans; omit for all active plans.")]
        Guid? planId = null,
        [Description("Only for trained: week (last 7 days, default) or fourWeeks (last 28 days, per week).")]
        string? period = null,
        CancellationToken cancellationToken = default)
    {
        MuscleVolumeSnapshot volume;
        switch (source.Trim().ToLowerInvariant())
        {
            case "planned":
                if (period is not null) throw new McpException("period applies only to source trained.");
                volume = await analysis.PlannedMuscleVolumeAsync(planId, cancellationToken)
                    ?? throw new McpException("The training plan was not found.");
                break;
            case "trained":
                if (planId is not null) throw new McpException("planId applies only to source planned.");
                (int days, int weeks) = (period ?? "week").Trim().ToLowerInvariant() switch
                {
                    "week" => (7, 1),
                    "fourweeks" => (28, 4),
                    _ => throw new McpException("period must be week or fourWeeks."),
                };
                DateTime now = timeProvider.GetUtcNow().UtcDateTime;
                volume = await analysis.TrainedMuscleVolumeAsync(now.AddDays(-days), now, weeks, cancellationToken);
                break;
            default:
                throw new McpException("source must be planned or trained.");
        }

        return new MuscleVolumeResult(
            volume.Muscles
                .Select(muscle => new MuscleSetsResult(
                    muscle.Muscle,
                    Round(muscle.Sets),
                    muscle.Level,
                    muscle.Contributions
                        .Select(item => new MuscleContributionResult(
                            item.ExerciseId, item.ExerciseName, item.Role, Round(item.WorkingSets), Round(item.Sets)))
                        .ToList()))
                .ToList(),
            volume.ExercisesWithoutMuscles.Select(item => new ExerciseReferenceResult(item.ExerciseId, item.Name)).ToList());
    }

    [McpServerTool(Name = "get_week_review", Title = "Wochenrückschau", ReadOnly = true, Idempotent = true,
        OpenWorld = false, UseStructuredContent = true)]
    [Description("The app's week review (week-review-v2) of one completed week, Monday to Sunday in local days " +
        "(Europe/Berlin), computed as in the app; default the last completed week. Each area is null without data in " +
        "the week; missing days are missing, not zero. training: distinct training days, the weekly goal that " +
        "applied at the end of the week (null without one), completed workouts, sets and volume in kg × repetitions " +
        "without warm-ups, the previous week's volume and the change in whole percent (null when the previous week has " +
        "no volume), and new records of the week (per exercise and kind the highest value that beat an earlier one: " +
        "maxWeight and estimatedOneRepMax in kg, volume in kg × repetitions, maxRepetitions, and for sets in time or distance maxLoad in kg, maxDuration in " +
        "seconds, maxDistance in metres). weekStreak: weeks in a row through this one that reached their weekly goal, and " +
        "paused when this week missed it but has a day of a break of the user; null without a weekly goal in this week. " +
        "nutrition: logged days " +
        "(days with entries), average kcal and protein in grams over logged days, days within ±10 % of the kcal target " +
        "and days with at least 90 % of the protein target, each out of the logged days with that target (rest-day " +
        "target when the day counts as rest day, kcal target with the activity adjustment when it is on, as in " +
        "get_nutrition_averages). weight: average of the daily highest " +
        "weight in kg, change against the previous week's average (null without weights there), weigh-in days and the " +
        "progress of the body goal active on Sunday. cardio: sessions, total active minutes without pauses and minutes in the target zone " +
        "(no weekly cardio goal, it is stored only on the phone). steps: average per day with steps (the higher of " +
        "daily activity and check-in). water: average ml per day with a stored amount. summary: the sentences of the " +
        "app's card in German, weights in the account's unit. days: seven entries Monday to Sunday with date, " +
        "workouts (counted as in training; 0 means no workout), kilocalories and proteinGrams (whole numbers), calories " +
        "and protein (hit, missed or noTarget by the same rules as the weekly counts), steps and cardioMinutes (active " +
        "minutes of the sessions started that day; their sum may differ from cardio's total by rounding). Missing values are " +
        "null, not zero.")]
    public async Task<WeekReviewResult> GetWeekReview(
        [Description("Monday of a completed week (YYYY-MM-DD); default the Monday of the last completed week.")]
        DateOnly? weekStart = null,
        CancellationToken cancellationToken = default)
    {
        DateOnly today = McpDates.Today(timeProvider);
        DateOnly start = weekStart ?? today.AddDays(-(((int)today.DayOfWeek + 6) % 7) - 7);
        if (start.DayOfWeek != DayOfWeek.Monday) throw new McpException("weekStart must be a Monday.");
        if (start.AddDays(7) > today) throw new McpException("The week of weekStart is not completed yet.");

        WeekReviewData data = await weekReviews.InputAsync(start, today, McpDates.TimeZone, cancellationToken);
        WeekReview review = WeekReviewCalculator.Compute(data.Input);
        return new WeekReviewResult
        {
            AlgorithmVersion = WeekReviewCalculator.AlgorithmVersion,
            WeekStart = review.WeekStart,
            WeekEnd = review.WeekEnd,
            HasData = review.HasData,
            WeekStreak = data.Streak.Goal is null ? null : new WeekReviewStreakResult(data.Streak.Weeks, data.Streak.Paused),
            Training = review.Training is { } training ? TrainingResult(training) : null,
            Nutrition = review.Nutrition is { } nutrition
                ? new WeekReviewNutritionResult(
                    nutrition.LoggedDays,
                    nutrition.AverageKilocalories,
                    nutrition.AverageProteinGrams,
                    nutrition.CaloriesHitDays,
                    nutrition.CaloriesTargetDays,
                    nutrition.ProteinHitDays,
                    nutrition.ProteinTargetDays)
                : null,
            Weight = review.Weight is { } weight ? WeightResult(weight) : null,
            Cardio = review.Cardio is { } cardio
                ? new WeekReviewCardioResult(cardio.Sessions, cardio.TotalMinutes, cardio.TargetMinutes)
                : null,
            Steps = review.Steps is { } steps ? new WeekReviewStepsResult(steps.Average, steps.Days) : null,
            Water = review.Water is { } water ? new WeekReviewWaterResult(water.Average, water.Days) : null,
            Summary = WeekReviewText.Summary(review, data.WeightUnit),
            Days = review.Days.Select(DayResult).ToList(),
        };
    }

    private static WeekReviewDayResult DayResult(WeekReviewDay day) => new()
    {
        Date = day.Date,
        Workouts = day.Workouts,
        Kilocalories = day.Kilocalories,
        ProteinGrams = day.ProteinGrams,
        Calories = StatusName(day.Calories),
        Protein = StatusName(day.Protein),
        Steps = day.Steps,
        CardioMinutes = day.CardioMinutes,
    };

    private static string? StatusName(WeekReviewTargetStatus? status) => status switch
    {
        WeekReviewTargetStatus.Hit => "hit",
        WeekReviewTargetStatus.Missed => "missed",
        WeekReviewTargetStatus.NoTarget => "noTarget",
        _ => null,
    };

    private static WeekReviewTrainingResult TrainingResult(WeekReviewTraining training) => new()
    {
        TrainingDays = training.TrainingDays,
        WeeklyGoal = training.WeeklyGoal,
        Workouts = training.Workouts,
        Sets = training.Sets,
        VolumeKgRepetitions = Round(training.VolumeKg),
        PreviousVolumeKgRepetitions = Round(training.PreviousVolumeKg),
        VolumeChangePercent = training.VolumeChangePercent,
        NewRecords = training.Records
            .Select(item => new WeekReviewRecordResult(item.ExerciseId, item.ExerciseName, item.Kind, Round(item.Value)))
            .ToList(),
    };

    private static WeekReviewWeightResult WeightResult(WeekReviewWeight weight) => new(
        Round(weight.AverageWeightKg),
        Round(weight.ChangeKg),
        weight.WeighInDays,
        weight.Goal is { } goal
            ? new WeekReviewGoalResult(goal.Status, Round(goal.RemainingKg), Round(goal.OffsetFromTargetKg))
            : null);

    private static decimal Minutes(TimeSpan duration) => Round(duration.Ticks / TimeSpan.TicksPerSecond / 60m);

    private static decimal Round(decimal value) => TrainingStatistics.RoundForOutput(value);

    private static decimal? Round(decimal? value) => TrainingStatistics.RoundForOutput(value);
}

public sealed record TrainingTrendsResult(
    TrendPeriod Period,
    DateOnly From,
    DateOnly Through,
    string BucketSize,
    int Workouts,
    decimal WorkoutsPerWeek,
    decimal? AverageDurationMinutes,
    decimal TotalDurationMinutes,
    decimal VolumeKgRepetitions,
    int Sets,
    int Repetitions,
    decimal? RepetitionsPerSet,
    decimal? LatestBodyweightKg,
    IReadOnlyList<TrendBucketResult> Buckets);

public sealed record TrendBucketResult(
    DateOnly From,
    DateOnly Through,
    int Workouts,
    decimal TotalDurationMinutes,
    decimal? AverageDurationMinutes,
    decimal VolumeKgRepetitions,
    int Sets,
    int Repetitions,
    decimal? RepetitionsPerSet,
    decimal? AverageBodyweightKg);

public sealed record TrainingHeatmapResult(
    DateOnly From,
    DateOnly Through,
    int Weeks,
    int TrainingDays,
    int TotalMinutes,
    IReadOnlyList<decimal> QuartileBoundsMinutes,
    IReadOnlyList<TrainingHeatmapDayResult> Days);

public sealed record TrainingHeatmapDayResult(DateOnly Date, int Minutes, int Level);

public sealed record MuscleVolumeResult(
    IReadOnlyList<MuscleSetsResult> Muscles,
    IReadOnlyList<ExerciseReferenceResult> ExercisesWithoutMuscles);

public sealed record MuscleSetsResult(
    string Muscle,
    decimal Sets,
    MuscleLevel Level,
    IReadOnlyList<MuscleContributionResult> Exercises);

public sealed record MuscleContributionResult(
    Guid ExerciseId,
    string Name,
    MuscleRole Role,
    decimal WorkingSets,
    decimal WeightedSets);

public sealed record ExerciseReferenceResult(Guid ExerciseId, string Name);

/// <summary>The week review of one completed week; every area is null without data in the week.</summary>
public sealed class WeekReviewResult
{
    public required string AlgorithmVersion { get; init; }

    public required DateOnly WeekStart { get; init; }

    public required DateOnly WeekEnd { get; init; }

    public required bool HasData { get; init; }

    /// <summary>Reached weekly goals in a row through this week; null when no weekly goal applied in it.</summary>
    public WeekReviewStreakResult? WeekStreak { get; init; }

    public WeekReviewTrainingResult? Training { get; init; }

    public WeekReviewNutritionResult? Nutrition { get; init; }

    public WeekReviewWeightResult? Weight { get; init; }

    public WeekReviewCardioResult? Cardio { get; init; }

    public WeekReviewStepsResult? Steps { get; init; }

    public WeekReviewWaterResult? Water { get; init; }

    public required IReadOnlyList<string> Summary { get; init; }

    /// <summary>Seven days, Monday to Sunday; missing values are null.</summary>
    public required IReadOnlyList<WeekReviewDayResult> Days { get; init; }
}

/// <summary>Values of one local day; <see cref="Calories"/> and <see cref="Protein"/> are hit, missed or noTarget.</summary>
public sealed class WeekReviewDayResult
{
    public required DateOnly Date { get; init; }

    public required int Workouts { get; init; }

    public int? Kilocalories { get; init; }

    public int? ProteinGrams { get; init; }

    public string? Calories { get; init; }

    public string? Protein { get; init; }

    public int? Steps { get; init; }

    public int? CardioMinutes { get; init; }
}

public sealed class WeekReviewTrainingResult
{
    public required int TrainingDays { get; init; }

    public int? WeeklyGoal { get; init; }

    public required int Workouts { get; init; }

    public required int Sets { get; init; }

    public required decimal VolumeKgRepetitions { get; init; }

    public required decimal PreviousVolumeKgRepetitions { get; init; }

    public int? VolumeChangePercent { get; init; }

    public required IReadOnlyList<WeekReviewRecordResult> NewRecords { get; init; }
}

/// <summary>Weeks in a row with a reached goal; Paused when this week missed its goal and has a day of a break.</summary>
public sealed record WeekReviewStreakResult(int Weeks, bool Paused);

public sealed record WeekReviewRecordResult(Guid ExerciseId, string ExerciseName, RecordKind Kind, decimal Value);

public sealed record WeekReviewNutritionResult(
    int LoggedDays,
    int AverageKilocalories,
    int? AverageProteinGrams,
    int CaloriesTargetHitDays,
    int CaloriesTargetDays,
    int ProteinTargetHitDays,
    int ProteinTargetDays);

public sealed record WeekReviewWeightResult(
    decimal AverageWeightKg,
    decimal? ChangeKg,
    int WeighInDays,
    WeekReviewGoalResult? Goal);

public sealed record WeekReviewGoalResult(BodyGoalPace Status, decimal? RemainingKg, decimal? OffsetFromTargetKg);

public sealed record WeekReviewCardioResult(int Sessions, int TotalMinutes, int MinutesInTargetZone);

public sealed record WeekReviewStepsResult(int AverageSteps, int Days);

public sealed record WeekReviewWaterResult(int AverageMilliliters, int Days);
