using System.Text.Json;
using Gainer.Core.Nutrition;
using static Gainer.UnitTests.ContractFixture;

namespace Gainer.UnitTests;

/// <summary>„Zuletzt verwendet“ follows the app's rule (contracts/fixtures/recent-foods.json).</summary>
[TestClass]
public sealed class RecentFoodsFixtureTests
{
    private const string FileName = "recent-foods.json";

    public static IEnumerable<object[]> Names => CaseNames(FileName);

    [TestMethod]
    [DynamicData(nameof(Names))]
    public void FixtureCaseMatchesRule(string caseName)
    {
        JsonElement item = Case(FileName, caseName);
        RecentFoodUse[] uses = item.GetProperty("days").EnumerateArray()
            .SelectMany(day => day.GetProperty("entries").EnumerateArray()
                .Select(entry => new RecentFoodUse(Date(day.GetProperty("localDate")), Entry(entry))))
            .ToArray();

        IReadOnlyList<RecentFoodSnapshot> result = RecentFoods.Compute(uses, item.GetProperty("limit").GetInt32());

        JsonElement[] expected = item.GetProperty("expected").EnumerateArray().ToArray();
        Assert.HasCount(expected.Length, result, caseName);
        for (int i = 0; i < expected.Length; i++)
        {
            JsonElement food = expected[i];
            RecentFoodSnapshot actual = result[i];
            string label = $"{caseName}[{i}]";
            Assert.AreEqual(Guid.Parse(food.GetProperty("entryId").GetString()!), actual.Newest.EntryId, label);
            Assert.AreEqual(food.GetProperty("name").GetString(), actual.Newest.ProductName, label);
            Assert.AreEqual(OptionalString(food, "brand"), actual.Newest.Brand, label);
            Assert.AreEqual(OptionalString(food, "barcode"), actual.Newest.Source?.Barcode, label);
            AssertRounded($"{label} kcal", food.GetProperty("kcalPer100g"), actual.Newest.Per100Grams.Kilocalories);
            AssertRounded($"{label} pieceGrams", food.GetProperty("pieceGrams"), actual.Newest.Portion?.PieceGrams);
            AssertPortion($"{label} last", food.GetProperty("last"), actual.Last);
            Dictionary<MealType, JsonElement> byMeal = food.GetProperty("byMeal").EnumerateObject()
                .ToDictionary(meal => Enum.Parse<MealType>(meal.Name), meal => meal.Value);
            Assert.AreSequenceEqual(byMeal.Keys.Order().ToArray(), actual.ByMeal.Keys.Order().ToArray(), label);
            foreach ((MealType meal, JsonElement portion) in byMeal)
            {
                AssertPortion($"{label} {meal}", portion, actual.ByMeal[meal]);
            }
        }
    }

    [TestMethod]
    public void PortionForFallsBackToTheLastPortion()
    {
        RecentFoodSnapshot food = RecentFoods.Compute(
            [
                new RecentFoodUse(new DateOnly(2026, 11, 1), Entry(MealType.Breakfast, 150m, null)),
                new RecentFoodUse(new DateOnly(2026, 11, 2), Entry(MealType.Snacks, 250m, null)),
            ],
            1).Single();

        Assert.AreEqual(150m, food.PortionFor(MealType.Breakfast).Grams);
        Assert.AreEqual(250m, food.PortionFor(MealType.Lunch).Grams);
        Assert.AreEqual(250m, food.PortionFor(null).Grams);
    }

    [TestMethod]
    [DataRow(0)]
    [DataRow(51)]
    public void LimitMustBeBetweenOneAndFifty(int limit) =>
        Assert.ThrowsExactly<ArgumentOutOfRangeException>(() => RecentFoods.Compute([], limit));

    private static void AssertPortion(string label, JsonElement expected, RecentPortion actual)
    {
        AssertRounded($"{label} grams", expected.GetProperty("grams"), actual.Grams);
        AssertRounded($"{label} pieces", expected.GetProperty("pieces"), actual.Pieces);
    }

    private static string? OptionalString(JsonElement item, string name) =>
        item.GetProperty(name).ValueKind == JsonValueKind.Null ? null : item.GetProperty(name).GetString();

    private static NutritionEntrySnapshot Entry(JsonElement entry)
    {
        decimal grams = entry.GetProperty("grams").GetDecimal();
        decimal kilocalories = entry.GetProperty("kcalPer100g").GetDecimal();
        return new NutritionEntrySnapshot(
            Guid.Parse(entry.GetProperty("entryId").GetString()!),
            Enum.Parse<MealType>(entry.GetProperty("meal").GetString()!),
            entry.GetProperty("position").GetInt32(),
            entry.GetProperty("name").GetString()!,
            OptionalString(entry, "brand"),
            grams,
            new NutritionTotals(kilocalories * grams / 100m, null, null, null, null),
            new NutritionPer100Grams(kilocalories, null, null, null, null),
            entry.GetProperty("manual").GetBoolean()
                ? null
                : new NutritionSourceSnapshot("Open Food Facts", OptionalString(entry, "barcode"), null, 100m),
            NutritionPortion.From(OptionalDecimal(entry, "pieceGrams"), OptionalDecimal(entry, "pieces")));
    }

    private static NutritionEntrySnapshot Entry(MealType meal, decimal grams, decimal? pieces) => new(
        Guid.NewGuid(),
        meal,
        0,
        "Skyr",
        null,
        grams,
        new NutritionTotals(0m, null, null, null, null),
        new NutritionPer100Grams(63m, null, null, null, null),
        null,
        pieces is null ? null : new NutritionPortion(grams / pieces.Value, pieces));
}
