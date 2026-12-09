using System.Net.Http.Json;
using System.Text.Json;
using Gainer.Contracts.Security;
using Gainer.Core.Feedback;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using Microsoft.EntityFrameworkCore;
using ModelContextProtocol.Client;
using ModelContextProtocol.Protocol;

namespace Gainer.IntegrationTests;

/// <summary>Feedback through MCP: visible to read-only connections, always confirmed, de-duplicated, two users.</summary>
public sealed partial class ConnectorFlowTests
{
    private const string FeedbackTool = "submit_feedback";

    [TestMethod]
    public async Task ReadOnlyConnectionSendsFeedbackOnlyAfterConfirmationOfTheExactText()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: false);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        McpClientTool tool = (await mcp.ListToolsAsync(cancellationToken: TestContext.CancellationToken))
            .Single(item => item.Name == FeedbackTool);
        Assert.IsFalse(tool.ProtocolTool.Annotations?.ReadOnlyHint ?? true);
        Assert.IsFalse(tool.ProtocolTool.Annotations?.DestructiveHint ?? true);

        Dictionary<string, object?> arguments = new()
        {
            ["category"] = "bug",
            ["area"] = "log_water",
            ["text"] = "log_water meldet einen Fehler, erwartet war ein Eintrag.",
        };
        string question = await ConfirmationQuestionAsync(mcp, FeedbackTool, arguments);
        Assert.Contains("Art: Fehler", question);
        Assert.Contains("Bereich: log_water", question);
        Assert.Contains("log_water meldet einen Fehler, erwartet war ein Eintrag.", question);
        Assert.AreEqual(0, await CountAsync<FeedbackEntry>(owner));

        string token = await ConfirmationTokenAsync(mcp, FeedbackTool, arguments);

        // A changed text needs its own confirmation.
        using (JsonDocument changed = await JsonAsync(mcp, FeedbackTool, new(arguments)
        {
            ["text"] = "Ein anderer Text",
            ["confirmationToken"] = token,
        }))
        {
            Assert.AreEqual("ConfirmationRequired", changed.RootElement.GetProperty("status").GetString());
        }

        Assert.AreEqual(0, await CountAsync<FeedbackEntry>(owner));

        // The token of the owner does not send feedback for another account.
        using (HttpClient otherApp = CreateClient(app))
        using (var otherAuthenticator = new SoftwarePasskeyAuthenticator())
        {
            await otherApp.AuthenticateAsync("other@example.test", Password);
            await RegisterPasskeyAsync(otherApp, otherAuthenticator);
            OAuthTokens otherTokens = await ConnectWithScopeAsync(app, otherAuthenticator, allowWrite: false);
            await using McpClient otherMcp = await ConnectMcpAsync(app, otherTokens.AccessToken);
            using JsonDocument foreign = await JsonAsync(otherMcp, FeedbackTool, new(arguments) { ["confirmationToken"] = token });
            Assert.AreEqual("ConfirmationRequired", foreign.RootElement.GetProperty("status").GetString());
            Assert.AreEqual(0, await CountAsync<FeedbackEntry>(other));
        }

        using (JsonDocument sent = await WriteAsync(mcp, FeedbackTool, new(arguments) { ["confirmationToken"] = token }))
        {
            Assert.AreEqual("Feedback gesendet. Danke!", sent.RootElement.GetProperty("summary").GetString());
            Assert.AreEqual("bug", sent.RootElement.GetProperty("result").GetProperty("category").GetString());
        }

        // The same confirmed call again within two minutes stores nothing new.
        using (JsonDocument repeated = await JsonAsync(mcp, FeedbackTool, new(arguments) { ["confirmationToken"] = token }))
        {
            Assert.AreEqual("AlreadyDone", repeated.RootElement.GetProperty("status").GetString());
            string? summary = repeated.RootElement.GetProperty("summary").GetString();
            Assert.IsNotNull(summary);
            Assert.DoesNotContain("again", summary, StringComparison.Ordinal);
        }

        List<ConnectorSessionResponse>? connectors = await appClient.GetFromJsonAsync<List<ConnectorSessionResponse>>(
            "/api/v1/auth/connectors", TestContext.CancellationToken);
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner);
        FeedbackEntry stored = await context.FeedbackEntries.AsNoTracking().SingleAsync(TestContext.CancellationToken);
        Assert.AreEqual(FeedbackSource.Mcp, stored.Source);
        Assert.AreEqual(FeedbackCategory.Bug, stored.Category);
        Assert.AreEqual("log_water", stored.Area);
        Assert.AreEqual(connectors!.Single().Name, stored.Client);
        Assert.AreEqual(FeedbackStatus.New, stored.Status);
    }

    [TestMethod]
    public async Task FeedbackOverTheDailyLimitIsAToolErrorAndStoresNothing()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        await using (AppDbContext seed = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            DateTime now = DateTime.UtcNow;
            for (int index = 0; index < FeedbackRules.MaxPerWindow; index++)
            {
                seed.FeedbackEntries.Add(new FeedbackEntry
                {
                    Id = Guid.NewGuid(),
                    Category = FeedbackCategory.Wish,
                    Text = $"Wunsch {index}",
                    Source = index % 2 == 0 ? FeedbackSource.App : FeedbackSource.Mcp,
                    Status = FeedbackStatus.New,
                    CreatedAtUtc = now.AddMinutes(-index),
                    StatusChangedAtUtc = now.AddMinutes(-index),
                });
            }

            await seed.SaveChangesAsync(TestContext.CancellationToken);
        }

        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: true);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);
        Dictionary<string, object?> arguments = new() { ["category"] = "wish", ["text"] = "Noch ein Wunsch" };
        string token = await ConfirmationTokenAsync(mcp, FeedbackTool, arguments);

        CallToolResult refused = await CallAsync(mcp, FeedbackTool, new(arguments) { ["confirmationToken"] = token });
        Assert.IsTrue(refused.IsError);
        Assert.Contains("Heute schon 10 Rückmeldungen gesendet", Text(refused));
        Assert.AreEqual(FeedbackRules.MaxPerWindow, await CountAsync<FeedbackEntry>(owner));

        CallToolResult invalid = await CallAsync(mcp, FeedbackTool, new() { ["category"] = "praise", ["text"] = "Toll" });
        Assert.IsTrue(invalid.IsError);
    }
}
