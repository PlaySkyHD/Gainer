using System.Text.Json;
using Gainer.Core.Sharing;
using Microsoft.AspNetCore.Builder;
using ModelContextProtocol.Client;
using ModelContextProtocol.Protocol;

namespace Gainer.IntegrationTests;

/// <summary>Share links through MCP: confirmation before publishing, own links only, hidden without write permission.</summary>
public sealed partial class ConnectorFlowTests
{
    private const string CreateShareLinkTool = "create_share_link";
    private const string ListShareLinksTool = "list_share_links";
    private const string RevokeShareLinkTool = "revoke_share_link";

    [TestMethod]
    public async Task ShareLinksNeedConfirmationAndStayWithTheirAccount()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        await CreateUserAsync(app, "other@example.test");
        (Guid exerciseId, string exerciseName) = await BaseStrengthExerciseAsync(owner);
        Guid workout = await SeedStrengthWorkoutAsync(owner, "Push A", Started, null,
            (exerciseId, exerciseName, [("normal", 80m, 8), ("normal", 80m, 8)]));
        await using McpClient mcp = await ConnectedAsync(app, "owner@example.test", allowWrite: true);

        // A day without anything has its own code and needs no confirmation: nothing would be published.
        CallToolResult emptyDay = await CallAsync(mcp, CreateShareLinkTool, new()
        {
            ["kind"] = "day",
            ["date"] = DateOnly.FromDateTime(Started).AddDays(-30).ToString("O"),
        });
        Assert.IsTrue(emptyDay.IsError);
        Assert.Contains(ShareLinkException.EmptyDay, Text(emptyDay));
        Assert.Contains("nothing to share", Text(emptyDay));

        Dictionary<string, object?> arguments = new()
        {
            ["kind"] = "workout",
            ["workoutId"] = workout,
            ["expiresInDays"] = 7,
        };
        string question = await ConfirmationQuestionAsync(mcp, CreateShareLinkTool, arguments);
        Assert.Contains("Art: Krafttraining", question);
        Assert.Contains("Titel: Push A", question);
        Assert.Contains("Ausgeblendet: Notizen, Körpergewicht", question);
        Assert.Contains("Gültig bis ", question);
        Assert.Contains("Öffentlich für alle mit dem Link", question);
        Assert.AreEqual(0, await CountAsync<ShareLink>(owner));

        string token = await ConfirmationTokenAsync(mcp, CreateShareLinkTool, arguments);
        string url;
        Guid linkId;
        using (JsonDocument created = await WriteAsync(mcp, CreateShareLinkTool, new(arguments) { ["confirmationToken"] = token }))
        {
            JsonElement result = created.RootElement.GetProperty("result");
            url = result.GetProperty("url").GetString()!;
            linkId = result.GetProperty("id").GetGuid();
            Assert.MatchesRegex("^https://gainer\\.markfort\\.xyz/s/[A-Za-z0-9_-]{22}$", url);
            Assert.Contains(url, created.RootElement.GetProperty("summary").GetString()!);
        }

        using (JsonDocument listed = await JsonAsync(mcp, ListShareLinksTool, []))
        {
            JsonElement link = listed.RootElement.GetProperty("links").EnumerateArray().Single();
            Assert.AreEqual(linkId, link.GetProperty("id").GetGuid());
            Assert.AreEqual("workout", link.GetProperty("kind").GetString());
            Assert.DoesNotContain(url[^22..], listed.RootElement.GetRawText());
        }

        await using (McpClient other = await ConnectedAsync(app, "other@example.test", allowWrite: true))
        {
            using (JsonDocument foreignList = await JsonAsync(other, ListShareLinksTool, []))
            {
                Assert.AreEqual(0, foreignList.RootElement.GetProperty("links").GetArrayLength());
            }

            CallToolResult foreignRevoke = await CallAsync(other, RevokeShareLinkTool, new() { ["linkId"] = linkId });
            Assert.IsTrue(foreignRevoke.IsError);
            Assert.Contains("Not found", Text(foreignRevoke));
            CallToolResult foreignCreate = await CallAsync(other, CreateShareLinkTool, arguments);
            Assert.IsTrue(foreignCreate.IsError);
            Assert.Contains(ShareLinkException.NotFound, Text(foreignCreate));
        }

        Assert.AreEqual(1, await CountAsync<ShareLink>(owner));
        Dictionary<string, object?> revoke = new() { ["linkId"] = linkId };
        Assert.Contains("Push A", await ConfirmationQuestionAsync(mcp, RevokeShareLinkTool, revoke));
        Assert.AreEqual(1, await CountAsync<ShareLink>(owner));
        await ConfirmAndWriteAsync(mcp, RevokeShareLinkTool, revoke);
        Assert.AreEqual(0, await CountAsync<ShareLink>(owner));
    }

    [TestMethod]
    public async Task WeekAndMonthShareLinksNeedConfirmationAndCountOnlyOwnData()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        DateOnly monday = Gainer.Core.Sharing.SharePeriods.Monday(Today).AddDays(-7);
        DateOnly lastMonth = new DateOnly(Today.Year, Today.Month, 1).AddMonths(-1);
        DateOnly foreignMonth = lastMonth.AddMonths(-1);
        (Guid exerciseId, string exerciseName) = await BaseStrengthExerciseAsync(owner);
        await SeedStrengthWorkoutAsync(owner, "Push A", monday.AddDays(1).ToDateTime(new TimeOnly(17, 0), DateTimeKind.Utc), null,
            (exerciseId, exerciseName, [("normal", 80m, 8)]));
        await SeedStrengthWorkoutAsync(owner, "Push A", lastMonth.AddDays(3).ToDateTime(new TimeOnly(17, 0), DateTimeKind.Utc), null,
            (exerciseId, exerciseName, [("normal", 80m, 8)]));
        (Guid otherExercise, string otherName) = await BaseStrengthExerciseAsync(other);
        await SeedStrengthWorkoutAsync(other, "Fremdtraining", foreignMonth.AddDays(3).ToDateTime(new TimeOnly(17, 0), DateTimeKind.Utc), null,
            (otherExercise, otherName, [("normal", 100m, 5)]));
        await using McpClient mcp = await ConnectedAsync(app, "owner@example.test", allowWrite: true);

        // The other account's month is empty for the owner: nothing would be published, so no confirmation.
        CallToolResult foreign = await CallAsync(mcp, CreateShareLinkTool, new()
        {
            ["kind"] = "month",
            ["date"] = foreignMonth.ToString("O"),
        });
        Assert.IsTrue(foreign.IsError);
        Assert.Contains(ShareLinkException.EmptyPeriod, Text(foreign));

        CallToolResult running = await CallAsync(mcp, CreateShareLinkTool, new()
        {
            ["kind"] = "week",
            ["date"] = monday.AddDays(7).ToString("O"),
        });
        Assert.IsTrue(running.IsError);
        Assert.Contains(ShareLinkException.Invalid, Text(running));

        Dictionary<string, object?> week = new()
        {
            ["kind"] = "week",
            ["date"] = monday.ToString("O"),
            ["includeNotes"] = true,
            ["includeMeals"] = false,
        };
        string question = await ConfirmationQuestionAsync(mcp, CreateShareLinkTool, week);
        Assert.Contains("Art: Woche", question);
        Assert.Contains("Titel: KW ", question);
        Assert.Contains("Ausgeblendet: Eiweißquellen, Körpergewicht", question);
        Assert.DoesNotContain("Notizen", question);
        Assert.AreEqual(0, await CountAsync<ShareLink>(owner));

        string token = await ConfirmationTokenAsync(mcp, CreateShareLinkTool, week);
        using (JsonDocument created = await WriteAsync(mcp, CreateShareLinkTool, new(week) { ["confirmationToken"] = token }))
        {
            Assert.StartsWith("KW ", created.RootElement.GetProperty("result").GetProperty("title").GetString()!);
        }

        using (JsonDocument listed = await JsonAsync(mcp, ListShareLinksTool, []))
        {
            JsonElement link = listed.RootElement.GetProperty("links").EnumerateArray().Single();
            Assert.AreEqual("week", link.GetProperty("kind").GetString());
            Assert.AreEqual(monday.ToString("O"), link.GetProperty("date").GetString());
            Assert.IsFalse(link.GetProperty("include").GetProperty("notes").GetBoolean());
            Assert.IsFalse(link.GetProperty("include").GetProperty("meals").GetBoolean());
        }

        Dictionary<string, object?> month = new() { ["kind"] = "month", ["date"] = lastMonth.ToString("O") };
        string monthQuestion = await ConfirmationQuestionAsync(mcp, CreateShareLinkTool, month);
        Assert.Contains("Art: Monat", monthQuestion);
        Assert.Contains("Eiweißquellen", monthQuestion);
        await ConfirmAndWriteAsync(mcp, CreateShareLinkTool, month);
        Assert.AreEqual(2, await CountAsync<ShareLink>(owner));
        Assert.AreEqual(0, await CountAsync<ShareLink>(other));
    }

    [TestMethod]
    public async Task ReadOnlyConnectionListsShareLinksButCannotCreateOrEndThem()
    {
        await using WebApplication app = await CreateApplicationAsync();
        await CreateUserAsync(app, "owner@example.test");
        await using McpClient mcp = await ConnectedAsync(app, "owner@example.test", allowWrite: false);

        string[] tools = (await mcp.ListToolsAsync(cancellationToken: TestContext.CancellationToken))
            .Select(tool => tool.Name)
            .ToArray();

        Assert.Contains(ListShareLinksTool, tools);
        Assert.DoesNotContain(CreateShareLinkTool, tools);
        Assert.DoesNotContain(RevokeShareLinkTool, tools);
        McpClientTool list = (await mcp.ListToolsAsync(cancellationToken: TestContext.CancellationToken))
            .Single(tool => tool.Name == ListShareLinksTool);
        Assert.IsTrue(list.ProtocolTool.Annotations?.ReadOnlyHint ?? false);
    }

    private async Task<McpClient> ConnectedAsync(WebApplication app, string email, bool allowWrite)
    {
        var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync(email, Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite);
        authenticator.Dispose();
        return await ConnectMcpAsync(app, tokens.AccessToken);
    }
}
