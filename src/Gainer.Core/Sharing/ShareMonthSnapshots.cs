using Gainer.Core.BodyTracking;
using Gainer.Core.Insights;

namespace Gainer.Core.Sharing;

/// <summary>Everything the month part of a share snapshot reads; all data belongs to one user.</summary>
public sealed record ShareMonthInput
{
    /// <summary>The first day of the month.</summary>
    public required DateOnly Start { get; init; }

    /// <summary>Workouts, nutrition and cardio of the month.</summary>
    public required SharePeriodData Period { get; init; }

    /// <summary>Weigh-ins from 30 days before the month to its last day; per day the highest counts.</summary>
    public required IReadOnlyList<WeightPoint> Weights { get; init; }

    /// <summary>The body goal active on the last day of the month.</summary>
    public BodyGoalSnapshot? Goal { get; init; }
}

/// <summary>
/// Maps a completed month to its part of the share snapshot: calendar, volume per week, main lifts, weight with the
/// 7-day average and the goal, and nutrition on average. Without body weight, exercises with a body weight share leave
/// volume and lifts and the weight part is missing.
/// </summary>
public static class ShareMonthSnapshots
{
    public const int LiftCount = 5;
    private const int AverageDays = 7;

    public static SharedMonth Build(ShareMonthInput input)
    {
        ArgumentNullException.ThrowIfNull(input);
        SharePeriodData data = input.Period;
        DateOnly last = input.Start.AddMonths(1).AddDays(-1);
        bool withBodyweight = data.Include.BodyWeight;
        Dictionary<DateOnly, decimal> volumePerDay = data.Training.Workouts
            .GroupBy(workout => LocalDays.DateOf(workout.StartedAtUtc, data.TimeZone))
            .ToDictionary(
                group => group.Key,
                group => group.Sum(workout => SharePeriods.VolumeOf(workout, data.Training, withBodyweight, data.TimeZone)));
        Dictionary<DateOnly, decimal?> distancePerDay = data.Cardio
            .GroupBy(session => LocalDays.DateOf(session.StartedAtUtc, data.TimeZone))
            .ToDictionary(group => group.Key, group => SumOrNull(group.Select(session => session.DistanceKm)));
        SharedMonthWeight? weight = withBodyweight ? Weight(input, last) : null;
        int units = data.Training.Workouts.Count + data.Cardio.Count;
        return new SharedMonth
        {
            Start = input.Start,
            Workouts = data.Training.Workouts.Count,
            VolumeKg = volumePerDay.Count == 0 ? null : TrainingStatistics.RoundForOutput(volumePerDay.Values.Sum()),
            VolumeWithoutBodyweight = data.Training.Workouts.Any(item =>
                SharePeriods.LeavesOutBodyweight(item, data.Training, withBodyweight)),
            Cardio = SharePeriods.CardioTotals(data.Cardio),
            UnitsPerWeek = decimal.Round(units * AverageDays / (decimal)last.Day, 1, MidpointRounding.AwayFromZero),
            Calendar = Calendar(volumePerDay, distancePerDay),
            Weeks = Weeks(input.Start, last, volumePerDay, distancePerDay),
            Lifts = Lifts(data),
            Weight = weight,
            Nutrition = SharePeriods.Nutrition(data.Nutrition, last.Day, weight is null ? null : MonthMean(input, last)),
            ProteinSources = data.Include.Meals ? SharePeriods.ProteinSources(data.Nutrition) : null,
        };
    }

    /// <summary>
    /// Days with strength or cardio. Strength days get a level by volume: 1 plus the quartiles of the month's daily
    /// volumes they exceed, as the training heatmap does with minutes; a day without counted volume has level 1.
    /// </summary>
    private static SharedCalendarDay[] Calendar(
        Dictionary<DateOnly, decimal> volumePerDay,
        Dictionary<DateOnly, decimal?> distancePerDay)
    {
        int[] volumes = volumePerDay.Values.Where(value => value > 0).Select(WholeKg).ToArray();
        IReadOnlyList<double> bounds = TrainingHeatmap.Bounds(volumes);
        return volumePerDay.Keys
            .Union(distancePerDay.Keys)
            .Order()
            .Select(date =>
            {
                bool strength = volumePerDay.TryGetValue(date, out decimal volume);
                int level = volume > 0 ? TrainingHeatmap.Level(WholeKg(volume), bounds) : 1;
                return new SharedCalendarDay(
                    date,
                    strength ? level : 0,
                    strength ? TrainingStatistics.RoundForOutput(volume) : null,
                    distancePerDay.ContainsKey(date),
                    distancePerDay.GetValueOrDefault(date));
            })
            .ToArray();
    }

    private static SharedWeekVolume[] Weeks(
        DateOnly first,
        DateOnly last,
        Dictionary<DateOnly, decimal> volumePerDay,
        Dictionary<DateOnly, decimal?> distancePerDay)
    {
        var weeks = new List<SharedWeekVolume>();
        for (DateOnly monday = SharePeriods.Monday(first); monday <= last; monday = monday.AddDays(AverageDays))
        {
            DateOnly from = monday;
            DateOnly through = monday.AddDays(AverageDays - 1);
            weeks.Add(new SharedWeekVolume(
                monday,
                SharePeriods.IsoWeek(monday),
                TrainingStatistics.RoundForOutput(volumePerDay.Where(item => item.Key >= from && item.Key <= through).Sum(item => item.Value)),
                SumOrNull(distancePerDay.Where(item => item.Key >= from && item.Key <= through).Select(item => item.Value))));
        }

        return [.. weeks];
    }

    /// <summary>
    /// The <see cref="LiftCount" /> exercises with the most working sets; the estimated 1RM is the best set of a
    /// session (Epley with effective weight), compared from the first to the last session of the month. Sets measured in
    /// time or distance have no 1RM and do not count here.
    /// </summary>
    public static IReadOnlyList<SharedLift> Lifts(SharePeriodData data)
    {
        ArgumentNullException.ThrowIfNull(data);
        var sessions = new List<(Guid Exercise, DateOnly Date, DateTime Start, int Sets, decimal OneRepMax)>();
        var names = new Dictionary<Guid, string>();
        foreach (SharePeriodWorkout workout in data.Training.Workouts.OrderBy(item => item.StartedAtUtc))
        {
            DateOnly date = LocalDays.DateOf(workout.StartedAtUtc, data.TimeZone);
            TrainingWorkoutInput statisticsInput = SharePeriods.Input(workout, data.Training, data.Include.BodyWeight);
            foreach (IGrouping<Guid, BlockStatistics> exercise in TrainingStatistics
                         .WorkoutBlocks(statisticsInput, data.Training.CheckIns, data.Training.Factors, data.TimeZone)
                         .Where(block => block.Sets.Count > 0)
                         .GroupBy(block => block.SourceExerciseId))
            {
                sessions.Add((exercise.Key, date, workout.StartedAtUtc, exercise.Sum(block => block.Sets.Count),
                    exercise.SelectMany(block => block.Sets).Max(set => set.EstimatedOneRepMaxKg)));
            }

            foreach (TrainingBlockInput block in statisticsInput.Exercises)
            {
                names[block.SourceExerciseId] = block.Name ?? string.Empty;
            }
        }

        return sessions
            .GroupBy(item => item.Exercise)
            .Select(group => (Name: names[group.Key], Sessions: group.OrderBy(item => item.Start).ToArray()))
            .OrderByDescending(item => item.Sessions.Sum(session => session.Sets))
            .ThenBy(item => item.Name, StringComparer.Ordinal)
            .Take(LiftCount)
            .Select(item =>
            {
                decimal first = TrainingStatistics.RoundForOutput(item.Sessions[0].OneRepMax);
                decimal lastValue = TrainingStatistics.RoundForOutput(item.Sessions[^1].OneRepMax);
                return new SharedLift(
                    item.Name,
                    item.Sessions.Sum(session => session.Sets),
                    item.Sessions.Length,
                    new SharedDayValue(item.Sessions[0].Date, first),
                    new SharedDayValue(item.Sessions[^1].Date, lastValue),
                    item.Sessions.Length < 2 ? null : ShareWorkoutSnapshots.ChangePercent(first, lastValue));
            })
            .ToArray();
    }

    /// <summary>
    /// Weigh-ins of the month, the mean of the weigh-ins of the 7 days up to each of them, and the goal active on the
    /// last day with its pace on that day. Null without a weigh-in in the month.
    /// </summary>
    private static SharedMonthWeight? Weight(ShareMonthInput input, DateOnly last)
    {
        Dictionary<DateOnly, decimal> daily = DailyWeights(input.Weights);
        DateOnly[] days = daily.Keys.Where(date => date >= input.Start && date <= last).Order().ToArray();
        if (days.Length == 0) return null;

        SharedDayValue[] average = days
            .Select(date => new SharedDayValue(date, TrainingStatistics.RoundForOutput(daily
                .Where(item => item.Key > date.AddDays(-AverageDays) && item.Key <= date)
                .Average(item => item.Value))))
            .ToArray();
        return new SharedMonthWeight
        {
            Points = days.Select(date => new SharedDayValue(date, daily[date])).ToArray(),
            Average = average,
            AverageKg = average[^1].Value,
            ChangeKg = average[^1].Value - average[0].Value,
            Goal = input.Goal is { } goal ? Goal(goal, input.Weights, last) : null,
        };
    }

    private static SharedWeightGoal Goal(BodyGoalSnapshot goal, IReadOnlyList<WeightPoint> weights, DateOnly last)
    {
        BodyGoalProgressSnapshot progress = BodyGoalProgressCalculator.Evaluate(goal, weights.ToArray(), last)!;
        string kind = goal.Kind switch
        {
            BodyGoalKind.Bulk => "bulk",
            BodyGoalKind.Cut => "cut",
            _ => "maintain",
        };
        return new SharedWeightGoal(
            kind,
            goal.StartDate,
            goal.StartWeightKg,
            goal.TargetWeightKg,
            goal.TargetDate,
            SharePeriods.PaceName(progress.Status));
    }

    /// <summary>The mean of the daily weights in the month, for g/kg.</summary>
    private static decimal? MonthMean(ShareMonthInput input, DateOnly last)
    {
        decimal[] values = DailyWeights(input.Weights)
            .Where(item => item.Key >= input.Start && item.Key <= last)
            .Select(item => item.Value)
            .ToArray();
        return values.Length == 0 ? null : values.Average();
    }

    /// <summary>One weight per local day, the highest, as the body goal counts it; 0 or less does not count.</summary>
    private static Dictionary<DateOnly, decimal> DailyWeights(IReadOnlyList<WeightPoint> weights) => weights
        .Where(item => item.WeightKg > 0)
        .GroupBy(item => item.Date)
        .ToDictionary(group => group.Key, group => group.Max(item => item.WeightKg));

    private static int WholeKg(decimal value) => (int)decimal.Round(value, 0, MidpointRounding.AwayFromZero);

    private static decimal? SumOrNull(IEnumerable<decimal?> values)
    {
        decimal[] known = values.OfType<decimal>().Where(value => value > 0).ToArray();
        return known.Length == 0 ? null : TrainingStatistics.RoundForOutput(known.Sum());
    }
}
