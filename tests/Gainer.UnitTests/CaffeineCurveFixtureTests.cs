using System.Globalization;
using System.Text.Json;
using Gainer.Core.Nutrition;
using Gainer.Core.Profile;
using static Gainer.UnitTests.ContractFixture;

namespace Gainer.UnitTests;

/// <summary>The caffeine curve computes as in the app (contracts/fixtures/caffeine-curve.json).</summary>
[TestClass]
public sealed class CaffeineCurveFixtureTests
{
    private const string FileName = "caffeine-curve.json";

    public static IEnumerable<object[]> Names => CaseNames(FileName);

    [TestMethod]
    [DynamicData(nameof(Names))]
    public void FixtureCaseMatchesCalculation(string caseName)
    {
        JsonElement item = Case(FileName, caseName);
        var settings = new EffectiveCaffeineSettings(
            item.GetProperty("halfLifeHours").GetDecimal(),
            Time(item.GetProperty("bedtime")),
            item.GetProperty("toleranceMilligrams").GetInt32());

        CaffeineCurve curve = CaffeineCurve.Create(
            Intakes(item.GetProperty("day")), Intakes(item.GetProperty("previousDay")), settings);

        JsonElement expected = item.GetProperty("expected");
        Assert.AreEqual(expected.GetProperty("dailyTotalMilligrams").GetDecimal(), curve.DailyTotalMilligrams);
        Assert.AreEqual(expected.GetProperty("visible").GetBoolean(), curve.Visible);
        Assert.AreEqual(expected.GetProperty("bedtimeMinute").GetInt32(), curve.BedtimeMinute);
        Assert.AreEqual(expected.GetProperty("bedtimeMilligrams").GetInt32(), curve.BedtimeMilligrams);
        Assert.AreEqual(expected.GetProperty("endMinute").GetInt32(), curve.EndMinute);
        Assert.AreEqual(expected.GetProperty("overTolerance").GetBoolean(), curve.OverTolerance);
        Assert.AreEqual(expected.GetProperty("overDailyLimit").GetBoolean(), curve.OverDailyLimit);
        foreach (JsonElement sample in expected.GetProperty("samples").EnumerateArray())
        {
            int minute = sample.GetProperty("minute").GetInt32();
            Assert.AreEqual(sample.GetProperty("milligrams").GetInt32(), curve.MilligramsAt(minute), $"minute {minute}");
        }
    }

    [TestMethod]
    public void HourlyPointsRunFromMidnightThroughTheEndOfTheCurve()
    {
        CaffeineCurve curve = CaffeineCurve.Create(
            [new CaffeineIntake(new TimeOnly(15, 0), 150m)],
            [],
            new EffectiveCaffeineSettings(5m, new TimeOnly(1, 0), 30));

        IReadOnlyList<CaffeineCurvePoint> hourly = curve.Hourly();

        Assert.HasCount(27, hourly);
        Assert.AreEqual(new CaffeineCurvePoint(0, 0), hourly[0]);
        Assert.AreEqual(new CaffeineCurvePoint(1200, 75), hourly[20]);
        Assert.AreEqual(new CaffeineCurvePoint(1560, curve.MilligramsAt(1560)), hourly[^1]);
    }

    private static CaffeineIntake[] Intakes(JsonElement entries) => entries.EnumerateArray()
        .Select(entry => new CaffeineIntake(
            Time(entry.GetProperty("time")),
            entry.GetProperty("caffeineMilligrams").ValueKind == JsonValueKind.Null
                ? null
                : entry.GetProperty("caffeineMilligrams").GetDecimal()))
        .ToArray();

    private static TimeOnly Time(JsonElement value) =>
        TimeOnly.ParseExact(value.GetString()!, "HH:mm", CultureInfo.InvariantCulture);
}
