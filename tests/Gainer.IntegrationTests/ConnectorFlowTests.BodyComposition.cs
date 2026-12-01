using System.Text.Json;
using Gainer.Contracts.Sync;
using Gainer.Core.BodyTracking;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using Microsoft.EntityFrameworkCore;
using ModelContextProtocol.Client;
using ModelContextProtocol.Protocol;

namespace Gainer.IntegrationTests;

/// <summary>
/// Body fat and lean body mass from the phone's Apple Health import: list_check_ins and get_overview return them for
/// the owner only, save_check_in keeps them, and the calorie calculator takes body fat from a recent check-in.
/// </summary>
public sealed partial class ConnectorFlowTests
{
    [TestMethod]
    public async Task AssistantReadsAndKeepsBodyCompositionOfItsOwnerOnly()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        await SeedBodyCompositionAsync(owner, Today.AddDays(-10), 82m, 22.4m, 61.2m);
        await SeedBodyCompositionAsync(owner, Today.AddDays(-5), 81.8m, null, null);
        await SeedBodyCompositionAsync(owner, Today.AddDays(-2), 81.5m, 21.9m, null);
        await SeedBodyCompositionAsync(other, Today.AddDays(-2), 99m, 35m, 50m);
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        await RegisterWriterAsync(appClient, SyncProtocol.CurrentVersion);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: true);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        using (JsonDocument checkIns = await JsonAsync(mcp, "list_check_ins", []))
        {
            JsonElement[] items = checkIns.RootElement.GetProperty("checkIns").EnumerateArray().ToArray();
            Assert.HasCount(3, items);
            JsonElement first = items.Single(item => item.GetProperty("date").GetString() == Iso(Today.AddDays(-10)));
            Assert.AreEqual(22.4m, first.GetProperty("bodyFatPercent").GetDecimal());
            Assert.AreEqual(61.2m, first.GetProperty("leanBodyMassKg").GetDecimal());
            // A day without a measurement has null, never zero (the output schema requires every property).
            JsonElement unmeasured = items.Single(item => item.GetProperty("date").GetString() == Iso(Today.AddDays(-5)));
            Assert.AreEqual(JsonValueKind.Null, unmeasured.GetProperty("bodyFatPercent").ValueKind);
            Assert.AreEqual(JsonValueKind.Null, unmeasured.GetProperty("leanBodyMassKg").ValueKind);
            JsonElement last = items.Single(item => item.GetProperty("date").GetString() == Iso(Today.AddDays(-2)));
            Assert.AreEqual(21.9m, last.GetProperty("bodyFatPercent").GetDecimal());
            Assert.AreEqual(JsonValueKind.Null, last.GetProperty("leanBodyMassKg").ValueKind);
            Assert.DoesNotContain(item => item.GetProperty("weightKg").GetDecimal() == 99m, items);
        }

        using (JsonDocument overview = await JsonAsync(mcp, "get_overview", new() { ["days"] = 30 }))
        {
            JsonElement composition = overview.RootElement.GetProperty("bodyComposition");
            JsonElement bodyFat = composition.GetProperty("bodyFatPercent");
            Assert.AreEqual(Iso(Today.AddDays(-2)), bodyFat.GetProperty("date").GetString());
            Assert.AreEqual(21.9m, bodyFat.GetProperty("latest").GetDecimal());
            Assert.AreEqual(-0.5m, bodyFat.GetProperty("changeInPeriod").GetDecimal());
            JsonElement lean = composition.GetProperty("leanBodyMassKg");
            Assert.AreEqual(Iso(Today.AddDays(-10)), lean.GetProperty("date").GetString());
            Assert.AreEqual(61.2m, lean.GetProperty("latest").GetDecimal());
            Assert.AreEqual(JsonValueKind.Null, lean.GetProperty("changeInPeriod").ValueKind);
            string[] seriesDays = composition.GetProperty("series").EnumerateArray()
                .Select(point => point.GetProperty("date").GetString()!).ToArray();
            Assert.AreSequenceEqual(new[] { Iso(Today.AddDays(-10)), Iso(Today.AddDays(-2)) }, seriesDays);
        }

        // The filled values match the advertised output schema, which clients like claude.ai validate.
        await AssertMatchesOutputSchemaAsync(mcp, "list_check_ins", []);
        await AssertMatchesOutputSchemaAsync(mcp, "get_overview", new() { ["days"] = 30 });

        using (JsonDocument earlier = await JsonAsync(mcp, "get_overview", new() { ["days"] = 7, ["endDaysAgo"] = 20 }))
        {
            Assert.AreEqual(JsonValueKind.Null, earlier.RootElement.GetProperty("bodyComposition").ValueKind);
        }

        // Correcting the weight keeps the imported body composition; a new check-in has none.
        await ConfirmAndWriteAsync(mcp, "save_check_in", new() { ["date"] = Iso(Today.AddDays(-10)), ["weightKg"] = 81.9m });
        (await WriteAsync(mcp, "save_check_in", new() { ["weightKg"] = 81.2m })).Dispose();
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            DailyCheckIn corrected = await context.DailyCheckIns.SingleAsync(
                item => item.LocalDate == Today.AddDays(-10), TestContext.CancellationToken);
            Assert.AreEqual(81.9m, corrected.WeightKg);
            Assert.AreEqual(22.4m, corrected.BodyFatPercent);
            Assert.AreEqual(61.2m, corrected.LeanBodyMassKg);
            DailyCheckIn created = await context.DailyCheckIns.SingleAsync(
                item => item.LocalDate == Today, TestContext.CancellationToken);
            Assert.IsNull(created.BodyFatPercent);
            Assert.IsNull(created.LeanBodyMassKg);
        }

        await using AppDbContext otherContext = PostgreSqlTestFixture.CreateContext(connectionString, other);
        DailyCheckIn foreign = await otherContext.DailyCheckIns.SingleAsync(TestContext.CancellationToken);
        Assert.AreEqual(35m, foreign.BodyFatPercent);
        Assert.AreEqual(1, foreign.Version);
    }

    [TestMethod]
    public async Task CalculatorTakesBodyFatFromACheckInOfTheLast30Days()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        await SeedBodyCompositionAsync(other, Today, 99m, 25m, null);
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        await RegisterWriterAsync(appClient, SyncProtocol.CurrentVersion);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: true);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);
        await SeedProfileAsync(owner, AdultProfile(Today.AddYears(-30)));
        await SeedBodyGoalAsync(owner, BodyGoalKind.Maintain);
        Dictionary<string, object?> quick = new() { ["mode"] = "quick", ["palLevel"] = "moderate" };

        // 31 days old is too old; the other user's body fat is never used.
        await SeedBodyCompositionAsync(owner, Today.AddDays(-31), 80m, 20m, null);
        await SeedBodyCompositionAsync(owner, Today.AddDays(-1), 80m, null, null);
        await AssertPreviewBodyFatAsync(mcp, quick, null, null);

        // Exactly 30 days old counts and comes from the check-in.
        await SeedBodyCompositionAsync(owner, Today.AddDays(-30), 80m, 15m, null);
        await AssertPreviewBodyFatAsync(mcp, quick, 15, Today.AddDays(-30));

        // A newest value outside the calculator's limits (2 to 70 %) means no body fat, not an error and not the
        // older value.
        await SeedBodyCompositionAsync(owner, Today.AddDays(-2), 80m, 72m, null);
        await AssertPreviewBodyFatAsync(mcp, quick, null, null);

        // The newest valid value wins, also when the weight is given.
        await SeedBodyCompositionAsync(owner, Today, 80m, 18.5m, null);
        await AssertPreviewBodyFatAsync(mcp, new(quick) { ["weightKg"] = 81 }, 18.5, Today);
        await AssertMatchesOutputSchemaAsync(mcp, Preview, quick);
    }

    private async Task AssertMatchesOutputSchemaAsync(McpClient mcp, string tool, Dictionary<string, object?> arguments)
    {
        McpClientTool definition = (await mcp.ListToolsAsync(cancellationToken: TestContext.CancellationToken))
            .Single(item => item.Name == tool);
        JsonElement schema = definition.ProtocolTool.OutputSchema ?? throw new AssertFailedException($"{tool} has no output schema.");
        CallToolResult result = await CallAsync(mcp, tool, arguments);
        Assert.IsFalse(result.IsError ?? false, $"{tool}: {Text(result)}");
        Assert.IsNotNull(result.StructuredContent, tool);
        using JsonDocument content = JsonDocument.Parse(result.StructuredContent.Value.GetRawText());
        var errors = new List<string>();
        OutputSchemaChecker.Check(schema, schema, content.RootElement, tool, errors);
        Assert.IsEmpty(errors, string.Join("\n", errors));
    }

    private async Task AssertPreviewBodyFatAsync(
        McpClient mcp, Dictionary<string, object?> arguments, double? bodyFatPercent, DateOnly? checkInDate)
    {
        using JsonDocument preview = await JsonAsync(mcp, Preview, arguments);
        JsonElement derivation = preview.RootElement.GetProperty("derivation");
        JsonElement origin = derivation.GetProperty("inputOrigins").GetProperty("bodyFatPercent");
        JsonElement katchMcArdle = derivation.GetProperty("formulaResults").GetProperty("comparisons").GetProperty("katchMcArdleKcal");
        if (bodyFatPercent is { } expected)
        {
            Assert.AreEqual(expected, derivation.GetProperty("inputs").GetProperty("bodyFatPercent").GetDouble());
            Assert.AreEqual("checkIn", origin.GetString());
            Assert.AreEqual(JsonValueKind.Number, katchMcArdle.ValueKind);
            Assert.AreEqual(Iso(checkInDate!.Value), preview.RootElement.GetProperty("bodyFatCheckInDate").GetString());
        }
        else
        {
            Assert.IsTrue(IsEmpty(derivation.GetProperty("inputs"), "bodyFatPercent"));
            Assert.AreEqual(JsonValueKind.Null, origin.ValueKind);
            Assert.AreEqual(JsonValueKind.Null, katchMcArdle.ValueKind);
            Assert.IsTrue(IsEmpty(preview.RootElement, "bodyFatCheckInDate"));
        }
    }

    private async Task SeedBodyCompositionAsync(
        Guid userId, DateOnly date, decimal weightKg, decimal? bodyFatPercent, decimal? leanBodyMassKg)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        context.DailyCheckIns.Add(new DailyCheckIn
        {
            Id = Guid.NewGuid(),
            LocalDate = date,
            WeightKg = weightKg,
            BodyFatPercent = bodyFatPercent,
            LeanBodyMassKg = leanBodyMassKg,
            CreatedAtUtc = DateTime.UtcNow,
            UpdatedAtUtc = DateTime.UtcNow,
            Version = 1,
        });
        await context.SaveChangesAsync(TestContext.CancellationToken);
    }
}
