using System.Text.Json;
using Gainer.Api.Composition;
using Gainer.Api.Controllers;
using Gainer.Contracts.Sync;
using Gainer.Core.Feedback;
using Gainer.Core.Memory;
using Gainer.Core.Sync;
using Gainer.Core.Training;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;
using Microsoft.EntityFrameworkCore;

namespace Gainer.IntegrationTests;

[TestClass]
public sealed class AccountDataExportTests
{
    public TestContext TestContext { get; set; } = null!;

    private static readonly string[] ExpectedUserMemoryCategories = ["equipment", "exercisePreference"];
    private static readonly JsonSerializerOptions WebJson = new(JsonSerializerDefaults.Web);
    private static readonly int[] TrackOffsets = [0, 5_000];
    private static readonly int[] TrackLatitudes = [52_520_000, 52_520_100];
    private static readonly int[] TrackLongitudes = [13_405_000, 13_405_000];
    private static readonly int?[] TrackAltitudes = [341, null];

    [TestMethod]
    public async Task ExportHoldsTheNewestStateOfEveryExistingResourceOfTheCurrentUserOnly()
    {
        (string connectionString, Guid firstUser, Guid secondUser) = await CreateDatabaseAsync();
        Guid workout = Guid.NewGuid();
        Guid checkIn = Guid.NewGuid();
        Guid deletedDay = Guid.NewGuid();
        Guid recreatedDay = Guid.NewGuid();
        Guid foreignWorkout = Guid.NewGuid();

        await AddBatchAsync(connectionString, firstUser, 1,
            Upsert("Workout", workout, 1, "{\"title\":\"first-v1\"}"),
            Upsert("DailyCheckIn", checkIn, 1, "{\"weightKg\":82.5}"),
            Upsert("NutritionDay", deletedDay, 1, "{\"day\":\"deleted\"}"),
            Upsert("NutritionDay", recreatedDay, 1, "{\"day\":\"old\"}"));
        await AddBatchAsync(connectionString, firstUser, 2,
            Upsert("Workout", workout, 2, "{\"title\":\"first-v2\"}"),
            Tombstone("NutritionDay", deletedDay, 2),
            Tombstone("NutritionDay", recreatedDay, 2));
        // Hard-deleted resources recreated under the same id restart at version 1.
        await AddBatchAsync(connectionString, firstUser, 3,
            Upsert("NutritionDay", recreatedDay, 1, "{\"day\":\"recreated\"}"));
        await AddBatchAsync(connectionString, secondUser, 1,
            Upsert("Workout", foreignWorkout, 5, "{\"title\":\"second-private\"}"));

        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, firstUser);
        AccountDataExport export = await new AccountDataExportQuery(context).ExportAsync(TestContext.CancellationToken);

        Assert.AreEqual(3, export.AsOfRevision);
        Assert.AreSequenceEqual(
            new[] { workout, checkIn, recreatedDay }, export.Resources.Select(item => item.ResourceId).ToArray(), SequenceOrder.InAnyOrder);
        AccountExportResource newestWorkout = export.Resources.Single(item => item.ResourceId == workout);
        Assert.AreEqual(2, newestWorkout.Version);
        Assert.AreEqual("first-v2", newestWorkout.Snapshot.GetProperty("title").GetString());
        Assert.AreEqual(
            "recreated",
            export.Resources.Single(item => item.ResourceId == recreatedDay).Snapshot.GetProperty("day").GetString());
        Assert.DoesNotContain(item => item.Snapshot.GetRawText().Contains("second-private", StringComparison.Ordinal), export.Resources);
        Assert.AreSequenceEqual(
            export.Resources.OrderBy(item => item.ResourceType, StringComparer.Ordinal).ThenBy(item => item.ResourceId)
                .Select(item => item.ResourceId).ToArray(), export.Resources.Select(item => item.ResourceId).ToArray());

        await using AppDbContext foreign = PostgreSqlTestFixture.CreateContext(connectionString, secondUser);
        AccountDataExport secondExport = await new AccountDataExportQuery(foreign).ExportAsync(TestContext.CancellationToken);
        Assert.AreEqual(1, secondExport.AsOfRevision);
        Assert.AreEqual(foreignWorkout, secondExport.Resources.Single().ResourceId);
    }

    [TestMethod]
    public async Task ExportOfAnAccountWithoutChangesIsEmpty()
    {
        (string connectionString, Guid firstUser, _) = await CreateDatabaseAsync();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, firstUser);
        AccountDataExport export = await new AccountDataExportQuery(context).ExportAsync(TestContext.CancellationToken);
        Assert.AreEqual(0, export.AsOfRevision);
        Assert.IsEmpty(export.Resources);
        Assert.IsEmpty(export.UserMemories);
        Assert.IsEmpty(export.CardioTracks);
    }

    [TestMethod]
    public async Task ExportHoldsTheUserMemoryOfTheCurrentUserOnly()
    {
        (string connectionString, Guid firstUser, Guid secondUser) = await CreateDatabaseAsync();
        UserMemoryEntry older = UserMemory(UserMemoryCategory.Equipment, "Kurzhanteln bis 24 kg", new DateTime(2026, 11, 1, 8, 0, 0, DateTimeKind.Utc));
        UserMemoryEntry newer = UserMemory(UserMemoryCategory.ExercisePreference, "Mag keine Kniebeugen", new DateTime(2026, 11, 2, 8, 0, 0, DateTimeKind.Utc));
        newer.Version = 2;
        await AddUserMemoriesAsync(connectionString, firstUser, newer, older);
        await AddUserMemoriesAsync(connectionString, secondUser,
            UserMemory(UserMemoryCategory.Health, "second-private", new DateTime(2026, 11, 3, 8, 0, 0, DateTimeKind.Utc)));

        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, firstUser);
        AccountDataExport export = await new AccountDataExportQuery(context).ExportAsync(TestContext.CancellationToken);

        Assert.AreSequenceEqual(new[] { older.Id, newer.Id }, export.UserMemories.Select(item => item.Id).ToArray());
        Assert.AreEqual(2, export.UserMemories[1].Version);
        Assert.DoesNotContain(item => item.Text == "second-private", export.UserMemories);

        var controller = new AccountExportController(new AccountDataExportQuery(context), TimeProvider.System)
        {
            ControllerContext = new ControllerContext { HttpContext = new DefaultHttpContext() },
        };
        ActionResult<AccountExportResponse> action = await controller.Get(TestContext.CancellationToken);
        AccountExportResponse response = (AccountExportResponse)((OkObjectResult)action.Result!).Value!;
        Assert.AreEqual(3, response.SchemaVersion);
        Assert.AreSequenceEqual(
            ExpectedUserMemoryCategories, response.UserMemories!.Select(item => item.Category).ToArray());
        string json = JsonSerializer.Serialize(response, WebJson);
        Assert.Contains("\"userMemories\":[", json);
        Assert.Contains("Mag keine Kniebeugen", json);
        Assert.DoesNotContain("second-private", json);

        await using AppDbContext foreign = PostgreSqlTestFixture.CreateContext(connectionString, secondUser);
        AccountDataExport secondExport = await new AccountDataExportQuery(foreign).ExportAsync(TestContext.CancellationToken);
        Assert.AreEqual("second-private", secondExport.UserMemories.Single().Text);
    }

    [TestMethod]
    public async Task ExportHoldsTheFeedbackOfTheCurrentUserOnlyWithoutAdminData()
    {
        (string connectionString, Guid firstUser, Guid secondUser) = await CreateDatabaseAsync();
        DateTime arrived = new(2026, 11, 4, 8, 0, 0, DateTimeKind.Utc);
        await AddFeedbackAsync(connectionString, firstUser, new FeedbackEntry
        {
            Id = Guid.NewGuid(),
            Category = FeedbackCategory.Wish,
            Area = "Training",
            Text = "Dunkelmodus bitte",
            Source = FeedbackSource.Mcp,
            Client = "Claude",
            Status = FeedbackStatus.Seen,
            CreatedAtUtc = arrived,
            StatusChangedAtUtc = arrived.AddDays(1),
        });
        await AddFeedbackAsync(connectionString, secondUser, new FeedbackEntry
        {
            Id = Guid.NewGuid(),
            Category = FeedbackCategory.Bug,
            Text = "second-feedback",
            Source = FeedbackSource.App,
            Status = FeedbackStatus.New,
            CreatedAtUtc = arrived,
            StatusChangedAtUtc = arrived,
        });

        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, firstUser);
        var controller = new AccountExportController(new AccountDataExportQuery(context), TimeProvider.System)
        {
            ControllerContext = new ControllerContext { HttpContext = new DefaultHttpContext() },
        };
        ActionResult<AccountExportResponse> action = await controller.Get(TestContext.CancellationToken);
        AccountExportResponse response = (AccountExportResponse)((OkObjectResult)action.Result!).Value!;
        FeedbackExportResponse feedback = response.Feedback!.Single();
        Assert.AreEqual(new FeedbackExportResponse("wish", "Training", "mcp", "Dunkelmodus bitte", "seen", arrived), feedback);
        string json = JsonSerializer.Serialize(response, WebJson);
        Assert.Contains("\"feedback\":[", json);
        Assert.DoesNotContain("second-feedback", json);
        Assert.DoesNotContain("Claude", json);
        Assert.DoesNotContain("@example", json);
    }

    [TestMethod]
    public async Task ExportHoldsTheGpsTracksOfTheCurrentUserOnlyWithoutDeletedSessions()
    {
        (string connectionString, Guid firstUser, Guid secondUser) = await CreateDatabaseAsync();
        DateTime started = new(2026, 11, 5, 7, 0, 0, DateTimeKind.Utc);
        CardioSession run = TrackedRun(started);
        CardioSession deletedRun = TrackedRun(started.AddDays(1));
        CardioSession foreignRun = TrackedRun(started);
        await AddTrackedRunAsync(connectionString, firstUser, run, TrackAltitudes);
        await AddTrackedRunAsync(connectionString, firstUser, deletedRun, null);
        await AddTrackedRunAsync(connectionString, secondUser, foreignRun, null);
        await using (AppDbContext deleting = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            deleting.CardioSessions.Remove(await deleting.CardioSessions.SingleAsync(
                item => item.Id == deletedRun.Id, TestContext.CancellationToken));
            await deleting.SaveChangesAsync(TestContext.CancellationToken);
        }

        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, firstUser);
        var controller = new AccountExportController(new AccountDataExportQuery(context), TimeProvider.System)
        {
            ControllerContext = new ControllerContext { HttpContext = new DefaultHttpContext() },
        };
        ActionResult<AccountExportResponse> action = await controller.Get(TestContext.CancellationToken);
        AccountExportResponse response = (AccountExportResponse)((OkObjectResult)action.Result!).Value!;

        Assert.AreEqual(3, response.SchemaVersion);
        CardioTrackExportResponse track = response.CardioTracks!.Single();
        Assert.AreEqual(run.Id, track.SessionId);
        Assert.AreSequenceEqual(TrackOffsets, track.OffsetsMs.ToArray());
        Assert.AreSequenceEqual(TrackLatitudes, track.LatitudesE6.ToArray());
        Assert.AreSequenceEqual(TrackLongitudes, track.LongitudesE6.ToArray());
        Assert.AreSequenceEqual(TrackAltitudes, track.AltitudesDm!.ToArray());
        string json = JsonSerializer.Serialize(response, WebJson);
        Assert.Contains("\"cardioTracks\":[{\"sessionId\":", json);
        Assert.DoesNotContain(foreignRun.Id.ToString(), json);
        Assert.DoesNotContain(deletedRun.Id.ToString(), json);

        await using AppDbContext foreign = PostgreSqlTestFixture.CreateContext(connectionString, secondUser);
        AccountDataExport secondExport = await new AccountDataExportQuery(foreign).ExportAsync(TestContext.CancellationToken);
        CardioTrackExportItem foreignTrack = secondExport.CardioTracks.Single();
        Assert.AreEqual(foreignRun.Id, foreignTrack.SessionId);
        Assert.IsNull(foreignTrack.AltitudesDm);
    }

    [TestMethod]
    public async Task ControllerReturnsVersionedFileWithResources()
    {
        (string connectionString, Guid firstUser, _) = await CreateDatabaseAsync();
        Guid workout = Guid.NewGuid();
        await AddBatchAsync(connectionString, firstUser, 1, Upsert("Workout", workout, 1, "{\"title\":\"push\"}"));
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, firstUser);
        var time = new FixedTimeProvider(new DateTimeOffset(2026, 10, 24, 18, 0, 0, TimeSpan.Zero));
        var controller = new AccountExportController(new AccountDataExportQuery(context), time)
        {
            ControllerContext = new ControllerContext { HttpContext = new DefaultHttpContext() },
        };

        ActionResult<AccountExportResponse> action = await controller.Get(TestContext.CancellationToken);

        AccountExportResponse response = (AccountExportResponse)((OkObjectResult)action.Result!).Value!;
        Assert.AreEqual(AccountExportFormat.Name, response.Format);
        Assert.AreEqual(AccountExportFormat.SchemaVersion, response.SchemaVersion);
        Assert.AreEqual(SyncProtocol.CurrentVersion, response.SyncProtocolVersion);
        Assert.AreEqual(1, response.AsOfRevision);
        Assert.AreEqual(time.GetUtcNow(), response.ExportedAtUtc);
        Assert.AreEqual(workout, response.Resources.Single().ResourceId);
        Assert.AreEqual(
            "attachment; filename=\"gainer-export-2026-10-24.json\"",
            controller.Response.Headers.ContentDisposition.ToString());
    }

    [TestMethod]
    public void EndpointRequiresAuthenticationAndItsOwnRateLimit()
    {
        Assert.IsNotNull(typeof(AccountExportController).GetCustomAttributes(typeof(AuthorizeAttribute), inherit: true).SingleOrDefault());
        var limit = (EnableRateLimitingAttribute)typeof(AccountExportController)
            .GetCustomAttributes(typeof(EnableRateLimitingAttribute), inherit: true).Single();
        Assert.AreEqual(ApiConstants.AccountExportRateLimitPolicy, limit.PolicyName);
        Assert.IsEmpty(typeof(AccountExportController).GetMethod(nameof(AccountExportController.Get))!
            .GetParameters().Where(parameter => parameter.ParameterType != typeof(CancellationToken)));
    }

    private static ChangeItem Upsert(string type, Guid id, long version, string snapshot) => new()
    {
        Id = Guid.NewGuid(),
        ResourceType = type,
        ResourceId = id,
        ResourceVersion = version,
        SnapshotJson = snapshot,
    };

    private static ChangeItem Tombstone(string type, Guid id, long version) => new()
    {
        Id = Guid.NewGuid(),
        ResourceType = type,
        ResourceId = id,
        ResourceVersion = version,
        IsTombstone = true,
    };

    private static UserMemoryEntry UserMemory(UserMemoryCategory category, string text, DateTime createdAtUtc) => new()
    {
        Id = Guid.NewGuid(),
        Category = category,
        Text = text,
        CreatedAtUtc = createdAtUtc,
        UpdatedAtUtc = createdAtUtc,
        Version = 1,
    };

    private static CardioSession TrackedRun(DateTime startedAtUtc) => new()
    {
        Id = Guid.NewGuid(),
        ActivityType = CardioActivityTypes.Running,
        StartedAtUtc = startedAtUtc,
        EndedAtUtc = startedAtUtc.AddMinutes(1),
        SampleIntervalSeconds = 5,
        HeartRateBpm = [120],
        DistanceKm = 0.011m,
        TrackRecorded = true,
        CreatedAtUtc = startedAtUtc,
        UpdatedAtUtc = startedAtUtc,
        Version = 1,
    };

    private async Task AddTrackedRunAsync(string connectionString, Guid userId, CardioSession session, int?[]? altitudes)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        context.CardioSessions.Add(session);
        context.CardioTracks.Add(new CardioTrack
        {
            SessionId = session.Id,
            OffsetsMs = TrackOffsets,
            LatitudesE6 = TrackLatitudes,
            LongitudesE6 = TrackLongitudes,
            AltitudesDm = altitudes,
            CreatedAtUtc = session.EndedAtUtc,
        });
        await context.SaveChangesAsync(TestContext.CancellationToken);
    }

    private async Task AddFeedbackAsync(string connectionString, Guid userId, FeedbackEntry entry)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        context.FeedbackEntries.Add(entry);
        await context.SaveChangesAsync(TestContext.CancellationToken);
    }

    private async Task AddUserMemoriesAsync(string connectionString, Guid userId, params UserMemoryEntry[] memories)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        context.UserMemoryEntries.AddRange(memories);
        await context.SaveChangesAsync(TestContext.CancellationToken);
    }

    private async Task AddBatchAsync(string connectionString, Guid userId, long revision, params ChangeItem[] items)
    {
        Guid batchId = Guid.NewGuid();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        context.ChangeBatches.Add(new ChangeBatch { Id = batchId, Revision = revision, CreatedAtUtc = DateTime.UtcNow });
        context.ChangeItems.AddRange(items.Select((item, position) => new ChangeItem
        {
            Id = item.Id,
            BatchId = batchId,
            Position = position,
            ResourceType = item.ResourceType,
            ResourceId = item.ResourceId,
            ResourceVersion = item.ResourceVersion,
            IsTombstone = item.IsTombstone,
            SnapshotJson = item.SnapshotJson,
        }));
        await context.SaveChangesAsync(TestContext.CancellationToken);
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
        EmailConfirmed = true,
        IsActive = true,
        SecurityStamp = Guid.NewGuid().ToString("N"),
        ConcurrencyStamp = Guid.NewGuid().ToString("N"),
    };

    private sealed class FixedTimeProvider(DateTimeOffset utcNow) : TimeProvider
    {
        public override DateTimeOffset GetUtcNow() => utcNow;
    }
}
