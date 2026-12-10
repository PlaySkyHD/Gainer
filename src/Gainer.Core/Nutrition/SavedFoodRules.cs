namespace Gainer.Core.Nutrition;

/// <summary>An amount of a saved food: grams and, for a portion or piece entry, the piece weight and count.</summary>
public sealed record SavedFoodAmount(decimal Grams, NutritionPortion? Portion);

/// <summary>Name, brand, values and source of a diary entry or meal component created from a saved food.</summary>
public sealed record SavedFoodEntryFood(
    string Name,
    string? Brand,
    NutritionPer100Grams Per100Grams,
    NutritionSourceSnapshot Source);

/// <summary>
/// Rules of saved foods that the app applies the same way (contracts/fixtures/saved-foods.json): stored value of
/// „values edited by user“, default amount, entry snapshot, search and display order.
/// </summary>
public static class SavedFoodRules
{
    /// <summary>Source of an entry created from an own food.</summary>
    public const string OwnFoodProvider = "Eigenes Lebensmittel";

    /// <summary>Appended to the catalog source when the user changed name, brand or a value.</summary>
    public const string EditedSuffix = " (von dir geändert)";

    /// <summary>
    /// Rounds a value per 100 g or a portion weight as the numeric(…, 2) columns do. Every check and comparison of
    /// saved foods uses it, so the stored food, the change feed, the app and the assistant hold the same values.
    /// </summary>
    public static decimal? Hundredths(decimal? value) =>
        value is { } number ? decimal.Round(number, 2, MidpointRounding.AwayFromZero) : null;

    /// <summary>
    /// The stored flag: false for an own food; otherwise true when the client sent true, the previous version had it,
    /// or the save changes name, brand or a value per 100 g of <paramref name="previous"/>. Category, portions,
    /// barcodes and status do not count.
    /// </summary>
    public static bool ValuesEditedByUser(SavedFoodOrigin origin, SavedFoodDraft next, SavedFoodSnapshot? previous)
    {
        ArgumentNullException.ThrowIfNull(next);
        if (origin == SavedFoodOrigin.Own) return false;
        if (next.ValuesEditedByUser || previous is { ValuesEditedByUser: true }) return true;
        return previous is not null &&
            (!string.Equals(previous.Name, next.Name, StringComparison.Ordinal) ||
             !string.Equals(previous.Brand, next.Brand, StringComparison.Ordinal) ||
             previous.Per100Grams != next.Per100Grams);
    }

    /// <summary>The default amount of <paramref name="food"/>; see <see cref="DefaultAmounts"/>.</summary>
    public static SavedFoodAmount DefaultAmount(SavedFoodSnapshot food, IEnumerable<RecentFoodUse> history)
    {
        ArgumentNullException.ThrowIfNull(food);
        return DefaultAmounts([food], history)[food.SavedFoodId];
    }

    /// <summary>
    /// Grams and pieces of the newest own entry (order of „Zuletzt verwendet“) whose source barcode is one of the
    /// food's barcodes, or, for a food without barcodes, with the same trimmed name and brand regardless of case.
    /// Without such an entry the first portion with one piece, without a portion 100 g.
    /// </summary>
    public static IReadOnlyDictionary<Guid, SavedFoodAmount> DefaultAmounts(
        IEnumerable<SavedFoodSnapshot> foods,
        IEnumerable<RecentFoodUse> history)
    {
        ArgumentNullException.ThrowIfNull(foods);
        ArgumentNullException.ThrowIfNull(history);
        var byBarcode = new Dictionary<string, (NutritionEntrySnapshot Entry, int Rank)>(StringComparer.Ordinal);
        var byName = new Dictionary<string, NutritionEntrySnapshot>(StringComparer.Ordinal);
        int rank = 0;
        foreach (NutritionEntrySnapshot entry in Newest(history))
        {
            if (entry.Source?.Barcode is { Length: > 0 } barcode) byBarcode.TryAdd(barcode, (entry, rank));
            byName.TryAdd(NameKey(entry.ProductName, entry.Brand), entry);
            rank++;
        }

        var amounts = new Dictionary<Guid, SavedFoodAmount>();
        foreach (SavedFoodSnapshot food in foods)
        {
            NutritionEntrySnapshot? match = food.Barcodes.Count > 0
                ? food.Barcodes
                    .Where(byBarcode.ContainsKey)
                    .Select(barcode => byBarcode[barcode])
                    .OrderBy(item => item.Rank)
                    .Select(item => item.Entry)
                    .FirstOrDefault()
                : byName.GetValueOrDefault(NameKey(food.Name, food.Brand));
            amounts[food.SavedFoodId] = match is not null
                ? new SavedFoodAmount(match.AmountGrams, match.Portion)
                : PortionAmount(food);
        }

        return amounts;
    }

    /// <summary>
    /// The snapshot of an entry or meal component: name, brand and values per 100 g on a basis of 100 g; the source is
    /// „Eigenes Lebensmittel“ for an own food, otherwise the saved source, marked when the user changed values. The
    /// barcode is the scanned one, otherwise the first one. The snapshot holds no reference to the saved food.
    /// </summary>
    public static SavedFoodEntryFood EntryFood(SavedFoodSnapshot food, string? scannedBarcode = null)
    {
        ArgumentNullException.ThrowIfNull(food);
        string suffix = food.ValuesEditedByUser ? EditedSuffix : string.Empty;
        string provider = food.Origin == SavedFoodOrigin.Own ? OwnFoodProvider : (food.SourceProvider ?? string.Empty) + suffix;
        string? barcode = string.IsNullOrWhiteSpace(scannedBarcode) ? FirstOrNull(food.Barcodes) : scannedBarcode.Trim();
        return new SavedFoodEntryFood(
            food.Name,
            food.Brand,
            food.Per100Grams,
            new NutritionSourceSnapshot(provider, barcode, food.SourceRetrievedAtUtc, 100m));
    }

    private static string? FirstOrNull(IReadOnlyList<string> items) => items.Count > 0 ? items[0] : null;

    /// <summary>Lower case with ä, ö, ü and ß written as ae, oe, ue and ss; the search compares these keys.</summary>
    public static string SearchKey(string? value) => (value ?? string.Empty)
        .Trim()
        .ToLowerInvariant()
        .Replace("ä", "ae", StringComparison.Ordinal)
        .Replace("ö", "oe", StringComparison.Ordinal)
        .Replace("ü", "ue", StringComparison.Ordinal)
        .Replace("ß", "ss", StringComparison.Ordinal);

    /// <summary>True when <paramref name="query"/> is empty or part of the food's name or brand.</summary>
    public static bool MatchesQuery(SavedFoodSnapshot food, string? query)
    {
        ArgumentNullException.ThrowIfNull(food);
        string key = SearchKey(query);
        return key.Length == 0 ||
            SearchKey(food.Name).Contains(key, StringComparison.Ordinal) ||
            SearchKey(food.Brand).Contains(key, StringComparison.Ordinal);
    }

    /// <summary>Category order, then name regardless of case, then id; the app sorts the same way.</summary>
    public static IEnumerable<SavedFoodSnapshot> Ordered(IEnumerable<SavedFoodSnapshot> foods) => foods
        .OrderBy(food => (int)food.Category)
        .ThenBy(food => food.Name.ToLowerInvariant(), StringComparer.Ordinal)
        .ThenBy(food => food.SavedFoodId.ToString(), StringComparer.Ordinal);

    private static IEnumerable<NutritionEntrySnapshot> Newest(IEnumerable<RecentFoodUse> history) => history
        .OrderByDescending(use => use.LocalDate)
        .ThenByDescending(use => (int)use.Entry.Meal)
        .ThenByDescending(use => use.Entry.Position)
        .Select(use => use.Entry);

    private static SavedFoodAmount PortionAmount(SavedFoodSnapshot food) => food.Portions.Count > 0
        ? new SavedFoodAmount(food.Portions[0].Grams, new NutritionPortion(food.Portions[0].Grams, 1m))
        : new SavedFoodAmount(100m, null);

    private static string NameKey(string name, string? brand) =>
        $"{name.Trim().ToLowerInvariant()}|{brand?.Trim().ToLowerInvariant() ?? string.Empty}";
}

/// <summary>Field checks of <see cref="SavedFoodDraft.Create"/>; error keys as in contracts/fixtures/saved-foods.json.</summary>
internal static class SavedFoodValidation
{
    internal static NutritionPer100Grams Per100Grams(SavedFoodInput input, Dictionary<string, string> errors)
    {
        const decimal maxMacroGrams = 100m;
        const decimal maxMacroSumGrams = 105m;
        if (input.KilocaloriesPer100Grams is null) errors["KilocaloriesPer100Grams"] = "KilocaloriesPer100Grams is required.";
        var values = new NutritionPer100Grams(
            SavedFoodRules.Hundredths(input.KilocaloriesPer100Grams) ?? 0m,
            SavedFoodRules.Hundredths(input.ProteinGramsPer100Grams),
            SavedFoodRules.Hundredths(input.CarbohydrateGramsPer100Grams),
            SavedFoodRules.Hundredths(input.FatGramsPer100Grams),
            SavedFoodRules.Hundredths(input.SaltGramsPer100Grams),
            SavedFoodRules.Hundredths(input.FiberGramsPer100Grams),
            SavedFoodRules.Hundredths(input.CaffeineMilligramsPer100Grams));
        NutritionLimits.ValidatePer100Grams(values, errors);
        if (values.Kilocalories > NutritionLimits.MaxSavedFoodKilocaloriesPer100Grams)
        {
            errors["KilocaloriesPer100Grams"] =
                $"KilocaloriesPer100Grams can be at most {NutritionLimits.MaxSavedFoodKilocaloriesPer100Grams}.";
        }

        foreach ((decimal? grams, string field) in new[]
                 {
                     (values.ProteinGrams, "ProteinGramsPer100Grams"),
                     (values.CarbohydrateGrams, "CarbohydrateGramsPer100Grams"),
                     (values.FatGrams, "FatGramsPer100Grams"),
                 })
        {
            if (grams > maxMacroGrams) errors[field] = $"{field} can be at most {maxMacroGrams} g.";
        }

        decimal sum = (values.ProteinGrams ?? 0m) + (values.CarbohydrateGrams ?? 0m) + (values.FatGrams ?? 0m);
        if (sum > maxMacroSumGrams) errors["MacroSum"] = $"Protein, carbohydrates and fat can be at most {maxMacroSumGrams} g.";
        return values;
    }

    internal static IReadOnlyList<SavedFoodPortionValue> Portions(
        IReadOnlyList<SavedFoodPortionValue?>? input,
        Dictionary<string, string> errors)
    {
        const string portionsKey = "Portions";
        SavedFoodPortionValue[] portions = (input ?? [])
            .Select(item => new SavedFoodPortionValue(item?.Label?.Trim() ?? string.Empty, SavedFoodRules.Hundredths(item?.Grams) ?? 0m))
            .ToArray();
        if (portions.Length > NutritionLimits.MaxSavedFoodPortions)
            errors[portionsKey] = $"A saved food can have at most {NutritionLimits.MaxSavedFoodPortions} portions.";
        else if (portions.Any(item => item.Label.Length is 0 or > NutritionLimits.MaxSavedFoodPortionLabelLength))
            errors[portionsKey] = $"Each portion needs a label of 1 to {NutritionLimits.MaxSavedFoodPortionLabelLength} characters.";
        else if (portions.Select(item => item.Label.ToLowerInvariant()).Distinct(StringComparer.Ordinal).Count() != portions.Length)
            errors[portionsKey] = "Portion labels must be unique.";
        else if (portions.Any(item => item.Grams is < NutritionLimits.MinAmountGrams or > NutritionPortion.MaxPieceGrams))
            errors[portionsKey] = $"Each portion must weigh {NutritionLimits.MinAmountGrams} to {NutritionPortion.MaxPieceGrams} g.";
        return portions;
    }

    internal static IReadOnlyList<string> Barcodes(IReadOnlyList<string?>? input, Dictionary<string, string> errors)
    {
        string[] barcodes = (input ?? []).Select(item => item?.Trim() ?? string.Empty).ToArray();
        if (barcodes.Length > NutritionLimits.MaxSavedFoodBarcodes)
            errors["Barcodes"] = $"A saved food can have at most {NutritionLimits.MaxSavedFoodBarcodes} barcodes.";
        else if (barcodes.Any(item => item.Length is < 4 or > 32 || !item.All(char.IsAsciiDigit)))
            errors["Barcodes"] = "Each barcode must contain 4 to 32 digits.";
        else if (barcodes.Distinct(StringComparer.Ordinal).Count() != barcodes.Length)
            errors["Barcodes"] = "A barcode can appear only once.";
        return barcodes;
    }

    internal static (string? Provider, string? Code, DateTime? RetrievedAtUtc) Source(
        SavedFoodInput input,
        Dictionary<string, string> errors)
    {
        string? provider = string.IsNullOrWhiteSpace(input.SourceProvider) ? null : input.SourceProvider.Trim();
        string? code = string.IsNullOrWhiteSpace(input.SourceCode) ? null : input.SourceCode.Trim();
        DateTime? retrievedAtUtc = input.SourceRetrievedAtUtc is { } time ? Utc(time) : null;
        (string Field, string? Error) problem = input.Origin switch
        {
            SavedFoodOrigin.Own => ("Source", provider is null && code is null && retrievedAtUtc is null ? null : "An own food has no source."),
            SavedFoodOrigin.Bls or SavedFoodOrigin.OpenFoodFacts =>
                ("Source", CatalogSourceError(input.Origin, provider, code, retrievedAtUtc)),
            _ => ("Origin", "Origin is invalid."),
        };
        if (problem.Error is not null) errors[problem.Field] = problem.Error;
        return (provider, code, retrievedAtUtc);
    }

    private static string? CatalogSourceError(SavedFoodOrigin origin, string? provider, string? code, DateTime? retrievedAtUtc)
    {
        if (provider is null || provider.Length > NutritionLimits.MaxSavedFoodSourceProviderLength)
            return $"A catalog food needs a source provider of 1 to {NutritionLimits.MaxSavedFoodSourceProviderLength} characters.";
        if (origin == SavedFoodOrigin.Bls)
        {
            if (retrievedAtUtc is not null) return "Only Open Food Facts foods have a retrieval time.";
            return code is null || (code.Length == NutritionLimits.SavedFoodBlsCodeLength && code.All(char.IsAsciiLetterOrDigit))
                ? null
                : $"A BLS code has {NutritionLimits.SavedFoodBlsCodeLength} letters or digits.";
        }

        return code is null ? null : "Only BLS foods have a source code.";
    }

    private static DateTime Utc(DateTime value) => value.Kind switch
    {
        DateTimeKind.Utc => value,
        DateTimeKind.Local => value.ToUniversalTime(),
        _ => DateTime.SpecifyKind(value, DateTimeKind.Utc),
    };
}
