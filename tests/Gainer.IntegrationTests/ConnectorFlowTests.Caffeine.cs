using System.Text.Json;
using Gainer.Api.Mcp;
using Gainer.Contracts.Sync;
using Gainer.Core.Nutrition;
using Gainer.Core.Profile;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using Microsoft.EntityFrameworkCore;
using ModelContextProtocol.Client;
using ModelContextProtocol.Protocol;

namespace Gainer.IntegrationTests;

/// <summary>Caffeine through MCP: log_food, update_nutrition_entry, get_caffeine and the settings of set_profile.</summary>
public sealed partial class ConnectorFlowTests
{
    [TestMethod]
    public async Task AssistantReadsTheCaffeineCurveOnlyForItsOwner()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "caffeine-owner@example.test");
        Guid other = await CreateUserAsync(app, "caffeine-other@example.test");
        await SeedCaffeineAsync(other, Today, 300m);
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

    private async Task SeedCaffeineAsync(Guid userId, DateOnly date, decimal milligrams)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        DateTime now = DateTime.UtcNow;
        var day = new NutritionDay { Id = Guid.NewGuid(), LocalDate = date, CreatedAtUtc = now, UpdatedAtUtc = now, Version = 1 };
        day.Entries.Add(new NutritionEntry
        {
            Id = Guid.NewGuid(),
            NutritionDayId = day.Id,
            Meal = MealType.Snacks,
            Position = 0,
            LocalTime = new TimeOnly(15, 0),
            ProductName = "Fremder Kaffee",
            AmountGrams = 300m,
            Kilocalories = 6m,
            CaffeineMilligrams = milligrams,
            BasisGrams = 100m,
            KilocaloriesPerBasis = 2m,
            CaffeineMilligramsPerBasis = milligrams / 3m,
        });
        context.NutritionDays.Add(day);
        await context.SaveChangesAsync(TestContext.CancellationToken);
    }
}
