using System.Globalization;
using Gainer.Core.Nutrition;
using ModelContextProtocol;

namespace Gainer.Api.Mcp;

/// <summary>A food a write tool may log: by barcode, from a recent entry, or with values the assistant states.</summary>
public sealed record FoodInput(
    string? Barcode = null,
    Guid? RecentEntryId = null,
    string? Name = null,
    string? Brand = null,
    decimal? KilocaloriesPer100Grams = null,
    decimal? ProteinPer100Grams = null,
    decimal? CarbohydratePer100Grams = null,
    decimal? FatPer100Grams = null,
    decimal? FiberPer100Grams = null,
    decimal? SaltPer100Grams = null)
{
    /// <summary>Caffeine in mg per 100 g of a food with stated values; null when unknown.</summary>
    public decimal? CaffeineMilligramsPer100Grams { get; init; }

    /// <summary>An active saved food of the user as the source; the entry is a snapshot of it.</summary>
    public Guid? SavedFoodId { get; init; }
}

/// <summary>A resolved food with its values per 100 g and the amount to log.</summary>
public sealed record FoodAmount(
    string Name,
    string? Brand,
    decimal Grams,
    NutritionPer100Grams Per100Grams,
    NutritionSourceSnapshot? Source,
    NutritionPortion? Portion);

/// <summary>
/// Resolves foods for the write tools the way the app does: the catalog supplies values of a barcode, a recent entry
/// is copied, a saved food becomes a snapshot, and values the assistant states are marked with the provider „Assistent“.
/// </summary>
public sealed class FoodSources(
    IExternalFoodCatalog catalog,
    INutritionQueries nutrition,
    ISavedFoodQueries savedFoods,
    TimeProvider timeProvider)
{
    /// <summary>Provider of values an assistant stated itself.</summary>
    public const string AssistantProvider = "Assistent";

    /// <summary>A barcode of 4 to 32 digits, as the app's catalog endpoint accepts it.</summary>
    public static string Barcode(string? barcode)
    {
        string value = barcode?.Trim() ?? string.Empty;
        return value.Length is < 4 or > 32 || !value.All(char.IsAsciiDigit)
            ? throw new McpException("barcode must contain 4 to 32 digits.")
            : value;
    }

    /// <summary>
    /// Resolves exactly one source of <paramref name="food"/> and the amount in grams or pieces. Without an amount, a
    /// recent food takes its habitual portion in <paramref name="meal"/> (otherwise its last portion) as the app's „+“,
    /// and a catalog product its serving size.
    /// </summary>
    public async Task<FoodAmount> ResolveAsync(
        FoodInput food,
        decimal? grams,
        decimal? pieces,
        MealType? meal,
        CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(food);
        int sources = (food.Barcode is null ? 0 : 1) + (food.RecentEntryId is null ? 0 : 1) + (food.Name is null ? 0 : 1) +
            (food.SavedFoodId is null ? 0 : 1);
        if (sources != 1)
        {
            throw new McpException(
                "Give exactly one food source: barcode, recentEntryId, savedFoodId, or name with kcalPer100g.");
        }

        if (food.RecentEntryId is { } entryId)
        {
            return await FromRecentAsync(entryId, grams, pieces, meal, cancellationToken);
        }

        if (food.SavedFoodId is { } savedFoodId)
        {
            return await FromSavedAsync(savedFoodId, grams, pieces, cancellationToken);
        }

        (string name, string? brand, NutritionPer100Grams per100, NutritionSourceSnapshot? source, decimal? pieceGrams, decimal? defaultGrams) =
            food.Barcode is { } barcode ? await FromCatalogAsync(barcode, cancellationToken) : FromStatedValues(food);
        return Amount(name, brand, per100, source, pieceGrams, grams ?? (pieces is null ? defaultGrams : null), pieces);
    }

    /// <summary>The amount in grams; with pieces the grams follow from the piece weight as in the app.</summary>
    public static FoodAmount Amount(
        string name,
        string? brand,
        NutritionPer100Grams per100,
        NutritionSourceSnapshot? source,
        decimal? pieceGrams,
        decimal? grams,
        decimal? pieces)
    {
        if (pieces is { } count)
        {
            if (pieceGrams is not { } weight)
            {
                throw new McpException("This food has no piece weight; give grams instead of pieces.");
            }

            var portion = new NutritionPortion(weight, count);
            return new FoodAmount(name, brand, portion.AmountGrams!.Value, per100, source, portion);
        }

        if (grams is not { } amount)
        {
            throw new McpException("Give the amount in grams (or pieces).");
        }

        return new FoodAmount(
            name, brand, amount, per100, source, pieceGrams is { } piece ? new NutritionPortion(piece, null) : null);
    }

    private async Task<(string, string?, NutritionPer100Grams, NutritionSourceSnapshot?, decimal?, decimal?)> FromCatalogAsync(
        string barcode,
        CancellationToken cancellationToken)
    {
        FoodCatalogProduct product = await GainerFoodTools.Catalog(
            () => catalog.GetByBarcodeAsync(Barcode(barcode), cancellationToken));
        return (
            product.ProductName,
            product.Brand,
            product.NutrientsPer100Grams,
            new NutritionSourceSnapshot(product.Source, product.Barcode, product.RetrievedAtUtc, product.BasisGrams),
            null,
            product.ServingGrams);
    }

    /// <summary>
    /// A recent food with the values of its newest entry. Without an amount, a portion logged in pieces counts as that
    /// many pieces of the newest piece weight, otherwise its grams count.
    /// </summary>
    private async Task<FoodAmount> FromRecentAsync(
        Guid entryId,
        decimal? grams,
        decimal? pieces,
        MealType? meal,
        CancellationToken cancellationToken)
    {
        RecentFoodSnapshot food = (await nutrition.GetRecentFoodsAsync(RecentFoods.MaxLimit, cancellationToken))
            .FirstOrDefault(item => item.Newest.EntryId == entryId)
            ?? throw new McpException("No recent food with this entry ID; call list_recent_foods for current IDs.");
        NutritionEntrySnapshot newest = food.Newest;
        decimal? pieceGrams = newest.Portion?.PieceGrams;
        if (grams is null && pieces is null)
        {
            RecentPortion portion = food.PortionFor(meal);
            if (portion.Pieces is { } count && pieceGrams is not null)
            {
                pieces = count;
            }
            else
            {
                grams = portion.Grams;
            }
        }

        return Amount(newest.ProductName, newest.Brand, newest.Per100Grams, newest.Source, pieceGrams, grams, pieces);
    }

    /// <summary>
    /// An active saved food as a snapshot (name, brand, values and source as the app creates it). Without an amount its
    /// default amount counts; pieces count the first portion of the food.
    /// </summary>
    private async Task<FoodAmount> FromSavedAsync(
        Guid savedFoodId,
        decimal? grams,
        decimal? pieces,
        CancellationToken cancellationToken)
    {
        SavedFoodSnapshot food = await ActiveSavedFoodAsync(savedFoods, savedFoodId, cancellationToken);
        SavedFoodEntryFood entry = SavedFoodRules.EntryFood(food);
        decimal? pieceGrams = food.Portions.Count > 0 ? food.Portions[0].Grams : null;
        if (grams is null && pieces is null)
        {
            SavedFoodAmount amount = (await savedFoods.DefaultAmountsAsync([food], cancellationToken))[food.SavedFoodId];
            pieceGrams = amount.Portion?.PieceGrams;
            pieces = amount.Portion?.PieceCount;
            grams = pieces is null ? amount.Grams : null;
        }

        return Amount(entry.Name, entry.Brand, entry.Per100Grams, entry.Source, pieceGrams, grams, pieces);
    }

    /// <summary>The user's active saved food; another user's id is not found like an unknown one.</summary>
    internal static async Task<SavedFoodSnapshot> ActiveSavedFoodAsync(
        ISavedFoodQueries savedFoods,
        Guid savedFoodId,
        CancellationToken cancellationToken) =>
        await savedFoods.GetAsync(savedFoodId, cancellationToken) is { Status: SavedFoodStatus.Active } food
            ? food
            : throw new McpException("No active saved food with this ID; call list_saved_foods for current IDs.");

    private (string, string?, NutritionPer100Grams, NutritionSourceSnapshot?, decimal?, decimal?) FromStatedValues(FoodInput food)
    {
        if (food.KilocaloriesPer100Grams is not { } kilocalories)
        {
            throw new McpException("kcalPer100g is required with a name.");
        }

        return (
            food.Name!,
            food.Brand,
            new NutritionPer100Grams(
                kilocalories,
                food.ProteinPer100Grams,
                food.CarbohydratePer100Grams,
                food.FatPer100Grams,
                food.SaltPer100Grams,
                food.FiberPer100Grams,
                food.CaffeineMilligramsPer100Grams),
            new NutritionSourceSnapshot(AssistantProvider, null, timeProvider.GetUtcNow().UtcDateTime, 100m),
            null,
            null);
    }

    /// <summary>Stable text of a food and amount, for de-duplication of repeated calls.</summary>
    public static string Describe(FoodInput food, decimal? grams, decimal? pieces) => string.Join(
        '|',
        food.Barcode,
        food.RecentEntryId,
        food.SavedFoodId,
        food.Name?.Trim().ToUpperInvariant(),
        food.Brand?.Trim().ToUpperInvariant(),
        Invariant(food.KilocaloriesPer100Grams),
        Invariant(food.ProteinPer100Grams),
        Invariant(food.CarbohydratePer100Grams),
        Invariant(food.FatPer100Grams),
        Invariant(food.FiberPer100Grams),
        Invariant(food.SaltPer100Grams),
        Invariant(food.CaffeineMilligramsPer100Grams),
        Invariant(grams),
        Invariant(pieces));

    private static string Invariant(decimal? value) => value?.ToString(CultureInfo.InvariantCulture) ?? string.Empty;
}
