using System.Text.Json;
using Gainer.Contracts.Sync;
using Gainer.Core.Mutations;
using Gainer.Core.Security;
using Gainer.Core.Sync;
using Gainer.Core.Training;
using Gainer.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace Gainer.IntegrationTests;

/// <summary>The rest timer presets as a sync resource: one row per account, only named presets change.</summary>
[TestClass]
public sealed class TrainingRestSettingsSyncTests
{
    private const string ResourceType = "TrainingRestSettings";
    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);
    private static readonly string[] SnapshotFields =
        ["trainingRestSettingsId", "warmupRestSeconds", "normalRestSeconds", "createdAtUtc", "updatedAtUtc", "version"];
    private static readonly DateTimeOffset ServerNow = new(2026, 12, 5, 9, 0, 0, TimeSpan.Zero);

    public TestContext TestContext { get; set; } = null!;

    [TestMethod]
    public async Task FirstChangeCreatesTheDefaultsWithTheNamedPresetAndAnotherDeviceContinues()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid phone = Guid.NewGuid();
        Guid tablet = Guid.NewGuid();
        await RegisterAsync(connectionString, user, phone);
        await RegisterAsync(connectionString, user, tablet, activate: false);
        Guid id = TrainingRestSettingsIdentity.For(user);
        await AssertNoSettingsAsync(connectionString, user);

        TrainingRestSettingsSnapshot created = await Apply(connectionString, user, phone, 1, Save(id, 0, new { warmupRestSeconds = 90 }));
        Assert.AreEqual(90, created.WarmupRestSeconds);
        Assert.AreEqual(180, created.NormalRestSeconds);
        Assert.AreEqual(1, created.Version);
        Assert.AreEqual(id, created.TrainingRestSettingsId);

        // The second device pulls the snapshot with exactly the agreed field names.
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            SyncChangeFeedPage feed = await new SyncChangeFeed(context).GetAsync(0, 50, SyncProtocol.CurrentVersion, TestContext.CancellationToken);
            SyncFeedChange change = feed.Batches.SelectMany(batch => batch.Changes).Single();
            Assert.AreEqual(ResourceType, change.ResourceType);
            Assert.AreEqual(id, change.ResourceId);
            JsonElement snapshot = change.Snapshot ?? throw new AssertFailedException("Snapshot missing.");
            CollectionAssert.IsSubsetOf(SnapshotFields, snapshot.EnumerateObject().Select(property => property.Name).ToArray());
            Assert.AreEqual(id, snapshot.GetProperty("trainingRestSettingsId").GetGuid());
            Assert.AreEqual(90, snapshot.GetProperty("warmupRestSeconds").GetInt32());
            Assert.AreEqual(180, snapshot.GetProperty("normalRestSeconds").GetInt32());
            Assert.AreEqual(1, snapshot.GetProperty("version").GetInt64());

            // Reading never writes.
            TrainingRestSettingsSnapshot? read = await new TrainingRestSettingsQueries(context).GetAsync(TestContext.CancellationToken);
            Assert.AreEqual(1, read!.Version);
            Assert.AreEqual(1, await context.ChangeBatches.CountAsync(TestContext.CancellationToken));
        }

        await ActivateAsync(connectionString, user, tablet);
        TrainingRestSettingsSnapshot fromTablet = await Apply(connectionString, user, tablet, 1, Save(id, 1, new { normalRestSeconds = 240 }));
        Assert.AreEqual(90, fromTablet.WarmupRestSeconds);
        Assert.AreEqual(240, fromTablet.NormalRestSeconds);
        Assert.AreEqual(2, fromTablet.Version);

        // The phone still holds version 1: a stale base is a conflict, not an overwrite.
        await ActivateAsync(connectionString, user, phone);
        await ExpectConflict(connectionString, user, phone, 2, Save(id, 1, new { normalRestSeconds = 200 }), "stale_base_version");
        await ExpectConflict(connectionString, user, phone, 2, Save(id, 7, new { normalRestSeconds = 200 }), "stale_base_version");
    }

    [TestMethod]
    public async Task AChangeToTheStoredValueGetsANewVersionAndAReplayDoesNot()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid phone = Guid.NewGuid();
        await RegisterAsync(connectionString, user, phone);
        Guid id = TrainingRestSettingsIdentity.For(user);
        _ = await Apply(connectionString, user, phone, 1, Save(id, 0, new { normalRestSeconds = 180 }));
        _ = await Apply(connectionString, user, phone, 2, Save(id, 1, new { warmupRestSeconds = 100 }));

        // Normal 180 is already stored in version 2; the waiting change is acknowledged with version 3 and a batch.
        ProcessSyncMutationCommand same = For(Save(id, 2, new { normalRestSeconds = 180 }), phone, 3);
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        ProcessedSyncMutationResult first = await Processor(context, user).ProcessAsync(same, TestContext.CancellationToken);
        Assert.IsFalse(first.Replayed);
        var acknowledged = (TrainingRestSettingsSnapshot)first.Changes.Single().Snapshot!;
        Assert.AreEqual(3, acknowledged.Version);
        Assert.AreEqual(180, acknowledged.NormalRestSeconds);
        Assert.AreEqual(100, acknowledged.WarmupRestSeconds);
        Assert.AreEqual(3, await context.ChangeBatches.CountAsync(TestContext.CancellationToken));

        // The same mutation id again: the stored result, no new version and no new batch.
        ProcessedSyncMutationResult replayed = await Processor(context, user).ProcessAsync(same, TestContext.CancellationToken);
        Assert.IsTrue(replayed.Replayed);
        context.ChangeTracker.Clear();
        TrainingRestSettings stored = await context.TrainingRestSettings.SingleAsync(TestContext.CancellationToken);
        Assert.AreEqual(3, stored.Version);
        Assert.AreEqual(3, await context.ChangeBatches.CountAsync(TestContext.CancellationToken));
    }

    [TestMethod]
    public async Task TrainingPresetsDefaultOnAndOnlyNamedValuesChange()
    {
        (string connectionString, Guid user, Guid other) = await CreateDatabaseAsync();
        Guid phone = Guid.NewGuid();
        Guid otherPhone = Guid.NewGuid();
        await RegisterAsync(connectionString, user, phone);
        await RegisterAsync(connectionString, other, otherPhone);
        Guid id = TrainingRestSettingsIdentity.For(user);

        // Created by a preset alone, as an older app does: both switches are on.
        TrainingRestSettingsSnapshot created = await Apply(connectionString, user, phone, 1, Save(id, 0, new { warmupRestSeconds = 90 }));
        Assert.IsTrue(created.SuggestionsAsPreviousValues);
        Assert.IsTrue(created.ShowSuggestionHint);

        TrainingRestSettingsSnapshot switched = await Apply(connectionString, user, phone, 2,
            Save(id, 1, new { suggestionsAsPreviousValues = false }));
        Assert.IsFalse(switched.SuggestionsAsPreviousValues);
        Assert.IsTrue(switched.ShowSuggestionHint);
        Assert.AreEqual(90, switched.WarmupRestSeconds);

        // Writing only the rest presets (an app with protocol 12 to 15) leaves the switches as they are.
        TrainingRestSettingsSnapshot restOnly = await Apply(connectionString, user, phone, 3, Save(id, 2, new { normalRestSeconds = 240 }));
        Assert.AreEqual(240, restOnly.NormalRestSeconds);
        Assert.IsFalse(restOnly.SuggestionsAsPreviousValues);

        // A first save with a switch off stores false, not the column default; the other account is untouched.
        Guid otherId = TrainingRestSettingsIdentity.For(other);
        _ = await Apply(connectionString, other, otherPhone, 1, Save(otherId, 0, new { showSuggestionHint = false }));
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        TrainingRestSettings stored = await context.TrainingRestSettings.SingleAsync(TestContext.CancellationToken);
        Assert.IsFalse(stored.SuggestionsAsPreviousValues);
        Assert.IsTrue(stored.ShowSuggestionHint);
        SyncChangeFeedPage feed = await new SyncChangeFeed(context).GetAsync(0, 50, SyncProtocol.CurrentVersion, TestContext.CancellationToken);
        JsonElement snapshot = feed.Batches.SelectMany(batch => batch.Changes).Last().Snapshot!.Value;
        Assert.IsFalse(snapshot.GetProperty("suggestionsAsPreviousValues").GetBoolean());
        Assert.IsTrue(snapshot.GetProperty("showSuggestionHint").GetBoolean());
        await using AppDbContext otherContext = PostgreSqlTestFixture.CreateContext(connectionString, other);
        TrainingRestSettings otherStored = await otherContext.TrainingRestSettings.SingleAsync(TestContext.CancellationToken);
        Assert.IsFalse(otherStored.ShowSuggestionHint);
        Assert.IsTrue(otherStored.SuggestionsAsPreviousValues);
    }

    [TestMethod]
    public async Task BoundaryValuesAreAccepted()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid phone = Guid.NewGuid();
        await RegisterAsync(connectionString, user, phone);
        Guid id = TrainingRestSettingsIdentity.For(user);

        TrainingRestSettingsSnapshot saved = await Apply(connectionString, user, phone, 1,
            Save(id, 0, new { warmupRestSeconds = 5, normalRestSeconds = 1800 }));

        Assert.AreEqual(5, saved.WarmupRestSeconds);
        Assert.AreEqual(1800, saved.NormalRestSeconds);
    }

    private static IEnumerable<object[]> InvalidPayloads(Guid id) =>
    [
        [new { trainingRestSettingsId = id, baseVersion = 0, warmupRestSeconds = 4 }],
        [new { trainingRestSettingsId = id, baseVersion = 0, normalRestSeconds = 1801 }],
        [new { trainingRestSettingsId = id, baseVersion = 0, warmupRestSeconds = (int?)null }],
        [new { trainingRestSettingsId = id, baseVersion = 0, normalRestSeconds = "90" }],
        [new { trainingRestSettingsId = id, baseVersion = 0, normalRestSeconds = 90.5m }],
        [new { trainingRestSettingsId = id, baseVersion = 0, warmupRestSeconds = 90, dropRestSeconds = 60 }],
        [new { trainingRestSettingsId = id, baseVersion = 0, suggestionsAsPreviousValues = "false" }],
        [new { trainingRestSettingsId = id, baseVersion = 0, showSuggestionHint = (bool?)null }],
        [new { trainingRestSettingsId = id, baseVersion = 0 }],
        [new { trainingRestSettingsId = id, warmupRestSeconds = 90 }],
        [new { baseVersion = 0, warmupRestSeconds = 90 }],
    ];

    [TestMethod]
    public async Task InvalidPayloadsAreRejectedWithoutStoringAnything()
    {
        (string connectionString, Guid user, Guid other) = await CreateDatabaseAsync();
        Guid phone = Guid.NewGuid();
        await RegisterAsync(connectionString, user, phone);
        Guid id = TrainingRestSettingsIdentity.For(user);

        foreach (object[] payload in InvalidPayloads(id))
        {
            await ExpectInvalid(connectionString, user, phone, 1, Command(id, 0, payload[0]));
        }

        // Another account's id or a random id cannot be created.
        await ExpectInvalid(connectionString, user, phone, 1, Save(TrainingRestSettingsIdentity.For(other), 0, new { warmupRestSeconds = 90 }));
        await ExpectInvalid(connectionString, user, phone, 1, Save(Guid.NewGuid(), 0, new { warmupRestSeconds = 90 }));
        await AssertNoSettingsAsync(connectionString, user);

        // A missing row with a base version is gone, not created.
        await ExpectConflict(connectionString, user, phone, 1, Save(id, 3, new { warmupRestSeconds = 90 }), "resource_not_found");
        await AssertNoSettingsAsync(connectionString, user);
    }

    [TestMethod]
    public async Task AccountsAreIsolatedAndExportAndDeletionIncludeTheSettings()
    {
        (string connectionString, Guid user, Guid other) = await CreateDatabaseAsync();
        Guid phone = Guid.NewGuid();
        Guid otherPhone = Guid.NewGuid();
        await RegisterAsync(connectionString, user, phone);
        await RegisterAsync(connectionString, other, otherPhone);
        Guid id = TrainingRestSettingsIdentity.For(user);
        _ = await Apply(connectionString, user, phone, 1, Save(id, 0, new { warmupRestSeconds = 90 }));
        _ = await Apply(connectionString, other, otherPhone, 1,
            Save(TrainingRestSettingsIdentity.For(other), 0, new { warmupRestSeconds = 60, normalRestSeconds = 150 }));

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            TrainingRestSettingsSnapshot? own = await new TrainingRestSettingsQueries(context).GetAsync(TestContext.CancellationToken);
            Assert.AreEqual(90, own!.WarmupRestSeconds);
            Assert.AreEqual(180, own.NormalRestSeconds);
            AccountDataExport export = await new AccountDataExportQuery(context).ExportAsync(TestContext.CancellationToken);
            AccountExportResource settings = export.Resources.Single(item => item.ResourceType == ResourceType);
            Assert.AreEqual(id, settings.ResourceId);
            Assert.AreEqual(90, settings.Snapshot.GetProperty("warmupRestSeconds").GetInt32());
            Assert.AreEqual(180, settings.Snapshot.GetProperty("normalRestSeconds").GetInt32());
        }

        // The other account cannot change these settings, not even with their id.
        await ExpectConflict(connectionString, other, otherPhone, 2, Save(id, 1, new { warmupRestSeconds = 30 }), "resource_not_found");

        await using (AppDbContext admin = PostgreSqlTestFixture.CreateContext(connectionString))
        {
            admin.Users.Remove(await admin.Users.SingleAsync(item => item.Id == user, TestContext.CancellationToken));
            await admin.SaveChangesAsync(TestContext.CancellationToken);
            Assert.AreEqual(0, await admin.TrainingRestSettings.IgnoreQueryFilters()
                .CountAsync(item => item.UserId == user, TestContext.CancellationToken));
            TrainingRestSettings remaining = await admin.TrainingRestSettings.IgnoreQueryFilters().SingleAsync(TestContext.CancellationToken);
            Assert.AreEqual(other, remaining.UserId);
            Assert.AreEqual(60, remaining.WarmupRestSeconds);
            Assert.AreEqual(150, remaining.NormalRestSeconds);
        }
    }

    [TestMethod]
    public async Task ProtocolElevenAppsMustUpdateOnceTheSettingsAreInTheFeed()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid phone = Guid.NewGuid();
        await RegisterAsync(connectionString, user, phone);

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            // Without settings in the feed a protocol-11 app still pulls.
            SyncChangeFeedPage before = await new SyncChangeFeed(context).GetAsync(
                0, 50, SyncProtocol.SequenceScheduleVersion, TestContext.CancellationToken);
            Assert.IsFalse(before.UpgradeRequired);
        }

        _ = await Apply(connectionString, user, phone, 1, Save(TrainingRestSettingsIdentity.For(user), 0, new { warmupRestSeconds = 90 }));

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            SyncChangeFeedPage old = await new SyncChangeFeed(context).GetAsync(
                0, 50, SyncProtocol.SequenceScheduleVersion, TestContext.CancellationToken);
            Assert.IsTrue(old.UpgradeRequired);
            Assert.IsEmpty(old.Batches);
            SyncChangeFeedPage current = await new SyncChangeFeed(context).GetAsync(
                0, 50, SyncProtocol.TrainingRestSettingsVersion, TestContext.CancellationToken);
            Assert.IsFalse(current.UpgradeRequired);
            Assert.HasCount(1, current.Batches);
        }
    }

    [TestMethod]
    public async Task ARowCreatedInParallelMakesTheFirstSaveAConflict()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid phone = Guid.NewGuid();
        await RegisterAsync(connectionString, user, phone);
        // A row the lookup by the fixed id cannot see, as when a parallel write inserts between read and save: the
        // "one row per user" index rejects the second row, and the push is a conflict the app retries on a new base.
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            context.TrainingRestSettings.Add(new TrainingRestSettings
            {
                Id = Guid.NewGuid(),
                WarmupRestSeconds = 60,
                NormalRestSeconds = 60,
                CreatedAtUtc = ServerNow.UtcDateTime,
                UpdatedAtUtc = ServerNow.UtcDateTime,
                Version = 1,
            });
            await context.SaveChangesAsync(TestContext.CancellationToken);
        }

        await ExpectConflict(connectionString, user, phone, 1,
            Save(TrainingRestSettingsIdentity.For(user), 0, new { warmupRestSeconds = 90 }), "stale_base_version");
        await using AppDbContext check = PostgreSqlTestFixture.CreateContext(connectionString, user);
        Assert.AreEqual(60, (await check.TrainingRestSettings.SingleAsync(TestContext.CancellationToken)).WarmupRestSeconds);
    }

    [TestMethod]
    public async Task HandlerRequiresAnAuthenticatedUser()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        var handler = new TrainingRestSettingsMutationHandler(context, new AnonymousContext(), new FixedTimeProvider(ServerNow));
        _ = await Assert.ThrowsAsync<UnauthorizedAccessException>(() =>
            handler.SaveAsync(Mutation(TrainingRestSettingsIdentity.For(user), 0, 90, null), TestContext.CancellationToken));
    }

    private static SaveTrainingRestSettingsMutation Mutation(Guid id, long baseVersion, int? warmup, int? normal) =>
        SaveTrainingRestSettingsMutation.Create(
            MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1),
            new TrainingRestSettingsChange(id, baseVersion, warmup, normal));

    private static ProcessSyncMutationCommand Save(Guid id, long baseVersion, object values)
    {
        Dictionary<string, object?> payload = JsonSerializer.SerializeToElement(values, JsonOptions)
            .EnumerateObject()
            .ToDictionary(property => property.Name, property => (object?)property.Value.Clone(), StringComparer.Ordinal);
        payload["trainingRestSettingsId"] = id;
        payload["baseVersion"] = baseVersion;
        return Command(id, baseVersion, payload);
    }

    private static ProcessSyncMutationCommand Command(Guid id, long baseVersion, object payload) => new(
        Guid.NewGuid(),
        new CanonicalMutationContent(
            SyncProtocol.CurrentVersion,
            Guid.Empty,
            0,
            "saveTrainingRestSettings",
            [new CanonicalResourceVersion(ResourceType, id, baseVersion)],
            null,
            JsonSerializer.SerializeToElement(payload, JsonOptions)));

    private static ProcessSyncMutationCommand For(ProcessSyncMutationCommand command, Guid client, long sequence) =>
        command with { Content = command.Content with { ClientId = client, ClientSequence = sequence } };

    private static async Task<TrainingRestSettingsSnapshot> Apply(
        string connectionString, Guid user, Guid client, long sequence, ProcessSyncMutationCommand command)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        ProcessedSyncMutationResult result = await Processor(context, user).ProcessAsync(For(command, client, sequence));
        ExecutedSyncChange change = result.Changes.Single();
        Assert.IsFalse(change.IsTombstone);
        return (TrainingRestSettingsSnapshot)(change.Snapshot ?? throw new AssertFailedException("Snapshot missing."));
    }

    private static async Task ExpectConflict(
        string connectionString, Guid user, Guid client, long sequence, ProcessSyncMutationCommand command, string code)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        SyncMutationConflictException conflict = await Assert.ThrowsAsync<SyncMutationConflictException>(() =>
            Processor(context, user).ProcessAsync(For(command, client, sequence)));
        Assert.AreEqual(code, conflict.Code);
    }

    private static async Task ExpectInvalid(
        string connectionString, Guid user, Guid client, long sequence, ProcessSyncMutationCommand command)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        SyncMutationValidationException invalid = await Assert.ThrowsAsync<SyncMutationValidationException>(() =>
            Processor(context, user).ProcessAsync(For(command, client, sequence)));
        Assert.AreEqual("invalid_payload", invalid.Code, command.Content.Payload.GetRawText());
    }

    private async Task AssertNoSettingsAsync(string connectionString, Guid user)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        Assert.AreEqual(0, await context.TrainingRestSettings.CountAsync(TestContext.CancellationToken));
        Assert.AreEqual(0, await context.ChangeBatches.CountAsync(TestContext.CancellationToken));
    }

    private static SyncMutationProcessor Processor(AppDbContext context, Guid userId)
    {
        var user = new UserContext(userId);
        var time = new FixedTimeProvider(ServerNow);
        return new SyncMutationProcessor(context, user, new SyncMutationExecutor(context, user, time), time);
    }

    private static async Task RegisterAsync(string connectionString, Guid userId, Guid clientId, bool activate = true)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        context.SyncClients.Add(new SyncClient
        {
            Id = clientId,
            DisplayName = "Rest settings test",
            ProtocolVersion = SyncProtocol.CurrentVersion,
            RegisteredAtUtc = DateTime.UtcNow,
            LastSeenAtUtc = DateTime.UtcNow,
        });
        if (activate)
        {
            context.UserSyncStates.Add(new UserSyncState
            {
                CurrentRevision = 0,
                ActiveClientId = clientId,
                UpdatedAtUtc = DateTime.UtcNow,
                Version = 1,
            });
        }
        await context.SaveChangesAsync();
    }

    /// <summary>Hands the writing role to another registered device of the same account.</summary>
    private static async Task ActivateAsync(string connectionString, Guid userId, Guid clientId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        UserSyncState state = await context.UserSyncStates.SingleAsync();
        state.ActiveClientId = clientId;
        await context.SaveChangesAsync();
    }

    private static async Task<(string ConnectionString, Guid FirstUser, Guid SecondUser)> CreateDatabaseAsync()
    {
        string connectionString = await PostgreSqlTestFixture.CreateMigratedDatabaseAsync();
        Guid first = Guid.NewGuid();
        Guid second = Guid.NewGuid();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString);
        context.Users.AddRange(User(first), User(second));
        await context.SaveChangesAsync();
        return (connectionString, first, second);
    }

    private static AppUser User(Guid id) => new()
    {
        Id = id,
        UserName = $"{id:N}@example.test",
        NormalizedUserName = $"{id:N}@EXAMPLE.TEST",
        Email = $"{id:N}@example.test",
        NormalizedEmail = $"{id:N}@EXAMPLE.TEST",
        IsActive = true,
        SecurityStamp = Guid.NewGuid().ToString("N"),
        ConcurrencyStamp = Guid.NewGuid().ToString("N"),
    };

    private sealed record UserContext(Guid Value) : IUserContext
    {
        Guid? IUserContext.UserId => Value;
    }

    private sealed class AnonymousContext : IUserContext
    {
        public Guid? UserId => null;
    }

    private sealed class FixedTimeProvider(DateTimeOffset utcNow) : TimeProvider
    {
        public override DateTimeOffset GetUtcNow() => utcNow;
    }
}
