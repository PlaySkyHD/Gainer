using System.Text.Json;
using Gainer.Api.Mcp;
using Gainer.Contracts.Sync;
using Gainer.Core.Nutrition;
using Gainer.Core.Profile;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using ModelContextProtocol.Client;
using ModelContextProtocol.Protocol;

namespace Gainer.IntegrationTests;

/// <summary>
/// Caffeine through MCP: log_food, update_nutrition_entry, get_caffeine, get_caffeine_timeline and the settings of
/// set_profile. Entries after now count only on the line with planned entries, so these tests fix the server clock.
/// </summary>
public sealed partial class ConnectorFlowTests
{
    [TestMethod]
    public async Task AssistantReadsTheCaffeineCurveOnlyForItsOwner()
    {
        // Not before 16:00, after the 15:00 coffee: logged entries up to now count on the day line.
        var clock = new CaffeineClock(new TimeOnly(16, 0));
        await using WebApplication app = await CreateApplicationAsync(services => services.AddSingleton<TimeProvider>(clock));
        Guid owner = await CreateUserAsync(app, "caffeine-owner@example.test");
        Guid other = await CreateUserAsync(app, "caffeine-other@example.test");
        await SeedCaffeineAsync(other, Today, (new TimeOnly(15, 0), 300m));
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("caffeine-owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        await RegisterWriterAsync(appClient, SyncProtocol.CurrentVersion);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: true);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        // 150 mg at 15:00 and a bedtime after midnight, as in the example of the issue.
        Guid coffee = await LogAsync(mcp, new()
        {
            ["meal"] = "Snacks",
            ["name"] = "Kaffee",
            ["kcalPer100g"] = 2m,
            ["grams"] = 150m,
            ["time"] = "15:00",
            ["caffeineMilligramsPer100Grams"] = 100m,
        }, "15:00");
        (await WriteAsync(mcp, "set_profile", new() { ["caffeineBedtime"] = "01:00" })).Dispose();

        using (JsonDocument caffeine = await JsonAsync(mcp, "get_caffeine", []))
        {
            JsonElement root = caffeine.RootElement;
            Assert.IsTrue(root.GetProperty("hasCaffeine").GetBoolean());
            Assert.AreEqual(150, root.GetProperty("dailyTotalMilligrams").GetInt32());
            Assert.AreEqual(38, root.GetProperty("bedtimeMilligrams").GetInt32());
            Assert.AreEqual(75, Hour(root, "20:00", nextDay: false));
            Assert.AreEqual(38, Hour(root, "01:00", nextDay: true));
            Assert.AreEqual(27, root.GetProperty("hours").GetArrayLength());
            JsonElement settings = root.GetProperty("settings");
            Assert.AreEqual(5m, settings.GetProperty("effectiveHalfLifeHours").GetDecimal());
            Assert.AreEqual("01:00", settings.GetProperty("effectiveBedtime").GetString());
            Assert.AreEqual(30, settings.GetProperty("effectiveToleranceMilligrams").GetInt32());
            JsonElement hints = root.GetProperty("hints");
            Assert.IsTrue(hints.GetProperty("exceedsToleranceAtBedtime").GetBoolean());
            Assert.IsFalse(hints.TryGetProperty("overTolerance", out _));
            Assert.IsFalse(hints.GetProperty("overDailyLimit").GetBoolean());
            Assert.AreEqual(GainerCaffeineTools.EstimateNote, hints.GetProperty("note").GetString());
        }

        using (JsonDocument days = await JsonAsync(mcp, "get_nutrition_days", []))
        {
            JsonElement day = days.RootElement.GetProperty("days")[0];
            Assert.AreEqual(150m, day.GetProperty("totals").GetProperty("caffeineMilligrams").GetDecimal());
            Assert.AreEqual(150m, day.GetProperty("entries")[0].GetProperty("nutrition").GetProperty("caffeineMilligrams").GetDecimal());
            Assert.DoesNotContain("Fremder Kaffee", days.RootElement.GetRawText());
        }

        // A longer half-life set through MCP is the one the curve uses.
        (await WriteAsync(mcp, "set_profile", new() { ["caffeineHalfLifeHours"] = 6m })).Dispose();
        await ConfirmAndWriteAsync(mcp, "update_nutrition_entry", new()
        {
            ["date"] = Iso(Today),
            ["entryId"] = coffee,
            ["caffeineMilligramsPer100Grams"] = 200m,
        });
        using (JsonDocument caffeine = await JsonAsync(mcp, "get_caffeine", new() { ["date"] = Iso(Today) }))
        {
            JsonElement root = caffeine.RootElement;
            Assert.AreEqual(300, root.GetProperty("dailyTotalMilligrams").GetInt32());
            Assert.AreEqual(6m, root.GetProperty("settings").GetProperty("halfLifeHours").GetDecimal());
            // 300 mg · 0.5^(300 / 360) = 168.4 mg at 20:00, 300 mg · 0.5^(600 / 360) = 94.5 mg at 01:00.
            Assert.AreEqual(168, Hour(root, "20:00", nextDay: false));
            Assert.AreEqual(94, root.GetProperty("bedtimeMilligrams").GetInt32());
        }

        using (JsonDocument profile = await JsonAsync(mcp, "get_profile", []))
        {
            JsonElement settings = profile.RootElement.GetProperty("caffeine");
            Assert.AreEqual(6m, settings.GetProperty("halfLifeHours").GetDecimal());
            Assert.AreEqual("01:00", settings.GetProperty("bedtime").GetString());
            Assert.IsTrue(IsEmpty(settings, "toleranceMilligrams"));
        }

        CallToolResult invalid = await CallAsync(mcp, "set_profile", new() { ["caffeineHalfLifeHours"] = 5.2m });
        Assert.IsTrue(invalid.IsError);
        Assert.Contains("caffeineHalfLifeHours", Text(invalid));

        // Changing stored settings asks first and names every changed value as the app shows it.
        var change = new Dictionary<string, object?>
        {
            ["caffeineHalfLifeHours"] = 7m,
            ["caffeineBedtime"] = "22:30",
            ["caffeineToleranceMilligrams"] = 50,
        };
        string question = await ConfirmationQuestionAsync(mcp, "set_profile", change);
        Assert.Contains("Koffein-Halbwertszeit 6 h → 7 h", question);
        Assert.Contains("Schlafenszeit 01:00 → 22:30", question);
        await ConfirmAndWriteAsync(mcp, "set_profile", change);
        using (JsonDocument profile = await JsonAsync(mcp, "get_profile", []))
        {
            JsonElement settings = profile.RootElement.GetProperty("caffeine");
            Assert.AreEqual(7m, settings.GetProperty("halfLifeHours").GetDecimal());
            Assert.AreEqual("22:30", settings.GetProperty("bedtime").GetString());
            Assert.AreEqual(50, settings.GetProperty("toleranceMilligrams").GetInt32());
        }

        // 300 mg at 15:00 with a 7 h half-life are exactly 150 mg at 22:00: equal to the tolerance is not above it.
        await ConfirmAndWriteAsync(mcp, "set_profile", new()
        {
            ["caffeineBedtime"] = "22:00",
            ["caffeineToleranceMilligrams"] = 150,
        });
        Assert.IsFalse(await ExceedsToleranceAsync(mcp));
        await ConfirmAndWriteAsync(mcp, "set_profile", new() { ["caffeineToleranceMilligrams"] = 145 });
        Assert.IsTrue(await ExceedsToleranceAsync(mcp));

        // The other user sees only their own caffeine with the default settings.
        await using (McpClient foreign = await ConnectAsUserAsync(app, "caffeine-other@example.test"))
        using (JsonDocument caffeine = await JsonAsync(foreign, "get_caffeine", []))
        {
            JsonElement root = caffeine.RootElement;
            Assert.AreEqual(300, root.GetProperty("dailyTotalMilligrams").GetInt32());
            Assert.AreEqual(5m, root.GetProperty("settings").GetProperty("effectiveHalfLifeHours").GetDecimal());
            Assert.AreEqual("23:00", root.GetProperty("settings").GetProperty("effectiveBedtime").GetString());
            // 300 mg · 0.5^(480 / 300) = 99 mg at 23:00, above the default 30 mg; the owner's 150 mg tolerance does not apply.
            Assert.AreEqual(99, root.GetProperty("bedtimeMilligrams").GetInt32());
            Assert.IsTrue(root.GetProperty("hints").GetProperty("exceedsToleranceAtBedtime").GetBoolean());
        }

        await using AppDbContext otherContext = PostgreSqlTestFixture.CreateContext(connectionString, other);
        Assert.AreEqual(0, await otherContext.UserProfiles.CountAsync(TestContext.CancellationToken));
    }

    [TestMethod]
    public async Task AssistantReadsTodaysCaffeineWithoutFurtherCaffeineAfterNow()
    {
        // Example 3 of #752 with the default settings (half-life 5 h, bedtime 23:00, tolerance 30 mg).
        var clock = new CaffeineClock(new TimeOnly(12, 0));
        await using WebApplication app = await CreateApplicationAsync(services => services.AddSingleton<TimeProvider>(clock));
        Guid owner = await CreateUserAsync(app, "caffeine-now@example.test");
        await SeedCaffeineAsync(owner, Today, (new TimeOnly(8, 0), 100m), (new TimeOnly(16, 0), 100m));
        await using McpClient mcp = await ConnectAsUserAsync(app, "caffeine-now@example.test");
        clock.Pin();

        using JsonDocument caffeine = await JsonAsync(mcp, "get_caffeine", []);
        JsonElement root = caffeine.RootElement;
        Assert.IsTrue(root.GetProperty("hasCaffeine").GetBoolean());
        Assert.AreEqual(200, root.GetProperty("dailyTotalMilligrams").GetInt32());
        // 100 mg · 0.5^(900 / 300) = 12.5 mg: the 16:00 entry lies after now and does not count.
        Assert.AreEqual(13, root.GetProperty("bedtimeMilligrams").GetInt32());
        Assert.IsFalse(root.GetProperty("hints").GetProperty("exceedsToleranceAtBedtime").GetBoolean());
        Assert.AreEqual(57, Hour(root, "12:00", nextDay: false));
        Assert.AreEqual(33, Hour(root, "16:00", nextDay: false));
        Assert.AreEqual(13, Hour(root, "23:00", nextDay: false));
    }

    [TestMethod]
    public async Task AssistantReadsTheCaffeineTimelineOnlyForItsOwner()
    {
        var clock = new CaffeineClock(new TimeOnly(12, 0));
        await using WebApplication app = await CreateApplicationAsync(services => services.AddSingleton<TimeProvider>(clock));
        Guid owner = await CreateUserAsync(app, "timeline-owner@example.test");
        Guid other = await CreateUserAsync(app, "timeline-other@example.test");
        await SeedCaffeineAsync(owner, Today.AddDays(-1), (new TimeOnly(18, 0), 200m));
        await SeedCaffeineAsync(owner, Today, (new TimeOnly(8, 0), 100m), (new TimeOnly(16, 0), 100m));
        await SeedCaffeineAsync(other, Today.AddDays(-1), (new TimeOnly(15, 0), 300m));
        await SeedCaffeineAsync(other, Today, (new TimeOnly(15, 0), 300m));
        await using McpClient mcp = await ConnectAsUserAsync(app, "timeline-owner@example.test");
        clock.Pin();

        using (JsonDocument timeline = await JsonAsync(mcp, "get_caffeine_timeline", new()
        {
            ["from"] = Iso(Today.AddDays(-1)),
            ["through"] = Iso(Today),
        }))
        {
            JsonElement root = timeline.RootElement;
            Assert.IsTrue(root.GetProperty("hasCaffeine").GetBoolean());
            Assert.AreEqual(GainerCaffeineTools.EstimateNote, root.GetProperty("note").GetString());
            Assert.AreEqual(5m, root.GetProperty("settings").GetProperty("effectiveHalfLifeHours").GetDecimal());
            Assert.AreEqual("23:00", root.GetProperty("settings").GetProperty("effectiveBedtime").GetString());
            JsonElement[] hours = root.GetProperty("hours").EnumerateArray().ToArray();
            Assert.HasCount(48, hours);
            Assert.AreEqual(Iso(Today.AddDays(-1)), hours[0].GetProperty("date").GetString());
            Assert.AreEqual("00:00", hours[0].GetProperty("time").GetString());
            Assert.AreEqual(Iso(Today), hours[^1].GetProperty("date").GetString());
            Assert.AreEqual("23:00", hours[^1].GetProperty("time").GetString());
            // The other user's 300 mg at 15:00 yesterday do not show.
            Assert.AreEqual(0, hours[16].GetProperty("milligrams").GetInt32());
            Assert.AreEqual(87, hours[24].GetProperty("milligrams").GetInt32());
            // Up to now (12:00) there is no line with planned entries; after it the 16:00 entry counts there only.
            Assert.IsTrue(hours.Take(37).All(hour => IsEmpty(hour, "withPlannedMilligrams")));
            Assert.IsTrue(hours.Skip(37).All(hour => !IsEmpty(hour, "withPlannedMilligrams")));
            Assert.AreEqual(64, hours[37].GetProperty("withPlannedMilligrams").GetInt32());
            Assert.AreEqual(42, hours[40].GetProperty("milligrams").GetInt32());
            Assert.AreEqual(142, hours[40].GetProperty("withPlannedMilligrams").GetInt32());
            JsonElement[] days = root.GetProperty("days").EnumerateArray().ToArray();
            Assert.HasCount(2, days);
            Assert.AreEqual(Iso(Today.AddDays(-1)), days[0].GetProperty("date").GetString());
            Assert.AreEqual(200, days[0].GetProperty("dailyTotalMilligrams").GetInt32());
            Assert.AreEqual(100, days[0].GetProperty("bedtimeMilligrams").GetInt32());
            Assert.IsTrue(days[0].GetProperty("exceedsToleranceAtBedtime").GetBoolean());
            Assert.IsFalse(days[0].GetProperty("overDailyLimit").GetBoolean());
            Assert.AreEqual(200, days[1].GetProperty("dailyTotalMilligrams").GetInt32());
            Assert.AreEqual(16, days[1].GetProperty("bedtimeMilligrams").GetInt32());
            Assert.IsFalse(days[1].GetProperty("exceedsToleranceAtBedtime").GetBoolean());
        }

        using (JsonDocument week = await JsonAsync(mcp, "get_caffeine_timeline", []))
        {
            JsonElement hours = week.RootElement.GetProperty("hours");
            Assert.AreEqual(7 * 24, hours.GetArrayLength());
            Assert.AreEqual(Iso(Today.AddDays(-6)), hours[0].GetProperty("date").GetString());
            Assert.AreEqual(Iso(Today), hours[hours.GetArrayLength() - 1].GetProperty("date").GetString());
        }

        CallToolResult tooLong = await CallAsync(mcp, "get_caffeine_timeline", new()
        {
            ["from"] = Iso(Today.AddDays(-31)),
            ["through"] = Iso(Today),
        });
        Assert.IsTrue(tooLong.IsError);
        CallToolResult reversed = await CallAsync(mcp, "get_caffeine_timeline", new()
        {
            ["from"] = Iso(Today),
            ["through"] = Iso(Today.AddDays(-1)),
        });
        Assert.IsTrue(reversed.IsError);
    }

    [TestMethod]
    public async Task AssistantReadsTheCaffeineFiguresOnlyFromItsOwnEntries()
    {
        // Worked example of #753: Monday 300 mg and Tuesday 100 mg at 08:00, now Wednesday 12:00 (here: today), default
        // settings (half-life 5 h, bedtime 23:00, tolerance 30 mg).
        var clock = new CaffeineClock(new TimeOnly(12, 0));
        await using WebApplication app = await CreateApplicationAsync(services => services.AddSingleton<TimeProvider>(clock));
        Guid owner = await CreateUserAsync(app, "figures-owner@example.test");
        Guid other = await CreateUserAsync(app, "figures-other@example.test");
        await SeedCaffeineAsync(owner, Today.AddDays(-2), (new TimeOnly(8, 0), 300m));
        await SeedCaffeineAsync(owner, Today.AddDays(-1), (new TimeOnly(8, 0), 100m));
        // Planned for later today: never counts in the figures.
        await SeedCaffeineAsync(owner, Today, (new TimeOnly(18, 0), 500m));
        // The other user's earlier first caffeine day must not move the start of the owner's interval.
        await SeedCaffeineAsync(other, Today.AddDays(-5), (new TimeOnly(8, 0), 400m));
        await using McpClient mcp = await ConnectAsUserAsync(app, "figures-owner@example.test");
        clock.Pin();

        foreach (DateOnly from in new[] { Today.AddDays(-2), Today.AddDays(-5) })
        {
            using JsonDocument week = await JsonAsync(mcp, "get_caffeine_timeline", new()
            {
                ["from"] = Iso(from),
                ["through"] = Iso(from.AddDays(6)),
            });
            JsonElement summary = week.RootElement.GetProperty("summary");
            Assert.AreEqual(48, summary.GetProperty("averageLevelMilligrams").GetInt32(), Iso(from));
            Assert.AreEqual(1, summary.GetProperty("nightsOverTolerance").GetInt32());
            Assert.AreEqual(2, summary.GetProperty("nightsCounted").GetInt32());
            Assert.AreEqual(1, summary.GetProperty("daysNeverZero").GetInt32());
            Assert.AreEqual(2, summary.GetProperty("daysCounted").GetInt32());
            Assert.AreEqual(200, summary.GetProperty("averageDailyTotalMilligrams").GetInt32());
            Assert.AreEqual(2, summary.GetProperty("daysWithCaffeine").GetInt32());
        }

        // Entirely in the future or before the first caffeine day: no figures.
        foreach ((DateOnly from, DateOnly through) in new[]
                 {
                     (Today.AddDays(1), Today.AddDays(3)),
                     (Today.AddDays(-9), Today.AddDays(-3)),
                 })
        {
            using JsonDocument empty = await JsonAsync(mcp, "get_caffeine_timeline", new()
            {
                ["from"] = Iso(from),
                ["through"] = Iso(through),
            });
            Assert.IsTrue(IsEmpty(empty.RootElement, "summary"), Iso(from));
        }
    }

    private async Task<bool> ExceedsToleranceAsync(McpClient mcp)
    {
        using JsonDocument caffeine = await JsonAsync(mcp, "get_caffeine", []);
        JsonElement root = caffeine.RootElement;
        Assert.AreEqual(150, root.GetProperty("bedtimeMilligrams").GetInt32());
        return root.GetProperty("hints").GetProperty("exceedsToleranceAtBedtime").GetBoolean();
    }

    private static int Hour(JsonElement caffeine, string time, bool nextDay) => caffeine.GetProperty("hours")
        .EnumerateArray()
        .Single(hour => hour.GetProperty("time").GetString() == time && hour.GetProperty("nextDay").GetBoolean() == nextDay)
        .GetProperty("milligrams")
        .GetInt32();

    private async Task SeedCaffeineAsync(Guid userId, DateOnly date, params (TimeOnly Time, decimal Milligrams)[] doses)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        DateTime now = DateTime.UtcNow;
        var day = new NutritionDay { Id = Guid.NewGuid(), LocalDate = date, CreatedAtUtc = now, UpdatedAtUtc = now, Version = 1 };
        foreach ((TimeOnly time, decimal milligrams) in doses)
        {
            day.Entries.Add(new NutritionEntry
            {
                Id = Guid.NewGuid(),
                NutritionDayId = day.Id,
                Meal = MealType.Snacks,
                Position = day.Entries.Count,
                LocalTime = time,
                ProductName = "Fremder Kaffee",
                AmountGrams = 300m,
                Kilocalories = 6m,
                CaffeineMilligrams = milligrams,
                BasisGrams = 100m,
                KilocaloriesPerBasis = 2m,
                CaffeineMilligramsPerBasis = milligrams / 3m,
            });
        }

        context.NutritionDays.Add(day);
        await context.SaveChangesAsync(TestContext.CancellationToken);
    }

    /// <summary>
    /// The server clock for caffeine tests: never before <c>time</c> of today (Europe/Berlin), later only with the real
    /// time, and exactly at it once pinned. Sign-in and consent protect their requests with an expiry that ASP.NET Core
    /// Data Protection checks against the real clock, so the clock may not lie before the real time while connecting.
    /// Pin it after connecting, when only read tools follow.
    /// </summary>
    private sealed class CaffeineClock(TimeOnly time) : TimeProvider
    {
        private readonly DateTimeOffset target = new(
            TimeZoneInfo.ConvertTimeToUtc(Today.ToDateTime(time), Gainer.Core.Insights.LocalDays.Default), TimeSpan.Zero);

        private volatile bool pinned;

        public override DateTimeOffset GetUtcNow()
        {
            DateTimeOffset real = System.GetUtcNow();
            return pinned || real < target ? target : real;
        }

        public void Pin() => pinned = true;
    }
}
