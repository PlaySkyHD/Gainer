using System.Text.Json;
using Gainer.Core.Nutrition;
using static Gainer.UnitTests.ContractFixture;

namespace Gainer.UnitTests;

/// <summary>Saved foods follow the app's rules (contracts/fixtures/saved-foods.json).</summary>
[TestClass]
public sealed class SavedFoodsFixtureTests
{
    private const string FileName = "saved-foods.json";

    public static IEnumerable<object[]> Names => CaseNames(FileName);

    [TestMethod]
    [DynamicData(nameof(Names))]
    public void FixtureCaseMatchesRule(string caseName)
    {
        JsonElement item = Case(FileName, caseName);
        switch (item.GetProperty("kind").GetString())
        {
            case "validate":
                VerifyValidation(caseName, item);
                break;
            case "defaultAmount":
                VerifyDefaultAmount(caseName, item);
                break;
            case "entryFood":
                VerifyEntryFood(caseName, item);
                break;
            case "valuesEdited":
                VerifyValuesEdited(caseName, item);
                break;
            case "list":
                VerifyList(caseName, item);
                break;
            case "rounded":
                VerifyRounded(caseName, item);
                break;
            default:
                Assert.Fail($"{caseName}: unknown kind");
                break;
        }
    }

    [TestMethod]
    public void CreateTrimsTextAndKeepsMissingNutrientsMissing()
    {
        SavedFoodDraft draft = SavedFoodDraft.Create(new SavedFoodInput
        {
            Name = "  Skyr  ",
            Brand = "   ",
            KilocaloriesPer100Grams = 63m,
            Portions = [new SavedFoodPortionValue(" Becher ", 150m)],
            Barcodes = [" 4006040000001 "],
        });

        Assert.AreEqual("Skyr", draft.Name);
        Assert.IsNull(draft.Brand);
        Assert.AreEqual(SavedFoodCategory.Other, draft.Category);
        Assert.AreEqual(SavedFoodOrigin.Own, draft.Origin);
        Assert.IsNull(draft.Per100Grams.ProteinGrams);
        Assert.AreEqual("Becher", draft.Portions.Single().Label);
        Assert.AreEqual("4006040000001", draft.Barcodes.Single());
    }

    [TestMethod]
    public void CreateStoresTheRetrievalTimeInUtc()
    {
        DateTimeOffset retrieved = new(2026, 12, 1, 9, 30, 0, TimeSpan.FromHours(1));
        SavedFoodDraft draft = SavedFoodDraft.Create(new SavedFoodInput
        {
            Origin = SavedFoodOrigin.OpenFoodFacts,
            SourceProvider = "Open Food Facts",
            SourceRetrievedAtUtc = retrieved.LocalDateTime,
            Name = "Skyr",
            KilocaloriesPer100Grams = 63m,
        });

        Assert.AreEqual(DateTimeKind.Utc, draft.SourceRetrievedAtUtc!.Value.Kind);
        Assert.AreEqual(retrieved.UtcDateTime, draft.SourceRetrievedAtUtc);
    }

    [TestMethod]
    public void TheLongestSourceOfAnEditedCatalogFoodFitsTheSourceOfAnEntry()
    {
        var food = new SavedFoodSnapshot
        {
            SavedFoodId = Guid.NewGuid(),
            Origin = SavedFoodOrigin.OpenFoodFacts,
            SourceProvider = new string('q', NutritionLimits.MaxSavedFoodSourceProviderLength),
            ValuesEditedByUser = true,
            Name = "Skyr",
            Category = SavedFoodCategory.DairyEggs,
            Per100Grams = new NutritionPer100Grams(63m, 11m, 4m, 0.2m, null),
            Portions = [],
            Barcodes = [],
            Status = SavedFoodStatus.Active,
        };

        SavedFoodEntryFood entry = SavedFoodRules.EntryFood(food);

        Assert.AreEqual(NutritionLimits.MaxSourceProviderLength, entry.Source.Provider!.Length);
    }

    private static void VerifyRounded(string caseName, JsonElement item)
    {
        SavedFoodDraft draft = SavedFoodDraft.Create(Input(Merged(item.GetProperty("changes"))));

        JsonElement expected = item.GetProperty("expected");
        Assert.AreEqual(Per100Grams(expected.GetProperty("per100Grams")), draft.Per100Grams, caseName);
        Assert.AreSequenceEqual(Portions(expected), draft.Portions.ToArray(), caseName);
    }

    private static void VerifyValidation(string caseName, JsonElement item)
    {
        JsonElement food = Merged(item.GetProperty("changes"));
        string[] expected = item.GetProperty("errors").EnumerateArray().Select(error => error.GetString()!).ToArray();
        string[] actual;
        try
        {
            SavedFoodDraft.Create(Input(food));
            actual = [];
        }
        catch (NutritionValidationException exception)
        {
            actual = exception.Errors.Keys.Select(Camel).Order(StringComparer.Ordinal).ToArray();
        }

        Assert.AreSequenceEqual(expected, actual, caseName);
    }

    private static void VerifyDefaultAmount(string caseName, JsonElement item)
    {
        SavedFoodSnapshot food = Snapshot(item.GetProperty("food"));
        RecentFoodUse[] history = item.GetProperty("days").EnumerateArray()
            .SelectMany(day => day.GetProperty("entries").EnumerateArray()
                .Select(entry => new RecentFoodUse(Date(day.GetProperty("localDate")), Entry(entry))))
            .ToArray();

        SavedFoodAmount amount = SavedFoodRules.DefaultAmount(food, history);

        JsonElement expected = item.GetProperty("expected");
        AssertRounded($"{caseName} grams", expected.GetProperty("grams"), amount.Grams);
        AssertRounded($"{caseName} pieces", expected.GetProperty("pieces"), amount.Portion?.PieceCount);
        AssertRounded($"{caseName} pieceGrams", expected.GetProperty("pieceGrams"), amount.Portion?.PieceGrams);
    }

    private static void VerifyEntryFood(string caseName, JsonElement item)
    {
        SavedFoodSnapshot food = Snapshot(item.GetProperty("food"));

        SavedFoodEntryFood result = SavedFoodRules.EntryFood(food, OptionalText(item, "scannedBarcode"));

        JsonElement expected = item.GetProperty("expected");
        Assert.AreEqual(expected.GetProperty("name").GetString(), result.Name, caseName);
        Assert.AreEqual(OptionalText(expected, "brand"), result.Brand, caseName);
        Assert.AreEqual(expected.GetProperty("provider").GetString(), result.Source.Provider, caseName);
        Assert.AreEqual(OptionalText(expected, "barcode"), result.Source.Barcode, caseName);
        Assert.AreEqual(OptionalUtc(expected, "retrievedAtUtc"), result.Source.RetrievedAtUtc, caseName);
        AssertRounded($"{caseName} basis", expected.GetProperty("basisGrams"), result.Source.BasisGrams);
        Assert.AreEqual(Per100Grams(expected.GetProperty("per100Grams")), result.Per100Grams, caseName);
    }

    private static void VerifyValuesEdited(string caseName, JsonElement item)
    {
        SavedFoodOrigin origin = Parse<SavedFoodOrigin>(item.GetProperty("origin"));
        JsonElement previousJson = item.GetProperty("previous");
        SavedFoodSnapshot? previous = previousJson.ValueKind == JsonValueKind.Null
            ? null
            : Snapshot(previousJson) with { Origin = origin };
        JsonElement next = item.GetProperty("next");
        SavedFoodDraft draft = SavedFoodDraft.Create(Input(next) with
        {
            Origin = origin,
            SourceProvider = origin == SavedFoodOrigin.Own ? null : "Open Food Facts",
        });

        Assert.AreEqual(
            item.GetProperty("expected").GetBoolean(),
            SavedFoodRules.ValuesEditedByUser(origin, draft, previous),
            caseName);
    }

    private static void VerifyList(string caseName, JsonElement item)
    {
        SavedFoodSnapshot[] foods = item.GetProperty("foods").EnumerateArray().Select(Snapshot).ToArray();
        string query = item.GetProperty("query").GetString()!;

        Guid[] actual = SavedFoodRules.Ordered(foods.Where(food => SavedFoodRules.MatchesQuery(food, query)))
            .Select(food => food.SavedFoodId)
            .ToArray();

        Guid[] expected = item.GetProperty("expected").EnumerateArray().Select(id => Guid.Parse(id.GetString()!)).ToArray();
        Assert.AreSequenceEqual(expected, actual, caseName);
    }

    /// <summary>The base food with the case's fields replaced.</summary>
    private static JsonElement Merged(JsonElement changes)
    {
        string path = Path.Combine(AppContext.BaseDirectory, "Fixtures", FileName);
        using JsonDocument document = JsonDocument.Parse(File.ReadAllText(path));
        Dictionary<string, JsonElement> food = document.RootElement.GetProperty("baseFood").EnumerateObject()
            .ToDictionary(property => property.Name, property => property.Value.Clone(), StringComparer.Ordinal);
        foreach (JsonProperty change in changes.EnumerateObject()) food[change.Name] = change.Value.Clone();
        return JsonSerializer.SerializeToElement(food);
    }

    private static SavedFoodInput Input(JsonElement food)
    {
        JsonElement per100 = food.GetProperty("per100Grams");
        return new SavedFoodInput
        {
            Origin = food.TryGetProperty("origin", out JsonElement origin) ? Parse<SavedFoodOrigin>(origin) : SavedFoodOrigin.Own,
            SourceProvider = OptionalText(food, "sourceProvider"),
            SourceCode = OptionalText(food, "sourceCode"),
            SourceRetrievedAtUtc = OptionalUtc(food, "sourceRetrievedAtUtc"),
            ValuesEditedByUser = food.TryGetProperty("valuesEditedByUser", out JsonElement edited) && edited.GetBoolean(),
            Name = OptionalText(food, "name"),
            Brand = OptionalText(food, "brand"),
            Category = Parse<SavedFoodCategory>(food.GetProperty("category")),
            KilocaloriesPer100Grams = OptionalDecimal(per100, "kilocalories"),
            ProteinGramsPer100Grams = OptionalDecimal(per100, "proteinGrams"),
            CarbohydrateGramsPer100Grams = OptionalDecimal(per100, "carbohydrateGrams"),
            FatGramsPer100Grams = OptionalDecimal(per100, "fatGrams"),
            SaltGramsPer100Grams = OptionalDecimal(per100, "saltGrams"),
            FiberGramsPer100Grams = OptionalDecimal(per100, "fiberGrams"),
            CaffeineMilligramsPer100Grams = OptionalDecimal(per100, "caffeineMilligrams"),
            Portions = Portions(food),
            Barcodes = Barcodes(food),
        };
    }

    private static SavedFoodSnapshot Snapshot(JsonElement food) => new()
    {
        SavedFoodId = food.TryGetProperty("savedFoodId", out JsonElement id) ? Guid.Parse(id.GetString()!) : Guid.NewGuid(),
        Origin = food.TryGetProperty("origin", out JsonElement origin) ? Parse<SavedFoodOrigin>(origin) : SavedFoodOrigin.Own,
        SourceProvider = OptionalText(food, "sourceProvider"),
        SourceRetrievedAtUtc = OptionalUtc(food, "sourceRetrievedAtUtc"),
        ValuesEditedByUser = food.TryGetProperty("valuesEditedByUser", out JsonElement edited) && edited.GetBoolean(),
        Name = food.GetProperty("name").GetString()!,
        Brand = OptionalText(food, "brand"),
        Category = food.TryGetProperty("category", out JsonElement category)
            ? Parse<SavedFoodCategory>(category)
            : SavedFoodCategory.Other,
        Per100Grams = food.TryGetProperty("per100Grams", out JsonElement per100)
            ? Per100Grams(per100)
            : new NutritionPer100Grams(100m, null, null, null, null),
        Portions = Portions(food),
        Barcodes = Barcodes(food),
        Status = SavedFoodStatus.Active,
    };

    private static NutritionPer100Grams Per100Grams(JsonElement value) => new(
        value.GetProperty("kilocalories").GetDecimal(),
        OptionalDecimal(value, "proteinGrams"),
        OptionalDecimal(value, "carbohydrateGrams"),
        OptionalDecimal(value, "fatGrams"),
        OptionalDecimal(value, "saltGrams"),
        OptionalDecimal(value, "fiberGrams"),
        OptionalDecimal(value, "caffeineMilligrams"));

    private static SavedFoodPortionValue[] Portions(JsonElement food) =>
        food.TryGetProperty("portions", out JsonElement portions)
            ? portions.EnumerateArray()
                .Select(portion => new SavedFoodPortionValue(Text(portion.GetProperty("label"))!, portion.GetProperty("grams").GetDecimal()))
                .ToArray()
            : [];

    private static string[] Barcodes(JsonElement food) =>
        food.TryGetProperty("barcodes", out JsonElement barcodes)
            ? barcodes.EnumerateArray().Select(barcode => Text(barcode)!).ToArray()
            : [];

    private static NutritionEntrySnapshot Entry(JsonElement entry)
    {
        decimal grams = entry.GetProperty("grams").GetDecimal();
        return new NutritionEntrySnapshot(
            Guid.Parse(entry.GetProperty("entryId").GetString()!),
            Enum.Parse<MealType>(entry.GetProperty("meal").GetString()!),
            entry.GetProperty("position").GetInt32(),
            entry.GetProperty("name").GetString()!,
            OptionalText(entry, "brand"),
            grams,
            new NutritionTotals(grams, null, null, null, null),
            new NutritionPer100Grams(100m, null, null, null, null),
            entry.GetProperty("manual").GetBoolean()
                ? null
                : new NutritionSourceSnapshot("Open Food Facts", OptionalText(entry, "barcode"), null, 100m),
            NutritionPortion.From(OptionalDecimal(entry, "pieceGrams"), OptionalDecimal(entry, "pieces")));
    }

    /// <summary>Exact enum names only, as the sync payload reads them; anything else is the invalid value 0.</summary>
    private static T Parse<T>(JsonElement value)
        where T : struct, Enum
    {
        string? text = value.GetString();
        return text is not null && Enum.GetNames<T>().Contains(text, StringComparer.Ordinal) ? Enum.Parse<T>(text) : default;
    }

    private static string? OptionalText(JsonElement item, string name) =>
        item.TryGetProperty(name, out JsonElement value) ? Text(value) : null;

    /// <summary>A string, or {"repeat": c, "count": n} for n times the character c.</summary>
    private static string? Text(JsonElement value) => value.ValueKind switch
    {
        JsonValueKind.String => value.GetString(),
        JsonValueKind.Object => string.Concat(Enumerable.Repeat(
            value.GetProperty("repeat").GetString(),
            value.GetProperty("count").GetInt32())),
        _ => null,
    };
}
