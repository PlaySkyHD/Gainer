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
    decimal? SaltPer100Grams = null);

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
/// is copied, and values the assistant states are marked with the provider „Assistent“.
/// </summary>
public sealed class FoodSources(IExternalFoodCatalog catalog, INutritionQueries nutrition, TimeProvider timeProvider)
{
    /// <summary>Provider of values an assistant stated itself.</summary>
    public const string AssistantProvider = "Assistent";

    private const int RecentEntriesSearched = 50;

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
    /// recent entry keeps its last amount and a catalog product its serving size.
    /// </summary>
    public async Task<FoodAmount> ResolveAsync(
        FoodInput food,
        decimal? grams,
        decimal? pieces,
        CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(food);
        int sources = (food.Barcode is null ? 0 : 1) + (food.RecentEntryId is null ? 0 : 1) + (food.Name is null ? 0 : 1);
        if (sources != 1)
        {
            throw new McpException("Give exactly one food source: barcode, recentEntryId, or name with kcalPer100g.");
        }

        (string name, string? brand, NutritionPer100Grams per100, NutritionSourceSnapshot? source, decimal? pieceGrams, decimal? defaultGrams) =
            food switch
            {
                { Barcode: { } barcode } => await FromCatalogAsync(barcode, cancellationToken),
                { RecentEntryId: { } entryId } => await FromRecentAsync(entryId, cancellationToken),
                _ => FromStatedValues(food),
            };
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

    private async Task<(string, string?, NutritionPer100Grams, NutritionSourceSnapshot?, decimal?, decimal?)> FromRecentAsync(
        Guid entryId,
        CancellationToken cancellationToken)
    {
        NutritionEntrySnapshot entry = (await nutrition.GetRecentEntriesAsync(RecentEntriesSearched, cancellationToken))
            .FirstOrDefault(item => item.EntryId == entryId)
            ?? throw new McpException("No recent food with this entry ID; call list_recent_foods for current IDs.");
        return (entry.ProductName, entry.Brand, entry.Per100Grams, entry.Source, entry.Portion?.PieceGrams, entry.AmountGrams);
    }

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
                food.FiberPer100Grams),
            new NutritionSourceSnapshot(AssistantProvider, null, timeProvider.GetUtcNow().UtcDateTime, 100m),
            null,
            null);
    }

    /// <summary>Stable text of a food and amount, for de-duplication of repeated calls.</summary>
    public static string Describe(FoodInput food, decimal? grams, decimal? pieces) => string.Join(
        '|',
        food.Barcode,
        food.RecentEntryId,
        food.Name?.Trim().ToUpperInvariant(),
        food.Brand?.Trim().ToUpperInvariant(),
        Invariant(food.KilocaloriesPer100Grams),
        Invariant(food.ProteinPer100Grams),
        Invariant(food.CarbohydratePer100Grams),
        Invariant(food.FatPer100Grams),
        Invariant(food.FiberPer100Grams),
        Invariant(food.SaltPer100Grams),
        Invariant(grams),
        Invariant(pieces));

    private static string Invariant(decimal? value) => value?.ToString(CultureInfo.InvariantCulture) ?? string.Empty;
}
