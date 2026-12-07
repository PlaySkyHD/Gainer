namespace Gainer.Core.Nutrition;

public interface INutritionQueries
{
    Task<NutritionDaySnapshot?> GetDayAsync(DateOnly localDate, CancellationToken cancellationToken = default);

    /// <summary>Logged days in the inclusive range with their entries, oldest first; days without a log are missing.</summary>
    Task<IReadOnlyList<NutritionDaySnapshot>> GetDaysAsync(
        DateOnly from,
        DateOnly through,
        CancellationToken cancellationToken = default);

    /// <summary>The earliest local day with an entry holding a caffeine value; null when there is none.</summary>
    Task<DateOnly?> GetFirstCaffeineDateAsync(CancellationToken cancellationToken = default);

    /// <summary>
    /// Up to <paramref name="limit"/> (1 to 50) distinct foods under „Zuletzt verwendet“ by the app's rule, newest first.
    /// </summary>
    Task<IReadOnlyList<RecentFoodSnapshot>> GetRecentFoodsAsync(
        int limit,
        CancellationToken cancellationToken = default);
}

public interface ISmartNutritionQueries
{
    Task<IReadOnlyList<ReusableMealSnapshot>> GetReusableMealsAsync(
        bool includeArchived,
        CancellationToken cancellationToken = default);

    Task<ReusableMealSnapshot?> GetReusableMealAsync(
        Guid reusableMealId,
        CancellationToken cancellationToken = default);

    Task<NutritionTargetScheduleSnapshot?> GetNutritionTargetScheduleAsync(
        CancellationToken cancellationToken = default);

    Task<NutritionTargetVersionDraft?> GetEffectiveNutritionTargetAsync(
        DateOnly localDate,
        CancellationToken cancellationToken = default);
}
