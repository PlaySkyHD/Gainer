using Gainer.Core.Nutrition;
using Microsoft.EntityFrameworkCore;

namespace Gainer.Infrastructure.Persistence;

public sealed class NutritionQueries(AppDbContext context) : INutritionQueries
{
    public async Task<NutritionDaySnapshot?> GetDayAsync(
        DateOnly localDate,
        CancellationToken cancellationToken = default)
    {
        NutritionDay? day = await context.NutritionDays
            .AsNoTracking()
            .Include(item => item.Entries)
            .SingleOrDefaultAsync(item => item.LocalDate == localDate, cancellationToken);
        return day is null ? null : NutritionSnapshots.Day(day);
    }

    public async Task<IReadOnlyList<NutritionDaySnapshot>> GetDaysAsync(
        DateOnly from,
        DateOnly through,
        CancellationToken cancellationToken = default)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(through, from);
        List<NutritionDay> days = await context.NutritionDays
            .AsNoTracking()
            .Include(item => item.Entries)
            .Where(item => item.LocalDate >= from && item.LocalDate <= through)
            .OrderBy(item => item.LocalDate)
            .ToListAsync(cancellationToken);
        return days.Select(day => NutritionSnapshots.Day(day)).ToList();
    }

    public async Task<DateOnly?> GetFirstCaffeineDateAsync(CancellationToken cancellationToken = default) =>
        await context.NutritionEntries
            .AsNoTracking()
            .Where(item => item.CaffeineMilligrams != null)
            .Select(item => (DateOnly?)item.NutritionDay.LocalDate)
            .MinAsync(cancellationToken);

    public async Task<IReadOnlyList<RecentFoodSnapshot>> GetRecentFoodsAsync(
        int limit,
        CancellationToken cancellationToken = default)
    {
        if (limit is < 1 or > RecentFoods.MaxLimit) throw new ArgumentOutOfRangeException(nameof(limit));
        // The whole history, as the app reads all local days: the portion per meal and the number of distinct foods
        // depend on it. Meal and position are sorted in memory by the enum value, not by the stored meal string.
        var entries = await context.NutritionEntries
            .AsNoTracking()
            .Select(item => new { item.NutritionDay.LocalDate, Entry = item })
            .OrderByDescending(item => item.LocalDate)
            .ToArrayAsync(cancellationToken);
        return RecentFoods.Compute(
            entries.Select(item => new RecentFoodUse(item.LocalDate, NutritionSnapshots.Entry(item.Entry))),
            limit);
    }
}
