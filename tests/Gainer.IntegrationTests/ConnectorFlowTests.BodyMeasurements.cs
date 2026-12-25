using System.Text.Json;
using Gainer.Contracts.Sync;
using Gainer.Core.BodyTracking;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using Microsoft.EntityFrameworkCore;
using ModelContextProtocol.Client;
using ModelContextProtocol.Protocol;

namespace Gainer.IntegrationTests;

/// <summary>Body measurements in the connector: own values only, changes as in the app, confirmation before replacing.</summary>
public sealed partial class ConnectorFlowTests
{
    private static readonly string[] WaistAndHip = ["Waist", "Hip"];

    [TestMethod]
    public async Task AssistantReadsAndSavesOwnBodyMeasurementsOnly()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        await SeedMeasurementsAsync(owner, Today.AddDays(-60), new(WaistCm: 84m));
        await SeedMeasurementsAsync(other, Today.AddDays(-1), new(WaistCm: 99m, HipCm: 120m));
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        await RegisterWriterAsync(appClient, SyncProtocol.CurrentVersion);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: true);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        (await WriteAsync(mcp, "save_body_measurements", new() { ["waistCm"] = 82.5m })).Dispose();
        // Another measure of the same day replaces nothing, so it needs no confirmation.
        (await WriteAsync(mcp, "save_body_measurements", new() { ["hipCm"] = 98m })).Dispose();
        using (JsonDocument list = await JsonAsync(mcp, "list_body_measurements", []))
        {
            JsonElement[] days = list.RootElement.GetProperty("days").EnumerateArray().ToArray();
            Assert.HasCount(2, days);
            Assert.AreEqual(Iso(Today), days[1].GetProperty("date").GetString());
            Assert.AreEqual(98m, days[1].GetProperty("hipCm").GetDecimal());
            Assert.IsTrue(IsEmpty(days[1], "chestCm"));
            JsonElement[] measures = list.RootElement.GetProperty("measures").EnumerateArray().ToArray();
            Assert.HasCount(2, measures);
            Assert.AreEqual("Waist", measures[0].GetProperty("measure").GetString());
            Assert.AreEqual(82.5m, measures[0].GetProperty("latestCm").GetDecimal());
            Assert.AreEqual(-1.5m, measures[0].GetProperty("changeSincePreviousCm").GetDecimal());
            Assert.IsTrue(IsEmpty(measures[1], "changeSincePreviousCm"));
        }

        await ConfirmAndWriteAsync(mcp, "save_body_measurements", new() { ["waistCm"] = 82m });
        Assert.AreEqual(new BodyMeasurementValues(WaistCm: 82m, HipCm: 98m), await StoredMeasurementsAsync(owner, Today));
        await ConfirmAndWriteAsync(mcp, "save_body_measurements", new() { ["clear"] = WaistAndHip });
        Assert.IsTrue((await StoredMeasurementsAsync(owner, Today)).IsEmpty);
        using (JsonDocument list = await JsonAsync(mcp, "list_body_measurements", []))
        {
            Assert.AreEqual(1, list.RootElement.GetProperty("days").GetArrayLength());
        }
        Assert.AreEqual(new BodyMeasurementValues(WaistCm: 99m, HipCm: 120m), await StoredMeasurementsAsync(other, Today.AddDays(-1)));

        foreach (Dictionary<string, object?> invalid in new Dictionary<string, object?>[]
        {
            [],
            new() { ["waistCm"] = 39.9m },
            new() { ["waistCm"] = 82.55m },
            new() { ["waistCm"] = 82m, ["clear"] = WaistAndHip },
            new() { ["waistCm"] = 82m, ["date"] = Iso(Today.AddDays(1)) },
        })
        {
            Assert.IsTrue((await CallAsync(mcp, "save_body_measurements", invalid)).IsError);
        }
    }

    [TestMethod]
    public async Task BodyMeasurementsNeedAWritingPhoneThatKnowsThem()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        await RegisterWriterAsync(appClient, SyncProtocol.BodyMeasurementsVersion - 1);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: true);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        CallToolResult refused = await CallAsync(mcp, "save_body_measurements", new() { ["waistCm"] = 82.5m });

        Assert.IsTrue(refused.IsError);
        Assert.Contains("too old", Text(refused));
        Assert.AreEqual(0, await CountAsync<BodyMeasurementDay>(owner));
    }

    private async Task SeedMeasurementsAsync(Guid userId, DateOnly date, BodyMeasurementValues values)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        var day = new BodyMeasurementDay
        {
            Id = Guid.NewGuid(),
            LocalDate = date,
            CreatedAtUtc = DateTime.UtcNow,
            UpdatedAtUtc = DateTime.UtcNow,
            Version = 1,
        };
        day.Set(values);
        context.BodyMeasurementDays.Add(day);
        await context.SaveChangesAsync(TestContext.CancellationToken);
    }

    private async Task<BodyMeasurementValues> StoredMeasurementsAsync(Guid userId, DateOnly date)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        return (await context.BodyMeasurementDays.AsNoTracking()
            .SingleAsync(item => item.LocalDate == date, TestContext.CancellationToken)).Values();
    }
}
