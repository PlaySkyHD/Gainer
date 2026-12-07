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

    /// <summary>Any calendar day works as the chosen day D: the fixture places entries relative to it.</summary>
    private static readonly DateOnly Day = new(2026, 12, 7);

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
        CaffeineIntake[] intakes = Intakes(item.GetProperty("entries"));

        CaffeineTimeline timeline = CaffeineTimeline.Create(intakes, settings, NowMinute(item, intakes, settings));
        CaffeineCurve curve = timeline.Day(Day);

        JsonElement expected = item.GetProperty("expected");
        AssertDayValues(expected, curve);
        AssertLines(expected, timeline);
        AssertExact(expected, timeline);
    }

    [TestMethod]
    public void HourlyPointsRunFromMidnightThroughTheEndOfTheCurve()
    {
        CaffeineCurve curve = CaffeineTimeline.Create(
                [new CaffeineIntake(Day, new TimeOnly(15, 0), 150m)],
                new EffectiveCaffeineSettings(5m, new TimeOnly(1, 0), 30),
                CaffeineTimeline.MinuteOf(Day, new TimeOnly(16, 0)))
            .Day(Day);

        IReadOnlyList<CaffeineCurvePoint> hourly = curve.Hourly();

        Assert.HasCount(27, hourly);
        Assert.AreEqual(new CaffeineCurvePoint(0, 0), hourly[0]);
        Assert.AreEqual(new CaffeineCurvePoint(1200, 75), hourly[20]);
        Assert.AreEqual(new CaffeineCurvePoint(1560, curve.MilligramsAt(1560)), hourly[^1]);
    }

    [TestMethod]
    public void PlannedDosesCountOnlyOnTheLineWithPlannedEntries()
    {
        // Example 3 of #752: now 12:00, 100 mg at 08:00 logged and 100 mg at 16:00 planned, half-life 5 h.
        CaffeineTimeline timeline = CaffeineTimeline.Create(
            [new CaffeineIntake(Day, new TimeOnly(8, 0), 100m), new CaffeineIntake(Day, new TimeOnly(16, 0), 100m)],
            new EffectiveCaffeineSettings(5m, new TimeOnly(23, 0), 30),
            CaffeineTimeline.MinuteOf(Day, new TimeOnly(12, 0)));
        long sixteen = CaffeineTimeline.MinuteOf(Day, new TimeOnly(16, 0));
        long bedtime = CaffeineTimeline.MinuteOf(Day, new TimeOnly(23, 0));

        Assert.AreEqual(Day, timeline.Today);
        Assert.IsFalse(timeline.HasPlannedThrough(sixteen - 1));
        Assert.IsTrue(timeline.HasPlannedThrough(sixteen));
        Assert.AreEqual(33, CaffeineTimeline.Round(timeline.MainAt(sixteen)));
        Assert.AreEqual(133, CaffeineTimeline.Round(timeline.WithPlannedAt(sixteen)));
        Assert.AreEqual(13, CaffeineTimeline.Round(timeline.MainAt(bedtime)));
        Assert.AreEqual(50, CaffeineTimeline.Round(timeline.WithPlannedAt(bedtime)));
        Assert.AreEqual(timeline.ActualAt(bedtime), timeline.WithPlannedAt(bedtime));
        // Today follows the main line; a future day the line with planned entries.
        Assert.AreEqual(13, timeline.Day(Day).BedtimeMilligrams);
        Assert.IsFalse(timeline.Day(Day).OverTolerance);
        Assert.AreEqual(
            CaffeineTimeline.Round(timeline.WithPlannedAt(CaffeineTimeline.MinuteOf(Day.AddDays(1)))),
            timeline.Day(Day.AddDays(1)).MilligramsAt(0));
    }

    [TestMethod]
    public void WithoutPlannedDosesBothLinesMatchAfterNow()
    {
        CaffeineTimeline timeline = CaffeineTimeline.Create(
            [new CaffeineIntake(Day, new TimeOnly(8, 0), 100m), new CaffeineIntake(Day, new TimeOnly(9, 0), null)],
            new EffectiveCaffeineSettings(5m, new TimeOnly(23, 0), 30),
            CaffeineTimeline.MinuteOf(Day, new TimeOnly(12, 0)));
        long nextDay = CaffeineTimeline.MinuteOf(Day.AddDays(1), new TimeOnly(23, 0));

        Assert.IsFalse(timeline.HasPlannedThrough(nextDay));
        Assert.AreEqual(timeline.MainAt(nextDay), timeline.WithPlannedAt(nextDay));
        Assert.AreEqual(100, timeline.Day(Day).DailyTotalMilligrams);
        Assert.IsFalse(timeline.Day(Day.AddDays(2)).Visible);
    }

    private static void AssertDayValues(JsonElement expected, CaffeineCurve curve)
    {
        Assert.AreEqual(expected.GetProperty("dailyTotalMilligrams").GetInt32(), curve.DailyTotalMilligrams);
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

    private static void AssertLines(JsonElement expected, CaffeineTimeline timeline)
    {
        if (!expected.TryGetProperty("lines", out JsonElement lines))
        {
            return;
        }

        foreach (JsonElement line in lines.EnumerateArray())
        {
            int minute = line.GetProperty("minute").GetInt32();
            long absolute = CaffeineTimeline.MinuteOf(Day) + minute;
            Assert.AreEqual(line.GetProperty("actual").GetInt32(), CaffeineTimeline.Round(timeline.ActualAt(absolute)), $"actual {minute}");
            Assert.AreEqual(line.GetProperty("main").GetInt32(), CaffeineTimeline.Round(timeline.MainAt(absolute)), $"main {minute}");
            Assert.AreEqual(
                line.GetProperty("withPlanned").GetInt32(),
                CaffeineTimeline.Round(timeline.WithPlannedAt(absolute)),
                $"withPlanned {minute}");
        }
    }

    private static void AssertExact(JsonElement expected, CaffeineTimeline timeline)
    {
        if (!expected.TryGetProperty("exact", out JsonElement exact))
        {
            return;
        }

        foreach (JsonElement value in exact.EnumerateArray())
        {
            int minute = value.GetProperty("minute").GetInt32();
            Assert.AreEqual(
                value.GetProperty("actual").GetDouble(),
                timeline.ActualAt(CaffeineTimeline.MinuteOf(Day) + minute),
                0.0001,
                $"exact {minute}");
        }
    }

    /// <summary>The fixture's now, or after D's curve and every entry when the case has none.</summary>
    private static long NowMinute(JsonElement item, CaffeineIntake[] intakes, EffectiveCaffeineSettings settings)
    {
        if (item.TryGetProperty("now", out JsonElement now))
        {
            return CaffeineTimeline.MinuteOf(
                Day.AddDays(now.GetProperty("dayOffset").GetInt32()), Time(now.GetProperty("time")));
        }

        int bedtime = (settings.Bedtime.Hour * 60) + settings.Bedtime.Minute;
        int bedtimeMinute = bedtime < 720 ? bedtime + CaffeineTimeline.MinutesPerDay : bedtime;
        long end = CaffeineTimeline.MinuteOf(Day) + Math.Max(CaffeineTimeline.MinutesPerDay, bedtimeMinute + 60);
        return intakes
            .Where(intake => intake.Milligrams is not null)
            .Select(intake => CaffeineTimeline.MinuteOf(intake.Date, intake.Time)).Append(end).Max();
    }

    private static CaffeineIntake[] Intakes(JsonElement entries) => entries.EnumerateArray()
        .Select(entry => new CaffeineIntake(
            Day.AddDays(entry.GetProperty("dayOffset").GetInt32()),
            Time(entry.GetProperty("time")),
            entry.GetProperty("caffeineMilligrams").ValueKind == JsonValueKind.Null
                ? null
                : entry.GetProperty("caffeineMilligrams").GetDecimal()))
        .ToArray();

    private static TimeOnly Time(JsonElement value) =>
        TimeOnly.ParseExact(value.GetString()!, "HH:mm", CultureInfo.InvariantCulture);
}
