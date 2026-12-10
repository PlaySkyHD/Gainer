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
