using Gainer.Core.Profile;

namespace Gainer.Core.Insights;

/// <summary>The inputs of the week review of the signed-in user and the weight unit of the account.</summary>
public sealed record WeekReviewData(WeekReviewInput Input, ProfileWeightUnit WeightUnit);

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
