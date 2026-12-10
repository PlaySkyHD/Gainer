using Gainer.Core.Nutrition;
using Microsoft.EntityFrameworkCore;

namespace Gainer.Infrastructure.Persistence;

/// <summary>Reads the saved foods of the session's user; the query filter hides every other user's foods.</summary>
public sealed class SavedFoodQueries(AppDbContext context) : ISavedFoodQueries
{
    public async Task<IReadOnlyList<SavedFoodSnapshot>> ListAsync(CancellationToken cancellationToken = default)
    {
        List<SavedFood> foods = await Foods().ToListAsync(cancellationToken);
        return SavedFoodRules.Ordered(foods.Select(SavedFoodSnapshot.From)).ToArray();
    }

    public async Task<SavedFoodSnapshot?> GetAsync(Guid savedFoodId, CancellationToken cancellationToken = default)
    {
        SavedFood? food = await Foods().SingleOrDefaultAsync(item => item.Id == savedFoodId, cancellationToken);
        return food is null ? null : SavedFoodSnapshot.From(food);
    }

    public async Task<SavedFoodSnapshot?> FindActiveByBarcodeAsync(
        string barcode,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(barcode);
        Guid? savedFoodId = await context.SavedFoodBarcodes
            .AsNoTracking()
            .Where(item => item.Barcode == barcode && item.SavedFood.Status == SavedFoodStatus.Active)
            .Select(item => (Guid?)item.SavedFoodId)
            .FirstOrDefaultAsync(cancellationToken);
        return savedFoodId is { } id ? await GetAsync(id, cancellationToken) : null;
    }

    public async Task<IReadOnlyDictionary<Guid, SavedFoodAmount>> DefaultAmountsAsync(
        IReadOnlyCollection<SavedFoodSnapshot> foods,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(foods);
        if (foods.Count == 0) return new Dictionary<Guid, SavedFoodAmount>();
        // The whole history, as „Zuletzt verwendet“ reads it; one read for all foods of a call.
        var entries = await context.NutritionEntries
            .AsNoTracking()
            .Select(item => new { item.NutritionDay.LocalDate, Entry = item })
            .ToArrayAsync(cancellationToken);
        return SavedFoodRules.DefaultAmounts(
            foods,
            entries.Select(item => new RecentFoodUse(item.LocalDate, NutritionSnapshots.Entry(item.Entry))));
    }

    private IQueryable<SavedFood> Foods() => context.SavedFoods
        .AsNoTracking()
        .Include(item => item.Portions)
        .Include(item => item.Barcodes)
        .AsSplitQuery();
}
