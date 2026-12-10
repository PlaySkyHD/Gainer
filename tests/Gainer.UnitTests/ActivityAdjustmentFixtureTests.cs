using System.Text.Json;
using Gainer.Core.Nutrition;
using static Gainer.UnitTests.ContractFixture;

namespace Gainer.UnitTests;

/// <summary>The activity adjustment computes as in the app (contracts/fixtures/activity-adjustment.json).</summary>
[TestClass]
public sealed class ActivityAdjustmentFixtureTests
{
    private const string FileName = "activity-adjustment.json";

    public static IEnumerable<object[]> Names => CaseNames(FileName);

    public static IEnumerable<object[]> SeriesNames =>
        Fixture().GetProperty("series").EnumerateArray()
            .Select(item => new object[] { item.GetProperty("name").GetString()! });

    [TestMethod]
    public void AlgorithmMatchesFixture() =>
        Assert.AreEqual(ActivityAdjustmentRule.Algorithm, Fixture().GetProperty("algorithm").GetString());

    [TestMethod]
    [DynamicData(nameof(Names))]
    public void FixtureCaseMatchesCalculation(string caseName)
    {
        JsonElement item = Case(FileName, caseName);
        (Func<DateOnly, int?> energy, Func<DateOnly, NutritionDayKind?> kind) = Inputs(item.GetProperty("days"));
        ActivityAdjustmentResult result = ActivityAdjustmentRule.Compute(
            item.GetProperty("enabled").GetBoolean(), Date(item.GetProperty("date")), energy, kind);

        JsonElement expected = item.GetProperty("expected");
        Assert.AreEqual(expected.GetProperty("status").GetString(), Camel(result.Status.ToString()));
        Assert.AreEqual(expected.GetProperty("adjustmentKcal").GetInt32(), result.AdjustmentKcal);
        if (result.Status == ActivityAdjustmentStatus.Off)
        {
            Assert.IsNull(result.ReferenceDate);
        }
        else
        {
            Assert.AreEqual(Date(expected.GetProperty("referenceDate")), result.ReferenceDate);
            JsonElement referenceKind = expected.GetProperty("referenceKind");
            Assert.AreEqual(
                referenceKind.ValueKind == JsonValueKind.Null ? null : referenceKind.GetString(),
                result.ReferenceKind is { } value ? Camel(value.ToString()) : null);
        }
        Assert.AreEqual(OptionalInt(expected, "activeEnergyKcal"), result.ActiveEnergyKcal);
        Assert.AreEqual(OptionalInt(expected, "baselineDays"), result.BaselineDays);
        Assert.AreEqual(OptionalInt(expected, "deviationKcal"), result.DeviationKcal);
        Assert.AreEqual(expected.TryGetProperty("limited", out JsonElement limited) && limited.GetBoolean(), result.Limited);
        if (OptionalDecimal(expected, "baselineKcal") is { } baseline)
        {
            Assert.IsNotNull(result.BaselineKcal);
            Assert.IsLessThan(1e-9m, Math.Abs(baseline - result.BaselineKcal.Value));
        }
        else
        {
            Assert.IsNull(result.BaselineKcal);
        }
        AssertTarget(result, item.GetProperty("base"), expected.GetProperty("target"));
    }

    [TestMethod]
    [DynamicData(nameof(SeriesNames))]
    public void SeriesAveragesToZero(string seriesName)
    {
        JsonElement series = Fixture().GetProperty("series").EnumerateArray()
            .Single(item => item.GetProperty("name").GetString() == seriesName);
        (Func<DateOnly, int?> energy, Func<DateOnly, NutritionDayKind?> kind) = Inputs(series.GetProperty("days"));
        bool enabled = series.GetProperty("enabled").GetBoolean();
        List<int> adjustments = [];
        for (DateOnly day = Date(series.GetProperty("from")); day <= Date(series.GetProperty("through")); day = day.AddDays(1))
        {
            adjustments.Add(ActivityAdjustmentRule.Compute(enabled, day, energy, kind).AdjustmentKcal);
        }

        JsonElement expected = series.GetProperty("expected");
        Assert.AreSequenceEqual(
            expected.GetProperty("adjustments").EnumerateArray().Select(value => value.GetInt32()).ToArray(),
            adjustments.ToArray());
        Assert.AreEqual(expected.GetProperty("sum").GetInt32(), adjustments.Sum());
    }

    private static void AssertTarget(ActivityAdjustmentResult result, JsonElement baseTarget, JsonElement expected)
    {
        if (baseTarget.ValueKind == JsonValueKind.Null)
        {
            Assert.AreEqual(JsonValueKind.Null, expected.ValueKind);
            return;
        }

        DayTargetValues target = result.ApplyTo(new DayTargetValues(
            null,
            false,
            baseTarget.GetProperty("kilocalories").GetDecimal(),
            baseTarget.GetProperty("proteinGrams").GetDecimal(),
            baseTarget.GetProperty("carbohydrateGrams").GetDecimal(),
            baseTarget.GetProperty("fatGrams").GetDecimal()));
        Assert.AreEqual(expected.GetProperty("kilocalories").GetDecimal(), target.Kilocalories);
        Assert.AreEqual(expected.GetProperty("proteinGrams").GetDecimal(), target.ProteinGrams);
        Assert.AreEqual(expected.GetProperty("carbohydrateGrams").GetDecimal(), target.CarbohydrateGrams);
        Assert.AreEqual(expected.GetProperty("fatGrams").GetDecimal(), target.FatGrams);
    }

    private static (Func<DateOnly, int?> Energy, Func<DateOnly, NutritionDayKind?> Kind) Inputs(JsonElement days)
    {
        Dictionary<DateOnly, int> energy = [];
        Dictionary<DateOnly, NutritionDayKind> kinds = [];
        foreach (JsonElement day in days.EnumerateArray())
        {
            DateOnly date = Date(day.GetProperty("date"));
            if (OptionalInt(day, "activeEnergyKcal") is { } value) energy[date] = value;
            if (day.TryGetProperty("kind", out JsonElement kind) && kind.ValueKind == JsonValueKind.String)
            {
                kinds[date] = Enum.Parse<NutritionDayKind>(kind.GetString()!, ignoreCase: true);
            }
        }
        return (
            date => energy.TryGetValue(date, out int value) ? value : null,
            date => kinds.TryGetValue(date, out NutritionDayKind value) ? value : null);
    }

    private static JsonElement Fixture()
    {
        string path = Path.Combine(AppContext.BaseDirectory, "Fixtures", FileName);
        using JsonDocument document = JsonDocument.Parse(File.ReadAllText(path));
        return document.RootElement.Clone();
    }
}
