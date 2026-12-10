using System.Text.Json;
using Gainer.Api.Mcp;
using Gainer.Contracts.Sync;
using Gainer.Core.Mutations;
using Gainer.Core.Profile;
using Gainer.Core.Sync;
using Gainer.Core.Training;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using Microsoft.EntityFrameworkCore;
using ModelContextProtocol.Client;
using ModelContextProtocol.Protocol;

namespace Gainer.IntegrationTests;

/// <summary>
/// list_cardio_templates, save_cardio_template and delete_cardio_template (#837): own templates only, built-in ones
/// fixed, changes and deletions confirmed, written through the same handler and change feed as the app.
/// </summary>
public sealed partial class ConnectorFlowTests
{
    private static readonly Dictionary<string, object?>[] RadPhases =
    [
        new() { ["name"] = "Aufwärmen", ["durationSeconds"] = 600, ["zone"] = 2 },
        new() { ["name"] = "Belastung", ["durationSeconds"] = 240, ["zone"] = 4 },
        new() { ["name"] = "Erholung", ["durationSeconds"] = 180, ["lowBpm"] = 110, ["highBpm"] = 130 },
    ];

    [TestMethod]
    public async Task AssistantCreatesChangesAndDeletesOnlyItsOwnersCardioTemplates()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        Guid foreign = await SeedCardioTemplateAsync(other, "Fremd");
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        Guid phone = await RegisterWriterAsync(appClient, SyncProtocol.OutdoorCardioVersion);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: true);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        // Built-in templates first with the app's phases; zones stay numbers and cannot resolve without a profile.
        using (JsonDocument initial = await JsonAsync(mcp, "list_cardio_templates", []))
        {
            JsonElement root = initial.RootElement;
            JsonElement[] templates = [.. root.GetProperty("templates").EnumerateArray()];
            Assert.AreSequenceEqual(
                new[] { CardioTemplateBuiltIns.Zone2Id, CardioTemplateBuiltIns.NorwegianId },
                templates.Select(item => item.GetProperty("templateId").GetString()).ToArray());
            JsonElement norwegian = templates[1];
            Assert.IsTrue(norwegian.GetProperty("builtIn").GetBoolean());
            Assert.AreEqual(JsonValueKind.Null, norwegian.GetProperty("version").ValueKind);
            Assert.AreEqual(2_400, norwegian.GetProperty("totalSeconds").GetInt32());
            Assert.IsTrue(norwegian.GetProperty("needsZones").GetBoolean());
            JsonElement work = norwegian.GetProperty("phases")[1];
            Assert.AreEqual("Belastung", work.GetProperty("name").GetString());
            Assert.AreEqual("Zone", work.GetProperty("target").GetString());
            Assert.AreEqual(4, work.GetProperty("zone").GetInt32());
            Assert.AreEqual(JsonValueKind.Null, work.GetProperty("lowBpm").ValueKind);
            Assert.AreEqual(0, root.GetProperty("ownCount").GetInt32());
            Assert.AreEqual(50, root.GetProperty("maxOwn").GetInt32());
            Assert.IsFalse(root.GetProperty("zonesAvailable").GetBoolean());
        }

        Dictionary<string, object?> create = new() { ["name"] = "4×4 Rad", ["phases"] = RadPhases };

        // A protocol-18 writer does not know templates: the feed stays unchanged.
        CallToolResult oldApp = await CallAsync(mcp, "save_cardio_template", create);
        Assert.IsTrue(oldApp.IsError);
        Assert.Contains("update the app", Text(oldApp));
        Assert.AreEqual(0, await ServerBatchesAsync(owner));
        await RegisterWriterAsync(appClient, SyncProtocol.CurrentVersion, phone);

        // Invalid phases fail before anything is written.
        CallToolResult tooShort = await CallAsync(mcp, "save_cardio_template", new()
        {
            ["name"] = "Sprints",
            ["phases"] = new[] { new Dictionary<string, object?> { ["name"] = "Sprint", ["durationSeconds"] = 20 } },
        });
        Assert.IsTrue(tooShort.IsError);
        Assert.Contains("phases[0].durationSeconds", Text(tooShort));
        CallToolResult both = await CallAsync(mcp, "save_cardio_template", new()
        {
            ["name"] = "Beides",
            ["phases"] = new[] { new Dictionary<string, object?> { ["name"] = "Lauf", ["durationSeconds"] = 600, ["zone"] = 2, ["lowBpm"] = 120, ["highBpm"] = 140 } },
        });
        Assert.IsTrue(both.IsError);
        Assert.Contains("not both", Text(both));
        CallToolResult missing = await CallAsync(mcp, "save_cardio_template", new() { ["name"] = "Ohne Phasen" });
        Assert.IsTrue(missing.IsError);

        // Creating needs no question; the same call again is not saved twice.
        Guid created;
        using (JsonDocument done = await JsonAsync(mcp, "save_cardio_template", create))
        {
            Assert.AreEqual("Done", done.RootElement.GetProperty("status").GetString());
            JsonElement result = done.RootElement.GetProperty("result");
            created = Guid.Parse(result.GetProperty("templateId").GetString()!);
            Assert.AreEqual(1, result.GetProperty("version").GetInt64());
            Assert.AreEqual("Bpm", result.GetProperty("phases")[2].GetProperty("target").GetString());
        }

        using (JsonDocument repeated = await JsonAsync(mcp, "save_cardio_template", create))
        {
            Assert.AreEqual("AlreadyDone", repeated.RootElement.GetProperty("status").GetString());
        }

        Assert.AreEqual(1, await CountAsync<CardioTemplate>(owner));
        Assert.AreEqual(1, await ServerBatchesAsync(owner));

        // The phone pulls it like any foreign change.
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            SyncChangeFeedPage feed = await new SyncChangeFeed(context).GetAsync(0, 50, SyncProtocol.CurrentVersion, TestContext.CancellationToken);
            SyncFeedChange change = feed.Batches.Single().Changes.Single();
            Assert.AreEqual("CardioTemplate", change.ResourceType);
            Assert.AreEqual(created, change.ResourceId);
            Assert.AreEqual("{\"type\":\"bpm\",\"lowBpm\":110,\"highBpm\":130}", JsonSerializer.Serialize(change.Snapshot!.Value.GetProperty("phases")[2].GetProperty("target")));
        }

        string id = created.ToString();

        // Renaming needs the confirmation and keeps the phases.
        Dictionary<string, object?> rename = new() { ["templateId"] = id, ["name"] = "4×4 Ergometer" };
        string question = await ConfirmationQuestionAsync(mcp, "save_cardio_template", rename);
        Assert.Contains("„4×4 Rad“", question);
        Assert.Contains("„4×4 Ergometer“", question);
        await ConfirmAndWriteAsync(mcp, "save_cardio_template", rename);
        CardioTemplateSnapshot renamed = (await OwnCardioTemplatesAsync(owner)).Single();
        Assert.AreEqual("4×4 Ergometer", renamed.Name);
        Assert.AreEqual(2, renamed.Version);
        Assert.HasCount(3, renamed.Phases);

        // The same content is unchanged and asks nothing.
        using (JsonDocument same = await JsonAsync(mcp, "save_cardio_template", new() { ["templateId"] = id, ["name"] = " 4×4 Ergometer " }))
        {
            Assert.AreEqual("Unchanged", same.RootElement.GetProperty("status").GetString());
        }

        CallToolResult nothing = await CallAsync(mcp, "save_cardio_template", new() { ["templateId"] = id });
        Assert.IsTrue(nothing.IsError);

        // A token for a rename, then the phone changes the phases: the token no longer fits and nothing changes.
        Dictionary<string, object?> staleRename = new() { ["templateId"] = id, ["name"] = "Neu" };
        string staleToken = await ConfirmationTokenAsync(mcp, "save_cardio_template", staleRename);
        await PushCardioTemplateAsync(owner, phone, 1, created, 2, "4×4 Ergometer",
            [new CardioTemplatePhase("Belastung", 300, CardioTemplateTarget.ForZone(4))]);
        using (JsonDocument stale = await JsonAsync(mcp, "save_cardio_template",
                   new Dictionary<string, object?>(staleRename) { ["confirmationToken"] = staleToken }))
        {
            Assert.AreEqual("ConfirmationRequired", stale.RootElement.GetProperty("status").GetString());
            Assert.Contains("passt nicht mehr", stale.RootElement.GetProperty("summary").GetString()!);
        }

        Assert.AreEqual("4×4 Ergometer", (await OwnCardioTemplatesAsync(owner)).Single().Name);

        // Built-in templates are fixed; another user's template and unknown ids are not found.
        CallToolResult builtIn = await CallAsync(mcp, "save_cardio_template", new() { ["templateId"] = CardioTemplateBuiltIns.NorwegianId, ["name"] = "Mein 4×4" });
        Assert.IsTrue(builtIn.IsError);
        Assert.Contains("copy under a new name", Text(builtIn));
        CallToolResult deleteBuiltIn = await CallAsync(mcp, "delete_cardio_template", new() { ["templateId"] = CardioTemplateBuiltIns.Zone2Id });
        Assert.IsTrue(deleteBuiltIn.IsError);
        Assert.Contains("cannot be deleted", Text(deleteBuiltIn));
        foreach (string unknown in new[] { foreign.ToString(), Guid.NewGuid().ToString(), "kein-guid" })
        {
            CallToolResult change = await CallAsync(mcp, "save_cardio_template", new() { ["templateId"] = unknown, ["name"] = "Gekapert" });
            Assert.IsTrue(change.IsError);
            Assert.Contains("No cardio template with this ID", Text(change));
            CallToolResult delete = await CallAsync(mcp, "delete_cardio_template", new() { ["templateId"] = unknown });
            Assert.IsTrue(delete.IsError);
            Assert.Contains("No cardio template with this ID", Text(delete));
        }

        // A birth date makes zones resolvable; the list shows the phone's change.
        await SeedProfileAsync(owner, new UserProfileValues(BirthDate: new DateOnly(1990, 5, 1)));
        using (JsonDocument listed = await JsonAsync(mcp, "list_cardio_templates", []))
        {
            JsonElement root = listed.RootElement;
            Assert.IsTrue(root.GetProperty("zonesAvailable").GetBoolean());
            Assert.AreEqual(1, root.GetProperty("ownCount").GetInt32());
            JsonElement own = root.GetProperty("templates")[2];
            Assert.AreEqual(id, own.GetProperty("templateId").GetString());
            Assert.IsFalse(own.GetProperty("builtIn").GetBoolean());
            Assert.AreEqual(3, own.GetProperty("version").GetInt64());
            Assert.AreEqual(300, own.GetProperty("totalSeconds").GetInt32());
        }

        // Deleting needs the confirmation and leaves a tombstone for the phone.
        string deleteQuestion = await ConfirmationQuestionAsync(mcp, "delete_cardio_template", new() { ["templateId"] = id });
        Assert.Contains("„4×4 Ergometer“ löschen", deleteQuestion);
        await ConfirmAndWriteAsync(mcp, "delete_cardio_template", new() { ["templateId"] = id });
        Assert.AreEqual(0, await CountAsync<CardioTemplate>(owner));
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            SyncChangeFeedPage feed = await new SyncChangeFeed(context).GetAsync(0, 50, SyncProtocol.CurrentVersion, TestContext.CancellationToken);
            Assert.IsTrue(feed.Batches[^1].Changes.Single().IsTombstone);
        }

        await using AppDbContext otherContext = PostgreSqlTestFixture.CreateContext(connectionString, other);
        CardioTemplate kept = await otherContext.CardioTemplates.SingleAsync(TestContext.CancellationToken);
        Assert.AreEqual("Fremd", kept.Name);
        Assert.AreEqual(1L, kept.Version);
    }

    [TestMethod]
    public async Task TheFiftiethTemplateCanBeRepeatedAndTheFiftyFirstFailsBeforeAnyWrite()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        for (int index = 0; index < CardioTemplateLimits.MaxTemplates - 1; index++)
        {
            _ = await SeedCardioTemplateAsync(owner, $"Vorlage {index + 1}");
        }

        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        await RegisterWriterAsync(appClient, SyncProtocol.CurrentVersion);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: true);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        // A retried 50th template is AlreadyDone, not „already has 50“.
        Dictionary<string, object?> fiftieth = new() { ["name"] = "Nummer 50", ["phases"] = RadPhases };
        using (JsonDocument done = await JsonAsync(mcp, "save_cardio_template", fiftieth))
        {
            Assert.AreEqual("Done", done.RootElement.GetProperty("status").GetString());
        }

        using (JsonDocument repeated = await JsonAsync(mcp, "save_cardio_template", fiftieth))
        {
            Assert.AreEqual("AlreadyDone", repeated.RootElement.GetProperty("status").GetString());
            // The tool has no again parameter; the hint names the way that exists.
            Assert.AreEqual(GainerCardioTemplateWriteTools.RepeatSummary, repeated.RootElement.GetProperty("summary").GetString());
            Assert.DoesNotContain("again", repeated.RootElement.GetProperty("summary").GetString()!);
        }

        CallToolResult full = await CallAsync(mcp, "save_cardio_template", new() { ["name"] = "Nummer 51", ["phases"] = RadPhases });
        Assert.IsTrue(full.IsError);
        Assert.Contains("50 own cardio templates", Text(full));
        Assert.AreEqual(1, await ServerBatchesAsync(owner));
        Assert.AreEqual(CardioTemplateLimits.MaxTemplates, await CountAsync<CardioTemplate>(owner));
    }

    [TestMethod]
    public async Task ReadOnlyConnectionListsCardioTemplatesButCannotChangeThem()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid own = await SeedCardioTemplateAsync(owner, "Eigene");
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        await RegisterWriterAsync(appClient, SyncProtocol.CurrentVersion);
        (_, OAuthTokens tokens) = await ConnectAsync(app, authenticator);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        string[] names = [.. (await mcp.ListToolsAsync(cancellationToken: TestContext.CancellationToken)).Select(tool => tool.Name)];
        Assert.Contains("list_cardio_templates", names);
        Assert.DoesNotContain("save_cardio_template", names);
        Assert.DoesNotContain("delete_cardio_template", names);
        using (JsonDocument listed = await JsonAsync(mcp, "list_cardio_templates", []))
        {
            Assert.AreEqual(own.ToString(), listed.RootElement.GetProperty("templates")[2].GetProperty("templateId").GetString());
        }

        CallToolResult refused = await CallAsync(mcp, "delete_cardio_template", new() { ["templateId"] = own.ToString() });
        Assert.IsTrue(refused.IsError);
        Assert.AreEqual(1, await CountAsync<CardioTemplate>(owner));
    }

    private async Task<Guid> SeedCardioTemplateAsync(Guid userId, string name)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        Guid id = Guid.NewGuid();
        _ = await new CardioTemplateMutationHandler(context, new CurrentUser(userId), TimeProvider.System).SaveAsync(
            SaveCardioTemplateMutation.Create(
                MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1),
                id,
                0,
                CardioTemplateDraft.Create(name, [new CardioTemplatePhase("Belastung", 240, CardioTemplateTarget.ForZone(4))])),
            TestContext.CancellationToken);
        return id;
    }

    private async Task<IReadOnlyList<CardioTemplateSnapshot>> OwnCardioTemplatesAsync(Guid userId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        return await new CardioTemplateQueries(context).ListAsync(TestContext.CancellationToken);
    }

    /// <summary>A push of the phone, as the sync endpoint processes it.</summary>
    private async Task PushCardioTemplateAsync(
        Guid userId, Guid phone, long sequence, Guid templateId, long baseVersion, string name, IReadOnlyList<CardioTemplatePhase> phases)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        var user = new CurrentUser(userId);
        var processor = new SyncMutationProcessor(context, user, new SyncMutationExecutor(context, user, TimeProvider.System), TimeProvider.System);
        _ = await processor.ProcessAsync(new ProcessSyncMutationCommand(
            Guid.NewGuid(),
            new CanonicalMutationContent(
                SyncProtocol.CurrentVersion,
                phone,
                sequence,
                "saveCardioTemplate",
                [new CanonicalResourceVersion("CardioTemplate", templateId, baseVersion)],
                null,
                JsonSerializer.SerializeToElement(new { templateId, baseVersion, name, phases }, SyncJson))), TestContext.CancellationToken);
    }
}
