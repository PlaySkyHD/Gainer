using System.Globalization;
using System.Text.Json;
using Gainer.Core.BodyTracking;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using ModelContextProtocol.Client;
using ModelContextProtocol.Protocol;

namespace Gainer.IntegrationTests;

/// <summary>Recovery values from Apple Health in the connector: comparison with the own average and the brakes.</summary>
public sealed partial class ConnectorFlowTests
{
    [TestMethod]
    public async Task AssistantSeesOwnRecoveryValuesAndTheirBrakesOnly()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        Guid exercise = await SeedCustomExerciseAsync(owner, "Schrägbank Erholung");
        foreach ((int daysAgo, decimal weight) in new[] { (22, 60m), (15, 62.5m), (8, 65m) })
        {
            DateTime start = Gainer.Core.Insights.LocalDays
                .StartOfDayUtc(Today.AddDays(-daysAgo), Gainer.Core.Insights.LocalDays.Default).AddHours(9);
            await SeedStrengthWorkoutAsync(owner, "Eigen", start, null,
                (exercise, "Schrägbank Erholung", [("normal", weight, 12), ("normal", weight, 12), ("normal", weight, 12)]));
        }
        for (int daysAgo = 1; daysAgo <= 14; daysAgo++)
        {
            await SeedRecoveryAsync(owner, Today.AddDays(-daysAgo), new(420, daysAgo % 2 == 0 ? 55 : 57, 52));
            await SeedRecoveryAsync(other, Today.AddDays(-daysAgo), new(480, 70, 30));
        }
        await SeedRecoveryAsync(other, Today, new(200, 90, 10));
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        (_, OAuthTokens tokens) = await ConnectAsync(app, authenticator);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        // The other account's values of today change nothing for the owner.
        Assert.AreEqual("IncreaseWeight", await RecommendationKindAsync(mcp));

        await SeedRecoveryAsync(owner, Today, new(430, 62, 38));
        using (JsonDocument recovery = await JsonAsync(mcp, "get_recovery", []))
        {
            JsonElement root = recovery.RootElement;
            Assert.AreEqual("recovery-baseline-v1", root.GetProperty("algorithmVersion").GetString());
            JsonElement[] days = root.GetProperty("days").EnumerateArray().ToArray();
            Assert.HasCount(7, days);
            JsonElement rate = days[^1].GetProperty("restingHeartRateBpm");
            Assert.AreEqual(62, rate.GetProperty("value").GetInt32());
            Assert.AreEqual(56, rate.GetProperty("average").GetInt32());
            Assert.AreEqual(6, rate.GetProperty("difference").GetInt32());
            Assert.AreEqual(14, rate.GetProperty("observedDays").GetInt32());
            Assert.AreEqual("AboveAverage", rate.GetProperty("status").GetString());
            Assert.AreEqual("BelowAverage", days[^1].GetProperty("hrvSdnnMs").GetProperty("status").GetString());
            Assert.AreEqual("AppleHealth", days[^1].GetProperty("sleepSource").GetString());
            Assert.AreEqual(
                "InsufficientData", days[^2].GetProperty("restingHeartRateBpm").GetProperty("status").GetString());
        }
        using (JsonDocument analysis = await JsonAsync(mcp, "get_training_analysis", []))
        {
            JsonElement keep = analysis.RootElement.GetProperty("exercises").EnumerateArray().Single().GetProperty("recommendation");
            Assert.AreEqual("KeepWeight", keep.GetProperty("kind").GetString());
            Assert.AreEqual(65m, keep.GetProperty("suggestedWeightKg").GetDecimal());
            Assert.AreEqual(12, keep.GetProperty("suggestedRepetitions").GetInt32());
            JsonElement brake = keep.GetProperty("recovery");
            Assert.AreEqual(62, brake.GetProperty("restingHeartRateBpm").GetInt32());
            Assert.AreEqual(56, brake.GetProperty("averageRestingHeartRateBpm").GetInt32());
            Assert.AreEqual(38, brake.GetProperty("hrvSdnnMs").GetInt32());
            Assert.AreEqual(52, brake.GetProperty("averageHrvSdnnMs").GetInt32());
        }

        // Sleep entered in a check-in wins, for the comparison and for the sleep brake.
        await SeedCheckInAsync(owner, Today, 80m, sleepMinutes: 340);
        using (JsonDocument recovery = await JsonAsync(mcp, "get_recovery", new()
        {
            ["from"] = Today.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
        }))
        {
            JsonElement today = recovery.RootElement.GetProperty("days").EnumerateArray().Single();
            Assert.AreEqual(340, today.GetProperty("sleepMinutes").GetProperty("value").GetInt32());
            Assert.AreEqual("CheckIn", today.GetProperty("sleepSource").GetString());
        }
        using (JsonDocument analysis = await JsonAsync(mcp, "get_training_analysis", []))
        {
            JsonElement keep = analysis.RootElement.GetProperty("exercises").EnumerateArray().Single().GetProperty("recommendation");
            Assert.AreEqual(340, keep.GetProperty("sleepMinutes").GetInt32());
            Assert.IsTrue(IsEmpty(keep, "recovery"));
        }

        CallToolResult tooLong = await CallAsync(mcp, "get_recovery", new()
        {
            ["from"] = Today.AddDays(-31).ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
        });
        Assert.IsTrue(tooLong.IsError);
    }

    private async Task<string?> RecommendationKindAsync(McpClient mcp)
    {
        using JsonDocument analysis = await JsonAsync(mcp, "get_training_analysis", []);
        return analysis.RootElement.GetProperty("exercises").EnumerateArray().Single()
            .GetProperty("recommendation").GetProperty("kind").GetString();
    }

    private async Task SeedRecoveryAsync(Guid userId, DateOnly day, DailyRecoveryValues values)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        context.DailyRecoveryDays.Add(new DailyRecoveryDay
        {
            Id = Guid.NewGuid(),
            LocalDate = day,
            SleepMinutes = values.SleepMinutes,
            RestingHeartRateBpm = values.RestingHeartRateBpm,
            HrvSdnnMs = values.HrvSdnnMs,
            CreatedAtUtc = DateTime.UtcNow,
            UpdatedAtUtc = DateTime.UtcNow,
            Version = 1,
        });
        await context.SaveChangesAsync(TestContext.CancellationToken);
    }
}
