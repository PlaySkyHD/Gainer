using System.Text.Json;
using Gainer.Core.Memory;
using Gainer.Contracts.Sync;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using Microsoft.EntityFrameworkCore;
using ModelContextProtocol.Client;
using ModelContextProtocol.Protocol;
using static Gainer.IntegrationTests.ConnectorOAuthEndpointTests;

namespace Gainer.IntegrationTests;

/// <summary>The user memory through MCP: reading for every connection, saving and deleting with confirmation, two users.</summary>
public sealed partial class ConnectorFlowTests
{
    [TestMethod]
    public async Task AssistantKeepsTheMemoryOfItsOwnerOnlyAndChangesEntriesOnlyWithConfirmation()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        Guid foreignEntry = await SeedUserMemoryAsync(other, UserMemoryCategory.Health, "Fremdes Knie");
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        await RegisterWriterAsync(appClient, SyncProtocol.CurrentVersion);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: true);

        await using (McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken))
        {
            // A new fact needs no confirmation; the same text again is not stored twice.
            Guid entry;
            using (JsonDocument saved = await WriteAsync(mcp, "save_user_memory", new()
            {
                ["category"] = "equipment",
                ["text"] = "Kurzhanteln bis 24 kg",
            }))
            {
                JsonElement result = saved.RootElement.GetProperty("result");
                entry = result.GetProperty("id").GetGuid();
                Assert.AreEqual("equipment", result.GetProperty("category").GetString());
                Assert.IsFalse(result.GetProperty("reviewDue").GetBoolean());
            }

            using (JsonDocument again = await JsonAsync(mcp, "save_user_memory", new()
            {
                ["category"] = "equipment",
                ["text"] = " kurzhanteln   bis 24 KG",
            }))
            {
                Assert.AreEqual("Unchanged", again.RootElement.GetProperty("status").GetString());
            }

            using (JsonDocument otherCategory = await JsonAsync(mcp, "save_user_memory", new()
            {
                ["category"] = "other",
                ["text"] = "Kurzhanteln bis 24 kg",
            }))
            {
                // The entry keeps its category, and the summary says which one.
                Assert.AreEqual("Unchanged", otherCategory.RootElement.GetProperty("status").GetString());
                Assert.Contains("equipment", otherCategory.RootElement.GetProperty("summary").GetString()!);
            }

            CallToolResult unknown = await CallAsync(mcp, "save_user_memory", new() { ["category"] = "diagnosis", ["text"] = "x" });
            Assert.IsTrue(unknown.IsError);
            Assert.Contains("exercisePreference", Text(unknown));

            using (JsonDocument listed = await JsonAsync(mcp, "get_user_memory", new() { ["category"] = "" }))
            {
                JsonElement entries = listed.RootElement.GetProperty("entries");
                Assert.AreEqual(1, entries.GetArrayLength());
                Assert.AreEqual("Kurzhanteln bis 24 kg", entries[0].GetProperty("text").GetString());
                Assert.AreEqual(UserMemoryRules.MaxEntriesPerUser, listed.RootElement.GetProperty("maxEntries").GetInt32());
                Assert.DoesNotContain("Fremdes Knie", listed.RootElement.GetRawText());
            }

            // Replacing shows the old and the new text first and changes nothing until the user agrees.
            Dictionary<string, object?> replace = new()
            {
                ["category"] = "equipment",
                ["text"] = "Kurzhanteln bis 32 kg",
                ["entryId"] = entry,
            };
            string token = await ConfirmationTokenAsync(mcp, "save_user_memory", replace);
            Assert.AreEqual("Kurzhanteln bis 24 kg", await StoredMemoryTextAsync(owner, entry));
            using (JsonDocument other32 = await JsonAsync(mcp, "save_user_memory", new(replace) { ["text"] = "Langhantel", ["confirmationToken"] = token }))
            {
                // A token covers only the change it was issued for.
                Assert.AreEqual("ConfirmationRequired", other32.RootElement.GetProperty("status").GetString());
            }

            (await WriteAsync(mcp, "save_user_memory", new(replace) { ["confirmationToken"] = token })).Dispose();
            Assert.AreEqual("Kurzhanteln bis 32 kg", await StoredMemoryTextAsync(owner, entry));

            // Entries of other users answer like unknown ids.
            CallToolResult foreignReplace = await CallAsync(mcp, "save_user_memory", new()
            {
                ["category"] = "health",
                ["text"] = "Gekapert",
                ["entryId"] = foreignEntry,
            });
            Assert.IsTrue(foreignReplace.IsError);
            CallToolResult foreignDelete = await CallAsync(mcp, "delete_user_memory", new() { ["entryId"] = foreignEntry });
            Assert.IsTrue(foreignDelete.IsError);
            Assert.DoesNotContain("Fremdes Knie", Text(foreignDelete));

            await ConfirmAndWriteAsync(mcp, "delete_user_memory", new() { ["entryId"] = entry });
            Assert.IsNull(await StoredMemoryTextAsync(owner, entry));

            // Write results match their output schema too, also the preview whose result is still empty.
            JsonElement schema = (await mcp.ListToolsAsync(cancellationToken: TestContext.CancellationToken))
                .Single(tool => tool.Name == "save_user_memory").ProtocolTool.OutputSchema!.Value;
            CallToolResult created = await CallAsync(mcp, "save_user_memory", new() { ["category"] = "other", ["text"] = "Laufen samstags" });
            Guid sport = created.StructuredContent!.Value.GetProperty("result").GetProperty("id").GetGuid();
            CallToolResult preview = await CallAsync(mcp, "save_user_memory", new()
            {
                ["category"] = "other",
                ["text"] = "Laufen sonntags",
                ["entryId"] = sport,
            });
            Assert.AreEqual("ConfirmationRequired", preview.StructuredContent!.Value.GetProperty("status").GetString());
            Assert.AreEqual(JsonValueKind.Null, preview.StructuredContent.Value.GetProperty("result").ValueKind);
            var schemaErrors = new List<string>();
            foreach ((string name, CallToolResult result) in new[] { ("created", created), ("preview", preview) })
            {
                using JsonDocument content = JsonDocument.Parse(result.StructuredContent!.Value.GetRawText());
                OutputSchemaChecker.Check(schema, schema, content.RootElement, name, schemaErrors);
            }

            Assert.IsEmpty(schemaErrors, string.Join("\n", schemaErrors));
        }

        Assert.AreEqual("Fremdes Knie", await StoredMemoryTextAsync(other, foreignEntry));

        // A connection that may only read still sees the memory, but cannot change it.
        await SeedUserMemoryAsync(owner, UserMemoryCategory.Sport, "Fußball dienstags");
        OAuthTokens readOnly = await ConnectWithScopeAsync(app, authenticator, allowWrite: false);
        await using McpClient reader = await ConnectMcpAsync(app, readOnly.AccessToken);
        using (JsonDocument listed = await JsonAsync(reader, "get_user_memory", new() { ["category"] = "sport" }))
        {
            Assert.AreEqual("Fußball dienstags", listed.RootElement.GetProperty("entries")[0].GetProperty("text").GetString());
        }

        CallToolResult refused = await CallAsync(reader, "save_user_memory", new() { ["category"] = "other", ["text"] = "x" });
        Assert.IsTrue(refused.IsError);
        Assert.Contains("only read", Text(refused));
    }

    private async Task<Guid> SeedUserMemoryAsync(Guid userId, UserMemoryCategory category, string text)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        DateTime now = DateTime.UtcNow;
        var entry = new UserMemoryEntry
        {
            Id = Guid.NewGuid(),
            Category = category,
            Text = text,
            CreatedAtUtc = now,
            UpdatedAtUtc = now,
            Version = 1,
        };
        context.UserMemoryEntries.Add(entry);
        await context.SaveChangesAsync(TestContext.CancellationToken);
        return entry.Id;
    }

    private async Task<string?> StoredMemoryTextAsync(Guid userId, Guid entryId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        return await context.UserMemoryEntries.Where(item => item.Id == entryId).Select(item => item.Text)
            .SingleOrDefaultAsync(TestContext.CancellationToken);
    }
}
