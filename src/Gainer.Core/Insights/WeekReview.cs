using Gainer.Core.BodyTracking;
using Gainer.Core.Nutrition;

namespace Gainer.Core.Insights;

/// <summary>A check-in of a local day with its weight and steps, each optional.</summary>
public sealed record WeekReviewCheckIn(DateOnly Date, decimal? WeightKg, int? Steps);

/// <summary>A body goal with the local day it ended on (null while active).</summary>
public sealed record WeekReviewGoal(BodyGoalSnapshot Goal, DateOnly? EndedOn);

/// <summary>A cardio session with its time in the target zone (<see cref="Training.CardioAnalysis.TimeInZone"/>).</summary>
public sealed record WeekReviewCardioSession(DateTime StartedAtUtc, DateTime EndedAtUtc, TimeSpan TimeInZone, bool Deleted = false);

/// <summary>A value of a local day: steps of the daily activity or millilitres of water.</summary>
public sealed record WeekReviewDayValue(DateOnly Date, int Value);

/// <summary>Everything <see cref="WeekReviewCalculator.Compute"/> reads; all data belongs to one user.</summary>
public sealed class WeekReviewInput
{
    /// <summary>Monday of the week.</summary>
    public required DateOnly WeekStart { get; init; }

    public required TimeZoneInfo TimeZone { get; init; }

    /// <summary>All workouts; only counted ones (ended, not deleted) are read.</summary>
    public IReadOnlyCollection<TrainingWorkoutInput> Workouts { get; init; } = [];

    public IReadOnlyDictionary<Guid, ExerciseFactorInput> ExerciseFactors { get; init; } = new Dictionary<Guid, ExerciseFactorInput>();

    /// <summary>Display names of the exercises; a missing one falls back to the name in the latest workout of the week.</summary>
    public IReadOnlyDictionary<Guid, string> ExerciseNames { get; init; } = new Dictionary<Guid, string>();

    public int? WeeklyGoal { get; init; }

    public IReadOnlyCollection<NutritionAverageDayInput> NutritionDays { get; init; } = [];

    public IReadOnlyCollection<NutritionAverageTargetInput> NutritionTargets { get; init; } = [];

    /// <summary>Day kind of a day without a chosen kind, see <see cref="NutritionAverages"/>.</summary>
    public Func<DateOnly, NutritionDayKind> AutomaticDayKind { get; init; } = _ => NutritionDayKind.Training;

    public IReadOnlyCollection<WeekReviewCheckIn> CheckIns { get; init; } = [];

    public IReadOnlyCollection<WeekReviewGoal> BodyGoals { get; init; } = [];

    public IReadOnlyCollection<WeekReviewCardioSession> CardioSessions { get; init; } = [];

    /// <summary>Steps of the daily activity per local day.</summary>
    public IReadOnlyCollection<WeekReviewDayValue> DailySteps { get; init; } = [];

    /// <summary>Stored water per local day in ml.</summary>
    public IReadOnlyCollection<WeekReviewDayValue> Water { get; init; } = [];
}

public sealed record WeekReviewRecord(Guid ExerciseId, string ExerciseName, RecordKind Kind, decimal Value);

public sealed record WeekReviewTraining(
    int TrainingDays,
    int? WeeklyGoal,
    int Workouts,
    int Sets,
    decimal VolumeKg,
    decimal PreviousVolumeKg,
    int? VolumeChangePercent,
    IReadOnlyList<WeekReviewRecord> Records);

public sealed record WeekReviewNutrition(
    int LoggedDays,
    int AverageKilocalories,
    int? AverageProteinGrams,
    int CaloriesHitDays,
    int CaloriesTargetDays,
    int ProteinHitDays,
    int ProteinTargetDays);

/// <summary>Progress of the goal active on Sunday; <see cref="Maintain"/> and <see cref="HasTargetDate"/> pick the word.</summary>
public sealed record WeekReviewGoalStatus(
    BodyGoalPace Status,
    bool Maintain,
    bool HasTargetDate,
    decimal? RemainingKg,
    decimal? OffsetFromTargetKg);

public sealed record WeekReviewWeight(decimal AverageWeightKg, decimal? ChangeKg, int WeighInDays, WeekReviewGoalStatus? Goal);

public sealed record WeekReviewCardio(int Sessions, int TotalMinutes, int TargetMinutes);

public sealed record WeekReviewAverage(int Average, int Days);

/// <summary>A closed week; every area is null without data in the week, never zero.</summary>
public sealed class WeekReview
{
    public required DateOnly WeekStart { get; init; }

    public DateOnly WeekEnd => WeekStart.AddDays(6);

    public WeekReviewTraining? Training { get; init; }

    public WeekReviewNutrition? Nutrition { get; init; }

    public WeekReviewWeight? Weight { get; init; }

    public WeekReviewCardio? Cardio { get; init; }

    public WeekReviewAverage? Steps { get; init; }

    public WeekReviewAverage? Water { get; init; }

    public bool HasData =>
        Training is not null || Nutrition is not null || Weight is not null || Cardio is not null || Steps is not null ||
        Water is not null;
}

/// <summary>
/// The week review, version <see cref="AlgorithmVersion"/>; a pure function. The app computes the same in
/// week_review.dart; both are checked against contracts/fixtures/week-review.json.
/// </summary>
public static class WeekReviewCalculator
{
    public const string AlgorithmVersion = "week-review-v1";

    public static WeekReview Compute(WeekReviewInput input)
    {
        ArgumentNullException.ThrowIfNull(input);
        if (input.WeekStart.DayOfWeek != DayOfWeek.Monday)
        {
            throw new ArgumentException("The week starts on a Monday.", nameof(input));
        }

        return new WeekReview
        {
            WeekStart = input.WeekStart,
            Training = Training(input),
            Nutrition = Nutrition(input),
            Weight = Weight(input),
            Cardio = Cardio(input),
            Steps = Steps(input),
            Water = Average(input.Water, input.WeekStart),
        };
    }

    private static bool InWeek(DateOnly date, DateOnly weekStart) => date >= weekStart && date <= weekStart.AddDays(6);

    private static WeekReviewTraining? Training(WeekReviewInput input)
    {
        DateOnly start = input.WeekStart;
        TrainingWorkoutInput[] counted = input.Workouts.Where(TrainingStatistics.IsCounted).ToArray();
        TrainingWorkoutInput[] week = counted
            .Where(workout => InWeek(LocalDays.DateOf(workout.StartedAtUtc, input.TimeZone), start))
            .ToArray();
        if (week.Length == 0) return null;

        CheckInWeight[] weights = input.CheckIns
            .Where(item => item.WeightKg is > 0)
            .Select(item => new CheckInWeight(item.Date, item.WeightKg!.Value))
            .ToArray();
        IReadOnlyList<WorkoutTrendEntry> entries = TrainingTrends.Entries(
            counted, weights, input.ExerciseFactors, input.TimeZone, includeWarmups: false);
        WorkoutTrendEntry[] thisWeek = entries.Where(entry => InWeek(entry.Day, start)).ToArray();
        decimal volume = thisWeek.Sum(entry => entry.VolumeKg);
        decimal previous = entries.Where(entry => InWeek(entry.Day, start.AddDays(-7))).Sum(entry => entry.VolumeKg);
        int? change = previous == 0
            ? null
            : (int)decimal.Round((volume - previous) * 100m / previous, 0, MidpointRounding.AwayFromZero);

        return new WeekReviewTraining(
            thisWeek.Select(entry => entry.Day).Distinct().Count(),
            input.WeeklyGoal,
            thisWeek.Length,
            thisWeek.Sum(entry => entry.SetCount),
            volume,
            previous,
            change,
            Records(input, counted, week, weights));
    }

    /// <summary>Record events of the week with an earlier value of the same kind, the highest per exercise and kind.</summary>
    private static List<WeekReviewRecord> Records(
        WeekReviewInput input,
        TrainingWorkoutInput[] counted,
        TrainingWorkoutInput[] week,
        CheckInWeight[] weights)
    {
        HashSet<Guid> weekIds = week.Select(workout => workout.WorkoutId).ToHashSet();
        var records = new List<WeekReviewRecord>();
        foreach (Guid exerciseId in week.SelectMany(workout => workout.Exercises).Select(block => block.SourceExerciseId).Distinct())
        {
            ExerciseRecords history = TrainingStatistics
                .History(exerciseId, counted, weights, input.ExerciseFactors, input.TimeZone)
                .Records();
            string name = ExerciseName(input, week, exerciseId);
            foreach (RecordKind kind in Enum.GetValues<RecordKind>())
            {
                decimal? best = history.Events(kind)
                    .Skip(1)
                    .Where(item => weekIds.Contains(item.WorkoutId))
                    .Select(item => (decimal?)item.Value)
                    .Max();
                if (best is { } value) records.Add(new WeekReviewRecord(exerciseId, name, kind, value));
            }
        }

        return records
            .OrderBy(item => item.ExerciseName, StringComparer.Ordinal)
            .ThenBy(item => item.Kind)
            .ToList();
    }

    private static string ExerciseName(WeekReviewInput input, TrainingWorkoutInput[] week, Guid exerciseId) =>
        input.ExerciseNames.TryGetValue(exerciseId, out string? name)
            ? name
            : week.OrderBy(workout => workout.StartedAtUtc)
                .SelectMany(workout => workout.Exercises)
                .Where(block => block.SourceExerciseId == exerciseId)
                .Select(block => block.Name)
                .OfType<string>()
                .LastOrDefault() ?? string.Empty;

    private static WeekReviewNutrition? Nutrition(WeekReviewInput input)
    {
        var logged = new List<(DateOnly Date, NutritionTotals Totals, NutritionDayKind? Kind)>();
        foreach (IGrouping<DateOnly, NutritionAverageDayInput> group in input.NutritionDays
            .Where(day => InWeek(day.Date, input.WeekStart))
            .GroupBy(day => day.Date))
        {
            NutritionAverageDayInput day = group.Last();
            if (day.Totals is { } totals) logged.Add((day.Date, totals, day.DayKind));
        }
        if (logged.Count == 0) return null;

        int caloriesHit = 0, caloriesTargets = 0, proteinHit = 0, proteinTargets = 0;
        foreach ((DateOnly date, NutritionTotals totals, NutritionDayKind? kind) in logged)
        {
            NutritionDayKind Automatic() => input.AutomaticDayKind(date);
            if (NutritionAverages.TargetOn(input.NutritionTargets, date, kind, Automatic) is { } kcalTarget)
            {
                caloriesTargets++;
                if (NutritionAverages.IsWithin(totals.Kilocalories, kcalTarget)) caloriesHit++;
            }
            if (NutritionAverages.ProteinTargetOn(input.NutritionTargets, date, kind, Automatic) is { } proteinTarget)
            {
                proteinTargets++;
                if (totals.ProteinGrams is { } protein && protein >= proteinTarget * 0.9m) proteinHit++;
            }
        }

        decimal[] proteins = logged.Select(day => day.Totals.ProteinGrams).OfType<decimal>().ToArray();
        return new WeekReviewNutrition(
            logged.Count,
            RoundWhole(logged.Average(day => day.Totals.Kilocalories)),
            proteins.Length == 0 ? null : RoundWhole(proteins.Average()),
            caloriesHit,
            caloriesTargets,
            proteinHit,
            proteinTargets);
    }

    private static WeekReviewWeight? Weight(WeekReviewInput input)
    {
        WeightPoint[] weights = input.CheckIns
            .Where(item => item.WeightKg is > 0)
            .Select(item => new WeightPoint(item.Date, item.WeightKg!.Value))
            .ToArray();
        decimal[] week = DayMaxima(weights, input.WeekStart);
        if (week.Length == 0) return null;

        decimal[] previous = DayMaxima(weights, input.WeekStart.AddDays(-7));
        decimal average = week.Average();
        DateOnly sunday = input.WeekStart.AddDays(6);
        WeekReviewGoal? active = input.BodyGoals
            .Where(item => item.Goal.StartDate <= sunday && (item.EndedOn is null || item.EndedOn > sunday))
            .OrderBy(item => item.Goal.StartDate)
            .LastOrDefault();
        WeekReviewGoalStatus? goal = null;
        if (active is not null && BodyGoalProgressCalculator.Evaluate(active.Goal, weights, sunday) is { } progress)
        {
            goal = new WeekReviewGoalStatus(
                progress.Status,
                active.Goal.Kind == BodyGoalKind.Maintain || active.Goal.StartWeightKg == active.Goal.TargetWeightKg,
                active.Goal.TargetDate is not null,
                progress.RemainingKg,
                progress.OffsetFromTargetKg);
        }

        return new WeekReviewWeight(
            average,
            previous.Length == 0 ? null : average - previous.Average(),
            week.Length,
            goal);
    }

    /// <summary>The highest weight per local day of the week starting on <paramref name="weekStart"/>.</summary>
    private static decimal[] DayMaxima(IEnumerable<WeightPoint> weights, DateOnly weekStart) => weights
        .Where(item => InWeek(item.Date, weekStart))
        .GroupBy(item => item.Date)
        .Select(group => group.Max(item => item.WeightKg))
        .ToArray();

    private static WeekReviewCardio? Cardio(WeekReviewInput input)
    {
        WeekReviewCardioSession[] sessions = input.CardioSessions
            .Where(item => !item.Deleted && InWeek(LocalDays.DateOf(item.StartedAtUtc, input.TimeZone), input.WeekStart))
            .ToArray();
        if (sessions.Length == 0) return null;

        long seconds = sessions.Sum(item => (item.EndedAtUtc - item.StartedAtUtc).Ticks / TimeSpan.TicksPerSecond);
        long inZone = sessions.Sum(item => item.TimeInZone.Ticks / TimeSpan.TicksPerSecond);
        return new WeekReviewCardio(sessions.Length, Minutes(seconds), Minutes(inZone));
    }

    /// <summary>Whole minutes, half a minute rounds up, as the app's cardio statistics.</summary>
    private static int Minutes(long seconds) => (int)((seconds + 30) / 60);

    private static WeekReviewAverage? Steps(WeekReviewInput input)
    {
        IEnumerable<WeekReviewDayValue> fromCheckIns = input.CheckIns
            .Where(item => item.Steps is not null)
            .Select(item => new WeekReviewDayValue(item.Date, item.Steps!.Value));
        return Average(input.DailySteps.Concat(fromCheckIns), input.WeekStart);
    }

    /// <summary>Average over the days of the week with a value (the highest per day); 0 is a value.</summary>
    private static WeekReviewAverage? Average(IEnumerable<WeekReviewDayValue> values, DateOnly weekStart)
    {
        int[] days = values
            .Where(item => InWeek(item.Date, weekStart))
            .GroupBy(item => item.Date)
            .Select(group => group.Max(item => item.Value))
            .ToArray();
        return days.Length == 0 ? null : new WeekReviewAverage(RoundWhole(days.Sum(day => (decimal)day) / days.Length), days.Length);
    }

    private static int RoundWhole(decimal value) => (int)decimal.Round(value, 0, MidpointRounding.AwayFromZero);
}
