using System.Globalization;
using System.Text.Json;
using Gainer.Core.Nutrition;
using Gainer.Core.Profile;
using static Gainer.UnitTests.ContractFixture;

namespace Gainer.UnitTests;

/// <summary>The caffeine figures compute as in the app (contracts/fixtures/caffeine-metrics.json).</summary>
[TestClass]
public sealed class CaffeineMetricsFixtureTests
{
    private const string FileName = "caffeine-metrics.json";

    /// <summary>Any calendar day works as the anchor: the fixture places everything relative to it.</summary>
    private static readonly DateOnly Anchor = new(2026, 12, 7);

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
        JsonElement now = item.GetProperty("now");
        CaffeineTimeline timeline = CaffeineTimeline.Create(
            Intakes(item.GetProperty("entries")),
            settings,
            CaffeineTimeline.MinuteOf(Anchor.AddDays(now.GetProperty("dayOffset").GetInt32()), Time(now.GetProperty("time"))));
        JsonElement period = item.GetProperty("period");
        DateOnly firstDay = Anchor.AddDays(period.GetProperty("firstDayOffset").GetInt32());
        JsonElement firstCaffeine = item.GetProperty("firstCaffeineDayOffset");

        CaffeineMetrics? metrics = CaffeineMetrics.Compute(
            timeline,
            firstDay,
            firstDay.AddDays(period.GetProperty("dayCount").GetInt32() - 1),
            firstCaffeine.ValueKind == JsonValueKind.Null ? null : Anchor.AddDays(firstCaffeine.GetInt32()));

        JsonElement expected = item.GetProperty("expected");
        if (expected.ValueKind == JsonValueKind.Null)
        {
            Assert.IsNull(metrics, caseName);
            return;
        }

        Assert.IsNotNull(metrics, caseName);
        Assert.AreEqual(expected.GetProperty("exactAverageLevel").GetDouble(), metrics.AverageLevel, 1e-4, caseName);
        Assert.AreEqual(expected.GetProperty("averageLevelMilligrams").GetInt32(), metrics.AverageLevelMilligrams, caseName);
        Assert.AreEqual(expected.GetProperty("nightsOverTolerance").GetInt32(), metrics.NightsOverTolerance, caseName);
        Assert.AreEqual(expected.GetProperty("nightsCounted").GetInt32(), metrics.NightsCounted, caseName);
        Assert.AreEqual(expected.GetProperty("daysNeverZero").GetInt32(), metrics.DaysNeverZero, caseName);
        Assert.AreEqual(expected.GetProperty("daysCounted").GetInt32(), metrics.DaysCounted, caseName);
        AssertOptionalInt(
            "averageDailyTotalMilligrams",
            expected.GetProperty("averageDailyTotalMilligrams"),
            metrics.AverageDailyTotalMilligrams);
        Assert.AreEqual(expected.GetProperty("daysWithCaffeine").GetInt32(), metrics.DaysWithCaffeine, caseName);
    }

    private static CaffeineIntake[] Intakes(JsonElement entries) => entries.EnumerateArray()
        .Select(entry => new CaffeineIntake(
            Anchor.AddDays(entry.GetProperty("dayOffset").GetInt32()),
            Time(entry.GetProperty("time")),
            entry.GetProperty("caffeineMilligrams").ValueKind == JsonValueKind.Null
                ? null
                : entry.GetProperty("caffeineMilligrams").GetDecimal()))
        .ToArray();

    private static TimeOnly Time(JsonElement value) =>
        TimeOnly.ParseExact(value.GetString()!, "HH:mm", CultureInfo.InvariantCulture);
}
