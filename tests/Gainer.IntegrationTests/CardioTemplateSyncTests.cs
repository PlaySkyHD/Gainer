using System.Text.Json;
using Gainer.Contracts.Sync;
using Gainer.Core.Mutations;
using Gainer.Core.Security;
using Gainer.Core.Sync;
using Gainer.Core.Training;
using Gainer.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace Gainer.IntegrationTests;

/// <summary>Cardio interval templates as a sync resource from protocol 19 (#837).</summary>
[TestClass]
public sealed class CardioTemplateSyncTests
{
    private const string ResourceType = "CardioTemplate";
    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);
    private static readonly string[] SnapshotFields = ["templateId", "name", "phases", "createdAtUtc", "updatedAtUtc", "version"];
    private static readonly string[] ExpectedOrder = ["B-Programm", "A-Programm", "a-Programm"];
    private static readonly DateTimeOffset ServerNow = new(2026, 12, 10, 9, 0, 0, TimeSpan.Zero);

    public TestContext TestContext { get; set; } = null!;

    [TestMethod]
    public async Task CreateChangeAndDeleteTravelThroughTheFeedInTheAppForm()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid phone = Guid.NewGuid();
        await RegisterAsync(connectionString, user, phone);
        Guid id = Guid.NewGuid();
        var clock = new MutableTimeProvider(ServerNow);

        CardioTemplateSnapshot created = await Apply(connectionString, user, phone, 1, Save(id, 0, "  4×4 Rad ", Norwegian()), clock);
        Assert.AreEqual(1, created.Version);
        Assert.AreEqual("4×4 Rad", created.Name);
        Assert.AreEqual("Aufwärmen", created.Phases[0].Name);
        Assert.AreEqual(ServerNow.UtcDateTime, created.CreatedAtUtc);

        // Another device pulls the snapshot with the app's field names; targets carry only their own values.
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            SyncChangeFeedPage feed = await new SyncChangeFeed(context).GetAsync(
                0, 50, SyncProtocol.CurrentVersion, TestContext.CancellationToken);
            SyncFeedChange change = feed.Batches.SelectMany(batch => batch.Changes).Single();
            Assert.AreEqual(ResourceType, change.ResourceType);
            JsonElement snapshot = change.Snapshot ?? throw new AssertFailedException("Snapshot missing.");
            CollectionAssert.IsSubsetOf(SnapshotFields, snapshot.EnumerateObject().Select(property => property.Name).ToArray());
            JsonElement[] phases = [.. snapshot.GetProperty("phases").EnumerateArray()];
            Assert.HasCount(3, phases);
            Assert.AreEqual("{\"type\":\"zone\",\"zone\":2}", JsonSerializer.Serialize(phases[0].GetProperty("target")));
            Assert.AreEqual("{\"type\":\"bpm\",\"lowBpm\":150,\"highBpm\":170}", JsonSerializer.Serialize(phases[1].GetProperty("target")));
            Assert.AreEqual("{\"type\":\"none\"}", JsonSerializer.Serialize(phases[2].GetProperty("target")));
        }

        clock.Advance(TimeSpan.FromMinutes(5));
        CardioTemplateSnapshot renamed = await Apply(connectionString, user, phone, 2, Save(id, 1, "4×4 Ergometer", Norwegian()), clock);
        Assert.AreEqual(2, renamed.Version);
        Assert.AreEqual(created.CreatedAtUtc, renamed.CreatedAtUtc);
        Assert.AreEqual(ServerNow.UtcDateTime.AddMinutes(5), renamed.UpdatedAtUtc);

        await ExpectConflict(connectionString, user, phone, 3, Save(id, 1, "Alt", Norwegian()), "stale_base_version");
        await ExpectConflict(connectionString, user, phone, 3, Delete(id, 1), "stale_base_version");
        await ExpectConflict(connectionString, user, phone, 3, Save(Guid.NewGuid(), 2, "Neu", Norwegian()), "resource_not_found");

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            ProcessedSyncMutationResult deleted = await Processor(context, user, clock)
                .ProcessAsync(For(Delete(id, 2), phone, 3), TestContext.CancellationToken);
            ExecutedSyncChange tombstone = deleted.Changes.Single();
            Assert.IsTrue(tombstone.IsTombstone);
            Assert.AreEqual(3, tombstone.Version);
        }

        await ExpectConflict(connectionString, user, phone, 4, Delete(id, 3), "resource_not_found");
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            Assert.AreEqual(0, await context.CardioTemplates.CountAsync(TestContext.CancellationToken));
        }
    }

    [TestMethod]
    public async Task ARepeatedMutationIsAppliedOnce()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid phone = Guid.NewGuid();
        await RegisterAsync(connectionString, user, phone);
        ProcessSyncMutationCommand save = For(Save(Guid.NewGuid(), 0, "Zone 2 lang", [Phase("Zone 2", 3_600, CardioTemplateTarget.ForZone(2))]), phone, 1);

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            ProcessedSyncMutationResult first = await Processor(context, user).ProcessAsync(save, TestContext.CancellationToken);
            Assert.IsFalse(first.Replayed);
        }

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            ProcessedSyncMutationResult again = await Processor(context, user).ProcessAsync(save, TestContext.CancellationToken);
            Assert.IsTrue(again.Replayed);
            Assert.AreEqual(1, await context.CardioTemplates.CountAsync(TestContext.CancellationToken));
            Assert.AreEqual(1, await context.ChangeBatches.CountAsync(TestContext.CancellationToken));
        }
    }

    [TestMethod]
    public async Task InvalidContentAndTheFiftyFirstTemplateAreRejectedWithFieldErrors()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid phone = Guid.NewGuid();
        await RegisterAsync(connectionString, user, phone);

        CardioTemplateValidationException invalid = await ExpectValidation(
            connectionString, user, phone, 1, Save(Guid.NewGuid(), 0, "Kurz", [Phase("Sprint", 20, CardioTemplateTarget.None)]));
        Assert.AreEqual("phases[0].durationSeconds", invalid.Errors.Keys.Single());
        CardioTemplateValidationException unknownTarget = await ExpectValidation(
            connectionString, user, phone, 1, Save(Guid.NewGuid(), 0, "Tempo", [Phase("Lauf", 600, new CardioTemplateTarget("pace"))]));
        Assert.AreEqual("phases[0].target", unknownTarget.Errors.Keys.Single());

        Guid first = Guid.NewGuid();
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            for (int index = 0; index < CardioTemplateLimits.MaxTemplates; index++)
            {
                context.CardioTemplates.Add(new CardioTemplate
                {
                    Id = index == 0 ? first : Guid.NewGuid(),
                    Name = $"Vorlage {index + 1}",
                    Phases = Norwegian(),
                    CreatedAtUtc = ServerNow.UtcDateTime,
                    UpdatedAtUtc = ServerNow.UtcDateTime,
                    Version = 1,
                });
            }

            await context.SaveChangesAsync(TestContext.CancellationToken);
        }

        CardioTemplateValidationException limit = await ExpectValidation(
            connectionString, user, phone, 1, Save(Guid.NewGuid(), 0, "Nummer 51", Norwegian()));
        Assert.AreEqual("templates", limit.Errors.Keys.Single());

        // Changing at the limit works; after a deletion a new template fits again.
        CardioTemplateSnapshot changed = await Apply(connectionString, user, phone, 1, Save(first, 1, "Vorlage eins", Norwegian()));
        Assert.AreEqual(2, changed.Version);
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            _ = await Processor(context, user).ProcessAsync(For(Delete(first, 2), phone, 2), TestContext.CancellationToken);
        }

        _ = await Apply(connectionString, user, phone, 3, Save(Guid.NewGuid(), 0, "Nummer 51", Norwegian()));
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            Assert.AreEqual(CardioTemplateLimits.MaxTemplates, await context.CardioTemplates.CountAsync(TestContext.CancellationToken));
        }
    }

    [TestMethod]
    public async Task OwnTemplatesAreListedOldestFirstThenByNameAndIsolatedPerAccount()
    {
        (string connectionString, Guid user, Guid other) = await CreateDatabaseAsync();
        Guid phone = Guid.NewGuid();
        Guid otherPhone = Guid.NewGuid();
        await RegisterAsync(connectionString, user, phone);
        await RegisterAsync(connectionString, other, otherPhone);
        var clock = new MutableTimeProvider(ServerNow);
        Guid b = Guid.NewGuid();
        _ = await Apply(connectionString, user, phone, 1, Save(b, 0, "B-Programm", Norwegian()), clock);
        clock.Advance(TimeSpan.FromMinutes(1));
        _ = await Apply(connectionString, user, phone, 2, Save(Guid.NewGuid(), 0, "a-Programm", Norwegian()), clock);
        _ = await Apply(connectionString, user, phone, 3, Save(Guid.NewGuid(), 0, "A-Programm", Norwegian()), clock);
        _ = await Apply(connectionString, other, otherPhone, 1, Save(Guid.NewGuid(), 0, "Fremd", Norwegian()), clock);

        // The other account can neither change nor delete the template, nor take over its id.
        await ExpectConflict(connectionString, other, otherPhone, 2, Save(b, 1, "Gekapert", Norwegian()), "resource_not_found");
        await ExpectConflict(connectionString, other, otherPhone, 2, Delete(b, 1), "resource_not_found");
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, other))
        {
            SyncMutationValidationException takeover = await Assert.ThrowsAsync<SyncMutationValidationException>(() =>
                Processor(context, other).ProcessAsync(For(Save(b, 0, "Gekapert", Norwegian()), otherPhone, 2), TestContext.CancellationToken));
            Assert.AreEqual("invalid_payload", takeover.Code);
        }

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            var queries = new CardioTemplateQueries(context);
            IReadOnlyList<CardioTemplateSnapshot> own = await queries.ListAsync(TestContext.CancellationToken);
            Assert.AreSequenceEqual(ExpectedOrder, own.Select(item => item.Name).ToArray());
            Assert.AreEqual("B-Programm", (await queries.FindAsync(b, TestContext.CancellationToken))!.Name);
        }

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, other))
        {
            var queries = new CardioTemplateQueries(context);
            Assert.AreEqual("Fremd", (await queries.ListAsync(TestContext.CancellationToken)).Single().Name);
            Assert.IsNull(await queries.FindAsync(b, TestContext.CancellationToken));
        }
    }

    [TestMethod]
    public async Task AppsBeforeProtocolNineteenMustUpdateForAnAccountWithTemplates()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid phone = Guid.NewGuid();
        await RegisterAsync(connectionString, user, phone);
        _ = await Apply(connectionString, user, phone, 1, Save(Guid.NewGuid(), 0, "4×4 Rad", Norwegian()));

        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        var feed = new SyncChangeFeed(context);
        SyncChangeFeedPage old = await feed.GetAsync(0, 50, SyncProtocol.OutdoorCardioVersion, TestContext.CancellationToken);
        Assert.IsTrue(old.UpgradeRequired);
        Assert.IsEmpty(old.Batches);
        SyncChangeFeedPage current = await feed.GetAsync(0, 50, SyncProtocol.CardioTemplatesVersion, TestContext.CancellationToken);
        Assert.IsFalse(current.UpgradeRequired);
        Assert.AreEqual(ResourceType, current.Batches.Single().Changes.Single().ResourceType);
    }

    [TestMethod]
    public async Task ExportAndAccountDeletionIncludeTheTemplates()
    {
        (string connectionString, Guid user, Guid other) = await CreateDatabaseAsync();
        Guid phone = Guid.NewGuid();
        Guid otherPhone = Guid.NewGuid();
        await RegisterAsync(connectionString, user, phone);
        await RegisterAsync(connectionString, other, otherPhone);
        Guid id = Guid.NewGuid();
        _ = await Apply(connectionString, user, phone, 1, Save(id, 0, "4×4 Rad", Norwegian()));
        _ = await Apply(connectionString, other, otherPhone, 1, Save(Guid.NewGuid(), 0, "Fremd", Norwegian()));

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            AccountDataExport export = await new AccountDataExportQuery(context).ExportAsync(TestContext.CancellationToken);
            AccountExportResource template = export.Resources.Single(item => item.ResourceType == ResourceType);
            Assert.AreEqual(id, template.ResourceId);
            Assert.AreEqual("4×4 Rad", template.Snapshot.GetProperty("name").GetString());
            Assert.AreEqual(3, template.Snapshot.GetProperty("phases").GetArrayLength());
        }

        await using AppDbContext admin = PostgreSqlTestFixture.CreateContext(connectionString);
        admin.Users.Remove(await admin.Users.SingleAsync(item => item.Id == user, TestContext.CancellationToken));
        await admin.SaveChangesAsync(TestContext.CancellationToken);
        Assert.AreEqual(0, await admin.CardioTemplates.IgnoreQueryFilters().CountAsync(item => item.UserId == user, TestContext.CancellationToken));
        Assert.AreEqual("Fremd", (await admin.CardioTemplates.IgnoreQueryFilters().SingleAsync(TestContext.CancellationToken)).Name);
    }

    private static CardioTemplatePhase[] Norwegian() =>
    [
        Phase("Aufwärmen", 600, CardioTemplateTarget.ForZone(2)),
        Phase("Belastung", 240, CardioTemplateTarget.ForBpm(150, 170)),
        Phase("Ausfahren", 300, CardioTemplateTarget.None),
    ];

    private static CardioTemplatePhase Phase(string name, int seconds, CardioTemplateTarget target) => new(name, seconds, target);

    private static ProcessSyncMutationCommand Save(Guid id, long baseVersion, string name, IReadOnlyList<CardioTemplatePhase> phases) =>
        Command("saveCardioTemplate", id, baseVersion, new { templateId = id, baseVersion, name, phases });

    private static ProcessSyncMutationCommand Delete(Guid id, long baseVersion) =>
        Command("deleteCardioTemplate", id, baseVersion, new { templateId = id, baseVersion });

    private static ProcessSyncMutationCommand Command(string operation, Guid id, long baseVersion, object payload) => new(
        Guid.NewGuid(),
        new CanonicalMutationContent(
            SyncProtocol.CurrentVersion,
            Guid.Empty,
            0,
            operation,
            [new CanonicalResourceVersion(ResourceType, id, baseVersion)],
            null,
            JsonSerializer.SerializeToElement(payload, JsonOptions)));

    private static ProcessSyncMutationCommand For(ProcessSyncMutationCommand command, Guid client, long sequence) =>
        command with { Content = command.Content with { ClientId = client, ClientSequence = sequence } };

    private async Task<CardioTemplateSnapshot> Apply(
        string connectionString, Guid user, Guid client, long sequence, ProcessSyncMutationCommand command, TimeProvider? clock = null)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        ProcessedSyncMutationResult result = await Processor(context, user, clock)
            .ProcessAsync(For(command, client, sequence), TestContext.CancellationToken);
        ExecutedSyncChange change = result.Changes.Single();
        Assert.IsFalse(change.IsTombstone);
        return (CardioTemplateSnapshot)(change.Snapshot ?? throw new AssertFailedException("Snapshot missing."));
    }

    private async Task ExpectConflict(
        string connectionString, Guid user, Guid client, long sequence, ProcessSyncMutationCommand command, string code)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        SyncMutationConflictException conflict = await Assert.ThrowsAsync<SyncMutationConflictException>(() =>
            Processor(context, user).ProcessAsync(For(command, client, sequence), TestContext.CancellationToken));
        Assert.AreEqual(code, conflict.Code);
    }

    private async Task<CardioTemplateValidationException> ExpectValidation(
        string connectionString, Guid user, Guid client, long sequence, ProcessSyncMutationCommand command)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        CardioTemplateValidationException invalid = await Assert.ThrowsAsync<CardioTemplateValidationException>(() =>
            Processor(context, user).ProcessAsync(For(command, client, sequence), TestContext.CancellationToken));
        context.ChangeTracker.Clear();
        Assert.AreEqual(0, await context.ProcessedMutations.CountAsync(item => item.MutationId == command.MutationId, TestContext.CancellationToken));
        return invalid;
    }

    private static SyncMutationProcessor Processor(AppDbContext context, Guid userId, TimeProvider? clock = null)
    {
        var user = new UserContext(userId);
        TimeProvider time = clock ?? new MutableTimeProvider(ServerNow);
        return new SyncMutationProcessor(context, user, new SyncMutationExecutor(context, user, time), time);
    }

    private static async Task RegisterAsync(string connectionString, Guid userId, Guid clientId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        context.SyncClients.Add(new SyncClient
        {
            Id = clientId,
            DisplayName = "Cardio template test",
            ProtocolVersion = SyncProtocol.CurrentVersion,
            RegisteredAtUtc = DateTime.UtcNow,
            LastSeenAtUtc = DateTime.UtcNow,
        });
        context.UserSyncStates.Add(new UserSyncState
        {
            CurrentRevision = 0,
            ActiveClientId = clientId,
            UpdatedAtUtc = DateTime.UtcNow,
            Version = 1,
        });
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

    private sealed class MutableTimeProvider(DateTimeOffset start) : TimeProvider
    {
        private DateTimeOffset now = start;

        public void Advance(TimeSpan delta) => now += delta;

        public override DateTimeOffset GetUtcNow() => now;
    }
}
