using System.Globalization;
using System.Text.Json;
using Gainer.Contracts.Sync;
using Gainer.Core.Nutrition;
using Microsoft.AspNetCore.Builder;
using ModelContextProtocol.Client;
using ModelContextProtocol.Protocol;

namespace Gainer.IntegrationTests;

public sealed partial class ConnectorFlowTests
{
    [TestMethod]
    public async Task AssistantLogsAndChangesEntryTimesOnlyForItsOwner()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "time-owner@example.test");
        Guid other = await CreateUserAsync(app, "time-other@example.test");
        await SeedOwnDataAsync(other, "Fremdes Müsli", Gainer.Core.BodyTracking.BodyGoalKind.Bulk);
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("time-owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        await RegisterWriterAsync(appClient, SyncProtocol.CurrentVersion);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: true);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        // A stated time wins; without one today takes the current local time, another day the meal's usual time.
        Guid coffee = await LogAsync(mcp, new() { ["meal"] = "Breakfast", ["name"] = "Kaffee", ["kcalPer100g"] = 2m, ["grams"] = 200m, ["time"] = "07:45" }, "07:45");
        TimeOnly before = NowInBerlin();
        Guid soup = await LogAsync(mcp, new() { ["meal"] = "Dinner", ["name"] = "Suppe", ["kcalPer100g"] = 40m, ["grams"] = 300m }, null);
        TimeOnly soupTime = (await DayAsync(owner, Today)).Entries.Single(entry => entry.EntryId == soup).LocalTime!.Value;
        Assert.IsTrue(soupTime >= new TimeOnly(before.Hour, before.Minute) && soupTime <= NowInBerlin(), soupTime.ToString(CultureInfo.InvariantCulture));
        _ = await LogAsync(mcp, new() { ["meal"] = "Dinner", ["date"] = Iso(Today.AddDays(-1)), ["name"] = "Reis", ["kcalPer100g"] = 130m, ["grams"] = 200m }, "19:00");

        CallToolResult invalid = await CallAsync(mcp, "log_food", new() { ["meal"] = "Snacks", ["name"] = "Apfel", ["kcalPer100g"] = 52m, ["grams"] = 150m, ["time"] = "25:00" });
        Assert.IsTrue(invalid.IsError);
        Assert.HasCount(2, (await DayAsync(owner, Today)).Entries);

        // Changing the time needs the confirmation and leaves the other entries' times alone.
        await ConfirmAndWriteAsync(mcp, "update_nutrition_entry", new() { ["date"] = Iso(Today), ["entryId"] = coffee, ["time"] = "09:15" });
        NutritionDaySnapshot today = await DayAsync(owner, Today);
        Assert.AreEqual(new TimeOnly(9, 15), today.Entries.Single(entry => entry.EntryId == coffee).LocalTime);
        Assert.AreEqual(MealType.Breakfast, today.Entries.Single(entry => entry.EntryId == coffee).Meal);
        Assert.AreEqual(soupTime, today.Entries.Single(entry => entry.EntryId == soup).LocalTime);

        using (JsonDocument days = await JsonAsync(mcp, "get_nutrition_days", new() { ["from"] = Iso(Today.AddDays(-1)), ["through"] = Iso(Today) }))
        {
            string raw = days.RootElement.GetRawText();
            Assert.Contains("\"localTime\":\"09:15\"", raw);
            Assert.Contains("\"localTime\":\"19:00\"", raw);
            Assert.DoesNotContain("Fremd", raw);
        }

        // A template carries no times; applying it sets each meal's usual time.
        Guid templateId;
        using (JsonDocument template = await WriteAsync(mcp, "save_day_template", new() { ["name"] = "Zeiten", ["fromDate"] = Iso(Today) }))
        {
            templateId = template.RootElement.GetProperty("result").GetProperty("id").GetGuid();
        }

        (await WriteAsync(mcp, "apply_day_template", new() { ["templateId"] = templateId, ["date"] = Iso(Today.AddDays(1)) })).Dispose();
        NutritionDaySnapshot tomorrow = await DayAsync(owner, Today.AddDays(1));
        Assert.AreEqual(new TimeOnly(8, 0), tomorrow.Entries.Single(entry => entry.Meal == MealType.Breakfast).LocalTime);
        Assert.AreEqual(new TimeOnly(19, 0), tomorrow.Entries.Single(entry => entry.Meal == MealType.Dinner).LocalTime);

        // The other user's entries keep their own times.
        Assert.IsTrue((await DayAsync(other, Today.AddDays(-1))).Entries.All(entry => entry.LocalTime == TimeOnly.MinValue));
    }

    /// <summary>Logs one food and returns its entry ID; checks the time in the result when one is expected.</summary>
    private async Task<Guid> LogAsync(McpClient mcp, Dictionary<string, object?> arguments, string? expectedTime)
    {
        using JsonDocument logged = await WriteAsync(mcp, "log_food", arguments);
        JsonElement result = logged.RootElement.GetProperty("result");
        Guid entryId = result.GetProperty("changedEntryIds")[0].GetGuid();
        JsonElement entry = result.GetProperty("entries").EnumerateArray()
            .Single(item => item.GetProperty("entryId").GetGuid() == entryId);
        if (expectedTime is not null)
        {
            Assert.AreEqual(expectedTime, entry.GetProperty("localTime").GetString());
        }

        return entryId;
    }

    private static TimeOnly NowInBerlin() =>
        TimeOnly.FromDateTime(TimeZoneInfo.ConvertTimeFromUtc(DateTime.UtcNow, Gainer.Core.Insights.LocalDays.Default));
}
