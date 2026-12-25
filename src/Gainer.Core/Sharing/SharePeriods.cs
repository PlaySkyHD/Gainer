using System.Globalization;
using Gainer.Core.Insights;
using Gainer.Core.Nutrition;
using Gainer.Core.Training;

namespace Gainer.Core.Sharing;

/// <summary>A completed, not deleted strength workout of a shared week or month with its energy from #820.</summary>
public sealed record SharePeriodWorkout
{
    public required Guid WorkoutId { get; init; }
    public required string Title { get; init; }
    public required DateTime StartedAtUtc { get; init; }
    public required DateTime EndedAtUtc { get; init; }
    public decimal? EnergyKcal { get; init; }
    public string? EnergyMethod { get; init; }
    public required IReadOnlyList<ShareExerciseInput> Exercises { get; init; }
}

/// <summary>
/// The strength training of a period, loaded by <see cref="IShareTrainingSource.PeriodAsync" /> for one user: the
/// workouts that started in the period, the factors and muscles of their exercises and the check-in weights up to the
/// last day for the effective weight.
/// </summary>
public sealed record SharePeriodTraining
{
    public required IReadOnlyList<SharePeriodWorkout> Workouts { get; init; }
    public required IReadOnlyDictionary<Guid, ExerciseFactorInput> Factors { get; init; }
    public required IReadOnlyList<CheckInWeight> CheckIns { get; init; }
    public required IReadOnlyDictionary<Guid, MuscleExerciseInput> MuscleExercises { get; init; }
}

/// <summary>
/// A logged day of the period: totals, the applied target (with activity adjustment) as the page may show it and the
/// entries. <see cref="TargetMacrosHidden" /> says the target's macros are left out (#931).
/// </summary>
public sealed record SharePeriodNutritionDay(
    DateOnly Date,
    SharedMacros Totals,
    SharedMacros? Target,
    IReadOnlyList<SharePeriodFood> Entries,
    bool TargetMacrosHidden = false);

/// <summary>A logged food; <see cref="Time" /> is the local time or the default time of its meal.</summary>
public sealed record SharePeriodFood(string Product, MealType Meal, string Time, decimal? ProteinGrams);

/// <summary>A cardio session of the period with its energy from #820.</summary>
public sealed record SharePeriodCardio
{
    public required DateTime StartedAtUtc { get; init; }
    public required string ActivityType { get; init; }
    public required string ActivityLabel { get; init; }
    public required int DurationMinutes { get; init; }
    public decimal? DistanceKm { get; init; }
    public decimal? EnergyKcal { get; init; }
    public string? EnergyMethod { get; init; }
}

/// <summary>The data of a shared week or month apart from what only one of them needs.</summary>
public sealed record SharePeriodData
{
    public required SharePeriodTraining Training { get; init; }

    /// <summary>Logged days only; a day without entries is missing, never zero.</summary>
    public required IReadOnlyList<SharePeriodNutritionDay> Nutrition { get; init; }

    public required IReadOnlyList<SharePeriodCardio> Cardio { get; init; }
    public required ShareLinkInclude Include { get; init; }
    public required TimeZoneInfo TimeZone { get; init; }
}

/// <summary>Rules shared by the week and the month: body weight exclusion, volume, units, cardio and nutrition.</summary>
public static class SharePeriods
{
    public const int ProteinSourceCount = 8;
    private const string RunningType = "Running";

    /// <summary>Whether a record of this kind can contain body weight.</summary>
    public static bool ShowsBodyweight(RecordKind kind) =>
        kind is RecordKind.MaxWeight or RecordKind.EstimatedOneRepMax or RecordKind.Volume;

    /// <summary>
    /// Whether the exercise moves a share of the body weight; such exercises leave volume and 1RM without body weight.
    /// Exercises measured in time or carries never count body weight.
    /// </summary>
    public static bool HasBodyweightShare(
        Guid exerciseId,
        ExerciseType type,
        IReadOnlyDictionary<Guid, ExerciseFactorInput> factors)
    {
        ArgumentNullException.ThrowIfNull(factors);
        if (ExerciseTypes.MeasureOf(type) != SetMeasure.Repetitions) return false;
        factors.TryGetValue(exerciseId, out ExerciseFactorInput? factor);
        return (factor?.BodyweightFactor ?? ExerciseFactors.DefaultBodyweightFactor(type)) > 0;
    }

    /// <summary>The workout as statistics input; without body weight the blocks with a body weight share are left out.</summary>
    public static TrainingWorkoutInput Input(SharePeriodWorkout workout, SharePeriodTraining training, bool withBodyweight)
    {
        ArgumentNullException.ThrowIfNull(workout);
        ArgumentNullException.ThrowIfNull(training);
        return new TrainingWorkoutInput(
            workout.WorkoutId,
            workout.StartedAtUtc,
            workout.EndedAtUtc,
            null,
            workout.Exercises
                .Where(block => withBodyweight || !HasBodyweightShare(block.SourceExerciseId, block.Type, training.Factors))
                .Select(block => new TrainingBlockInput(
                    block.WorkoutExerciseId,
                    block.SourceExerciseId,
                    block.Type,
                    block.Sets.Select(set => set.ToStatistics()).ToArray(),
                    block.Name))
                .ToArray());
    }

    /// <summary>Whether the switch leaves exercises of this workout out of its volume.</summary>
    public static bool LeavesOutBodyweight(SharePeriodWorkout workout, SharePeriodTraining training, bool withBodyweight)
    {
        ArgumentNullException.ThrowIfNull(workout);
        ArgumentNullException.ThrowIfNull(training);
        return !withBodyweight && workout.Exercises.Any(block =>
            HasBodyweightShare(block.SourceExerciseId, block.Type, training.Factors));
    }

    /// <summary>Working-set volume of the workout with effective weights, as the workout summary counts it.</summary>
    public static decimal VolumeOf(SharePeriodWorkout workout, SharePeriodTraining training, bool withBodyweight, TimeZoneInfo timeZone)
    {
        ArgumentNullException.ThrowIfNull(training);
        return TrainingStatistics
            .WorkoutBlocks(Input(workout, training, withBodyweight), training.CheckIns, training.Factors, timeZone)
            .Sum(block => block.VolumeKg);
    }

    public static int Minutes(SharePeriodWorkout workout)
    {
        ArgumentNullException.ThrowIfNull(workout);
        return (int)Math.Round((workout.EndedAtUtc - workout.StartedAtUtc).TotalMinutes, MidpointRounding.AwayFromZero);
    }

    public static SharedCardioTotals CardioTotals(IReadOnlyList<SharePeriodCardio> sessions)
    {
        ArgumentNullException.ThrowIfNull(sessions);
        decimal?[] distances = sessions.Select(item => item.DistanceKm).Where(item => item is > 0).ToArray();
        return new SharedCardioTotals(
            sessions.Count,
            sessions.Sum(item => item.DurationMinutes),
            distances.Length == 0 ? null : TrainingStatistics.RoundForOutput(distances.Sum()!.Value),
            sessions.Count > 0 && sessions.All(item => item.ActivityType == RunningType));
    }

    /// <summary>
    /// Strength workouts and cardio sessions in the order of their start; an estimated energy only with body weight.
    /// </summary>
    public static IReadOnlyList<SharedUnit> Units(SharePeriodData data)
    {
        ArgumentNullException.ThrowIfNull(data);
        bool withBodyweight = data.Include.BodyWeight;
        IEnumerable<(DateTime Start, SharedUnit Unit)> strength = data.Training.Workouts.Select(workout =>
        {
            DateTime local = Local(workout.StartedAtUtc, data.TimeZone);
            return (workout.StartedAtUtc, WithEnergy(new SharedUnit
            {
                Kind = "strength",
                Date = DateOnly.FromDateTime(local),
                Start = Time(local),
                Name = workout.Title,
                DurationMinutes = Minutes(workout),
                VolumeKg = TrainingStatistics.RoundForOutput(VolumeOf(workout, data.Training, withBodyweight, data.TimeZone)),
                VolumeWithoutBodyweight = LeavesOutBodyweight(workout, data.Training, withBodyweight),
            }, workout.EnergyKcal, workout.EnergyMethod, withBodyweight));
        });
        IEnumerable<(DateTime Start, SharedUnit Unit)> cardio = data.Cardio.Select(session =>
        {
            DateTime local = Local(session.StartedAtUtc, data.TimeZone);
            return (session.StartedAtUtc, WithEnergy(new SharedUnit
            {
                Kind = "cardio",
                Date = DateOnly.FromDateTime(local),
                Start = Time(local),
                Name = session.ActivityLabel,
                DurationMinutes = session.DurationMinutes,
                DistanceKm = session.DistanceKm is > 0 ? session.DistanceKm : null,
            }, session.EnergyKcal, session.EnergyMethod, withBodyweight));
        });
        return strength.Concat(cardio).OrderBy(item => item.Start).Select(item => item.Unit).ToArray();
    }

    /// <summary>
    /// The unit with its stored energy and method, or marked as hidden for an estimate with body weight hidden (#930).
    /// </summary>
    private static SharedUnit WithEnergy(SharedUnit unit, decimal? kcal, string? method, bool withBodyweight)
    {
        if (SharedEnergy.IsHidden(kcal, method, withBodyweight))
        {
            return unit with { EnergyHidden = true };
        }

        return unit with { EnergyKcal = kcal, EnergyMethod = kcal is null ? null : method };
    }

    /// <summary>
    /// Averages over the logged days, the average target of the logged days with a target and the protein days at 90 %
    /// of their target. <paramref name="weightKg" /> gives g/kg and is only passed with body weight. Null without
    /// logged days.
    /// </summary>
    public static SharedPeriodNutrition? Nutrition(IReadOnlyList<SharePeriodNutritionDay> days, int periodDays, decimal? weightKg)
    {
        ArgumentNullException.ThrowIfNull(days);
        if (days.Count == 0) return null;

        SharedMacros average = Average(days.Select(day => day.Totals).ToArray())!;
        SharePeriodNutritionDay[] proteinDays = days.Where(day => day.Target?.ProteinGrams is > 0).ToArray();
        return new SharedPeriodNutrition
        {
            LoggedDays = days.Count,
            Days = periodDays,
            Average = average,
            AverageTarget = AverageTarget(days),
            TargetMacrosHidden = days.Any(day => day.TargetMacrosHidden),
            ProteinHitDays = proteinDays.Count(ProteinHit),
            ProteinTargetDays = proteinDays.Length,
            ProteinPerKg = weightKg is > 0 && average.ProteinGrams is { } protein
                ? decimal.Round(protein / weightKg.Value, 1, MidpointRounding.AwayFromZero)
                : null,
        };
    }

    /// <summary>
    /// The average target of the logged days with a target; only its kcal when a day's macro targets are left out
    /// (#931), because macros averaged over the other days would not belong to the average kcal.
    /// </summary>
    public static SharedMacros? AverageTarget(IReadOnlyList<SharePeriodNutritionDay> days)
    {
        ArgumentNullException.ThrowIfNull(days);
        SharedMacros? average = Average(days.Select(day => day.Target).OfType<SharedMacros>().ToArray());
        return days.Any(day => day.TargetMacrosHidden) ? average?.KcalOnly() : average;
    }

    /// <summary>At least 90 % of the protein target, as the week review counts it; null without protein target.</summary>
    public static bool? ProteinHitOrNull(SharePeriodNutritionDay day)
    {
        ArgumentNullException.ThrowIfNull(day);
        return day.Target?.ProteinGrams is > 0 ? ProteinHit(day) : null;
    }

    /// <summary>Whole-number averages; a macro averages over the values it has. Null for no values.</summary>
    public static SharedMacros? Average(IReadOnlyList<SharedMacros> values)
    {
        ArgumentNullException.ThrowIfNull(values);
        if (values.Count == 0) return null;
        return new SharedMacros(
            Round(values.Average(item => item.Kcal)),
            AverageOrNull(values.Select(item => item.ProteinGrams)),
            AverageOrNull(values.Select(item => item.CarbsGrams)),
            AverageOrNull(values.Select(item => item.FatGrams)));
    }

    /// <summary>Protein per food name, the largest <see cref="ProteinSourceCount" /> and the rest; null without protein.</summary>
    public static SharedProteinSources? ProteinSources(IReadOnlyList<SharePeriodNutritionDay> days)
    {
        ArgumentNullException.ThrowIfNull(days);
        var entries = days
            .SelectMany(day => day.Entries
                .Where(item => item.ProteinGrams is > 0)
                .Select(item => (Name: item.Product.Trim(), Meal: (day.Date, item.Meal), Grams: item.ProteinGrams!.Value)))
            .ToArray();
        if (entries.Length == 0) return null;

        var sources = entries
            .GroupBy(item => item.Name, StringComparer.Ordinal)
            .Select(group => (
                Name: group.Key,
                Grams: group.Sum(item => item.Grams),
                Meals: group.Select(item => item.Meal).Distinct().ToArray()))
            .OrderByDescending(item => item.Grams)
            .ThenBy(item => item.Name, StringComparer.Ordinal)
            .ToArray();
        var rest = sources.Skip(ProteinSourceCount).ToArray();
        return new SharedProteinSources(
            sources.Take(ProteinSourceCount)
                .Select(item => new SharedProteinSource(item.Name, Round(item.Grams), item.Meals.Length))
                .ToArray(),
            Round(rest.Sum(item => item.Grams)),
            rest.SelectMany(item => item.Meals).Distinct().Count(),
            Round(entries.Sum(item => item.Grams)));
    }

    /// <summary>Wire name of a body goal pace.</summary>
    public static string PaceName(Gainer.Core.BodyTracking.BodyGoalPace pace) => pace switch
    {
        Gainer.Core.BodyTracking.BodyGoalPace.OnTrack => "onTrack",
        Gainer.Core.BodyTracking.BodyGoalPace.TooSlow => "tooSlow",
        Gainer.Core.BodyTracking.BodyGoalPace.WrongDirection => "wrongDirection",
        Gainer.Core.BodyTracking.BodyGoalPace.Reached => "reached",
        _ => "insufficientData",
    };

    public static int IsoWeek(DateOnly date) => ISOWeek.GetWeekOfYear(date.ToDateTime(TimeOnly.MinValue));

    public static DateOnly Monday(DateOnly date) => date.AddDays(-(((int)date.DayOfWeek + 6) % 7));

    internal static DateTime Local(DateTime utc, TimeZoneInfo timeZone) => DateTime.SpecifyKind(
        TimeZoneInfo.ConvertTimeFromUtc(DateTime.SpecifyKind(utc, DateTimeKind.Utc), timeZone),
        DateTimeKind.Unspecified);

    internal static decimal Round(decimal value) => decimal.Round(value, 0, MidpointRounding.AwayFromZero);

    private static bool ProteinHit(SharePeriodNutritionDay day) =>
        (day.Totals.ProteinGrams ?? 0m) * 10m >= day.Target!.ProteinGrams!.Value * 9m;

    private static decimal? AverageOrNull(IEnumerable<decimal?> values)
    {
        decimal[] known = values.OfType<decimal>().ToArray();
        return known.Length == 0 ? null : Round(known.Average());
    }

    private static string Time(DateTime local) => local.ToString("HH:mm", CultureInfo.InvariantCulture);
}
