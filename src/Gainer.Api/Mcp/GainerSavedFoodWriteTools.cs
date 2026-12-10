using System.ComponentModel;
using System.Globalization;
using Gainer.Core.Connectors;
using Gainer.Core.Nutrition;
using Gainer.Core.Security;
using Gainer.Core.Sync;
using ModelContextProtocol;
using ModelContextProtocol.Protocol;
using ModelContextProtocol.Server;

namespace Gainer.Api.Mcp;

/// <summary>
/// Saves, changes, restores and archives the user's saved foods for connected assistants with write permission. Every
/// write needs an active writer on sync protocol 13, which knows saved foods.
/// </summary>
[McpServerToolType]
public sealed class GainerSavedFoodWriteTools(
    IConnectorWriter writer,
    ISavedFoodQueries savedFoods,
    INutritionQueries nutrition,
    IExternalFoodCatalog catalog,
    ConnectorConfirmations confirmations,
    ConnectorWriteDeduplicator deduplicator,
    IUserContext userContext)
{
    private const string ConfirmHint = " Changing, restoring or archiving needs the user's confirmation: the first " +
        "call changes nothing and returns a summary and a confirmationToken (unless the client asks the user itself); " +
        "show the summary, and only after the user agrees call again with the same arguments and the token. Only on " +
        "the user's explicit request.";

    private const string OpenFoodFactsProvider = "Open Food Facts";

    [McpServerTool(Name = "save_saved_food", Title = "Lebensmittel speichern", ReadOnly = false, Destructive = true,
        Idempotent = false, OpenWorld = true, UseStructuredContent = true)]
    [Description("Saves a food in the user's saved foods (the app's „Gespeichert“) or changes one. Without savedFoodId " +
        "it creates one without confirmation: from fromBarcode (if an active saved food already has the barcode, the " +
        "result is AlreadySaved with its savedFoodId and nothing is added; otherwise the Open Food Facts product is " +
        "bookmarked with its source), from fromRecentEntryId (a food of list_recent_foods; BLS and Open Food Facts " +
        "entries keep their source), or as an own food from name and kcalPer100g. Stated name, brand, values, " +
        "category, portions and barcodes override those of the source. With savedFoodId (from list_saved_foods) it " +
        "changes that food or restores an archived one: omitted values stay, portions and barcodes replace the stored " +
        "ones when given, an empty brand clears it. Limits: name 1–200 characters, kcal 0–950 per 100 g, protein, " +
        "carbohydrates and fat each at most 100 g and together at most 105 g per 100 g, up to 10 portions and 5 " +
        "barcodes; a barcode belongs to one active saved food only, and at most 1000 can be active." + ConfirmHint)]
    public async Task<WriteResult<SavedFoodResult>> SaveSavedFood(
        RequestContext<CallToolRequestParams> request,
        [Description("ID of a saved food to change or restore, from list_saved_foods.")] Guid? savedFoodId = null,
        [Description("Barcode of a product to bookmark from Open Food Facts, 4 to 32 digits.")] string? fromBarcode = null,
        [Description("Entry ID from list_recent_foods to save that food.")] Guid? fromRecentEntryId = null,
        [Description("Name, 1 to 200 characters; required for an own food.")] string? name = null,
        [Description("Brand, at most 160 characters; empty clears it.")] string? brand = null,
        [Description("Category: FruitVegetables, BreadGrainsSides, DairyEggs, MeatFish, LegumesNutsTofu, SnacksSweets, Drinks, Supplements or Other (default).")] SavedFoodCategory? category = null,
        [Description("kcal per 100 g, 0 to 950; required for an own food.")] decimal? kcalPer100g = null,
        [Description("Protein in g per 100 g.")] decimal? proteinPer100g = null,
        [Description("Carbohydrates in g per 100 g.")] decimal? carbsPer100g = null,
        [Description("Fat in g per 100 g.")] decimal? fatPer100g = null,
        [Description("Fiber in g per 100 g.")] decimal? fiberPer100g = null,
        [Description("Salt in g per 100 g.")] decimal? saltPer100g = null,
        [Description("Caffeine in mg per 100 g, only when known.")] decimal? caffeineMilligramsPer100Grams = null,
        [Description("Portions with label and grams, e.g. „1 Becher“ 150 g; replaces the stored ones.")] IReadOnlyList<SavedFoodPortionInput>? portions = null,
        [Description("Barcodes, 4 to 32 digits each; replaces the stored ones.")] IReadOnlyList<string>? barcodes = null,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        CancellationToken cancellationToken = default)
    {
        var stated = new StatedValues(
            name, brand, category,
            new NutrientValues(kcalPer100g, proteinPer100g, carbsPer100g, fatPer100g, fiberPer100g, saltPer100g, caffeineMilligramsPer100Grams),
            portions?.Select(portion => new SavedFoodPortionValue(portion.Label, portion.Grams)).ToArray(),
            barcodes);
        if (savedFoodId is { } id)
        {
            if (fromBarcode is not null || fromRecentEntryId is not null)
            {
                throw new McpException("fromBarcode and fromRecentEntryId only create a new saved food; omit savedFoodId.");
            }

            return await ChangeAsync(request, id, stated, confirmationToken, cancellationToken);
        }

        return await CreateAsync(request, stated, fromBarcode, fromRecentEntryId, cancellationToken);
    }

    [McpServerTool(Name = "archive_saved_food", Title = "Lebensmittel archivieren", ReadOnly = false, Destructive = true,
        Idempotent = false, OpenWorld = false, UseStructuredContent = true)]
    [Description("Archives a saved food (ID from list_saved_foods), as removing it from „Gespeichert“ in the app. " +
        "Logged entries and saved meals keep their values; save_saved_food with the ID restores it." + ConfirmHint)]
    public async Task<WriteResult<SavedFoodResult>> ArchiveSavedFood(
        RequestContext<CallToolRequestParams> request,
        [Description("ID of the saved food.")] Guid savedFoodId,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        CancellationToken cancellationToken = default)
    {
        SavedFoodSnapshot existing = await savedFoods.GetAsync(savedFoodId, cancellationToken)
            ?? throw new McpException("No saved food with this ID.");
        if (existing.Status == SavedFoodStatus.Archived)
        {
            return new WriteResult<SavedFoodResult>(
                WriteStatus.Unchanged, $"„{existing.Name}“ ist schon archiviert.", Result: SavedFoodResult.From(existing));
        }

        if (confirmations.Check<SavedFoodResult>(request, UserId(), $"{savedFoodId}|{existing.Version}",
            $"Gespeichertes Lebensmittel „{existing.Name}“ archivieren?", confirmationToken) is { } pending)
        {
            return pending;
        }

        return await McpWrites.RunAsync(() => writer.WriteAsync(SyncResourceProtocol.ProtocolThirteen, async (session, token) =>
        {
            SavedFoodSnapshot saved = await session.ArchiveSavedFoodAsync(savedFoodId, existing.Version, token);
            return new WriteResult<SavedFoodResult>(
                WriteStatus.Done, $"„{saved.Name}“ archiviert.", Result: SavedFoodResult.From(saved));
        }, cancellationToken));
    }

    private async Task<WriteResult<SavedFoodResult>> CreateAsync(
        RequestContext<CallToolRequestParams> request,
        StatedValues stated,
        string? fromBarcode,
        Guid? fromRecentEntryId,
        CancellationToken cancellationToken)
    {
        if (fromBarcode is not null && fromRecentEntryId is not null)
        {
            throw new McpException("Give fromBarcode or fromRecentEntryId, not both.");
        }

        SavedFoodInput source;
        if (fromBarcode is not null)
        {
            string code = FoodSources.Barcode(fromBarcode);
            if (await savedFoods.FindActiveByBarcodeAsync(code, cancellationToken) is { } existing)
            {
                return new WriteResult<SavedFoodResult>(
                    WriteStatus.AlreadySaved,
                    $"„{existing.Name}“ ist schon gespeichert; nichts hinzugefügt.",
                    Result: SavedFoodResult.From(existing));
            }

            // The catalog is asked before the write: no network call while the sync state is locked.
            source = await FromCatalogAsync(code, cancellationToken);
        }
        else
        {
            source = fromRecentEntryId is { } entryId ? await FromRecentAsync(entryId, cancellationToken) : new SavedFoodInput();
        }

        SavedFoodInput input = stated.ApplyTo(source) with
        {
            ValuesEditedByUser = source.ValuesEditedByUser || stated.ChangesValues(source),
        };
        return await deduplicator.RunOnceAsync(request.User, "save_saved_food", Describe(input), again: false, () =>
            McpWrites.RunAsync(() => writer.WriteAsync(SyncResourceProtocol.ProtocolThirteen, async (session, token) =>
            {
                SavedFoodSnapshot saved = await session.SaveSavedFoodAsync(
                    Guid.NewGuid(), 0, SavedFoodDraft.Create(input), token);
                return new WriteResult<SavedFoodResult>(
                    WriteStatus.Done, $"„{saved.Name}“ gespeichert.", Result: SavedFoodResult.From(saved));
            }, cancellationToken)), cancellationToken);
    }

    private async Task<WriteResult<SavedFoodResult>> ChangeAsync(
        RequestContext<CallToolRequestParams> request,
        Guid savedFoodId,
        StatedValues stated,
        string? confirmationToken,
        CancellationToken cancellationToken)
    {
        SavedFoodSnapshot existing = await savedFoods.GetAsync(savedFoodId, cancellationToken)
            ?? throw new McpException("No saved food with this ID.");
        SavedFoodInput stored = InputOf(existing);
        SavedFoodInput input = stated.ApplyTo(stored);
        bool restores = existing.Status == SavedFoodStatus.Archived;
        if (!restores && Describe(input) == Describe(stored))
        {
            return new WriteResult<SavedFoodResult>(
                WriteStatus.Unchanged, $"„{existing.Name}“ hat diese Werte schon.", Result: SavedFoodResult.From(existing));
        }

        string question = restores
            ? $"Gespeichertes Lebensmittel „{existing.Name}“ wiederherstellen{Changes(stored, input)}?"
            : $"Gespeichertes Lebensmittel „{existing.Name}“ ändern{Changes(stored, input)}?";
        string operation = string.Join('|', existing.SavedFoodId, existing.Version, Describe(input));
        if (confirmations.Check<SavedFoodResult>(request, UserId(), operation, question, confirmationToken) is { } pending)
        {
            return pending;
        }

        return await McpWrites.RunAsync(() => writer.WriteAsync(SyncResourceProtocol.ProtocolThirteen, async (session, token) =>
        {
            SavedFoodSnapshot saved = await session.SaveSavedFoodAsync(
                existing.SavedFoodId, existing.Version, SavedFoodDraft.Create(input), token);
            string done = restores ? "wiederhergestellt" : "gespeichert";
            return new WriteResult<SavedFoodResult>(
                WriteStatus.Done, $"„{saved.Name}“ {done}.", Result: SavedFoodResult.From(saved));
        }, cancellationToken));
    }

    /// <summary>The Open Food Facts product bookmarked with its source; its serving size becomes a portion.</summary>
    private async Task<SavedFoodInput> FromCatalogAsync(string barcode, CancellationToken cancellationToken)
    {
        FoodCatalogProduct product = await GainerFoodTools.Catalog(
            () => catalog.GetByBarcodeAsync(barcode, cancellationToken));
        return new SavedFoodInput
        {
            Origin = SavedFoodOrigin.OpenFoodFacts,
            SourceProvider = product.Source,
            SourceRetrievedAtUtc = product.RetrievedAtUtc,
            Name = product.ProductName,
            Brand = product.Brand,
            KilocaloriesPer100Grams = product.NutrientsPer100Grams.Kilocalories,
            ProteinGramsPer100Grams = product.NutrientsPer100Grams.ProteinGrams,
            CarbohydrateGramsPer100Grams = product.NutrientsPer100Grams.CarbohydrateGrams,
            FatGramsPer100Grams = product.NutrientsPer100Grams.FatGrams,
            SaltGramsPer100Grams = product.NutrientsPer100Grams.SaltGrams,
            FiberGramsPer100Grams = product.NutrientsPer100Grams.FiberGrams,
            CaffeineMilligramsPer100Grams = product.NutrientsPer100Grams.CaffeineMilligrams,
            Portions = product.ServingGrams is { } serving and > 0m and <= NutritionPortion.MaxPieceGrams
                ? [new SavedFoodPortionValue("1 Portion", serving)]
                : [],
            Barcodes = [barcode],
        };
    }

    /// <summary>
    /// A recent food with the values of its newest entry. A BLS or Open Food Facts source makes it a bookmarked catalog
    /// food (BLS without code); any other source makes it an own food. A known piece weight becomes a portion.
    /// </summary>
    private async Task<SavedFoodInput> FromRecentAsync(Guid entryId, CancellationToken cancellationToken)
    {
        NutritionEntrySnapshot entry = (await nutrition.GetRecentFoodsAsync(RecentFoods.MaxLimit, cancellationToken))
            .Select(food => food.Newest)
            .FirstOrDefault(item => item.EntryId == entryId)
            ?? throw new McpException("No recent food with this entry ID; call list_recent_foods for current IDs.");
        (SavedFoodOrigin origin, string? provider, bool edited) = OriginOf(entry.Source?.Provider);
        string? barcode = entry.Source?.Barcode;
        return new SavedFoodInput
        {
            Origin = origin,
            SourceProvider = provider,
            SourceRetrievedAtUtc = origin == SavedFoodOrigin.OpenFoodFacts ? entry.Source?.RetrievedAtUtc : null,
            ValuesEditedByUser = edited,
            Name = entry.ProductName,
            Brand = entry.Brand,
            KilocaloriesPer100Grams = entry.Per100Grams.Kilocalories,
            ProteinGramsPer100Grams = entry.Per100Grams.ProteinGrams,
            CarbohydrateGramsPer100Grams = entry.Per100Grams.CarbohydrateGrams,
            FatGramsPer100Grams = entry.Per100Grams.FatGrams,
            SaltGramsPer100Grams = entry.Per100Grams.SaltGrams,
            FiberGramsPer100Grams = entry.Per100Grams.FiberGrams,
            CaffeineMilligramsPer100Grams = entry.Per100Grams.CaffeineMilligrams,
            Portions = entry.Portion?.PieceGrams is { } pieceGrams ? [new SavedFoodPortionValue("1 Stück", pieceGrams)] : [],
            Barcodes = barcode is { Length: >= 4 and <= 32 } && barcode.All(char.IsAsciiDigit) ? [barcode] : [],
        };
    }

    /// <summary>
    /// Origin of a logged entry's source: „BLS …“ and „Open Food Facts“ (also with the suffix of changed values) are
    /// catalog sources, everything else (own foods, the assistant, labels) is an own food.
    /// </summary>
    internal static (SavedFoodOrigin Origin, string? Provider, bool Edited) OriginOf(string? provider)
    {
        string value = provider?.Trim() ?? string.Empty;
        bool edited = value.EndsWith(SavedFoodRules.EditedSuffix, StringComparison.Ordinal);
        if (edited) value = value[..^SavedFoodRules.EditedSuffix.Length];
        if (value.StartsWith("BLS", StringComparison.Ordinal)) return (SavedFoodOrigin.Bls, value, edited);
        return value == OpenFoodFactsProvider
            ? (SavedFoodOrigin.OpenFoodFacts, value, edited)
            : (SavedFoodOrigin.Own, null, false);
    }

    private static SavedFoodInput InputOf(SavedFoodSnapshot food) => new()
    {
        Origin = food.Origin,
        SourceProvider = food.SourceProvider,
        SourceCode = food.SourceCode,
        SourceRetrievedAtUtc = food.SourceRetrievedAtUtc,
        Name = food.Name,
        Brand = food.Brand,
        Category = food.Category,
        KilocaloriesPer100Grams = food.Per100Grams.Kilocalories,
        ProteinGramsPer100Grams = food.Per100Grams.ProteinGrams,
        CarbohydrateGramsPer100Grams = food.Per100Grams.CarbohydrateGrams,
        FatGramsPer100Grams = food.Per100Grams.FatGrams,
        SaltGramsPer100Grams = food.Per100Grams.SaltGrams,
        FiberGramsPer100Grams = food.Per100Grams.FiberGrams,
        CaffeineMilligramsPer100Grams = food.Per100Grams.CaffeineMilligrams,
        Portions = food.Portions,
        Barcodes = food.Barcodes,
    };

    /// <summary>The changed parts in German, e.g. „ (Name, Nährwerte)“; empty when nothing but the status changes.</summary>
    private static string Changes(SavedFoodInput before, SavedFoodInput after)
    {
        var parts = new List<string>();
        if (!string.Equals(before.Name, after.Name, StringComparison.Ordinal)) parts.Add("Name");
        if (!string.Equals(before.Brand ?? string.Empty, after.Brand ?? string.Empty, StringComparison.Ordinal)) parts.Add("Marke");
        if (before.Category != after.Category) parts.Add("Kategorie");
        if (NutrientValues.Of(before) != NutrientValues.Of(after)) parts.Add("Nährwerte");
        if (PortionText(before) != PortionText(after)) parts.Add("Portionen");
        if (BarcodeText(before) != BarcodeText(after)) parts.Add("Barcodes");
        return parts.Count == 0 ? string.Empty : $" ({string.Join(", ", parts)})";
    }

    /// <summary>Stable text of a food's values, for confirmations and de-duplication of repeated calls.</summary>
    private static string Describe(SavedFoodInput input) => string.Join(
        '|',
        input.Origin,
        input.Name?.Trim(),
        input.Brand?.Trim(),
        input.Category,
        NutrientValues.Of(input).ToString(),
        PortionText(input),
        BarcodeText(input));

    private static string PortionText(SavedFoodInput input) => string.Join(
        ';', (input.Portions ?? []).Select(portion => $"{portion.Label}={Invariant(SavedFoodRules.Hundredths(portion.Grams))}"));

    private static string BarcodeText(SavedFoodInput input) => string.Join(';', input.Barcodes ?? []);

    // Without trailing zeros, so 4.5 and the stored 4.50 describe the same value.
    private static string Invariant(decimal? value) =>
        value?.ToString("0.############", CultureInfo.InvariantCulture) ?? string.Empty;

    private Guid UserId() => userContext.UserId ?? throw new McpException("No user.");

    /// <summary>Values the assistant stated; each one overrides the value of the source or the stored food.</summary>
    private sealed record StatedValues(
        string? Name,
        string? Brand,
        SavedFoodCategory? Category,
        NutrientValues Nutrients,
        IReadOnlyList<SavedFoodPortionValue>? Portions,
        IReadOnlyList<string>? Barcodes)
    {
        public SavedFoodInput ApplyTo(SavedFoodInput source) => source with
        {
            Name = Name ?? source.Name,
            Brand = Brand ?? source.Brand,
            Category = Category ?? source.Category,
            KilocaloriesPer100Grams = Nutrients.Kilocalories ?? source.KilocaloriesPer100Grams,
            ProteinGramsPer100Grams = Nutrients.Protein ?? source.ProteinGramsPer100Grams,
            CarbohydrateGramsPer100Grams = Nutrients.Carbohydrates ?? source.CarbohydrateGramsPer100Grams,
            FatGramsPer100Grams = Nutrients.Fat ?? source.FatGramsPer100Grams,
            FiberGramsPer100Grams = Nutrients.Fiber ?? source.FiberGramsPer100Grams,
            SaltGramsPer100Grams = Nutrients.Salt ?? source.SaltGramsPer100Grams,
            CaffeineMilligramsPer100Grams = Nutrients.Caffeine ?? source.CaffeineMilligramsPer100Grams,
            Portions = Portions ?? source.Portions,
            Barcodes = Barcodes ?? source.Barcodes,
        };

        /// <summary>True when name, brand or a value per 100 g differs from <paramref name="source"/>.</summary>
        public bool ChangesValues(SavedFoodInput source)
        {
            SavedFoodInput applied = ApplyTo(source);
            return !string.Equals(applied.Name?.Trim(), source.Name?.Trim(), StringComparison.Ordinal) ||
                !string.Equals(applied.Brand?.Trim() ?? string.Empty, source.Brand?.Trim() ?? string.Empty, StringComparison.Ordinal) ||
                NutrientValues.Of(applied) != NutrientValues.Of(source);
        }
    }

    private sealed record NutrientValues(
        decimal? Kilocalories,
        decimal? Protein,
        decimal? Carbohydrates,
        decimal? Fat,
        decimal? Fiber,
        decimal? Salt,
        decimal? Caffeine)
    {
        /// <summary>The values as stored, rounded to hundredths, so 10.666… from the catalog equals a stated 10.67.</summary>
        public static NutrientValues Of(SavedFoodInput input) => new(
            SavedFoodRules.Hundredths(input.KilocaloriesPer100Grams),
            SavedFoodRules.Hundredths(input.ProteinGramsPer100Grams),
            SavedFoodRules.Hundredths(input.CarbohydrateGramsPer100Grams),
            SavedFoodRules.Hundredths(input.FatGramsPer100Grams),
            SavedFoodRules.Hundredths(input.FiberGramsPer100Grams),
            SavedFoodRules.Hundredths(input.SaltGramsPer100Grams),
            SavedFoodRules.Hundredths(input.CaffeineMilligramsPer100Grams));

        public override string ToString() => string.Join(
            ';', Invariant(Kilocalories), Invariant(Protein), Invariant(Carbohydrates), Invariant(Fat), Invariant(Fiber),
            Invariant(Salt), Invariant(Caffeine));
    }
}
