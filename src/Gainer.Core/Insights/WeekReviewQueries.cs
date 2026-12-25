using Gainer.Core.Profile;
using Gainer.Core.Training;

namespace Gainer.Core.Insights;

/// <summary>
/// The inputs of the week review of the signed-in user, the weight unit of the account and the streak of reached weekly
/// goals up to and including the week.
/// </summary>
public sealed record WeekReviewData(WeekReviewInput Input, ProfileWeightUnit WeightUnit, WeekStreakResult Streak);

/// <summary>Loads everything <see cref="WeekReviewCalculator.Compute"/> reads for the signed-in user.</summary>
public interface IWeekReviewQueries
{
    /// <summary>
    /// Inputs of the week starting on Monday <paramref name="weekStart"/> (local days in <paramref name="timeZone"/>):
    /// the data of this and the previous week, the history of the week's exercises for records and the weights for
    /// the body goal. <paramref name="today"/> is the local day the training schedule projects from.
    /// </summary>
    Task<WeekReviewData> InputAsync(
        DateOnly weekStart,
        DateOnly today,
        TimeZoneInfo timeZone,
        CancellationToken cancellationToken = default);
}
