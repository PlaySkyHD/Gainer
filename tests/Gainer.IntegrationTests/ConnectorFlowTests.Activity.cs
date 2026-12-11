using System.Globalization;
using System.Text.Json;
using Gainer.Core.BodyTracking;
using Gainer.Core.Training;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using ModelContextProtocol.Client;

namespace Gainer.IntegrationTests;

/// <summary>Apple Health data in the connector: daily activity in list_check_ins and the source of cardio sessions.</summary>
public sealed partial class ConnectorFlowTests
{
    [TestMethod]
    public async Task AssistantSeesOwnAppleHealthActivityAndCardioSourcesOnly()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        // Check-in with 9000 steps two days ago; Apple Health has more steps that day.
        await SeedCheckInAsync(owner, Today.AddDays(-2), 81.5m);
        await SeedActivityAsync(owner, Today.AddDays(-2), 11_000, 650);
        // A day with Apple Health data and no weight; and a day with activity but no steps.
        await SeedActivityAsync(owner, Today.AddDays(-1), 7_300, 420);
        await SeedActivityAsync(owner, Today.AddDays(-3), null, 380);
        // Check-in with more steps than Apple Health.
        await SeedCheckInAsync(owner, Today.AddDays(-4), 81.8m);
        await SeedActivityAsync(owner, Today.AddDays(-4), 5_000, null);
        await SeedActivityAsync(other, Today, 30_000, 1_900);
        await SeedCheckInAsync(other, Today.AddDays(-5), 99m);
        DateTime cardioStart = Gainer.Core.Insights.LocalDays.StartOfDayUtc(Today.AddDays(-1), Gainer.Core.Insights.LocalDays.Default)
            .AddHours(7);
        Guid imported = await SeedSourcedCardioAsync(owner, cardioStart, CardioSessionSources.HealthKit, "Apple Watch");
        Guid recorded = await SeedSourcedCardioAsync(owner, cardioStart.AddHours(2), null, null);
        Guid foreign = await SeedSourcedCardioAsync(other, cardioStart, CardioSessionSources.HealthKit, "Fremde Uhr");
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        (_, OAuthTokens tokens) = await ConnectAsync(app, authenticator);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        using (JsonDocument checkIns = await JsonAsync(mcp, "list_check_ins", new()
        {
            ["from"] = Today.AddDays(-7).ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
            ["through"] = Today.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
        }))
        {
            JsonElement[] days = checkIns.RootElement.GetProperty("checkIns").EnumerateArray().ToArray();
            Assert.AreSequenceEqual(
                new[] { Today.AddDays(-4), Today.AddDays(-3), Today.AddDays(-2), Today.AddDays(-1) },
                days.Select(day => DateOnly.Parse(day.GetProperty("date").GetString()!, System.Globalization.CultureInfo.InvariantCulture)).ToArray());

            Assert.AreEqual(81.8m, days[0].GetProperty("weightKg").GetDecimal());
            Assert.AreEqual(9000, days[0].GetProperty("steps").GetInt32());
            Assert.IsTrue(IsEmpty(days[0], "activeEnergyKcal"));

            Assert.IsTrue(IsEmpty(days[1], "weightKg"));
            Assert.IsTrue(IsEmpty(days[1], "steps"));
            Assert.AreEqual(380, days[1].GetProperty("activeEnergyKcal").GetInt32());

            Assert.AreEqual(81.5m, days[2].GetProperty("weightKg").GetDecimal());
            Assert.AreEqual(11_000, days[2].GetProperty("steps").GetInt32());
            Assert.AreEqual(650, days[2].GetProperty("activeEnergyKcal").GetInt32());
            Assert.AreEqual(52, days[2].GetProperty("restingHrvMs").GetInt32());

            Assert.IsTrue(IsEmpty(days[3], "weightKg"));
            Assert.IsTrue(IsEmpty(days[3], "restingHrvMs"));
            Assert.AreEqual(7_300, days[3].GetProperty("steps").GetInt32());
            Assert.AreEqual(420, days[3].GetProperty("activeEnergyKcal").GetInt32());
        }

        using (JsonDocument sessions = await JsonAsync(mcp, "list_cardio_sessions", []))
        {
            JsonElement[] list = sessions.RootElement.GetProperty("sessions").EnumerateArray().ToArray();
            Assert.AreSequenceEqual(new[] { recorded, imported }, list.Select(item => item.GetProperty("sessionId").GetGuid()).ToArray());
            Assert.IsTrue(IsEmpty(list[0], "source"));
            Assert.IsTrue(IsEmpty(list[0], "sourceName"));
            Assert.AreEqual("healthKit", list[1].GetProperty("source").GetString());
            Assert.AreEqual("Apple Watch", list[1].GetProperty("sourceName").GetString());
        }

        using (JsonDocument detail = await JsonAsync(mcp, "get_cardio_session", new() { ["sessionId"] = imported }))
        {
            Assert.AreEqual("healthKit", detail.RootElement.GetProperty("source").GetString());
            Assert.AreEqual("Apple Watch", detail.RootElement.GetProperty("sourceName").GetString());
        }

        ModelContextProtocol.Protocol.CallToolResult foreignSession =
            await CallAsync(mcp, "get_cardio_session", new() { ["sessionId"] = foreign });
        Assert.IsTrue(foreignSession.IsError);
        Assert.DoesNotContain("Fremde Uhr", Text(foreignSession));
    }

    private async Task SeedActivityAsync(Guid userId, DateOnly date, int? steps, int? activeEnergyKcal)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        context.DailyActivityDays.Add(new DailyActivityDay
        {
            Id = Guid.NewGuid(),
            LocalDate = date,
            Steps = steps,
            ActiveEnergyKcal = activeEnergyKcal,
            CreatedAtUtc = DateTime.UtcNow,
            UpdatedAtUtc = DateTime.UtcNow,
            Version = 1,
        });
        await context.SaveChangesAsync(TestContext.CancellationToken);
    }

    private async Task<Guid> SeedSourcedCardioAsync(Guid userId, DateTime startedAtUtc, string? source, string? sourceName)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        CardioSession session = Cardio(Guid.NewGuid(), startedAtUtc, null, DateTime.UtcNow, CardioActivityTypes.Running);
        session.AveragePowerWatts = null;
        session.Source = source;
        session.SourceName = sourceName;
        context.CardioSessions.Add(session);
        await context.SaveChangesAsync(TestContext.CancellationToken);
        return session.Id;
    }
}
