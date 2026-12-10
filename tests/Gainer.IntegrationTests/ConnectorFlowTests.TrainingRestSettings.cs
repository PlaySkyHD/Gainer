using System.Text.Json;
using Gainer.Contracts.Sync;
using Gainer.Core.Mutations;
using Gainer.Core.Sync;
using Gainer.Core.Training;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using Microsoft.EntityFrameworkCore;
using ModelContextProtocol.Client;
using ModelContextProtocol.Protocol;

namespace Gainer.IntegrationTests;

/// <summary>
/// get_training_rest_settings and set_training_rest_settings: own presets only, every change confirmed, written through
/// the same handler and change feed as the app.
/// </summary>
public sealed partial class ConnectorFlowTests
{
    [TestMethod]
    public async Task AssistantReadsAndChangesTheRestPresetsOnlyForItsOwner()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        await SeedRestSettingsAsync(other, 60, 150);
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        Guid phone = await RegisterWriterAsync(appClient, SyncProtocol.SequenceScheduleVersion);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: true);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        // Nothing saved: the defaults, and reading stores nothing.
        using (JsonDocument defaults = await JsonAsync(mcp, "get_training_rest_settings", []))
        {
            AssertRestSettings(defaults.RootElement, 120, 180, saved: false, version: 0);
        }

        Assert.AreEqual(0, await CountAsync<TrainingRestSettings>(owner));
        Assert.AreEqual(0, await ChangeBatchesAsync(owner));

        // Validation fails before any question; at least one preset is needed.
        CallToolResult tooShort = await CallAsync(mcp, "set_training_rest_settings", new() { ["warmupRestSeconds"] = 4 });
        Assert.IsTrue(tooShort.IsError);
        Assert.Contains("warmupRestSeconds", Text(tooShort));
        Assert.DoesNotContain("confirmationToken", Text(tooShort));
        CallToolResult tooLong = await CallAsync(mcp, "set_training_rest_settings", new() { ["normalRestSeconds"] = 1801 });
        Assert.IsTrue(tooLong.IsError);
        Assert.Contains("normalRestSeconds", Text(tooLong));
        CallToolResult nothing = await CallAsync(mcp, "set_training_rest_settings", []);
        Assert.IsTrue(nothing.IsError);

        // The defaults again change nothing and need no question.
        using (JsonDocument unchangedDefaults = await JsonAsync(mcp, "set_training_rest_settings", new() { ["normalRestSeconds"] = 180 }))
        {
            Assert.AreEqual("Unchanged", unchangedDefaults.RootElement.GetProperty("status").GetString());
        }

        // A protocol-11 writer does not know the presets: confirmed, the write still waits for the app update.
        Dictionary<string, object?> normal240 = new() { ["normalRestSeconds"] = 240 };
        string oldAppToken = await ConfirmationTokenAsync(mcp, "set_training_rest_settings", normal240);
        CallToolResult oldApp = await CallAsync(mcp, "set_training_rest_settings",
            new Dictionary<string, object?>(normal240) { ["confirmationToken"] = oldAppToken });
        Assert.IsTrue(oldApp.IsError);
        Assert.Contains("update the app", Text(oldApp));
        Assert.AreEqual(0, await ChangeBatchesAsync(owner));
        await RegisterWriterAsync(appClient, SyncProtocol.CurrentVersion, phone);

        // The phone changed only warm-up to 90 offline and synchronizes.
        await PushRestSettingsAsync(owner, phone, 1, 0, new { warmupRestSeconds = 90 });
        using (JsonDocument pushed = await JsonAsync(mcp, "get_training_rest_settings", []))
        {
            AssertRestSettings(pushed.RootElement, 90, 180, saved: true, version: 1);
        }

        // Normal 240 needs the user's confirmation; a wrong token changes nothing.
        string question = await ConfirmationQuestionAsync(mcp, "set_training_rest_settings", normal240);
        Assert.Contains("Normal 3:00 → 4:00", question);
        using (JsonDocument wrongToken = await JsonAsync(mcp, "set_training_rest_settings",
                   new Dictionary<string, object?>(normal240) { ["confirmationToken"] = "not-a-token" }))
        {
            Assert.AreEqual("ConfirmationRequired", wrongToken.RootElement.GetProperty("status").GetString());
        }

        Assert.AreEqual(0, await ServerBatchesAsync(owner));
        await ConfirmAndWriteAsync(mcp, "set_training_rest_settings", normal240);
        using (JsonDocument changed = await JsonAsync(mcp, "get_training_rest_settings", []))
        {
            AssertRestSettings(changed.RootElement, 90, 240, saved: true, version: 2);
        }

        // One batch without an origin mutation, which the phone pulls as a foreign change.
        Assert.AreEqual(1, await ServerBatchesAsync(owner));
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            SyncChangeFeedPage feed = await new SyncChangeFeed(context).GetAsync(1, 50, SyncProtocol.CurrentVersion, TestContext.CancellationToken);
            SyncFeedChange change = feed.Batches.Single().Changes.Single();
            Assert.AreEqual("TrainingRestSettings", change.ResourceType);
            Assert.AreEqual(TrainingRestSettingsIdentity.For(owner), change.ResourceId);
            Assert.AreEqual(240, change.Snapshot!.Value.GetProperty("normalRestSeconds").GetInt32());
            Assert.AreEqual(90, change.Snapshot!.Value.GetProperty("warmupRestSeconds").GetInt32());
        }

        // The same values again: unchanged, no write.
        using (JsonDocument same = await JsonAsync(mcp, "set_training_rest_settings",
                   new() { ["warmupRestSeconds"] = 90, ["normalRestSeconds"] = 240 }))
        {
            Assert.AreEqual("Unchanged", same.RootElement.GetProperty("status").GetString());
        }

        Assert.AreEqual(1, await ServerBatchesAsync(owner));

        // A token for normal 300, then the phone changes warm-up: the token no longer fits and nothing changes.
        Dictionary<string, object?> normal300 = new() { ["normalRestSeconds"] = 300 };
        string staleToken = await ConfirmationTokenAsync(mcp, "set_training_rest_settings", normal300);
        await PushRestSettingsAsync(owner, phone, 2, 2, new { warmupRestSeconds = 75 });
        using (JsonDocument stale = await JsonAsync(mcp, "set_training_rest_settings",
                   new Dictionary<string, object?>(normal300) { ["confirmationToken"] = staleToken }))
        {
            Assert.AreEqual("ConfirmationRequired", stale.RootElement.GetProperty("status").GetString());
            Assert.Contains("passt nicht mehr", stale.RootElement.GetProperty("summary").GetString()!);
        }

        await using (AppDbContext ownerContext = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            TrainingRestSettings stored = await ownerContext.TrainingRestSettings.SingleAsync(TestContext.CancellationToken);
            Assert.AreEqual(TrainingRestSettingsIdentity.For(owner), stored.Id);
            Assert.AreEqual(75, stored.WarmupRestSeconds);
            Assert.AreEqual(240, stored.NormalRestSeconds);
            Assert.AreEqual(3, stored.Version);
        }

        await using AppDbContext otherContext = PostgreSqlTestFixture.CreateContext(connectionString, other);
        TrainingRestSettings foreign = await otherContext.TrainingRestSettings.SingleAsync(TestContext.CancellationToken);
        Assert.AreEqual(60, foreign.WarmupRestSeconds);
        Assert.AreEqual(150, foreign.NormalRestSeconds);
        Assert.AreEqual(1L, foreign.Version);
    }

    [TestMethod]
    public async Task AssistantReadsAndChangesTheTrainingPresetsOnlyForItsOwner()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        await SeedRestSettingsAsync(owner, 90, 180);
        await SeedRestSettingsAsync(other, 60, 150);
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        Guid phone = await RegisterWriterAsync(appClient, SyncProtocol.CurrentVersion);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: true);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        // Switching suggestions off needs the confirmation and keeps the presets and the hint switch.
        Dictionary<string, object?> off = new() { ["suggestionsAsPreviousValues"] = false };
        string question = await ConfirmationQuestionAsync(mcp, "set_training_rest_settings", off);
        Assert.Contains("Vorschläge als Vorwerte an → aus", question);
        await ConfirmAndWriteAsync(mcp, "set_training_rest_settings", off);
        using (JsonDocument changed = await JsonAsync(mcp, "get_training_rest_settings", []))
        {
            AssertRestSettings(changed.RootElement, 90, 180, saved: true, version: 2, suggestions: false, hint: true);
        }

        // The phone, like an app before the switches, changes only a rest preset: the switch stays off.
        await PushRestSettingsAsync(owner, phone, 1, 2, new { normalRestSeconds = 240 });
        using (JsonDocument afterPhone = await JsonAsync(mcp, "get_training_rest_settings", []))
        {
            AssertRestSettings(afterPhone.RootElement, 90, 240, saved: true, version: 3, suggestions: false, hint: true);
        }

        // The same value again is unchanged.
        using (JsonDocument same = await JsonAsync(mcp, "set_training_rest_settings", off))
        {
            Assert.AreEqual("Unchanged", same.RootElement.GetProperty("status").GetString());
        }

        await using AppDbContext otherContext = PostgreSqlTestFixture.CreateContext(connectionString, other);
        TrainingRestSettings foreign = await otherContext.TrainingRestSettings.SingleAsync(TestContext.CancellationToken);
        Assert.IsTrue(foreign.SuggestionsAsPreviousValues);
        Assert.IsTrue(foreign.ShowSuggestionHint);
        Assert.AreEqual(1L, foreign.Version);
    }

    [TestMethod]
    public async Task ReadOnlyConnectionReadsTheRestPresetsButCannotChangeThem()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        await SeedRestSettingsAsync(owner, 90, 200);
        await SeedRestSettingsAsync(other, 60, 150);
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        await RegisterWriterAsync(appClient, SyncProtocol.CurrentVersion);
        (_, OAuthTokens tokens) = await ConnectAsync(app, authenticator);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        IList<McpClientTool> tools = await mcp.ListToolsAsync(cancellationToken: TestContext.CancellationToken);
        Assert.Contains("get_training_rest_settings", tools.Select(tool => tool.Name));
        Assert.DoesNotContain("set_training_rest_settings", tools.Select(tool => tool.Name));
        using (JsonDocument own = await JsonAsync(mcp, "get_training_rest_settings", []))
        {
            AssertRestSettings(own.RootElement, 90, 200, saved: true, version: 1);
        }

        CallToolResult refused = await CallAsync(mcp, "set_training_rest_settings", new() { ["normalRestSeconds"] = 240 });
        Assert.IsTrue(refused.IsError);
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner);
        Assert.AreEqual(200, (await context.TrainingRestSettings.SingleAsync(TestContext.CancellationToken)).NormalRestSeconds);
    }

    private static void AssertRestSettings(
        JsonElement result, int warmup, int normal, bool saved, long version, bool suggestions = true, bool hint = true)
    {
        Assert.AreEqual(suggestions, result.GetProperty("suggestionsAsPreviousValues").GetBoolean());
        Assert.AreEqual(hint, result.GetProperty("showSuggestionHint").GetBoolean());
        Assert.AreEqual(warmup, result.GetProperty("warmupRestSeconds").GetInt32());
        Assert.AreEqual(normal, result.GetProperty("normalRestSeconds").GetInt32());
        Assert.AreEqual(saved, result.GetProperty("saved").GetBoolean());
        Assert.AreEqual(version, result.GetProperty("version").GetInt64());
    }

    private async Task SeedRestSettingsAsync(Guid userId, int warmup, int normal)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        await new TrainingRestSettingsMutationHandler(context, new CurrentUser(userId), TimeProvider.System).SaveAsync(
            SaveTrainingRestSettingsMutation.Create(
                MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1),
                new TrainingRestSettingsChange(TrainingRestSettingsIdentity.For(userId), 0, warmup, normal)),
            TestContext.CancellationToken);
    }

    /// <summary>A push of the phone, as the sync endpoint processes it.</summary>
    private async Task PushRestSettingsAsync(Guid userId, Guid phone, long sequence, long baseVersion, object values)
    {
        Guid id = TrainingRestSettingsIdentity.For(userId);
        Dictionary<string, object?> payload = JsonSerializer.SerializeToElement(values, SyncJson)
            .EnumerateObject()
            .ToDictionary(property => property.Name, property => (object?)property.Value.Clone(), StringComparer.Ordinal);
        payload["trainingRestSettingsId"] = id;
        payload["baseVersion"] = baseVersion;
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        var user = new CurrentUser(userId);
        var processor = new SyncMutationProcessor(context, user, new SyncMutationExecutor(context, user, TimeProvider.System), TimeProvider.System);
        _ = await processor.ProcessAsync(new ProcessSyncMutationCommand(
            Guid.NewGuid(),
            new CanonicalMutationContent(
                SyncProtocol.CurrentVersion,
                phone,
                sequence,
                "saveTrainingRestSettings",
                [new CanonicalResourceVersion("TrainingRestSettings", id, baseVersion)],
                null,
                JsonSerializer.SerializeToElement(payload, SyncJson))), TestContext.CancellationToken);
    }

    private async Task<int> ChangeBatchesAsync(Guid userId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        return await context.ChangeBatches.CountAsync(TestContext.CancellationToken);
    }
}
