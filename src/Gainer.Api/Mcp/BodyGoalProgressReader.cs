using Gainer.Core.BodyTracking;
using Gainer.Core.Insights;

namespace Gainer.Api.Mcp;

/// <summary>
/// How far the active body goal is as of today: current weight from the last 30 days, remaining kg (bulk and cut) or
/// offset from the target (maintain), achieved percent, the weekly trend since the goal start, the required rate with
/// a target date and the verdict. Computed like the app, see <see cref="BodyGoalProgressCalculator"/>.
/// </summary>
public sealed record BodyGoalProgressResult(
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
/// Reads the progress of the signed-in user's active body goal for today, from that user's goal and check-ins only;
/// the period of a tool never moves it. set_body_goal passes the goal it has just saved.
/// </summary>
public sealed class BodyGoalProgressReader(IBodyTrackingQueries bodyTracking, TimeProvider timeProvider)
{
    /// <summary>Null without an active goal.</summary>
    public async Task<BodyGoalProgressResult?> ReadAsync(CancellationToken cancellationToken) =>
        await bodyTracking.GetActiveGoalAsync(cancellationToken) is { } goal
            ? await ReadAsync(goal, cancellationToken)
            : null;

    /// <summary>
    /// The progress of <paramref name="goal"/>, a goal of the signed-in user such as the one set_body_goal has just
    /// saved, from that user's check-ins.
    /// </summary>
    public async Task<BodyGoalProgressResult> ReadAsync(BodyGoalSnapshot goal, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(goal);
        DateOnly today = McpDates.Today(timeProvider);
        IReadOnlyList<DailyCheckInSnapshot> checkIns = await bodyTracking.GetCheckInsBetweenAsync(
            today.AddDays(1 - BodyGoalProgressCalculator.WindowDays), today, cancellationToken);
        WeightPoint[] weights = [.. checkIns.Select(item => new WeightPoint(item.LocalDate, item.Values.WeightKg))];
        // The calculator returns null only without a goal.
        BodyGoalProgressSnapshot progress = BodyGoalProgressCalculator.Evaluate(goal, weights, today)!;
        return new BodyGoalProgressResult(
            progress.Status,
            progress.CurrentWeightKg,
            progress.CurrentDate,
            progress.RemainingKg,
            progress.OffsetFromTargetKg,
            progress.AchievedPercent,
            progress.TrendKgPerWeek,
            progress.RequiredKgPerWeek,
            progress.WeighInDays);
    }
}
