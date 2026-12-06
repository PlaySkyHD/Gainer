using System.Text.Json;
using System.Text.Json.Serialization;
using Gainer.Core.Nutrition;

namespace Gainer.UnitTests;

[TestClass]
public sealed class NutritionMealTimesTests
{
    private static readonly JsonSerializerOptions SyncJson = CreateSyncJson();

    [TestMethod]
    [DataRow(MealType.Breakfast, 8)]
    [DataRow(MealType.Lunch, 12)]
    [DataRow(MealType.Dinner, 19)]
    [DataRow(MealType.Snacks, 15)]
    public void EveryMealHasItsDefaultTime(MealType meal, int hour)
    {
        Assert.AreEqual(new TimeOnly(hour, 0), NutritionMealTimes.Default(meal));
    }

    [TestMethod]
    public void UnknownMealHasNoDefaultTime()
    {
        Assert.ThrowsExactly<ArgumentOutOfRangeException>(() => NutritionMealTimes.Default((MealType)9));
    }

    [TestMethod]
    [DataRow("07:45", 7, 45)]
    [DataRow("7:05", 7, 5)]
    [DataRow(" 23:59 ", 23, 59)]
    public void ParsesHoursAndMinutes(string value, int hour, int minute)
    {
        Assert.AreEqual(new TimeOnly(hour, minute), NutritionMealTimes.Parse(value));
    }

    [TestMethod]
    [DataRow("25:00")]
    [DataRow("07:30:15")]
    [DataRow("7")]
    [DataRow("")]
    [DataRow(null)]
    public void RejectsOtherTimes(string? value)
    {
        Assert.IsNull(NutritionMealTimes.Parse(value));
    }

    [TestMethod]
    public void FormatsWithLeadingZero()
    {
        Assert.AreEqual("07:05", NutritionMealTimes.Format(new TimeOnly(7, 5)));
    }

    [TestMethod]
    public void EntryInputRejectsSecondsButKeepsWholeMinutes()
    {
        NutritionEntryInput input = Create(new TimeOnly(14, 37));
        Assert.AreEqual(new TimeOnly(14, 37), input.LocalTime);
        Assert.IsNull(Create(null).LocalTime);

        NutritionValidationException exception = Assert.ThrowsExactly<NutritionValidationException>(() => Create(new TimeOnly(14, 37, 10)));
        Assert.IsTrue(exception.Errors.ContainsKey(nameof(NutritionEntryInput.LocalTime)));
    }

    [TestMethod]
    public void SnapshotWritesTheTimeAsHoursAndMinutesAndOmitsItForTemplates()
    {
        NutritionEntrySnapshot entry = Snapshot(new TimeOnly(8, 0));

        JsonElement json = JsonSerializer.SerializeToElement(entry, SyncJson);
        Assert.AreEqual("08:00", json.GetProperty("localTime").GetString());
        Assert.IsFalse(JsonSerializer.SerializeToElement(Snapshot(null), SyncJson).TryGetProperty("localTime", out _));
        Assert.AreEqual(new TimeOnly(8, 0), JsonSerializer.Deserialize<NutritionEntrySnapshot>(json.GetRawText(), SyncJson)!.LocalTime);
    }

    [TestMethod]
    public void ConverterRejectsOtherFormats()
    {
        JsonElement json = JsonSerializer.SerializeToElement(Snapshot(new TimeOnly(8, 0)), SyncJson);
        string invalid = json.GetRawText().Replace("\"08:00\"", "\"8 Uhr\"", StringComparison.Ordinal);

        Assert.ThrowsExactly<JsonException>(() => JsonSerializer.Deserialize<NutritionEntrySnapshot>(invalid, SyncJson));
    }

    private static NutritionEntryInput Create(TimeOnly? localTime) =>
        NutritionEntryInput.Create(Guid.NewGuid(), MealType.Lunch, 0, "Reis", 100m,
            new NutritionPer100Grams(130m, 3m, 28m, 0m)).WithLocalTime(localTime);

    private static NutritionEntrySnapshot Snapshot(TimeOnly? localTime) => new(
        Guid.NewGuid(), MealType.Breakfast, 0, "Hafer", null, 50m,
        new NutritionTotals(180m, 6m, 30m, 3m), new NutritionPer100Grams(360m, 12m, 60m, 6m), null, null, localTime);

    private static JsonSerializerOptions CreateSyncJson()
    {
        var options = new JsonSerializerOptions(JsonSerializerDefaults.Web);
        options.Converters.Add(new JsonStringEnumConverter());
        return options;
    }
}
