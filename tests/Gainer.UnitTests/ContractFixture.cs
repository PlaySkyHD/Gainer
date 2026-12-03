using System.Globalization;
using System.Text.Json;
using System.Text.Json.Nodes;
using Gainer.Core.Insights;
using Gainer.Core.Training;

namespace Gainer.UnitTests;

/// <summary>
/// Reads the shared fixtures under contracts/fixtures (copied to the output directory) that the app tests too, so
/// server and app compute the same figures.
/// </summary>
internal static class ContractFixture
{
    public static IEnumerable<object[]> CaseNames(string fileName) =>
        Cases(fileName).Select(item => new object[] { item.GetProperty("name").GetString()! });

    public static JsonElement Case(string fileName, string caseName) =>
        Cases(fileName).Single(item => item.GetProperty("name").GetString() == caseName);

    public static DateOnly Date(JsonElement value) =>
        DateOnly.ParseExact(value.GetString()!, "yyyy-MM-dd", CultureInfo.InvariantCulture);

    public static DateTime Utc(JsonElement value) =>
        DateTimeOffset.Parse(value.GetString()!, CultureInfo.InvariantCulture).UtcDateTime;

    public static DateTime? OptionalUtc(JsonElement item, string name) =>
        item.TryGetProperty(name, out JsonElement value) && value.ValueKind == JsonValueKind.String ? Utc(value) : null;

    public static decimal? OptionalDecimal(JsonElement item, string name) =>
        item.TryGetProperty(name, out JsonElement value) && value.ValueKind == JsonValueKind.Number ? value.GetDecimal() : null;

    public static int? OptionalInt(JsonElement item, string name) =>
        item.TryGetProperty(name, out JsonElement value) && value.ValueKind == JsonValueKind.Number ? value.GetInt32() : null;

    /// <summary>Compares rounded to two decimals; null must match exactly.</summary>
    public static void AssertRounded(string label, JsonElement expected, decimal? actual)
    {
        if (expected.ValueKind == JsonValueKind.Null)
        {
            Assert.IsNull(actual, label);
            return;
        }

        Assert.IsNotNull(actual, label);
        Assert.AreEqual(expected.GetDecimal(), TrainingStatistics.RoundForOutput(actual.Value), label);
    }

    public static void AssertOptionalInt(string label, JsonElement expected, int? actual) =>
        Assert.AreEqual(expected.ValueKind == JsonValueKind.Null ? null : expected.GetInt32(), actual, label);

    /// <summary>Every expected property must match the computed one and no computed property may be missing.</summary>
    public static void AssertJsonMatches(string path, JsonElement expected, JsonNode? actual)
    {
        switch (expected.ValueKind)
        {
            case JsonValueKind.Object:
                JsonObject actualObject = actual!.AsObject();
                string[] expectedNames = expected.EnumerateObject().Select(item => item.Name).Order(StringComparer.Ordinal).ToArray();
                Assert.AreSequenceEqual(expectedNames, actualObject.Select(item => item.Key).Order(StringComparer.Ordinal).ToArray(), path);
                foreach (JsonProperty property in expected.EnumerateObject())
                {
                    AssertJsonMatches($"{path}.{property.Name}", property.Value, actualObject[property.Name]);
                }
                break;
            case JsonValueKind.Array:
                JsonArray actualArray = actual!.AsArray();
                JsonElement[] items = expected.EnumerateArray().ToArray();
                Assert.HasCount(items.Length, actualArray, path);
                for (int i = 0; i < items.Length; i++) AssertJsonMatches($"{path}[{i}]", items[i], actualArray[i]);
                break;
            case JsonValueKind.Number:
                Assert.AreEqual(expected.GetDecimal(), JsonSerializer.Deserialize<decimal>(actual!.ToJsonString()), path);
                break;
            case JsonValueKind.Null:
                Assert.IsNull(actual, path);
                break;
            case JsonValueKind.String:
                Assert.AreEqual(expected.GetString(), actual!.GetValue<string>(), path);
                break;
            default:
                Assert.AreEqual(expected.GetBoolean(), actual!.GetValue<bool>(), path);
                break;
        }
    }

    public static string Camel(string value) => JsonNamingPolicy.CamelCase.ConvertName(value);

    public static string Iso(DateOnly date) => date.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);

    public static decimal? Round(decimal? value) => TrainingStatistics.RoundForOutput(value);

    /// <summary>Catalog of a case; the name defaults to the ID, isBase to true.</summary>
    public static CatalogExerciseInput[] Catalog(JsonElement fixtureCase, FixtureNames ids) =>
        fixtureCase.GetProperty("exercises").EnumerateArray()
            .Select(item => new CatalogExerciseInput(
                ids.Of(item.GetProperty("id")),
                OptionalString(item, "name") ?? item.GetProperty("id").GetString()!,
                ExerciseTypes.Parse(item.GetProperty("exerciseType").GetString()),
                OptionalString(item, "equipment"),
                !(OptionalBool(item, "isBase") ?? true),
                OptionalBool(item, "isArchived") ?? false,
                Strings(item, "primaryMuscles"),
                Strings(item, "secondaryMuscles")))
            .ToArray();

    public static JsonObject AlternativeJson(ExerciseAlternative item, FixtureNames ids) => new()
    {
        ["exerciseId"] = ids.NameOf(item.ExerciseId),
        ["score"] = item.Score,
        ["sameEquipment"] = item.SameEquipment,
        ["isCustom"] = item.IsCustom,
        ["sharedPrimaryMuscles"] = Array(item.SharedPrimaryMuscles),
        ["sharedOtherMuscles"] = Array(item.SharedOtherMuscles),
        ["otherPrimaryMuscles"] = Array(item.OtherPrimaryMuscles),
    };

    public static JsonArray Array(IEnumerable<string> values) => new(values.Select(value => (JsonNode)value).ToArray());

    private static string? OptionalString(JsonElement item, string name) =>
        item.TryGetProperty(name, out JsonElement value) && value.ValueKind == JsonValueKind.String ? value.GetString() : null;

    private static bool? OptionalBool(JsonElement item, string name) =>
        item.TryGetProperty(name, out JsonElement value) && value.ValueKind is JsonValueKind.True or JsonValueKind.False
            ? value.GetBoolean()
            : null;

    private static string[] Strings(JsonElement item, string name) =>
        item.TryGetProperty(name, out JsonElement value) && value.ValueKind == JsonValueKind.Array
            ? value.EnumerateArray().Select(entry => entry.GetString()!).ToArray()
            : [];

    private static JsonElement[] Cases(string fileName)
    {
        string path = Path.Combine(AppContext.BaseDirectory, "Fixtures", fileName);
        using JsonDocument document = JsonDocument.Parse(File.ReadAllText(path));
        return document.RootElement.GetProperty("cases").Clone().EnumerateArray().ToArray();
    }
}

/// <summary>Maps the readable fixture IDs to stable GUIDs and back.</summary>
internal sealed class FixtureNames
{
    private readonly Dictionary<string, Guid> byName = new(StringComparer.Ordinal);
    private readonly Dictionary<Guid, string> byId = [];

    public Guid Of(string name)
    {
        if (!byName.TryGetValue(name, out Guid id))
        {
            // A name that is a GUID keeps it, so fixtures can pin an order of IDs (e.g. a tie-break).
            id = Guid.TryParse(name, out Guid given) ? given : Guid.NewGuid();
            byName[name] = id;
            byId[id] = name;
        }
        return id;
    }

    public Guid Of(JsonElement value) => Of(value.GetString()!);

    public string NameOf(Guid id) => byId[id];
}
