using Gainer.Core.Insights;

namespace Gainer.Core.BodyTracking;

/// <summary>The verdict on the active body goal, see <see cref="BodyGoalProgressCalculator"/>.</summary>
public enum BodyGoalPace
{
    OnTrack,
    TooSlow,
    WrongDirection,
    Reached,
    InsufficientData,
}

/// <summary>
/// How far the active body goal is: weights and rates in kg with two decimals, per week where named so.
/// <see cref="RemainingKg"/>, <see cref="AchievedPercent"/> and <see cref="RequiredKgPerWeek"/> are only set for bulk
/// and cut, <see cref="OffsetFromTargetKg"/> only for maintain.
/// </summary>
public sealed record BodyGoalProgressSnapshot(
    BodyGoalPace Status,
    decimal? CurrentWeightKg,
    DateOnly? CurrentDate,
    decimal? RemainingKg,
    decimal? OffsetFromTargetKg,
    int? AchievedPercent,
    decimal? TrendKgPerWeek,
    decimal? RequiredKgPerWeek,
    int WeighInDays);

/// <summary>
/// Progress of the active body goal, version <see cref="AlgorithmVersion"/>; a pure function. The app computes the
/// same in body_goal_progress.dart; both are checked against contracts/fixtures/body-goal-progress.json.
/// </summary>
public static class BodyGoalProgressCalculator
{
    public const string AlgorithmVersion = "body-goal-progress-v1";

    /// <summary>Local days up to and including today that give the current weight and bound the trend.</summary>
    public const int WindowDays = 30;

    /// <summary>The trend needs at least this many weigh-in days since the goal start.</summary>
    public const int MinWeighInDays = 3;

    /// <summary>
    /// Null without an active goal. Weights are counted in whole hundredths of a kilogram, every step in 64-bit
    /// integers with rounding half away from zero, so the app and the server get the same figures.
    /// </summary>
    /// <param name="goal">The active goal.</param>
    /// <param name="weights">Check-in weights; per local day the highest counts, weights of 0 or less do not.</param>
    /// <param name="today">The local day the progress applies to.</param>
    public static BodyGoalProgressSnapshot? Evaluate(
        BodyGoalSnapshot? goal,
        IReadOnlyCollection<WeightPoint> weights,
        DateOnly today)
    {
        ArgumentNullException.ThrowIfNull(weights);
        if (goal is null)
        {
            return null;
        }

        DateOnly windowFrom = today.AddDays(1 - WindowDays);
        DayWeight[] window = Points(weights, windowFrom, today);
        DayWeight[] trendPoints = Points(weights, goal.StartDate > windowFrom ? goal.StartDate : windowFrom, today);
        if (window.Length == 0)
        {
            return new BodyGoalProgressSnapshot(
                BodyGoalPace.InsufficientData, null, null, null, null, null, null, null, trendPoints.Length);
        }

        DayWeight current = window[^1];
        var observation = new Observation(current.Date, current.Weight, Trend(trendPoints), trendPoints.Length);
        long start = Hundredths(goal.StartWeightKg);
        long target = Hundredths(goal.TargetWeightKg);
        return goal.Kind == BodyGoalKind.Maintain || start == target
            ? Maintain(target, observation)
            : Directional(new GoalLine(start, target, goal.TargetDate), observation, today);
    }

    /// <summary>One weight per local day in the inclusive range, the highest, oldest first.</summary>
    private static DayWeight[] Points(IReadOnlyCollection<WeightPoint> weights, DateOnly from, DateOnly through) =>
        weights
            .Where(item => item.Date >= from && item.Date <= through && item.WeightKg > 0)
            .GroupBy(item => item.Date)
            .Select(group => new DayWeight(group.Key, group.Max(item => Hundredths(item.WeightKg))))
            .OrderBy(item => item.Date)
            .ToArray();

    /// <summary>The least-squares slope times 7 in hundredths per week; null below <see cref="MinWeighInDays"/>.</summary>
    private static long? Trend(DayWeight[] points)
    {
        if (points.Length < MinWeighInDays)
        {
            return null;
        }

        int origin = points[0].Date.DayNumber;
        long count = points.Length;
        long sumX = 0;
        long sumW = 0;
        long sumXx = 0;
        long sumXw = 0;
        foreach (DayWeight point in points)
        {
            long x = point.Date.DayNumber - origin;
            sumX += x;
            sumW += point.Weight;
            sumXx += x * x;
            sumXw += x * point.Weight;
        }

        long numerator = (count * sumXw) - (sumX * sumW);
        long denominator = (count * sumXx) - (sumX * sumX);
        return DivideRounded(7 * numerator, denominator);
    }

    /// <summary>Maintain: the offset from the target weight; on track while the trend stays small or leads back.</summary>
    private static BodyGoalProgressSnapshot Maintain(long target, Observation observation)
    {
        long offset = observation.Current - target;
        BodyGoalPace status = observation.TrendPerWeek switch
        {
            null => BodyGoalPace.InsufficientData,
            { } trend when 400 * Math.Abs(trend) <= observation.Current => BodyGoalPace.OnTrack,
            { } trend when offset != 0 && Math.Sign(trend) == -Math.Sign(offset) => BodyGoalPace.OnTrack,
            _ => BodyGoalPace.WrongDirection,
        };
        return new BodyGoalProgressSnapshot(
            status,
            Kilograms(observation.Current),
            observation.Date,
            null,
            Kilograms(offset),
            null,
            Kilograms(observation.TrendPerWeek),
            null,
            observation.WeighInDays);
    }

    /// <summary>Bulk and cut: remaining weight, achieved share, required rate with a target date, and the verdict.</summary>
    private static BodyGoalProgressSnapshot Directional(GoalLine line, Observation observation, DateOnly today)
    {
        int direction = Math.Sign(line.Target - line.Start);
        long total = (line.Target - line.Start) * direction;
        long remaining = (line.Target - observation.Current) * direction;
        long achieved = (observation.Current - line.Start) * direction;
        int achievedPercent = remaining <= 0 ? 100 : (int)Math.Max(0, 100 * achieved / total);
        long? daysLeft = line.TargetDate is { } targetDate && remaining > 0
            ? Math.Max(targetDate.DayNumber - today.DayNumber, 1)
            : null;
        long? required = daysLeft is { } days ? direction * DivideRounded(7 * remaining, days) : null;
        return new BodyGoalProgressSnapshot(
            Pace(remaining, daysLeft, observation, direction),
            Kilograms(observation.Current),
            observation.Date,
            Kilograms(Math.Max(remaining, 0)),
            null,
            achievedPercent,
            Kilograms(observation.TrendPerWeek),
            Kilograms(required),
            observation.WeighInDays);
    }

    /// <summary>
    /// The verdict for bulk and cut. Noise floor: 0.25 % of the current weight per week. With a target date the
    /// tolerance is the larger of half the required rate and the noise floor (as the rate hints of the app).
    /// </summary>
    private static BodyGoalPace Pace(long remaining, long? daysLeft, Observation observation, int direction)
    {
        if (remaining <= 0)
        {
            return BodyGoalPace.Reached;
        }

        if (observation.TrendPerWeek is not { } trend)
        {
            return BodyGoalPace.InsufficientData;
        }

        long speed = trend * direction;
        long current = observation.Current;
        if (400 * speed < -current)
        {
            return BodyGoalPace.WrongDirection;
        }

        bool onTrack = daysLeft is { } days
            ? OnTrackByDate(remaining, days, speed, current)
            : 400 * speed >= current;
        return onTrack ? BodyGoalPace.OnTrack : BodyGoalPace.TooSlow;
    }

    /// <summary>Speed at least the required rate minus the tolerance, in whole numbers.</summary>
    private static bool OnTrackByDate(long remaining, long days, long speed, long current) =>
        1400 * remaining >= days * current
            ? 2 * days * speed >= 7 * remaining
            : 400 * days * speed >= (2800 * remaining) - (days * current);

    /// <summary><paramref name="numerator"/> / <paramref name="denominator"/> (positive), rounded half away from zero.</summary>
    private static long DivideRounded(long numerator, long denominator) =>
        Math.Sign(numerator) * (((2 * Math.Abs(numerator)) + denominator) / (2 * denominator));

    private static long Hundredths(decimal kilograms) =>
        (long)decimal.Round(kilograms * 100m, 0, MidpointRounding.AwayFromZero);

    private static decimal Kilograms(long hundredths) => hundredths / 100m;

    private static decimal? Kilograms(long? hundredths) => hundredths is { } value ? Kilograms(value) : null;

    private readonly record struct DayWeight(DateOnly Date, long Weight);

    /// <summary>The current weight with its day, the trend and the weigh-in days of the trend window.</summary>
    private readonly record struct Observation(DateOnly Date, long Current, long? TrendPerWeek, int WeighInDays);

    /// <summary>Start and target weight in hundredths and the optional target date.</summary>
    private readonly record struct GoalLine(long Start, long Target, DateOnly? TargetDate);
}
