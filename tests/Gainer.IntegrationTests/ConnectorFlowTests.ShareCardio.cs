using System.Text.Json;
using Gainer.Core.Sharing;
using Gainer.Core.Training;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using Microsoft.EntityFrameworkCore;
using ModelContextProtocol.Client;
using ModelContextProtocol.Protocol;

namespace Gainer.IntegrationTests;

/// <summary>Share links of cardio sessions through MCP: route hidden at start and finish, heart rate off by default (#844).</summary>
public sealed partial class ConnectorFlowTests
{
    [TestMethod]
    public async Task CardioShareLinkHidesStartAndFinishAndLeavesHeartRateOffUnlessAsked()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        Guid run = await SeedOutdoorRunAsync(
            owner, Started, [new CardioBestEffortValues(1_000, 290, 300), new CardioBestEffortValues(5_000, 1_500, 0)], track: true);
        Guid foreignRun = await SeedOutdoorRunAsync(other, Started, [], track: true);
        await using McpClient mcp = await ConnectedAsync(app, "owner@example.test", allowWrite: true);

        Dictionary<string, object?> arguments = new() { ["kind"] = "cardio", ["cardioSessionId"] = run };
        string question = await ConfirmationQuestionAsync(mcp, CreateShareLinkTool, arguments);
        Assert.Contains("Art: Cardio.", question);
        Assert.Contains("Titel: Laufen über 5,2 km mit neuer Bestzeit über 5 km.", question);
        Assert.Contains("Enthalten: Strecke, Splits, Höhe, Bestzeiten, Energie.", question);
        Assert.Contains("Ausgeblendet: Notizen, Puls.", question, "heart rate is off unless asked for");
        Assert.Contains("Start und Ziel sind auf 200 m verdeckt.", question);
        Assert.AreEqual(0, await CountAsync<ShareLink>(owner));

        Dictionary<string, object?> withHeartRate = new(arguments) { ["includeHeartRate"] = true };
        string heartRateQuestion = await ConfirmationQuestionAsync(mcp, CreateShareLinkTool, withHeartRate);
        Assert.Contains("Enthalten: Strecke, Splits, Höhe, Bestzeiten, Energie, Puls.", heartRateQuestion);
        Assert.Contains("Ausgeblendet: Notizen.", heartRateQuestion);

        string token = await ConfirmationTokenAsync(mcp, CreateShareLinkTool, arguments);
        Guid linkId;
        using (JsonDocument created = await WriteAsync(mcp, CreateShareLinkTool, new(arguments) { ["confirmationToken"] = token }))
        {
            linkId = created.RootElement.GetProperty("result").GetProperty("id").GetGuid();
        }

        using (JsonDocument listed = await JsonAsync(mcp, ListShareLinksTool, []))
        {
            JsonElement link = listed.RootElement.GetProperty("links").EnumerateArray().Single();
            Assert.AreEqual(linkId, link.GetProperty("id").GetGuid());
            Assert.AreEqual("cardio", link.GetProperty("kind").GetString());
            Assert.AreEqual(run, link.GetProperty("cardioSessionId").GetGuid());
            Assert.IsFalse(link.GetProperty("include").GetProperty("heartRate").GetBoolean());
            Assert.IsFalse(link.GetProperty("include").GetProperty("bodyWeight").GetBoolean());
        }

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            string snapshot = await context.ShareLinks.Where(link => link.Id == linkId).Select(link => link.Snapshot)
                .SingleAsync(TestContext.CancellationToken);
            using JsonDocument shared = JsonDocument.Parse(snapshot);
            JsonElement cardio = shared.RootElement.GetProperty("cardio");
            Assert.IsGreaterThan(0, cardio.GetProperty("route").GetProperty("pieces").GetArrayLength());
            Assert.IsFalse(cardio.TryGetProperty("heartRate", out _));
            Assert.DoesNotContain("52520000", snapshot, "no coordinate of the track");
            Assert.DoesNotContain("13405000", snapshot);
            Assert.DoesNotContain("atitude", snapshot);
        }

        await using McpClient otherMcp = await ConnectedAsync(app, "other@example.test", allowWrite: true);
        using (JsonDocument foreignList = await JsonAsync(otherMcp, ListShareLinksTool, []))
        {
            Assert.AreEqual(0, foreignList.RootElement.GetProperty("links").GetArrayLength());
        }

        CallToolResult foreignShare = await CallAsync(otherMcp, CreateShareLinkTool, arguments);
        Assert.IsTrue(foreignShare.IsError);
        Assert.Contains(ShareLinkException.NotFound, Text(foreignShare));
        Assert.Contains("no cardio session with this id", Text(foreignShare));
        Assert.Contains("Art: Cardio.", await ConfirmationQuestionAsync(
            otherMcp, CreateShareLinkTool, new() { ["kind"] = "cardio", ["cardioSessionId"] = foreignRun }));
    }
}
