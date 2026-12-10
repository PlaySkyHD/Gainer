using System.Text.Json;
using Gainer.Contracts.Sync;
using Gainer.Core.Mutations;
using Gainer.Core.Security;
using Gainer.Core.Sync;
using Gainer.Core.Training;
using Gainer.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace Gainer.IntegrationTests;

/// <summary>
/// Outdoor cardio with GPS (#823) through sync: the track fields of a session are stored and synced under protocol
/// 17, checked before saving, fixed after the first save, deleted with their track, and invisible to other users.
/// </summary>
[TestClass]
public sealed class OutdoorCardioSyncTests
{
    private static readonly DateTime Start = new(2026, 11, 8, 7, 0, 0, DateTimeKind.Utc);
    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);

    public TestContext TestContext { get; set; } = null!;

    [TestMethod]
    public async Task GpsFieldsSyncOnlyToTheirOwnerUnderProtocolSeventeen()
    {
        (string connectionString, Guid owner, Guid other) = await CreateDatabaseAsync();
        Guid writer = Guid.NewGuid();
        await RegisterClientAsync(connectionString, owner, writer);
        Guid sessionId = Guid.NewGuid();

        await ProcessAsync(connectionString, owner, Save(writer, 1, SyncProtocol.CurrentVersion, 0, Run(sessionId)));

        await using (AppDbContext reader = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            CardioSession stored = await reader.CardioSessions.AsNoTracking().SingleAsync(TestContext.CancellationToken);
            Assert.IsTrue(stored.TrackRecorded);
            Assert.AreEqual(2.5m, stored.DistanceKm);
            Assert.AreEqual(31, stored.ElevationGainM);
            Assert.AreEqual(28, stored.ElevationLossM);
            Assert.HasCount(3, stored.Splits!);
            Assert.AreEqual(new CardioSplitValues(3, 500, 150, 2, null, null), stored.Splits![2]);
            Assert.AreEqual(new CardioBestEffortValues(1_000, 290, 300), stored.BestEfforts!.Single());

            SyncChangeFeedPage page = await new SyncChangeFeed(reader).GetAsync(0, 200, SyncProtocol.CurrentVersion, TestContext.CancellationToken);
            JsonElement snapshot = page.Batches.Single().Changes.Single().Snapshot!.Value;
            Assert.IsTrue(snapshot.GetProperty("trackRecorded").GetBoolean());
            Assert.AreEqual(31, snapshot.GetProperty("elevationGainM").GetInt32());
            Assert.AreEqual(28, snapshot.GetProperty("elevationLossM").GetInt32());
            JsonElement split = snapshot.GetProperty("splits")[0];
            Assert.AreEqual(1, split.GetProperty("index").GetInt32());
            Assert.AreEqual(1_000, split.GetProperty("distanceM").GetInt32());
            Assert.AreEqual(300, split.GetProperty("activeSeconds").GetInt32());
            Assert.AreEqual(151, split.GetProperty("averageHeartRateBpm").GetInt32());
            JsonElement effort = snapshot.GetProperty("bestEfforts")[0];
            Assert.AreEqual(1_000, effort.GetProperty("distanceM").GetInt32());
            Assert.AreEqual(290, effort.GetProperty("seconds").GetInt32());
            Assert.AreEqual(300, effort.GetProperty("startOffsetSeconds").GetInt32());

            CardioSessionSummary listed = (await new CardioSessionQueries(reader).ListAsync(
                new DateOnly(2026, 11, 8), new DateOnly(2026, 11, 8), TimeZoneInfo.Utc, TestContext.CancellationToken)).Single();
            Assert.IsTrue(listed.TrackRecorded);
            Assert.AreEqual(31, listed.ElevationGainM);

            // A protocol-16 app does not know the fields and must update before it pulls.
            SyncChangeFeedPage old = await new SyncChangeFeed(reader).GetAsync(0, 200, SyncProtocol.ActivityAdjustmentVersion, TestContext.CancellationToken);
            Assert.IsTrue(old.UpgradeRequired);
            Assert.IsEmpty(old.Batches);
        }
        await Assert.ThrowsAsync<SyncUpgradeRequiredException>(() => ProcessAsync(connectionString, owner,
            Save(writer, 2, SyncProtocol.ActivityAdjustmentVersion, 1, Run(sessionId) with { Notes = "alt" })));

        await using AppDbContext foreign = PostgreSqlTestFixture.CreateContext(connectionString, other);
        Assert.IsNull(await new CardioSessionQueries(foreign).GetAsync(sessionId, TestContext.CancellationToken));
        Assert.IsEmpty(await new CardioSessionQueries(foreign).EarlierBestEffortsAsync(
            CardioActivityTypes.Running, Start.AddDays(1), TestContext.CancellationToken));
        Assert.IsEmpty((await new SyncChangeFeed(foreign).GetAsync(0, 200, SyncProtocol.CurrentVersion, TestContext.CancellationToken)).Batches);
    }

    [TestMethod]
    public async Task InvalidOrChangedGpsFieldsAreRejectedAndOlderSavesKeepThem()
    {
        (string connectionString, Guid owner, _) = await CreateDatabaseAsync();
        Guid writer = Guid.NewGuid();
        await RegisterClientAsync(connectionString, owner, writer);
        Guid sessionId = Guid.NewGuid();

        CardioSessionValidationException invalid = await Assert.ThrowsAsync<CardioSessionValidationException>(() =>
            ProcessAsync(connectionString, owner, Save(writer, 1, SyncProtocol.CurrentVersion, 0,
                Run(sessionId) with { ActivityType = CardioActivityTypes.Rowing, Splits = null, BestEfforts = null })));
        Assert.IsTrue(invalid.Errors.ContainsKey(nameof(CardioSessionValues.TrackRecorded)));
        CardioSessionValidationException wrongSplits = await Assert.ThrowsAsync<CardioSessionValidationException>(() =>
            ProcessAsync(connectionString, owner, Save(writer, 2, SyncProtocol.CurrentVersion, 0,
                Run(sessionId) with { DistanceKm = 3m })));
        Assert.IsTrue(wrongSplits.Errors.ContainsKey(nameof(CardioSessionValues.Splits)));
        Assert.AreEqual(0, await CountAsync(connectionString, owner));

        await ProcessAsync(connectionString, owner, Save(writer, 3, SyncProtocol.CurrentVersion, 0, Run(sessionId)));

        // Distance and track fields stay as recorded.
        CardioSessionValidationException distance = await Assert.ThrowsAsync<CardioSessionValidationException>(() =>
            ProcessAsync(connectionString, owner, Save(writer, 4, SyncProtocol.CurrentVersion, 1,
                Run(sessionId) with
                {
                    DistanceKm = 2.6m,
                    ElevationGainM = null,
                    ElevationLossM = null,
                    Splits = null,
                    BestEfforts = null,
                    TrackRecorded = null,
                })));
        Assert.IsTrue(distance.Errors.ContainsKey(nameof(CardioSessionValues.DistanceKm)));
        CardioSessionValidationException switchedOff = await Assert.ThrowsAsync<CardioSessionValidationException>(() =>
            ProcessAsync(connectionString, owner, Save(writer, 5, SyncProtocol.CurrentVersion, 1,
                Run(sessionId) with
                {
                    TrackRecorded = false,
                    ElevationGainM = null,
                    ElevationLossM = null,
                    Splits = null,
                    BestEfforts = null,
                })));
        Assert.IsTrue(switchedOff.Errors.ContainsKey(nameof(CardioSessionValues.TrackRecorded)));

        // A save without the fields (an older outbox entry) changes the notes and keeps the track fields.
        await ProcessAsync(connectionString, owner, Save(writer, 6, SyncProtocol.CurrentVersion, 1, Run(sessionId) with
        {
            Notes = "Am Fluss",
            TrackRecorded = null,
            ElevationGainM = null,
            ElevationLossM = null,
            Splits = null,
            BestEfforts = null,
        }));
        await using AppDbContext reader = PostgreSqlTestFixture.CreateContext(connectionString, owner);
        CardioSession stored = await reader.CardioSessions.AsNoTracking().SingleAsync(TestContext.CancellationToken);
        Assert.AreEqual("Am Fluss", stored.Notes);
        Assert.AreEqual(2, stored.Version);
        Assert.IsTrue(stored.TrackRecorded);
        Assert.AreEqual(31, stored.ElevationGainM);
        Assert.HasCount(3, stored.Splits!);
        Assert.HasCount(1, stored.BestEfforts!);
    }

    [TestMethod]
    public async Task DeletingASessionThroughSyncDeletesOnlyItsTrack()
    {
        (string connectionString, Guid owner, Guid other) = await CreateDatabaseAsync();
        Guid writer = Guid.NewGuid();
        Guid otherWriter = Guid.NewGuid();
        await RegisterClientAsync(connectionString, owner, writer);
        await RegisterClientAsync(connectionString, other, otherWriter);
        Guid sessionId = Guid.NewGuid();
        Guid otherSession = Guid.NewGuid();
        await ProcessAsync(connectionString, owner, Save(writer, 1, SyncProtocol.CurrentVersion, 0, Run(sessionId)));
        await ProcessAsync(connectionString, other, Save(otherWriter, 1, SyncProtocol.CurrentVersion, 0, Run(otherSession)));
        Assert.AreEqual(CardioTrackSaveResult.Saved, await SaveTrackAsync(connectionString, owner, sessionId));
        Assert.AreEqual(CardioTrackSaveResult.Saved, await SaveTrackAsync(connectionString, other, otherSession));
        // A track is only stored for an own session.
        Assert.AreEqual(CardioTrackSaveResult.SessionNotFound, await SaveTrackAsync(connectionString, other, sessionId));

        await ProcessAsync(connectionString, owner, Command(writer, 2, SyncProtocol.CurrentVersion, "deleteCardioSession",
            sessionId, 1, new { sessionId, baseVersion = 1 }));

        await using (AppDbContext reader = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            Assert.AreEqual(0, await reader.CardioTracks.CountAsync(TestContext.CancellationToken));
            Assert.IsNull(await new CardioTrackStore(reader, new CurrentUser(owner), TimeProvider.System)
                .GetAsync(sessionId, TestContext.CancellationToken));
        }
        await using AppDbContext foreign = PostgreSqlTestFixture.CreateContext(connectionString, other);
        CardioTrackValues? kept = await new CardioTrackStore(foreign, new CurrentUser(other), TimeProvider.System)
            .GetAsync(otherSession, TestContext.CancellationToken);
        Assert.IsNotNull(kept);
        Assert.AreEqual(2, kept.Count);
    }

    private async Task<CardioTrackSaveResult> SaveTrackAsync(string connectionString, Guid userId, Guid sessionId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        var store = new CardioTrackStore(context, new CurrentUser(userId), TimeProvider.System);
        return await store.SaveAsync(
            sessionId,
            new CardioTrackValues([0, 5_000], [52_520_000, 52_520_100], [13_405_000, 13_405_000], null),
            TestContext.CancellationToken);
    }

    private async Task<int> CountAsync(string connectionString, Guid userId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        return await context.CardioSessions.CountAsync(TestContext.CancellationToken);
    }

    private static CardioSessionValues Run(Guid id) => new(
        id,
        CardioActivityTypes.Running,
        Start,
        Start.AddMinutes(15),
        null,
        5,
        [140, 150],
        [],
        null,
        2.5m,
        null,
        null,
        null,
        TrackRecorded: true,
        ElevationGainM: 31,
        ElevationLossM: 28,
        Splits:
        [
            new CardioSplitValues(1, 1_000, 300, 20, 10, 151),
            new CardioSplitValues(2, 1_000, 300, 9, 18, 155),
            new CardioSplitValues(3, 500, 150, 2, null, null),
        ],
        BestEfforts: [new CardioBestEffortValues(1_000, 290, 300)]);

    private static ProcessSyncMutationCommand Save(Guid clientId, long sequence, int protocol, long baseVersion, CardioSessionValues session) =>
        Command(clientId, sequence, protocol, "saveCardioSession", session.SessionId, baseVersion, new { baseVersion, session });

    private static ProcessSyncMutationCommand Command(
        Guid clientId,
        long sequence,
        int protocol,
        string operation,
        Guid resourceId,
        long baseVersion,
        object payload) => new(
        Guid.NewGuid(),
        new CanonicalMutationContent(
            protocol,
            clientId,
            sequence,
            operation,
            [new CanonicalResourceVersion("CardioSession", resourceId, baseVersion)],
            null,
            JsonSerializer.SerializeToElement(payload, JsonOptions)));

    private async Task ProcessAsync(string connectionString, Guid userId, ProcessSyncMutationCommand command)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        var user = new CurrentUser(userId);
        var processor = new SyncMutationProcessor(context, user, new SyncMutationExecutor(context, user, TimeProvider.System), TimeProvider.System);
        await processor.ProcessAsync(command, TestContext.CancellationToken);
    }

    private static async Task RegisterClientAsync(string connectionString, Guid userId, Guid clientId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        context.SyncClients.Add(new SyncClient
        {
            Id = clientId,
            DisplayName = "Test device",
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

    private static async Task<(string ConnectionString, Guid Owner, Guid Other)> CreateDatabaseAsync()
    {
        string connectionString = await PostgreSqlTestFixture.CreateMigratedDatabaseAsync();
        Guid owner = Guid.NewGuid();
        Guid other = Guid.NewGuid();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString);
        context.Users.AddRange(User(owner), User(other));
        await context.SaveChangesAsync();
        return (connectionString, owner, other);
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

    private sealed record CurrentUser(Guid Value) : IUserContext
    {
        Guid? IUserContext.UserId => Value;
    }
}
