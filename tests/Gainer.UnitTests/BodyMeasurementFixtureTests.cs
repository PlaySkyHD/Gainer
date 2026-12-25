using System.Text.Json;
using System.Text.Json.Nodes;
using Gainer.Core.BodyTracking;
using static Gainer.UnitTests.ContractFixture;

namespace Gainer.UnitTests;

/// <summary>Body measurements are summarised and limited as in the app (contracts/fixtures/body-measurements.json).</summary>
[TestClass]
public sealed class BodyMeasurementFixtureTests
{
    private const string FileName = "body-measurements.json";

    public static IEnumerable<object[]> Names => CaseNames(FileName);

    [TestMethod]
    [DynamicData(nameof(Names))]
    public void FixtureCaseMatchesSummary(string caseName)
    {
        JsonElement fixtureCase = Case(FileName, caseName);

        IReadOnlyList<BodyMeasureSummary> summaries = BodyMeasurementSummaries.Of(
            fixtureCase.GetProperty("days").EnumerateArray().Select(day => (Date(day.GetProperty("localDate")), Values(day))));

        AssertJsonMatches("expected", fixtureCase.GetProperty("expected"), new JsonArray([.. summaries.Select(ToJson)]));
    }

    [TestMethod]
    public void LimitsAcceptTheirEndsAndOneDecimalPlaceOnly()
    {
        using JsonDocument fixture = JsonDocument.Parse(
            File.ReadAllText(Path.Combine(AppContext.BaseDirectory, "Fixtures", FileName)));
        foreach (JsonElement limit in fixture.RootElement.GetProperty("limits").EnumerateArray())
        {
            BodyMeasure measure = Enum.Parse<BodyMeasure>(limit.GetProperty("measure").GetString()!, ignoreCase: true);
            foreach (decimal valid in limit.GetProperty("valid").EnumerateArray().Select(item => item.GetDecimal()))
            {
                Assert.IsEmpty(BodyMeasurementLimits.Validate(new BodyMeasurementValues().With(measure, valid)), $"{measure} {valid}");
            }
            foreach (decimal invalid in limit.GetProperty("invalid").EnumerateArray().Select(item => item.GetDecimal()))
            {
                Assert.AreEqual(
                    $"{measure}Cm",
                    BodyMeasurementLimits.Validate(new BodyMeasurementValues().With(measure, invalid)).Single().Key,
                    $"{measure} {invalid}");
            }
        }
    }

    private static BodyMeasurementValues Values(JsonElement day) => Enum.GetValues<BodyMeasure>().Aggregate(
        new BodyMeasurementValues(),
        (values, measure) => values.With(measure, OptionalDecimal(day, $"{JsonNamingPolicy.CamelCase.ConvertName(measure.ToString())}Cm")));

    private static JsonObject ToJson(BodyMeasureSummary summary) => new()
    {
        ["measure"] = JsonNamingPolicy.CamelCase.ConvertName(summary.Measure.ToString()),
        ["count"] = summary.Count,
        ["firstDate"] = Iso(summary.FirstDate),
        ["firstCm"] = summary.FirstCm,
        ["latestDate"] = Iso(summary.LatestDate),
        ["latestCm"] = summary.LatestCm,
        ["previousDate"] = Iso(summary.PreviousDate),
        ["previousCm"] = summary.PreviousCm,
        ["changeSincePreviousCm"] = summary.ChangeSincePreviousCm,
        ["changeSinceFirstCm"] = summary.ChangeSinceFirstCm,
    };

    private static string? Iso(DateOnly? date) => date?.ToString("yyyy-MM-dd", System.Globalization.CultureInfo.InvariantCulture);
}
