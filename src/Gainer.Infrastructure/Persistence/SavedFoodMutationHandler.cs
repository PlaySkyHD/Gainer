using Gainer.Core.Mutations;
using Gainer.Core.Nutrition;
using Gainer.Core.Security;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Storage;

namespace Gainer.Infrastructure.Persistence;

/// <summary>
/// Saves and archives the user's saved foods. Sync pushes and connector writes lock the user's sync state first, so
/// the checks of barcode uniqueness among active foods and of the limit run serialized per user.
/// </summary>
public sealed class SavedFoodMutationHandler(
    AppDbContext context,
    IUserContext userContext,
    TimeProvider timeProvider,
    IChangeCollector? changeCollector = null) : ISavedFoodMutationHandler
{
    public async Task<SavedFoodSnapshot> SaveAsync(
        SaveSavedFoodMutation mutation,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(mutation);
        _ = CurrentUserId();
        SavedFood? food = await LoadAsync(mutation.SavedFoodId, cancellationToken);
        DateTime utcNow = timeProvider.GetUtcNow().UtcDateTime;
        SavedFoodDraft values = mutation.Values;
        await using IDbContextTransaction? transaction = context.Database.CurrentTransaction is null
            ? await context.Database.BeginTransactionAsync(cancellationToken)
            : null;
        SavedFoodSnapshot? previous = null;
        if (food is null)
        {
            if (mutation.BaseVersion != 0) throw new SavedFoodNotFoundException();
            await EnsureAllowedAsync(mutation.SavedFoodId, values.Barcodes, activates: true, cancellationToken);
            // Origin and source are fixed when the food is created.
            food = new SavedFood
            {
                Id = mutation.SavedFoodId,
                Origin = values.Origin,
                SourceProvider = values.SourceProvider,
                SourceCode = values.SourceCode,
                SourceRetrievedAtUtc = values.SourceRetrievedAtUtc,
                CreatedAtUtc = utcNow,
                UpdatedAtUtc = utcNow,
                Version = 1,
                Status = SavedFoodStatus.Active,
            };
            context.SavedFoods.Add(food);
        }
        else
        {
            if (food.Version != mutation.BaseVersion)
                throw new SavedFoodConflictException("The saved food changed since the supplied base version.");
            previous = SavedFoodSnapshot.From(food);
            await EnsureAllowedAsync(
                food.Id, values.Barcodes, activates: food.Status == SavedFoodStatus.Archived, cancellationToken);
            // Removals are flushed before the positions are reused by the replacement rows.
            context.SavedFoodPortions.RemoveRange(food.Portions.ToArray());
            context.SavedFoodBarcodes.RemoveRange(food.Barcodes.ToArray());
            await SaveAsync(cancellationToken);
            food.Status = SavedFoodStatus.Active;
            food.UpdatedAtUtc = utcNow;
            food.Version++;
        }

        Apply(food, values, SavedFoodRules.ValuesEditedByUser(food.Origin, values, previous));
        SavedFoodPortion[] portions = values.Portions
            .Select((item, position) => new SavedFoodPortion
            {
                SavedFoodId = food.Id,
                Position = position,
                Label = item.Label,
                Grams = item.Grams,
            })
            .ToArray();
        SavedFoodBarcode[] barcodes = values.Barcodes
            .Select((item, position) => new SavedFoodBarcode { SavedFoodId = food.Id, Position = position, Barcode = item })
            .ToArray();
        context.SavedFoodPortions.AddRange(portions);
        context.SavedFoodBarcodes.AddRange(barcodes);
        await SaveAsync(cancellationToken);
        if (transaction is not null) await transaction.CommitAsync(cancellationToken);
        SavedFoodSnapshot snapshot = SavedFoodSnapshot.From(food) with
        {
            Portions = values.Portions,
            Barcodes = values.Barcodes,
        };
        changeCollector?.CaptureUpsert(snapshot);
        return snapshot;
    }

    public async Task<SavedFoodSnapshot> ArchiveAsync(
        ArchiveSavedFoodMutation mutation,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(mutation);
        _ = CurrentUserId();
        SavedFood food = await LoadAsync(mutation.SavedFoodId, cancellationToken)
            ?? throw new SavedFoodNotFoundException();
        if (food.Version != mutation.BaseVersion)
            throw new SavedFoodConflictException("The saved food changed since the supplied base version.");
        if (food.Status != SavedFoodStatus.Archived)
        {
            food.Status = SavedFoodStatus.Archived;
            food.UpdatedAtUtc = timeProvider.GetUtcNow().UtcDateTime;
            food.Version++;
            await SaveAsync(cancellationToken);
        }

        SavedFoodSnapshot snapshot = SavedFoodSnapshot.From(food);
        changeCollector?.CaptureUpsert(snapshot);
        return snapshot;
    }

    private Task<SavedFood?> LoadAsync(Guid savedFoodId, CancellationToken cancellationToken) => context.SavedFoods
        .Include(item => item.Portions)
        .Include(item => item.Barcodes)
        .AsSplitQuery()
        .SingleOrDefaultAsync(item => item.Id == savedFoodId, cancellationToken);

    /// <summary>
    /// Rejects a barcode of another active food and, when the save makes a food active, the 1,001st active food.
    /// </summary>
    private async Task EnsureAllowedAsync(
        Guid savedFoodId,
        IReadOnlyList<string> barcodes,
        bool activates,
        CancellationToken cancellationToken)
    {
        if (barcodes.Count > 0)
        {
            string[] wanted = barcodes.ToArray();
            var taken = await context.SavedFoodBarcodes
                .AsNoTracking()
                .Where(item => wanted.Contains(item.Barcode) &&
                    item.SavedFoodId != savedFoodId &&
                    item.SavedFood.Status == SavedFoodStatus.Active)
                .Select(item => new { item.SavedFoodId, item.SavedFood.Name, item.Barcode })
                .ToArrayAsync(cancellationToken);
            var first = taken.OrderBy(item => Array.IndexOf(wanted, item.Barcode)).FirstOrDefault();
            if (first is not null) throw new SavedFoodBarcodeTakenException(first.SavedFoodId, first.Name, first.Barcode);
        }

        if (!activates) return;
        int active = await context.SavedFoods.CountAsync(
            item => item.Status == SavedFoodStatus.Active && item.Id != savedFoodId,
            cancellationToken);
        if (active >= NutritionLimits.MaxSavedFoods) throw new SavedFoodLimitReachedException();
    }

    private static void Apply(SavedFood food, SavedFoodDraft values, bool valuesEditedByUser)
    {
        food.ValuesEditedByUser = valuesEditedByUser;
        food.Name = values.Name;
        food.Brand = values.Brand;
        food.Category = values.Category;
        food.KilocaloriesPer100Grams = values.Per100Grams.Kilocalories;
        food.ProteinGramsPer100Grams = values.Per100Grams.ProteinGrams;
        food.CarbohydrateGramsPer100Grams = values.Per100Grams.CarbohydrateGrams;
        food.FatGramsPer100Grams = values.Per100Grams.FatGrams;
        food.SaltGramsPer100Grams = values.Per100Grams.SaltGrams;
        food.FiberGramsPer100Grams = values.Per100Grams.FiberGrams;
        food.CaffeineMilligramsPer100Grams = values.Per100Grams.CaffeineMilligrams;
    }

    private async Task SaveAsync(CancellationToken cancellationToken)
    {
        try { await context.SaveChangesAsync(cancellationToken); }
        catch (DbUpdateConcurrencyException)
        {
            throw new SavedFoodConflictException("The saved food changed concurrently.");
        }
        // The lookup already found the user's own food, so a key violation means the id belongs to another user. No
        // pull heals that; the sync processor reports it as a permanent invalid payload.
    }

    private Guid CurrentUserId() =>
        userContext.UserId ?? throw new UnauthorizedAccessException("An authenticated user is required.");
}
