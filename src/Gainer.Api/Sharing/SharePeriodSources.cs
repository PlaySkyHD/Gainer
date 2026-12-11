using Gainer.Api.Mcp;
using Gainer.Core.BodyTracking;
using Gainer.Core.Insights;
using Gainer.Core.Nutrition;
using Gainer.Core.Sharing;

namespace Gainer.Api.Sharing;

/// <summary>
/// The week and month parts of a share snapshot. Workouts come from <see cref="IShareTrainingSource" />, records and the
/// previous week from the week review, nutrition, cardio and check-ins from the assistant's tool classes, so the page
/// computes like the app and the assistant. The user always comes from the session; data of other accounts is never
/// read.
/// </summary>
public sealed class SharePeriodSources(
    IShareTrainingSource training,
    IWeekReviewQueries weekReviews,
    GainerNutritionTools nutrition,
    GainerCardioTools cardio,
    GainerBodyTools body,
    IBodyTrackingQueries bodyTracking)
{
    private const int WeightLookbackDays = 30;

    /// <summary>
    /// The week from <paramref name="monday" />; throws <see cref="ShareLinkException" /> with
    /// <see cref="ShareLinkException.EmptyPeriod" /> without workouts, cardio, entries, steps and weights.
    /// </summary>
    public async Task<SharedWeek> WeekAsync(
        DateOnly monday,
        DateOnly today,
        ShareLinkInclude include,
        CancellationToken cancellationToken)
    {
        WeekReviewData review = await weekReviews.InputAsync(monday, today, LocalDays.Default, cancellationToken);
        SharePeriodData period = await PeriodAsync(monday, monday.AddDays(6), include, cancellationToken);
        WeekReview computed = WeekReviewCalculator.Compute(review.Input);
        if (IsEmpty(period) && computed.Steps is null && computed.Weight is null)
        {
            throw Empty();
        }

        return ShareWeekSnapshots.Build(new ShareWeekInput { Review = review.Input, Period = period });
    }

    /// <summary>The month from <paramref name="first" />; throws like <see cref="WeekAsync" /> for an empty month.</summary>
    public async Task<SharedMonth> MonthAsync(DateOnly first, ShareLinkInclude include, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(include);
        DateOnly last = first.AddMonths(1).AddDays(-1);
        SharePeriodData period = await PeriodAsync(first, last, include, cancellationToken);
        IReadOnlyList<CheckInResult> checkIns =
            (await body.ListCheckIns(first.AddDays(-WeightLookbackDays), last, cancellationToken)).CheckIns;
        bool stepsOrWeight = checkIns.Any(item => item.Date >= first && (item.Steps is > 0 || item.WeightKg is > 0));
        if (IsEmpty(period) && !stepsOrWeight)
        {
            throw Empty();
        }

        return ShareMonthSnapshots.Build(new ShareMonthInput
        {
            Start = first,
            Period = period,
            Weights = include.BodyWeight
                ? checkIns
                    .Where(item => item.WeightKg is > 0)
                    .Select(item => new WeightPoint(item.Date, item.WeightKg!.Value))
                    .ToArray()
                : [],
            Goal = include.BodyWeight ? await GoalOnAsync(last, cancellationToken) : null,
        });
    }

    /// <summary>The goal active on <paramref name="day" />: started by then and not ended on or before it.</summary>
    private async Task<BodyGoalSnapshot?> GoalOnAsync(DateOnly day, CancellationToken cancellationToken)
    {
        var goals = new List<BodyGoalSnapshot>();
        if (await bodyTracking.GetActiveGoalAsync(cancellationToken) is { } active) goals.Add(active);
        goals.AddRange(await bodyTracking.GetGoalHistoryAsync(cancellationToken));
        return goals
            .Where(goal => goal.StartDate <= day &&
                (goal.EndedAtUtc is not { } ended || LocalDays.DateOf(ended, LocalDays.Default) > day))
            .OrderByDescending(goal => goal.StartDate)
            .ThenByDescending(goal => goal.CreatedAtUtc)
            .FirstOrDefault();
    }

    private async Task<SharePeriodData> PeriodAsync(
        DateOnly from,
        DateOnly through,
        ShareLinkInclude include,
        CancellationToken cancellationToken)
    {
        SharePeriodTraining workouts = await training.PeriodAsync(from, through, LocalDays.Default, cancellationToken);
        NutritionDaysResult days = await nutrition.GetNutritionDays(from, through, cancellationToken);
        CardioSessionListResult sessions = await cardio.ListCardioSessions(from, through, cancellationToken);
        return new SharePeriodData
        {
            Training = workouts,
            Nutrition = days.Days
                .Where(day => day.Entries.Count > 0)
                .Select(day => NutritionDay(day, include.BodyWeight))
                .ToArray(),
            Cardio = sessions.Sessions
                .OrderBy(item => item.StartedAtUtc)
                .Select(item => new SharePeriodCardio
                {
                    StartedAtUtc = item.StartedAtUtc,
                    ActivityType = item.ActivityType,
                    ActivityLabel = item.ActivityLabel,
                    DurationMinutes = item.DurationMinutes,
                    DistanceKm = item.DistanceKm,
                    EnergyKcal = item.EnergyKcal,
                    EnergyMethod = item.EnergyMethod,
                })
                .ToArray(),
            Include = include,
            TimeZone = LocalDays.Default,
        };
    }

    /// <summary>A logged day; its target follows <see cref="SharedMacros.VisibleTarget" /> like a shared day (#931).</summary>
    private static SharePeriodNutritionDay NutritionDay(NutritionDayResult day, bool withBodyWeight)
    {
        bool manual = ShareDaySources.IsManual(day);
        return new SharePeriodNutritionDay(
            day.Date,
            new SharedMacros(
                day.Totals.Kilocalories,
                day.Totals.ProteinGrams,
                day.Totals.CarbohydrateGrams,
                day.Totals.FatGrams),
            day.AppliedTarget is { } target
                ? SharedMacros.VisibleTarget(ShareDaySources.AppliedMacros(target), manual, withBodyWeight)
                : null,
            day.Entries
                .Select(item => new SharePeriodFood(
                    item.Product,
                    item.Meal,
                    ShareDayParts.TimeOf(item),
                    item.Nutrition.ProteinGrams))
                .ToArray(),
            day.AppliedTarget is not null && SharedMacros.TargetMacrosHidden(manual, withBodyWeight));
    }

    private static bool IsEmpty(SharePeriodData period) =>
        period.Training.Workouts.Count == 0 && period.Cardio.Count == 0 && period.Nutrition.Count == 0;

    private static ShareLinkException Empty() =>
        new(ShareLinkException.EmptyPeriod, "The period has no workout, cardio, entry, steps or weight.");
}
