using System.Globalization;
using Gainer.Core.Insights;
using Gainer.Core.Training;

namespace Gainer.Core.Sharing;

/// <summary>Everything the week part of a share snapshot reads; all data belongs to one user.</summary>
public sealed record ShareWeekInput
{
    /// <summary>The input of the week review for the same week: records, previous week, steps and weights.</summary>
    public required WeekReviewInput Review { get; init; }

    /// <summary>Workouts, nutrition and cardio of the seven days.</summary>
    public required SharePeriodData Period { get; init; }
}

/// <summary>
/// Maps a completed week to its part of the share snapshot. Records and the volume against the previous week come from
/// <see cref="WeekReviewCalculator" />; without body weight it runs a second time without the exercises with a body
/// weight share, and their records keep only repetitions. Days without entries are missing, never zero.
/// </summary>
public static class ShareWeekSnapshots
{
    /// <summary>The kcal status of a day: within ±5 % of the target.</summary>
    public static string? Status(SharedMacros? intake, SharedMacros? target)
    {
        if (intake is null || target is not { Kcal: > 0 })
        {
            return null;
        }

        decimal deviation = intake.Kcal - target.Kcal;
        if (Math.Abs(deviation) * 20m <= target.Kcal)
        {
            return "within";
        }

        return deviation < 0 ? "below" : "above";
    }

    public static SharedWeek Build(ShareWeekInput input)
    {
        ArgumentNullException.ThrowIfNull(input);
        SharePeriodData data = input.Period;
        DateOnly monday = input.Review.WeekStart;
        bool withBodyweight = data.Include.BodyWeight;
        WeekReview review = WeekReviewCalculator.Compute(input.Review);
        WeekReview volume = withBodyweight ? review : WeekReviewCalculator.Compute(WithoutBodyweight(input.Review));
        decimal? weightKg = withBodyweight ? review.Weight?.AverageWeightKg : null;
        IReadOnlyList<SharePeriodWorkout> workouts = data.Training.Workouts;
        return new SharedWeek
        {
            Start = monday,
            Number = SharePeriods.IsoWeek(monday),
            StrengthWorkouts = workouts.Count,
            StrengthMinutes = workouts.Sum(SharePeriods.Minutes),
            VolumeKg = workouts.Count == 0 ? null : TrainingStatistics.RoundForOutput(volume.Training?.VolumeKg ?? 0m),
            PreviousVolumeKg = volume.Training is { PreviousVolumeKg: > 0 } previous
                ? TrainingStatistics.RoundForOutput(previous.PreviousVolumeKg)
                : null,
            VolumeChangePercent = volume.Training?.VolumeChangePercent,
            VolumeWithoutBodyweight = workouts.Any(item => SharePeriods.LeavesOutBodyweight(item, data.Training, withBodyweight)),
            Cardio = SharePeriods.CardioTotals(data.Cardio),
            AverageSteps = review.Steps?.Average,
            Nutrition = SharePeriods.Nutrition(data.Nutrition, 7, weightKg),
            Records = Records(input, review),
            Days = Days(data, review),
            Explained = Explained(data),
            Muscles = ShareWorkoutSnapshots.Muscles(
                workouts.Select(MuscleInput).ToArray(),
                data.Training.MuscleExercises,
                LocalDays.StartOfDayUtc(monday, data.TimeZone),
                LocalDays.StartOfDayUtc(monday.AddDays(7), data.TimeZone)),
            ProteinSources = data.Include.Meals ? SharePeriods.ProteinSources(data.Nutrition) : null,
            Units = SharePeriods.Units(data),
        };
    }

    /// <summary>A copy of the review input whose workouts lack the blocks with a body weight share.</summary>
    private static WeekReviewInput WithoutBodyweight(WeekReviewInput input) => new()
    {
        WeekStart = input.WeekStart,
        TimeZone = input.TimeZone,
        Workouts = input.Workouts
            .Select(workout => workout with
            {
                Exercises = workout.Exercises
                    .Where(block => !SharePeriods.HasBodyweightShare(block.SourceExerciseId, block.ExerciseType, input.ExerciseFactors))
                    .ToArray(),
            })
            .ToArray(),
        ExerciseFactors = input.ExerciseFactors,
        ExerciseNames = input.ExerciseNames,
        CheckIns = input.CheckIns,
    };

    /// <summary>
    /// The week's records, 1RM first. Without body weight, exercises with a body weight share keep only repetition
    /// records, as on a shared workout.
    /// </summary>
    private static SharedRecord[] Records(ShareWeekInput input, WeekReview review)
    {
        bool withBodyweight = input.Period.Include.BodyWeight;
        Dictionary<Guid, ExerciseType> types = input.Review.Workouts
            .SelectMany(workout => workout.Exercises)
            .GroupBy(block => block.SourceExerciseId)
            .ToDictionary(group => group.Key, group => group.First().ExerciseType);
        return (review.Training?.Records ?? [])
            .Where(record => withBodyweight || record.Kind == RecordKind.MaxRepetitions ||
                !SharePeriods.HasBodyweightShare(
                    record.ExerciseId,
                    types.GetValueOrDefault(record.ExerciseId),
                    input.Review.ExerciseFactors))
            .OrderBy(record => record.Kind == RecordKind.EstimatedOneRepMax ? 0 : 1)
            .ThenBy(record => record.ExerciseName, StringComparer.Ordinal)
            .Select(record => new SharedRecord(
                record.ExerciseName,
                ShareWorkoutSnapshots.RecordKindName(record.Kind),
                TrainingStatistics.RoundForOutput(record.Value)))
            .ToArray();
    }

    private static SharedWeekDay[] Days(SharePeriodData data, WeekReview review)
    {
        Dictionary<DateOnly, SharePeriodNutritionDay> nutrition = data.Nutrition.ToDictionary(day => day.Date);
        return review.Days.Select(day =>
        {
            SharePeriodNutritionDay? logged = nutrition.GetValueOrDefault(day.Date);
            int[] cardio = data.Cardio
                .Where(item => LocalDays.DateOf(item.StartedAtUtc, data.TimeZone) == day.Date)
                .Select(item => item.DurationMinutes)
                .ToArray();
            return new SharedWeekDay
            {
                Date = day.Date,
                Workouts = data.Training.Workouts.Count(item => LocalDays.DateOf(item.StartedAtUtc, data.TimeZone) == day.Date),
                CardioMinutes = cardio.Length == 0 ? null : cardio.Sum(),
                Intake = logged?.Totals,
                Target = logged?.Target,
                Status = Status(logged?.Totals, logged?.Target),
                ProteinHit = logged is null ? null : SharePeriods.ProteinHitOrNull(logged),
                Steps = day.Steps,
            };
        }).ToArray();
    }

    /// <summary>The lines of "Kurz erklärt"; null without logged days.</summary>
    public static SharedWeekExplained? Explained(SharePeriodData data)
    {
        ArgumentNullException.ThrowIfNull(data);
        IReadOnlyList<SharePeriodNutritionDay> days = data.Nutrition;
        if (SharePeriods.Average(days.Select(day => day.Totals).ToArray()) is not { } average)
        {
            return null;
        }

        SharedMacros? target = SharePeriods.Average(days.Select(day => day.Target).OfType<SharedMacros>().ToArray());
        return new SharedWeekExplained
        {
            Calories = Calories(days, average, target),
            Protein = average.ProteinGrams is { } protein
                ? new SharedProteinNote(
                    protein,
                    target?.ProteinGrams,
                    days.Where(day => SharePeriods.ProteinHitOrNull(day) == false)
                        .Select(day => new SharedDayValue(day.Date, SharePeriods.Round(day.Totals.ProteinGrams ?? 0m)))
                        .ToArray())
                : null,
            Carbs = average.CarbsGrams is { } carbs ? Carbs(data, carbs) : null,
            Fat = average.FatGrams is { } fat ? new SharedFatNote(fat, target?.FatGrams) : null,
            Logged = Logged(days),
        };
    }

    private static SharedCaloriesNote Calories(
        IReadOnlyList<SharePeriodNutritionDay> days,
        SharedMacros average,
        SharedMacros? target)
    {
        const decimal kcalPerKilogram = 7700m;
        SharePeriodNutritionDay[] withTarget = days.Where(day => day.Target is { Kcal: > 0 }).ToArray();
        decimal? deviation = withTarget.Length == 0
            ? null
            : SharePeriods.Round(withTarget.Sum(day => day.Totals.Kcal - day.Target!.Kcal));
        int? bodyFat = deviation is { } kcal
            ? (int)(decimal.Round(Math.Abs(kcal) / kcalPerKilogram * 100m, 0, MidpointRounding.AwayFromZero) * 10m)
            : null;
        return new SharedCaloriesNote(average.Kcal, target?.Kcal, deviation, bodyFat);
    }

    private static SharedCarbsNote? Carbs(SharePeriodData data, decimal average)
    {
        SharePeriodNutritionDay? peak = data.Nutrition
            .Where(day => day.Totals.CarbsGrams is not null)
            .OrderByDescending(day => day.Totals.CarbsGrams)
            .ThenBy(day => day.Date)
            .FirstOrDefault();
        if (peak is null) return null;

        string[] workouts = data.Training.Workouts
            .Where(item => LocalDays.DateOf(item.StartedAtUtc, data.TimeZone) == peak.Date)
            .OrderBy(item => item.StartedAtUtc)
            .Select(item => item.Title)
            .ToArray();
        return new SharedCarbsNote(
            average,
            new SharedDayValue(peak.Date, SharePeriods.Round(peak.Totals.CarbsGrams!.Value)),
            workouts);
    }

    /// <summary>Logged days, distinct meals per day and the median first and last time of a day.</summary>
    private static SharedLoggedNote? Logged(IReadOnlyList<SharePeriodNutritionDay> days)
    {
        SharePeriodNutritionDay[] withEntries = days.Where(day => day.Entries.Count > 0).ToArray();
        if (withEntries.Length == 0) return null;

        decimal meals = (decimal)withEntries.Average(day => day.Entries.Select(item => item.Meal).Distinct().Count());
        return new SharedLoggedNote(
            days.Count,
            decimal.Round(meals, 1, MidpointRounding.AwayFromZero),
            MedianTime(withEntries.Select(day => day.Entries.Min(item => Minute(item.Time)))),
            MedianTime(withEntries.Select(day => day.Entries.Max(item => Minute(item.Time)))));
    }

    private static MuscleWorkoutInput MuscleInput(SharePeriodWorkout workout) => new(
        workout.StartedAtUtc,
        workout.EndedAtUtc,
        null,
        workout.Exercises
            .Select(block => new MuscleBlockInput(
                block.SourceExerciseId,
                block.Name,
                block.Type,
                block.Sets.Select(set => new TrainingSetInput(set.Type, set.WeightKg, set.Reps, set.Rir)).ToArray()))
            .ToArray());

    private static int Minute(string time) =>
        TimeOnly.TryParseExact(time, "HH:mm", CultureInfo.InvariantCulture, DateTimeStyles.None, out TimeOnly parsed) ? parsed.Hour * 60 + parsed.Minute : 0;

    /// <summary>The median minute as HH:mm; with an even count the mean of the middle two, rounded half up.</summary>
    private static string MedianTime(IEnumerable<int> minutes)
    {
        int[] sorted = minutes.Order().ToArray();
        int middle = sorted.Length / 2;
        int median = sorted.Length % 2 == 1
            ? sorted[middle]
            : (sorted[middle - 1] + sorted[middle] + 1) / 2;
        return string.Create(CultureInfo.InvariantCulture, $"{median / 60:00}:{median % 60:00}");
    }
}
