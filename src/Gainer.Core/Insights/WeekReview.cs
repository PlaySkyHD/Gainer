using Gainer.Core.BodyTracking;
using Gainer.Core.Nutrition;

namespace Gainer.Core.Insights;

/// <summary>A check-in of a local day with its weight and steps, each optional.</summary>
public sealed record WeekReviewCheckIn(DateOnly Date, decimal? WeightKg, int? Steps);

/// <summary>A body goal with the local day it ended on (null while active).</summary>
public sealed record WeekReviewGoal(BodyGoalSnapshot Goal, DateOnly? EndedOn);

/// <summary>
/// A cardio session with its time in the target zone (<see cref="Training.CardioAnalysis.TimeInZone"/>) and the sum of
/// its pauses; its duration is the active time.
/// </summary>
public sealed record WeekReviewCardioSession(
    DateTime StartedAtUtc, DateTime EndedAtUtc, TimeSpan TimeInZone, bool Deleted = false, long PausedSeconds = 0);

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

    /// <summary>The weekly goal that applied at the end of the week (<see cref="Training.WeekStreak.GoalOf"/>).</summary>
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

    /// <summary>
    /// Active energy per local day for the activity adjustment of the kcal target; <see cref="NutritionDays"/> then
    /// also holds the 29 days before the week for their chosen day kinds.
    /// </summary>
    public IReadOnlyDictionary<DateOnly, int> ActiveEnergyKcal { get; init; } = new Dictionary<DateOnly, int>();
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

/// <summary>Whether a logged day met its target; <see cref="NoTarget"/> when the day has none.</summary>
public enum WeekReviewTargetStatus
{
    Hit,
    Missed,
    NoTarget,
}

/// <summary>Values of one local day of the week; a missing value is null, never zero.</summary>
public sealed class WeekReviewDay
{
    public required DateOnly Date { get; init; }

    /// <summary>Workouts of the day counted as in <see cref="WeekReviewTraining.Workouts"/>; 0 means none.</summary>
    public int Workouts { get; init; }

    public int? Kilocalories { get; init; }

    public int? ProteinGrams { get; init; }

    public WeekReviewTargetStatus? Calories { get; init; }

    public WeekReviewTargetStatus? Protein { get; init; }

    /// <summary>The higher of daily activity and check-in; 0 is a value.</summary>
    public int? Steps { get; init; }

    public int? CardioMinutes { get; init; }
}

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

    /// <summary>Seven days, Monday to Sunday, also without data.</summary>
    public IReadOnlyList<WeekReviewDay> Days { get; init; } = [];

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
    public const string AlgorithmVersion = "week-review-v2";

    public static WeekReview Compute(WeekReviewInput input)
    {
        ArgumentNullException.ThrowIfNull(input);
        if (input.WeekStart.DayOfWeek != DayOfWeek.Monday)
        {
            throw new ArgumentException("The week starts on a Monday.", nameof(input));
        }

        TrainingData training = TrainingData.Of(input);
        List<LoggedDay> logged = LoggedDays(input);
        Dictionary<DateOnly, int> steps = ValuePerDay(StepValues(input), input.WeekStart);
        return new WeekReview
        {
            WeekStart = input.WeekStart,
            Training = Training(input, training),
            Nutrition = Nutrition(logged),
            Weight = Weight(input),
            Cardio = Cardio(input),
            Steps = Average(steps),
            Water = Average(ValuePerDay(input.Water, input.WeekStart)),
            Days = Days(input, training, logged, steps),
        };
    }

    /// <summary>Counted workouts, their check-in weights and trend entries, shared by the training area and the days.</summary>
    private sealed record TrainingData(
        TrainingWorkoutInput[] Counted,
        TrainingWorkoutInput[] Week,
        CheckInWeight[] Weights,
        IReadOnlyList<WorkoutTrendEntry> Entries)
    {
        public static TrainingData Of(WeekReviewInput input)
        {
            TrainingWorkoutInput[] counted = input.Workouts.Where(TrainingStatistics.IsCounted).ToArray();
            TrainingWorkoutInput[] week = counted
                .Where(workout => InWeek(LocalDays.DateOf(workout.StartedAtUtc, input.TimeZone), input.WeekStart))
                .ToArray();
            if (week.Length == 0) return new TrainingData(counted, week, [], []);

            CheckInWeight[] weights = input.CheckIns
                .Where(item => item.WeightKg is > 0)
                .Select(item => new CheckInWeight(item.Date, item.WeightKg!.Value))
                .ToArray();
            IReadOnlyList<WorkoutTrendEntry> entries = TrainingTrends.Entries(
                counted, weights, input.ExerciseFactors, input.TimeZone, includeWarmups: false);
            return new TrainingData(counted, week, weights, entries);
        }
    }

    /// <summary>A logged nutrition day with its target statuses, shared by the nutrition area and the days.</summary>
    private sealed record LoggedDay(
        DateOnly Date,
        NutritionTotals Totals,
        WeekReviewTargetStatus Calories,
        WeekReviewTargetStatus Protein);

    private static List<WeekReviewDay> Days(
        WeekReviewInput input,
        TrainingData training,
        List<LoggedDay> logged,
        Dictionary<DateOnly, int> steps)
    {
        Dictionary<DateOnly, int> workouts = training.Entries
            .Where(entry => InWeek(entry.Day, input.WeekStart))
            .GroupBy(entry => entry.Day)
            .ToDictionary(group => group.Key, group => group.Count());
        Dictionary<DateOnly, LoggedDay> nutrition = logged.ToDictionary(day => day.Date);
        Dictionary<DateOnly, int> cardio = WeekSessions(input)
            .GroupBy(item => LocalDays.DateOf(item.StartedAtUtc, input.TimeZone))
            .ToDictionary(group => group.Key, group => Minutes(group.Sum(Seconds)));
        return Enumerable.Range(0, 7)
            .Select(offset => input.WeekStart.AddDays(offset))
            .Select(date =>
            {
                LoggedDay? day = nutrition.GetValueOrDefault(date);
                return new WeekReviewDay
                {
                    Date = date,
                    Workouts = workouts.GetValueOrDefault(date),
                    Kilocalories = day is null ? null : RoundWhole(day.Totals.Kilocalories),
                    ProteinGrams = day?.Totals.ProteinGrams is { } protein ? RoundWhole(protein) : null,
                    Calories = day?.Calories,
                    Protein = day?.Protein,
                    Steps = steps.TryGetValue(date, out int value) ? value : null,
                    CardioMinutes = cardio.TryGetValue(date, out int minutes) ? minutes : null,
                };
            })
            .ToList();
    }

    private static bool InWeek(DateOnly date, DateOnly weekStart) => date >= weekStart && date <= weekStart.AddDays(6);

    private static WeekReviewTraining? Training(WeekReviewInput input, TrainingData training)
    {
        DateOnly start = input.WeekStart;
        if (training.Week.Length == 0) return null;

        IReadOnlyList<WorkoutTrendEntry> entries = training.Entries;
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
            Records(input, training.Counted, training.Week, training.Weights));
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

    /// <summary>Days of the week with totals (the last entry per date) and their kcal and protein status.</summary>
    private static List<LoggedDay> LoggedDays(WeekReviewInput input)
    {
        ActivityAdjustmentDays activity = NutritionAverages.AdjustmentDays(
            input.NutritionTargets, LastPerDate(input.NutritionDays), input.AutomaticDayKind, input.ActiveEnergyKcal);
        var logged = new List<LoggedDay>();
        foreach (IGrouping<DateOnly, NutritionAverageDayInput> group in input.NutritionDays
            .Where(day => InWeek(day.Date, input.WeekStart))
            .GroupBy(day => day.Date)
            .OrderBy(group => group.Key))
        {
            NutritionAverageDayInput day = group.Last();
            if (day.Totals is not { } totals) continue;

            DateOnly date = day.Date;
            NutritionDayKind Automatic() => input.AutomaticDayKind(date);
            WeekReviewTargetStatus calories = NutritionAverages.TargetOn(input.NutritionTargets, date, day.DayKind, Automatic) switch
            {
                null => WeekReviewTargetStatus.NoTarget,
                decimal target => Status(NutritionAverages.IsWithin(
                    totals.Kilocalories, activity.On(date).ApplyToKilocalories(target))),
            };
            WeekReviewTargetStatus protein = NutritionAverages.ProteinTargetOn(input.NutritionTargets, date, day.DayKind, Automatic) switch
            {
                null => WeekReviewTargetStatus.NoTarget,
                decimal target => Status(totals.ProteinGrams is { } grams && grams >= target * 0.9m),
            };
            logged.Add(new LoggedDay(date, totals, calories, protein));
        }

        return logged;
    }

    private static IEnumerable<NutritionAverageDayInput> LastPerDate(IEnumerable<NutritionAverageDayInput> days) =>
        days.GroupBy(day => day.Date).Select(group => group.Last());

    private static WeekReviewTargetStatus Status(bool hit) => hit ? WeekReviewTargetStatus.Hit : WeekReviewTargetStatus.Missed;

    private static WeekReviewNutrition? Nutrition(List<LoggedDay> logged)
    {
        if (logged.Count == 0) return null;

        decimal[] proteins = logged.Select(day => day.Totals.ProteinGrams).OfType<decimal>().ToArray();
        return new WeekReviewNutrition(
            logged.Count,
            RoundWhole(logged.Average(day => day.Totals.Kilocalories)),
            proteins.Length == 0 ? null : RoundWhole(proteins.Average()),
            logged.Count(day => day.Calories == WeekReviewTargetStatus.Hit),
            logged.Count(day => day.Calories != WeekReviewTargetStatus.NoTarget),
            logged.Count(day => day.Protein == WeekReviewTargetStatus.Hit),
            logged.Count(day => day.Protein != WeekReviewTargetStatus.NoTarget));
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

    private static WeekReviewCardioSession[] WeekSessions(WeekReviewInput input) => input.CardioSessions
        .Where(item => !item.Deleted && InWeek(LocalDays.DateOf(item.StartedAtUtc, input.TimeZone), input.WeekStart))
        .ToArray();

    private static long Seconds(WeekReviewCardioSession session) =>
        (session.EndedAtUtc - session.StartedAtUtc - TimeSpan.FromSeconds(session.PausedSeconds)).Ticks / TimeSpan.TicksPerSecond;

    private static WeekReviewCardio? Cardio(WeekReviewInput input)
    {
        WeekReviewCardioSession[] sessions = WeekSessions(input);
        if (sessions.Length == 0) return null;

        long seconds = sessions.Sum(Seconds);
        long inZone = sessions.Sum(item => item.TimeInZone.Ticks / TimeSpan.TicksPerSecond);
        return new WeekReviewCardio(sessions.Length, Minutes(seconds), Minutes(inZone));
    }

    /// <summary>Whole minutes, half a minute rounds up, as the app's cardio statistics.</summary>
    private static int Minutes(long seconds) => (int)((seconds + 30) / 60);

    /// <summary>Steps of the daily activity and the check-ins.</summary>
    private static IEnumerable<WeekReviewDayValue> StepValues(WeekReviewInput input) => input.DailySteps.Concat(input.CheckIns
        .Where(item => item.Steps is not null)
        .Select(item => new WeekReviewDayValue(item.Date, item.Steps!.Value)));

    /// <summary>The highest value per day of the week starting on <paramref name="weekStart"/>; 0 is a value.</summary>
    private static Dictionary<DateOnly, int> ValuePerDay(IEnumerable<WeekReviewDayValue> values, DateOnly weekStart) => values
        .Where(item => InWeek(item.Date, weekStart))
        .GroupBy(item => item.Date)
        .ToDictionary(group => group.Key, group => group.Max(item => item.Value));

    /// <summary>Average over the days with a value.</summary>
    private static WeekReviewAverage? Average(Dictionary<DateOnly, int> days) => days.Count == 0
        ? null
        : new WeekReviewAverage(RoundWhole(days.Values.Sum(day => (decimal)day) / days.Count), days.Count);

    private static int RoundWhole(decimal value) => (int)decimal.Round(value, 0, MidpointRounding.AwayFromZero);
}
