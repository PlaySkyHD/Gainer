using System.Text.Json;
using Gainer.Contracts.Sync;
using Gainer.Core.BodyTracking;
using Gainer.Core.Security;
using Gainer.Core.Sync;
using Gainer.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace Gainer.IntegrationTests;

[TestClass]
public sealed class BodyMeasurementSyncTests
{
    private const int OldProtocol = SyncProtocol.BodyMeasurementsVersion - 1;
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

        BodyMeasurementDaySnapshot created = await Apply(connectionString, user, client, 1, Set(dayId, 0, new(WaistCm: 82.5m)));
        Assert.AreEqual(new BodyMeasurementValues(WaistCm: 82.5m), created.Values());
        _ = await Apply(connectionString, user, client, 2, Set(dayId, 1, new(WaistCm: 82.5m, ThighRightCm: 58.6m)));

        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        SyncChangeFeedPage feed = await new SyncChangeFeed(context).GetAsync(0, 50, SyncProtocol.CurrentVersion, TestContext.CancellationToken);
        JsonElement last = feed.Batches.SelectMany(batch => batch.Changes).Last().Snapshot
            ?? throw new AssertFailedException("Snapshot missing.");
        Assert.AreEqual(dayId, last.GetProperty("bodyMeasurementDayId").GetGuid());
        Assert.AreEqual("2026-11-30", last.GetProperty("localDate").GetString());
        Assert.AreEqual(82.5m, last.GetProperty("waistCm").GetDecimal());
        Assert.AreEqual(58.6m, last.GetProperty("thighRightCm").GetDecimal());
        Assert.AreEqual(JsonValueKind.Null, last.GetProperty("hipCm").ValueKind);
        AccountDataExport export = await new AccountDataExportQuery(context).ExportAsync(TestContext.CancellationToken);
        Assert.AreEqual(2, export.Resources.Single(item => item.ResourceType == "BodyMeasurementDay").Version);
    }

    [TestMethod]
    public async Task EmptyingADayKeepsItsIdForTheNextMeasurement()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid client = Guid.NewGuid();
        await RegisterAsync(connectionString, user, client);
        Guid dayId = Guid.NewGuid();
        _ = await Apply(connectionString, user, client, 1, Set(dayId, 0, new(WaistCm: 82.5m)));

        BodyMeasurementDaySnapshot emptied = await Apply(connectionString, user, client, 2, Set(dayId, 1, new()));
        BodyMeasurementDaySnapshot again = await Apply(connectionString, user, client, 3, Set(dayId, 2, new(HipCm: 98m)));

        Assert.IsTrue(emptied.Values().IsEmpty);
        Assert.AreEqual(new BodyMeasurementValues(HipCm: 98m), again.Values());
    }

    [TestMethod]
    public async Task StaleBaseVersionSecondIdForTheSameDayAndInvalidValuesAreRejected()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid client = Guid.NewGuid();
        await RegisterAsync(connectionString, user, client);
        Guid dayId = Guid.NewGuid();
        _ = await Apply(connectionString, user, client, 1, Set(dayId, 0, new(WaistCm: 84m)));
        _ = await Apply(connectionString, user, client, 2, Set(dayId, 1, new(WaistCm: 83m)));

        await ExpectConflict(connectionString, user, client, 3, Set(dayId, 1, new(WaistCm: 80m)), "stale_base_version");
        // Another id for a stored date is no stale version: retrying cannot resolve it.
        await ExpectInvalid(
            connectionString, user, client, 3, Set(Guid.NewGuid(), 0, new(WaistCm: 80m)), "body_measurement_day_exists");
        await ExpectConflict(connectionString, user, client, 3, Set(Guid.NewGuid(), 1, new(WaistCm: 80m)), "resource_not_found");
        // The id belongs to one date.
        await ExpectInvalid(connectionString, user, client, 3, Set(dayId, 2, new(WaistCm: 80m), Day.AddDays(1)));
        await ExpectInvalid(connectionString, user, client, 3, Set(dayId, 2, new(WaistCm: 82.55m)));

        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        BodyMeasurementDay stored = await context.BodyMeasurementDays.SingleAsync(TestContext.CancellationToken);
        Assert.AreEqual(83m, stored.WaistCm);
        Assert.AreEqual(2, stored.Version);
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
        _ = await Apply(connectionString, user, client, 1, Set(dayId, 0, new(WaistCm: 82.5m)));

        await ExpectConflict(connectionString, otherUser, otherClient, 1, Set(dayId, 1, new(WaistCm: 90m)), "resource_not_found");
        // The same local date is free for the other user.
        _ = await Apply(connectionString, otherUser, otherClient, 1, Set(Guid.NewGuid(), 0, new(WaistCm: 90m)));

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            IReadOnlyList<BodyMeasurementDaySnapshot> own = await new BodyMeasurementQueries(context)
                .GetDaysAsync(Day, Day, TestContext.CancellationToken);
            Assert.AreEqual(82.5m, own.Single().WaistCm);
        }
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString))
        {
            AppUser account = await context.Users.SingleAsync(item => item.Id == user, TestContext.CancellationToken);
            context.Users.Remove(account);
            await context.SaveChangesAsync(TestContext.CancellationToken);
        }

        await using (AppDbContext deleted = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            Assert.IsFalse(await deleted.BodyMeasurementDays.AnyAsync(TestContext.CancellationToken));
        }
        await using AppDbContext other = PostgreSqlTestFixture.CreateContext(connectionString, otherUser);
        Assert.AreEqual(90m, (await other.BodyMeasurementDays.SingleAsync(TestContext.CancellationToken)).WaistCm);
    }

    [TestMethod]
    public async Task OldProtocolMustUpdateOnceTheAccountHasMeasurements()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid client = Guid.NewGuid();
        await RegisterAsync(connectionString, user, client);
        ProcessSyncMutationCommand set = Set(Guid.NewGuid(), 0, new(WaistCm: 82.5m));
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

    private static ProcessSyncMutationCommand Set(
        Guid dayId, long baseVersion, BodyMeasurementValues values, DateOnly? localDate = null) =>
        Command("setBodyMeasurements", "BodyMeasurementDay", dayId, baseVersion, new
        {
            bodyMeasurementDayId = dayId,
            localDate = localDate ?? Day,
            baseVersion,
            values.WaistCm,
            values.HipCm,
            values.ChestCm,
            values.UpperArmLeftCm,
            values.UpperArmRightCm,
            values.ThighLeftCm,
            values.ThighRightCm,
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

    private static async Task<BodyMeasurementDaySnapshot> Apply(
        string connectionString, Guid user, Guid client, long sequence, ProcessSyncMutationCommand command)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        ProcessedSyncMutationResult result = await Processor(context, user).ProcessAsync(For(command, client, sequence));
        ExecutedSyncChange change = result.Changes.Single();
        Assert.IsFalse(change.IsTombstone);
        return (BodyMeasurementDaySnapshot)(change.Snapshot ?? throw new AssertFailedException("Snapshot missing."));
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
            DisplayName = "Measurement test",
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
