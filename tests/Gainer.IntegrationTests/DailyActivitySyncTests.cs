using System.Text.Json;
using Gainer.Contracts.Sync;
using Gainer.Core.BodyTracking;
using Gainer.Core.Security;
using Gainer.Core.Sync;
using Gainer.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace Gainer.IntegrationTests;

[TestClass]
public sealed class DailyActivitySyncTests
{
    private const int OldProtocol = SyncProtocol.DailyActivityVersion - 1;
    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);
    private static readonly DateTimeOffset ServerNow = new(2026, 12, 1, 9, 0, 0, TimeSpan.Zero);
    private static readonly DateOnly Day = new(2026, 11, 30);
    public TestContext TestContext { get; set; } = null!;

    [TestMethod]
    public async Task SetAdvancesVersionsAndPublishesSnapshots()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid client = Guid.NewGuid();
        await RegisterAsync(connectionString, user, client);
        Guid dayId = Guid.NewGuid();

        DailyActivityDaySnapshot created = await Apply(connectionString, user, client, 1, Set(dayId, 0, 4_200, 310));
        Assert.AreEqual(4_200, created.Steps);
        Assert.AreEqual(310, created.ActiveEnergyKcal);
        Assert.AreEqual(1, created.Version);
        Assert.AreEqual(Day, created.LocalDate);

        // A later import sends the new totals; a metric without data becomes null, not zero.
        DailyActivityDaySnapshot raised = await Apply(connectionString, user, client, 2, Set(dayId, 1, 9_800, null));
        Assert.AreEqual(9_800, raised.Steps);
        Assert.IsNull(raised.ActiveEnergyKcal);
        Assert.AreEqual(2, raised.Version);

        // A day without any value stays a stored state.
        DailyActivityDaySnapshot empty = await Apply(connectionString, user, client, 3, Set(dayId, 2, null, null));
        Assert.IsNull(empty.Steps);
        Assert.IsNull(empty.ActiveEnergyKcal);
        Assert.AreEqual(3, empty.Version);

        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        SyncChangeFeedPage feed = await new SyncChangeFeed(context).GetAsync(0, 50, SyncProtocol.CurrentVersion, TestContext.CancellationToken);
        SyncFeedChange[] changes = feed.Batches.SelectMany(batch => batch.Changes).ToArray();
        Assert.HasCount(3, changes);
        Assert.IsTrue(changes.All(change => change.ResourceType == "DailyActivityDay" && change.ResourceId == dayId));
        Assert.DoesNotContain(change => change.IsTombstone, changes);
        JsonElement first = changes[0].Snapshot ?? throw new AssertFailedException("Snapshot missing.");
        Assert.AreEqual(dayId, first.GetProperty("dailyActivityDayId").GetGuid());
        Assert.AreEqual("2026-11-30", first.GetProperty("localDate").GetString());
        Assert.AreEqual(4_200, first.GetProperty("steps").GetInt32());
        Assert.AreEqual(310, first.GetProperty("activeEnergyKcal").GetInt32());
        Assert.AreEqual(1, first.GetProperty("version").GetInt64());
        JsonElement last = changes[^1].Snapshot ?? throw new AssertFailedException("Snapshot missing.");
        Assert.AreEqual(JsonValueKind.Null, last.GetProperty("steps").ValueKind);
        Assert.AreEqual(JsonValueKind.Null, last.GetProperty("activeEnergyKcal").ValueKind);

        AccountDataExport export = await new AccountDataExportQuery(context).ExportAsync(TestContext.CancellationToken);
        AccountExportResource activity = export.Resources.Single(item => item.ResourceType == "DailyActivityDay");
        Assert.AreEqual(dayId, activity.ResourceId);
        Assert.AreEqual(3, activity.Version);
    }

    [TestMethod]
    public async Task ReplayedSetIsAppliedOnce()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid client = Guid.NewGuid();
        await RegisterAsync(connectionString, user, client);
        ProcessSyncMutationCommand set = For(Set(Guid.NewGuid(), 0, 5_000, 200), client, 1);

        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        ProcessedSyncMutationResult first = await Processor(context, user).ProcessAsync(set, TestContext.CancellationToken);
        ProcessedSyncMutationResult replayed = await Processor(context, user).ProcessAsync(set, TestContext.CancellationToken);

        Assert.IsFalse(first.Replayed);
        Assert.IsTrue(replayed.Replayed);
        DailyActivityDay stored = await context.DailyActivityDays.SingleAsync(TestContext.CancellationToken);
        Assert.AreEqual(5_000, stored.Steps);
        Assert.AreEqual(1, stored.Version);
    }

    [TestMethod]
    public async Task StaleBaseVersionAndSecondIdForTheSameDayAreRejected()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid client = Guid.NewGuid();
        await RegisterAsync(connectionString, user, client);
        Guid dayId = Guid.NewGuid();
        _ = await Apply(connectionString, user, client, 1, Set(dayId, 0, 3_000, 150));
        _ = await Apply(connectionString, user, client, 2, Set(dayId, 1, 6_000, 300));

        await ExpectConflict(connectionString, user, client, 3, Set(dayId, 1, 2_000, 100), "stale_base_version");
        await ExpectConflict(connectionString, user, client, 3, Set(dayId, 3, 2_000, 100), "stale_base_version");
        await ExpectConflict(connectionString, user, client, 3, Set(dayId, 0, 2_000, 100), "stale_base_version");
        // Another id for a stored date is no stale version: retrying cannot resolve it.
        await ExpectInvalid(connectionString, user, client, 3, Set(Guid.NewGuid(), 0, 2_000, 100), "daily_activity_day_exists");
        await ExpectConflict(connectionString, user, client, 3, Set(Guid.NewGuid(), 1, 2_000, 100), "resource_not_found");
        // The id belongs to one date.
        await ExpectInvalid(connectionString, user, client, 3, Set(dayId, 2, 2_000, 100, Day.AddDays(1)));

        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        DailyActivityDay stored = await context.DailyActivityDays.SingleAsync(TestContext.CancellationToken);
        Assert.AreEqual(Day, stored.LocalDate);
        Assert.AreEqual(6_000, stored.Steps);
        Assert.AreEqual(300, stored.ActiveEnergyKcal);
        Assert.AreEqual(2, stored.Version);
    }

    [TestMethod]
    public async Task ValuesOutsideTheLimitsAreRejected()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid client = Guid.NewGuid();
        await RegisterAsync(connectionString, user, client);
        Guid dayId = Guid.NewGuid();
        _ = await Apply(connectionString, user, client, 1, Set(dayId, 0, 0, 0));

        await ExpectInvalid(connectionString, user, client, 2, Set(dayId, 1, 200_001, 100));
        await ExpectInvalid(connectionString, user, client, 2, Set(dayId, 1, -1, 100));
        await ExpectInvalid(connectionString, user, client, 2, Set(dayId, 1, 100, 20_001));
        await ExpectInvalid(connectionString, user, client, 2, Set(dayId, 1, 100, -1));

        DailyActivityDaySnapshot atLimit = await Apply(connectionString, user, client, 2, Set(dayId, 1, 200_000, 20_000));
        Assert.AreEqual(DailyActivityLimits.MaxSteps, atLimit.Steps);
        Assert.AreEqual(DailyActivityLimits.MaxActiveEnergyKcal, atLimit.ActiveEnergyKcal);
    }

    [TestMethod]
    public async Task UsersOnlySeeAndChangeTheirOwnActivity()
    {
        (string connectionString, Guid user, Guid otherUser) = await CreateDatabaseAsync();
        Guid client = Guid.NewGuid();
        Guid otherClient = Guid.NewGuid();
        await RegisterAsync(connectionString, user, client);
        await RegisterAsync(connectionString, otherUser, otherClient);
        Guid dayId = Guid.NewGuid();
        _ = await Apply(connectionString, user, client, 1, Set(dayId, 0, 7_000, 400));

        // The other user addresses the foreign id like a missing resource and cannot change it.
        await ExpectConflict(connectionString, otherUser, otherClient, 1, Set(dayId, 1, 300, 10), "resource_not_found");
        // The same local date is free for the other user.
        DailyActivityDaySnapshot own = await Apply(connectionString, otherUser, otherClient, 1, Set(Guid.NewGuid(), 0, 2_500, null));
        Assert.AreEqual(2_500, own.Steps);

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, otherUser))
        {
            DailyActivityDay[] visible = await context.DailyActivityDays.ToArrayAsync(TestContext.CancellationToken);
            Assert.HasCount(1, visible);
            Assert.AreEqual(2_500, visible[0].Steps);
            IReadOnlyList<DailyActivityDaySnapshot> queried = await new DailyActivityQueries(context)
                .GetDaysAsync(Day.AddDays(-7), Day, TestContext.CancellationToken);
            Assert.AreEqual(2_500, queried.Single().Steps);
            AccountDataExport export = await new AccountDataExportQuery(context).ExportAsync(TestContext.CancellationToken);
            Assert.DoesNotContain(item => item.ResourceId == dayId, export.Resources);
        }

        await using AppDbContext owner = PostgreSqlTestFixture.CreateContext(connectionString, user);
        DailyActivityDay stored = await owner.DailyActivityDays.SingleAsync(TestContext.CancellationToken);
        Assert.AreEqual(7_000, stored.Steps);
        Assert.AreEqual(400, stored.ActiveEnergyKcal);
        Assert.AreEqual(1, stored.Version);
    }

    [TestMethod]
    public async Task DeletingTheAccountRemovesItsActivityDays()
    {
        (string connectionString, Guid user, Guid otherUser) = await CreateDatabaseAsync();
        Guid client = Guid.NewGuid();
        Guid otherClient = Guid.NewGuid();
        await RegisterAsync(connectionString, user, client);
        await RegisterAsync(connectionString, otherUser, otherClient);
        _ = await Apply(connectionString, user, client, 1, Set(Guid.NewGuid(), 0, 7_000, 400));
        _ = await Apply(connectionString, otherUser, otherClient, 1, Set(Guid.NewGuid(), 0, 3_000, 100));

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString))
        {
            AppUser account = await context.Users.SingleAsync(item => item.Id == user, TestContext.CancellationToken);
            context.Users.Remove(account);
            await context.SaveChangesAsync(TestContext.CancellationToken);
        }

        await using (AppDbContext deleted = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            Assert.IsFalse(await deleted.DailyActivityDays.AnyAsync(TestContext.CancellationToken));
        }
        await using AppDbContext other = PostgreSqlTestFixture.CreateContext(connectionString, otherUser);
        Assert.AreEqual(3_000, (await other.DailyActivityDays.SingleAsync(TestContext.CancellationToken)).Steps);
    }

    [TestMethod]
    public async Task OldProtocolCannotWriteActivityAndMustUpdateOnceTheAccountHasIt()
    {
        (string connectionString, Guid user, Guid otherUser) = await CreateDatabaseAsync();
        Guid client = Guid.NewGuid();
        await RegisterAsync(connectionString, user, client);
        ProcessSyncMutationCommand set = Set(Guid.NewGuid(), 0, 3_000, 100);
        ProcessSyncMutationCommand old = set with { Content = set.Content with { ProtocolVersion = OldProtocol } };

        await ExpectConflict(connectionString, user, client, 1, old, "upgrade_required");

        Guid oldDevice = Guid.NewGuid();
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            Assert.IsFalse(await context.DailyActivityDays.AnyAsync(TestContext.CancellationToken));
            RegisteredSyncClient registered = await Registry(context, user)
                .RegisterAsync(new RegisterSyncClientCommand(oldDevice, "Altes iPhone", OldProtocol, false), TestContext.CancellationToken);
            Assert.AreEqual(OldProtocol, registered.ProtocolVersion);
        }

        _ = await Apply(connectionString, user, client, 1, set);

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            SyncUpgradeRequiredException upgrade = await Assert.ThrowsAsync<SyncUpgradeRequiredException>(() =>
                Registry(context, user).RegisterAsync(
                    new RegisterSyncClientCommand(oldDevice, "Altes iPhone", OldProtocol, false), TestContext.CancellationToken));
            Assert.AreEqual("upgrade_required", upgrade.Code);
            SyncChangeFeedPage oldFeed = await new SyncChangeFeed(context).GetAsync(0, 200, OldProtocol, TestContext.CancellationToken);
            Assert.IsTrue(oldFeed.UpgradeRequired);
            Assert.IsEmpty(oldFeed.Batches);
        }

        // Activity of one account does not block old apps of another account.
        await using AppDbContext other = PostgreSqlTestFixture.CreateContext(connectionString, otherUser);
        RegisteredSyncClient foreign = await Registry(other, otherUser)
            .RegisterAsync(new RegisterSyncClientCommand(Guid.NewGuid(), "Anderes Konto", OldProtocol, false), TestContext.CancellationToken);
        Assert.AreEqual(OldProtocol, foreign.ProtocolVersion);
    }

    [TestMethod]
    public async Task TheSameIdAsAWaterDayIsAnIndependentResource()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid client = Guid.NewGuid();
        await RegisterAsync(connectionString, user, client);
        Guid sharedId = Guid.NewGuid();
        ProcessSyncMutationCommand water = Command("setWaterIntake", "WaterIntakeDay", sharedId, 0,
            new { waterIntakeDayId = sharedId, localDate = Day, baseVersion = 0, amountMl = 750 });
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            _ = await Processor(context, user).ProcessAsync(For(water, client, 1), TestContext.CancellationToken);
        }

        DailyActivityDaySnapshot activity = await Apply(connectionString, user, client, 2, Set(sharedId, 0, 6_000, 250));
        DailyActivityDaySnapshot updated = await Apply(connectionString, user, client, 3, Set(sharedId, 1, 6_500, 260));

        Assert.AreEqual(1, activity.Version);
        Assert.AreEqual(2, updated.Version);
        await using AppDbContext reader = PostgreSqlTestFixture.CreateContext(connectionString, user);
        Assert.AreEqual(750, (await reader.WaterIntakeDays.SingleAsync(TestContext.CancellationToken)).AmountMl);
        AccountDataExport export = await new AccountDataExportQuery(reader).ExportAsync(TestContext.CancellationToken);
        Assert.AreEqual(1, export.Resources.Single(item => item.ResourceType == "WaterIntakeDay" && item.ResourceId == sharedId).Version);
        Assert.AreEqual(2, export.Resources.Single(item => item.ResourceType == "DailyActivityDay" && item.ResourceId == sharedId).Version);
    }

    [TestMethod]
    public async Task HandlerRequiresAnAuthenticatedUser()
    {
        (string connectionString, _, _) = await CreateDatabaseAsync();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString);
        var handler = new DailyActivityMutationHandler(context, new AnonymousContext(), new FixedTimeProvider(ServerNow));
        SetDailyActivityMutation mutation = SetDailyActivityMutation.Create(
            Gainer.Core.Mutations.MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1),
            Guid.NewGuid(), Day, 0, 200, null);

        _ = await Assert.ThrowsAsync<UnauthorizedAccessException>(() =>
            handler.SetAsync(mutation, TestContext.CancellationToken));
    }

    private static ProcessSyncMutationCommand Set(
        Guid dayId, long baseVersion, int? steps, int? activeEnergyKcal, DateOnly? localDate = null) =>
        Command("setDailyActivity", "DailyActivityDay", dayId, baseVersion,
            new { dailyActivityDayId = dayId, localDate = localDate ?? Day, baseVersion, steps, activeEnergyKcal });

    private static ProcessSyncMutationCommand Command(
        string operation, string resourceType, Guid resourceId, long baseVersion, object payload) => new(
            Guid.NewGuid(),
            new CanonicalMutationContent(
                SyncProtocol.CurrentVersion,
                Guid.Empty,
                0,
                operation,
                [new CanonicalResourceVersion(resourceType, resourceId, baseVersion)],
                null,
                JsonSerializer.SerializeToElement(payload, JsonOptions)));

    private static ProcessSyncMutationCommand For(ProcessSyncMutationCommand command, Guid client, long sequence) =>
        command with { Content = command.Content with { ClientId = client, ClientSequence = sequence } };

    private static async Task<DailyActivityDaySnapshot> Apply(
        string connectionString, Guid user, Guid client, long sequence, ProcessSyncMutationCommand command)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        ProcessedSyncMutationResult result = await Processor(context, user).ProcessAsync(For(command, client, sequence));
        ExecutedSyncChange change = result.Changes.Single();
        Assert.IsFalse(change.IsTombstone);
        return (DailyActivityDaySnapshot)(change.Snapshot ?? throw new AssertFailedException("Snapshot missing."));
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
        string connectionString,
        Guid user,
        Guid client,
        long sequence,
        ProcessSyncMutationCommand command,
        string code = "invalid_payload")
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        SyncMutationValidationException invalid = await Assert.ThrowsAsync<SyncMutationValidationException>(() =>
            Processor(context, user).ProcessAsync(For(command, client, sequence)));
        Assert.AreEqual(code, invalid.Code);
    }

    private static SyncMutationProcessor Processor(AppDbContext context, Guid userId)
    {
        var user = new UserContext(userId);
        var time = new FixedTimeProvider(ServerNow);
        return new SyncMutationProcessor(context, user, new SyncMutationExecutor(context, user, time), time);
    }

    private static SyncClientRegistry Registry(AppDbContext context, Guid userId) =>
        new(context, new UserContext(userId), new FixedTimeProvider(ServerNow));

    private static async Task RegisterAsync(string connectionString, Guid userId, Guid clientId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        context.SyncClients.Add(new SyncClient
        {
            Id = clientId,
            DisplayName = "Activity test",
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

    private sealed class AnonymousContext : IUserContext
    {
        public Guid? UserId => null;
    }

    private sealed class FixedTimeProvider(DateTimeOffset utcNow) : TimeProvider
    {
        public override DateTimeOffset GetUtcNow() => utcNow;
    }
}
