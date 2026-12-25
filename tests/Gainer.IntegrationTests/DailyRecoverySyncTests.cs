using System.Text.Json;
using Gainer.Contracts.Sync;
using Gainer.Core.BodyTracking;
using Gainer.Core.Insights;
using Gainer.Core.Security;
using Gainer.Core.Sync;
using Gainer.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace Gainer.IntegrationTests;

[TestClass]
public sealed class DailyRecoverySyncTests
{
    private const int OldProtocol = SyncProtocol.DailyRecoveryVersion - 1;
    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);
    private static readonly DateTimeOffset ServerNow = new(2026, 12, 1, 9, 0, 0, TimeSpan.Zero);
    private static readonly DateOnly Day = new(2026, 11, 30);
    public TestContext TestContext { get; set; } = null!;

    [TestMethod]
    public async Task SetPublishesTheDayAndExportsItsLatestValues()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid client = Guid.NewGuid();
        await RegisterAsync(connectionString, user, client);
        Guid dayId = Guid.NewGuid();

        DailyRecoveryDaySnapshot created = await Apply(connectionString, user, client, 1, Set(dayId, 0, new(455, null, null)));
        Assert.AreEqual(new DailyRecoveryValues(455, null, null), Values(created));
        DailyRecoveryDaySnapshot completed = await Apply(connectionString, user, client, 2, Set(dayId, 1, new(455, 56, 51)));
        Assert.AreEqual(2, completed.Version);

        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        SyncChangeFeedPage feed = await new SyncChangeFeed(context).GetAsync(0, 50, SyncProtocol.CurrentVersion, TestContext.CancellationToken);
        JsonElement last = feed.Batches.SelectMany(batch => batch.Changes).Last().Snapshot
            ?? throw new AssertFailedException("Snapshot missing.");
        Assert.AreEqual(dayId, last.GetProperty("dailyRecoveryDayId").GetGuid());
        Assert.AreEqual("2026-11-30", last.GetProperty("localDate").GetString());
        Assert.AreEqual(455, last.GetProperty("sleepMinutes").GetInt32());
        Assert.AreEqual(56, last.GetProperty("restingHeartRateBpm").GetInt32());
        Assert.AreEqual(51, last.GetProperty("hrvSdnnMs").GetInt32());
        AccountDataExport export = await new AccountDataExportQuery(context).ExportAsync(TestContext.CancellationToken);
        Assert.AreEqual(2, export.Resources.Single(item => item.ResourceType == "DailyRecoveryDay").Version);
    }

    [TestMethod]
    public async Task StaleBaseVersionAndSecondIdForTheSameDayAreRejected()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid client = Guid.NewGuid();
        await RegisterAsync(connectionString, user, client);
        Guid dayId = Guid.NewGuid();
        _ = await Apply(connectionString, user, client, 1, Set(dayId, 0, new(400, 56, 50)));
        _ = await Apply(connectionString, user, client, 2, Set(dayId, 1, new(420, 56, 50)));

        await ExpectConflict(connectionString, user, client, 3, Set(dayId, 1, new(300, 60, 40)), "stale_base_version");
        // Another id for a stored date is no stale version: retrying cannot resolve it.
        await ExpectInvalid(
            connectionString, user, client, 3, Set(Guid.NewGuid(), 0, new(300, 60, 40)), "daily_recovery_day_exists");
        await ExpectConflict(connectionString, user, client, 3, Set(Guid.NewGuid(), 1, new(300, 60, 40)), "resource_not_found");
        // The id belongs to one date.
        await ExpectInvalid(connectionString, user, client, 3, Set(dayId, 2, new(300, 60, 40), Day.AddDays(1)));

        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        DailyRecoveryDay stored = await context.DailyRecoveryDays.SingleAsync(TestContext.CancellationToken);
        Assert.AreEqual(420, stored.SleepMinutes);
        Assert.AreEqual(2, stored.Version);
    }

    [TestMethod]
    public async Task ValuesOutsideTheLimitsAreRejected()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid client = Guid.NewGuid();
        await RegisterAsync(connectionString, user, client);
        Guid dayId = Guid.NewGuid();
        DailyRecoveryValues[] outside =
        [
            new(0, null, null), new(1441, null, null), new(null, 24, null), new(null, 151, null), new(null, null, 0),
            new(null, null, 301),
        ];
        foreach (DailyRecoveryValues values in outside)
        {
            await ExpectInvalid(connectionString, user, client, 1, Set(dayId, 0, values));
        }

        DailyRecoveryDaySnapshot lowest = await Apply(connectionString, user, client, 1, Set(dayId, 0, new(1, 25, 1)));
        DailyRecoveryDaySnapshot highest = await Apply(connectionString, user, client, 2, Set(dayId, 1, new(1440, 150, 300)));

        Assert.AreEqual(new DailyRecoveryValues(1, 25, 1), Values(lowest));
        Assert.AreEqual(new DailyRecoveryValues(1440, 150, 300), Values(highest));
    }

    [TestMethod]
    public async Task UsersOnlySeeChangeAndLoseTheirOwnValues()
    {
        (string connectionString, Guid user, Guid otherUser) = await CreateDatabaseAsync();
        Guid client = Guid.NewGuid();
        Guid otherClient = Guid.NewGuid();
        await RegisterAsync(connectionString, user, client);
        await RegisterAsync(connectionString, otherUser, otherClient);
        Guid dayId = Guid.NewGuid();
        _ = await Apply(connectionString, user, client, 1, Set(dayId, 0, new(400, 56, 50)));

        await ExpectConflict(connectionString, otherUser, otherClient, 1, Set(dayId, 1, new(300, 80, 20)), "resource_not_found");
        // The same local date is free for the other user.
        _ = await Apply(connectionString, otherUser, otherClient, 1, Set(Guid.NewGuid(), 0, new(300, 80, 20)));

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            IReadOnlyList<RecoveryAssessment> own = await new RecoveryQueries(context)
                .GetAssessmentsAsync(Day, Day, TestContext.CancellationToken);
            Assert.AreEqual(400, own.Single().Sleep.Value);
            Assert.AreEqual(56, own.Single().RestingHeartRate.Value);
        }
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString))
        {
            AppUser account = await context.Users.SingleAsync(item => item.Id == user, TestContext.CancellationToken);
            context.Users.Remove(account);
            await context.SaveChangesAsync(TestContext.CancellationToken);
        }

        await using (AppDbContext deleted = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            Assert.IsFalse(await deleted.DailyRecoveryDays.AnyAsync(TestContext.CancellationToken));
        }
        await using AppDbContext other = PostgreSqlTestFixture.CreateContext(connectionString, otherUser);
        Assert.AreEqual(80, (await other.DailyRecoveryDays.SingleAsync(TestContext.CancellationToken)).RestingHeartRateBpm);
    }

    [TestMethod]
    public async Task OldProtocolMustUpdateOnceTheAccountHasRecoveryValues()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid client = Guid.NewGuid();
        await RegisterAsync(connectionString, user, client);
        ProcessSyncMutationCommand set = Set(Guid.NewGuid(), 0, new(400, 56, 50));
        ProcessSyncMutationCommand old = set with { Content = set.Content with { ProtocolVersion = OldProtocol } };

        await ExpectConflict(connectionString, user, client, 1, old, "upgrade_required");
        _ = await Apply(connectionString, user, client, 1, set);

        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        SyncUpgradeRequiredException upgrade = await Assert.ThrowsAsync<SyncUpgradeRequiredException>(() =>
            Registry(context, user).RegisterAsync(
                new RegisterSyncClientCommand(Guid.NewGuid(), "Altes iPhone", OldProtocol, false), TestContext.CancellationToken));
        Assert.AreEqual("upgrade_required", upgrade.Code);
        SyncChangeFeedPage oldFeed = await new SyncChangeFeed(context).GetAsync(0, 200, OldProtocol, TestContext.CancellationToken);
        Assert.IsTrue(oldFeed.UpgradeRequired);
        Assert.IsEmpty(oldFeed.Batches);
    }

    private static DailyRecoveryValues Values(DailyRecoveryDaySnapshot day) =>
        new(day.SleepMinutes, day.RestingHeartRateBpm, day.HrvSdnnMs);

    private static ProcessSyncMutationCommand Set(
        Guid dayId, long baseVersion, DailyRecoveryValues values, DateOnly? localDate = null) =>
        Command("setDailyRecovery", "DailyRecoveryDay", dayId, baseVersion, new
        {
            dailyRecoveryDayId = dayId,
            localDate = localDate ?? Day,
            baseVersion,
            values.SleepMinutes,
            values.RestingHeartRateBpm,
            values.HrvSdnnMs,
        });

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

    private static async Task<DailyRecoveryDaySnapshot> Apply(
        string connectionString, Guid user, Guid client, long sequence, ProcessSyncMutationCommand command)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        ProcessedSyncMutationResult result = await Processor(context, user).ProcessAsync(For(command, client, sequence));
        ExecutedSyncChange change = result.Changes.Single();
        Assert.IsFalse(change.IsTombstone);
        return (DailyRecoveryDaySnapshot)(change.Snapshot ?? throw new AssertFailedException("Snapshot missing."));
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
            DisplayName = "Recovery test",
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

    private sealed class FixedTimeProvider(DateTimeOffset utcNow) : TimeProvider
    {
        public override DateTimeOffset GetUtcNow() => utcNow;
    }
}
