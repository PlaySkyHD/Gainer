using System.Xml.Linq;
using Gainer.Core.Integrations;
using Gainer.Core.Security;
using Gainer.Core.Training;
using Gainer.Infrastructure.Integrations;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.DataProtection;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Caching.Memory;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging.Abstractions;
using Microsoft.Extensions.Options;

namespace Gainer.IntegrationTests;

[TestClass]
public sealed class StravaExportTests
{
    private const long Athlete = 4242;
    private static readonly DateTime Connected = DateTime.UtcNow.AddDays(-10);
    private readonly FakeStrava strava = new();
    private readonly MutableTime time = new(DateTime.UtcNow.AddHours(1));
    private readonly IDataProtectionProvider dataProtection = new EphemeralDataProtectionProvider();
    private readonly MemoryCache usedStates = new(new MemoryCacheOptions());

    [TestCleanup]
    public void DisposeCache() => usedStates.Dispose();

    [TestMethod]
    public async Task CardioIsUploadedOnceAndCompletedAfterProcessing()
    {
        (string db, Guid user, Guid _) = await CreateDatabaseAsync();
        await ConnectAsync(db, user);
        Guid sessionId = await AddCardioAsync(db, user, Connected.AddDays(1));
        strava.Upload = _ => new StravaUploadState(77, null, null, null);

        await RunAsync(db, user);

        Assert.HasCount(1, strava.Uploads);
        Assert.AreEqual($"gainer-cardio-{sessionId:N}", strava.Uploads[0].ExternalId);
        StravaExport processing = await SingleExportAsync(db, user);
        Assert.AreEqual(StravaExportStatus.Processing, processing.Status);
        Assert.AreEqual(77, processing.UploadId);

        strava.Poll = id => new StravaUploadState(id, 9001, null, null);
        time.Advance(TimeSpan.FromSeconds(10));
        await RunAsync(db, user);
        StravaExport completed = await SingleExportAsync(db, user);
        Assert.AreEqual(StravaExportStatus.Completed, completed.Status);
        Assert.AreEqual(9001, completed.ActivityId);

        time.Advance(TimeSpan.FromMinutes(10));
        await RunAsync(db, user);
        Assert.HasCount(1, strava.Uploads, "A completed record is never sent again.");
        Assert.IsEmpty(strava.SportTypes, "Cardio keeps the type from the file.");
    }

    [TestMethod]
    public async Task RowingIsRetypedAfterTheUploadAndAfterAProcessingCheck()
    {
        (string db, Guid user, Guid _) = await CreateDatabaseAsync();
        await ConnectAsync(db, user);
        await AddCardioAsync(db, user, Connected.AddDays(1), CardioActivityTypes.Rowing);
        strava.Upload = _ => new StravaUploadState(78, null, null, null);

        await RunAsync(db, user);
        Assert.HasCount(1, strava.Uploads);
        Assert.IsEmpty(strava.SportTypes, "The type is set once the activity exists.");

        strava.Poll = id => new StravaUploadState(id, 9002, null, null);
        time.Advance(TimeSpan.FromSeconds(10));
        await RunAsync(db, user);

        Assert.AreEqual((9002L, "Rowing"), strava.SportTypes.Single());
        Assert.AreEqual(StravaExportStatus.Completed, (await SingleExportAsync(db, user)).Status);
    }

    [TestMethod]
    public async Task GpsSessionWaitsForItsTrackAndGoesOutWithPositions()
    {
        (string db, Guid user, Guid _) = await CreateDatabaseAsync();
        await ConnectAsync(db, user);
        DateTime ended = time.Now.AddDays(-2);
        Guid sessionId = await AddCardioAsync(db, user, ended, CardioActivityTypes.Running, trackRecorded: true);
        strava.Upload = _ => new StravaUploadState(79, 9003, null, null);

        await RunAsync(db, user);

        Assert.IsEmpty(strava.Uploads, "The session waits for its track.");
        StravaExport waiting = await SingleExportAsync(db, user);
        Assert.AreEqual(StravaExportStatus.Pending, waiting.Status);
        Assert.AreEqual(0, waiting.Attempts);
        Assert.IsNull(waiting.LastErrorCode);
        AssertNear(time.Now + StravaExportProcessor.TrackCheckDelay, waiting.NextAttemptAtUtc);

        time.Advance(StravaExportProcessor.TrackCheckDelay);
        await RunAsync(db, user);
        Assert.IsEmpty(strava.Uploads, "Still no track.");

        await AddTrackAsync(db, user, sessionId);
        time.Advance(StravaExportProcessor.TrackCheckDelay);
        await RunAsync(db, user);

        RecordedUpload upload = strava.Uploads.Single();
        XNamespace tcx = "http://www.garmin.com/xmlschemas/TrainingCenterDatabase/v2";
        XElement[] points = XDocument.Load(new MemoryStream(upload.TcxFile)).Descendants(tcx + "Trackpoint").ToArray();
        Assert.HasCount(2, points);
        Assert.AreEqual("52.520100", points[1].Element(tcx + "Position")!.Element(tcx + "LatitudeDegrees")!.Value);
        Assert.AreEqual(StravaExportStatus.Completed, (await SingleExportAsync(db, user)).Status);
        Assert.AreEqual((9003L, "Run"), strava.SportTypes.Single());
    }

    [TestMethod]
    public async Task GpsSessionGoesOutWithoutPositionsSevenDaysAfterItsEnd()
    {
        (string db, Guid user, Guid _) = await CreateDatabaseAsync();
        await ConnectAsync(db, user);
        DateTime ended = time.Now - StravaExportProcessor.TrackWaitLimit + TimeSpan.FromMinutes(10);
        await AddCardioAsync(db, user, ended, CardioActivityTypes.OutdoorCycling, trackRecorded: true);
        strava.Upload = _ => new StravaUploadState(80, 9004, null, null);

        await RunAsync(db, user);

        Assert.IsEmpty(strava.Uploads);
        AssertNear(ended + StravaExportProcessor.TrackWaitLimit, (await SingleExportAsync(db, user)).NextAttemptAtUtc);

        time.Advance(TimeSpan.FromMinutes(10));
        await RunAsync(db, user);

        RecordedUpload upload = strava.Uploads.Single();
        XNamespace tcx = "http://www.garmin.com/xmlschemas/TrainingCenterDatabase/v2";
        XDocument document = XDocument.Load(new MemoryStream(upload.TcxFile));
        Assert.IsEmpty(document.Descendants(tcx + "Position"));
        Assert.AreEqual("Biking", document.Descendants(tcx + "Activity").Single().Attribute("Sport")!.Value);
        Assert.AreEqual((9004L, "Ride"), strava.SportTypes.Single());
    }

    [TestMethod]
    public async Task RecentlyChangedRecordsWaitUntilSettled()
    {
        (string db, Guid user, Guid _) = await CreateDatabaseAsync();
        await ConnectAsync(db, user);
        await AddCardioAsync(db, user, time.Now.AddSeconds(-30));
        strava.Upload = _ => new StravaUploadState(1, 2, null, null);

        await RunAsync(db, user);
        Assert.IsEmpty(strava.Uploads);

        time.Advance(TimeSpan.FromMinutes(3));
        await RunAsync(db, user);
        Assert.HasCount(1, strava.Uploads);
    }

    [TestMethod]
    public async Task DuplicateUploadCountsAsCompleted()
    {
        (string db, Guid user, Guid _) = await CreateDatabaseAsync();
        await ConnectAsync(db, user);
        await AddCardioAsync(db, user, Connected.AddDays(1));
        strava.Upload = _ => new StravaUploadState(5, null, "x.tcx duplicate of activity 42", 42);

        await RunAsync(db, user);

        StravaExport export = await SingleExportAsync(db, user);
        Assert.AreEqual(StravaExportStatus.Completed, export.Status);
        Assert.AreEqual(42, export.ActivityId);
    }

    [TestMethod]
    public async Task UnavailableStravaIsRetriedWithBackoffAndThenFails()
    {
        (string db, Guid user, Guid _) = await CreateDatabaseAsync();
        await ConnectAsync(db, user);
        await AddCardioAsync(db, user, Connected.AddDays(1));
        strava.Upload = _ => throw new StravaApiException(StravaFailure.Transient, "503", 503);

        await RunAsync(db, user);

        StravaExport export = await SingleExportAsync(db, user);
        Assert.AreEqual(StravaExportStatus.Pending, export.Status);
        Assert.AreEqual(1, export.Attempts);
        Assert.AreEqual("strava_unavailable", export.LastErrorCode);
        Assert.IsGreaterThan(time.Now, export.NextAttemptAtUtc);

        for (int attempt = 2; attempt <= StravaExportProcessor.MaximumAttempts; attempt++)
        {
            time.Advance(TimeSpan.FromHours(2));
            await RunAsync(db, user);
        }
        Assert.AreEqual(StravaExportStatus.Failed, (await SingleExportAsync(db, user)).Status);
        Assert.HasCount(StravaExportProcessor.MaximumAttempts, strava.Uploads);
    }

    [TestMethod]
    public async Task RejectedRefreshMarksTheConnectionForReconnect()
    {
        (string db, Guid user, Guid _) = await CreateDatabaseAsync();
        await ConnectAsync(db, user, expiresAtUtc: time.Now.AddMinutes(-1));
        await AddCardioAsync(db, user, Connected.AddDays(1));
        strava.Refresh = _ => throw new StravaApiException(StravaFailure.Unauthorized, "400", 400);

        await RunAsync(db, user);

        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(db, user);
        Assert.IsTrue((await context.StravaConnections.SingleAsync(TestContext.CancellationToken)).NeedsReconnect);
        Assert.IsEmpty(strava.Uploads);
        Assert.IsTrue((await Service(context, user).GetStatusAsync(TestContext.CancellationToken)).NeedsReconnect);
        StravaIntegrationException blocked = await Assert.ThrowsExactlyAsync<StravaIntegrationException>(() =>
            Service(context, user).RequestExportAsync(StravaExportKind.Cardio, Guid.NewGuid(), TestContext.CancellationToken));
        Assert.AreEqual(StravaIntegrationException.NeedsReconnect, blocked.Code);
    }

    [TestMethod]
    public async Task RefreshedTokensAreStoredEncrypted()
    {
        (string db, Guid user, Guid _) = await CreateDatabaseAsync();
        await ConnectAsync(db, user, expiresAtUtc: time.Now.AddMinutes(1));
        await AddCardioAsync(db, user, Connected.AddDays(1));
        strava.Refresh = _ => new StravaTokens("new-access", "new-refresh", time.Now.AddHours(6), null, null);
        strava.Upload = _ => new StravaUploadState(1, 2, null, null);

        await RunAsync(db, user);

        Assert.AreEqual("new-access", strava.Uploads.Single().AccessToken);
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(db, user);
        StravaConnection connection = await context.StravaConnections.SingleAsync(TestContext.CancellationToken);
        Assert.DoesNotContain("new-access", connection.ProtectedAccessToken);
        Assert.DoesNotContain("new-refresh", connection.ProtectedRefreshToken);
        Assert.IsLessThan(1, Math.Abs((time.Now.AddHours(6) - connection.AccessTokenExpiresAtUtc).TotalSeconds));
    }

    [TestMethod]
    public async Task OnlySwitchedOnKindsAfterSwitchingOnAreExported()
    {
        (string db, Guid user, Guid _) = await CreateDatabaseAsync();
        await ConnectAsync(db, user);
        await AddCardioAsync(db, user, Connected.AddDays(-1));
        await AddWorkoutAsync(db, user, Connected.AddDays(1));
        strava.Upload = _ => new StravaUploadState(1, 100 + strava.Uploads.Count, null, null);

        await RunAsync(db, user);
        Assert.IsEmpty(strava.Uploads, "Cardio before connecting and strength while off stay local.");

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(db, user))
        {
            StravaStatus status = await Service(context, user).UpdateSettingsAsync(exportCardio: true, exportStrength: true, TestContext.CancellationToken);
            Assert.IsTrue(status.ExportStrength);
            Assert.IsTrue(status.ExportCardio);
        }
        Guid newWorkout = await AddWorkoutAsync(db, user, time.Now.AddMinutes(1));
        time.Advance(TimeSpan.FromMinutes(10));
        await RunAsync(db, user);

        Assert.HasCount(1, strava.Uploads);
        Assert.AreEqual($"gainer-strength-{newWorkout:N}", strava.Uploads[0].ExternalId);
        Assert.AreEqual("Bankdrücken: 3 × 8 · 80 kg", strava.Uploads[0].Description);
        Assert.AreEqual((101L, "WeightTraining"), strava.SportTypes.Single());
    }

    [TestMethod]
    public async Task ManualExportSendsOlderRecordsButNotForeignOnes()
    {
        (string db, Guid first, Guid second) = await CreateDatabaseAsync();
        await ConnectAsync(db, first);
        Guid older = await AddCardioAsync(db, first, Connected.AddDays(-3));
        Guid foreign = await AddCardioAsync(db, second, Connected.AddDays(1));
        strava.Upload = _ => new StravaUploadState(1, 55, null, null);

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(db, first))
        {
            StravaIntegrationService service = Service(context, first);
            StravaIntegrationException foreignRequest = await Assert.ThrowsExactlyAsync<StravaIntegrationException>(() =>
                service.RequestExportAsync(StravaExportKind.Cardio, foreign, TestContext.CancellationToken));
            Assert.AreEqual(StravaIntegrationException.ResourceNotFound, foreignRequest.Code);
            Assert.IsNull(await service.GetExportAsync(StravaExportKind.Cardio, foreign, TestContext.CancellationToken));

            StravaExportState queued = await service.RequestExportAsync(StravaExportKind.Cardio, older, TestContext.CancellationToken);
            Assert.AreEqual(StravaExportStatus.Pending, queued.Status);
        }
        await RunAsync(db, first);
        await RunAsync(db, second);

        Assert.AreEqual($"gainer-cardio-{older:N}", strava.Uploads.Single().ExternalId);
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(db, first))
        {
            StravaExportState? state = await Service(context, first).GetExportAsync(StravaExportKind.Cardio, older, TestContext.CancellationToken);
            Assert.AreEqual(StravaExportStatus.Completed, state?.Status);
            Assert.AreEqual(55, state?.ActivityId);
        }
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(db, second))
        {
            Assert.AreEqual(0, await context.StravaExports.CountAsync(TestContext.CancellationToken));
            Assert.IsFalse((await Service(context, second).GetStatusAsync(TestContext.CancellationToken)).Connected);
        }
    }

    [TestMethod]
    public async Task SessionsImportedFromAppleHealthAreNeverExported()
    {
        (string db, Guid user, Guid _) = await CreateDatabaseAsync();
        await ConnectAsync(db, user);
        Guid recorded = await AddCardioAsync(db, user, Connected.AddDays(1));
        Guid imported = await AddCardioAsync(db, user, Connected.AddDays(2), source: CardioSessionSources.HealthKit);
        // Queued before the session turned out to be imported (e.g. an older app re-saved it meanwhile).
        Guid queuedImport = await AddCardioAsync(db, user, Connected.AddDays(3), source: CardioSessionSources.HealthKit);
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(db, user))
        {
            context.StravaExports.Add(new StravaExport
            {
                Id = Guid.NewGuid(),
                Kind = StravaExportKind.Cardio,
                ResourceId = queuedImport,
                AthleteId = Athlete,
                Status = StravaExportStatus.Pending,
                NextAttemptAtUtc = time.Now,
                CreatedAtUtc = time.Now,
                UpdatedAtUtc = time.Now,
            });
            await context.SaveChangesAsync(TestContext.CancellationToken);
        }
        strava.Upload = _ => new StravaUploadState(1, 55, null, null);

        await RunAsync(db, user);

        Assert.AreEqual($"gainer-cardio-{recorded:N}", strava.Uploads.Single().ExternalId);
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(db, user))
        {
            StravaExport export = await context.StravaExports.AsNoTracking().SingleAsync(TestContext.CancellationToken);
            Assert.AreEqual(recorded, export.ResourceId);

            StravaIntegrationService service = Service(context, user);
            StravaIntegrationException manual = await Assert.ThrowsExactlyAsync<StravaIntegrationException>(() =>
                service.RequestExportAsync(StravaExportKind.Cardio, imported, TestContext.CancellationToken));
            Assert.AreEqual(StravaIntegrationException.ResourceImported, manual.Code);
            Assert.AreEqual(409, manual.StatusCode);
            Assert.IsNull(await service.GetExportAsync(StravaExportKind.Cardio, imported, TestContext.CancellationToken));
        }

        time.Advance(TimeSpan.FromMinutes(10));
        await RunAsync(db, user);
        Assert.HasCount(1, strava.Uploads);
    }

    [TestMethod]
    public async Task SessionsLoggedAfterwardsAreSentOnlyOnRequestAsManualActivities()
    {
        (string db, Guid user, Guid _) = await CreateDatabaseAsync();
        await ConnectAsync(db, user);
        Guid recorded = await AddCardioAsync(db, user, Connected.AddDays(1));
        Guid run = await AddCardioAsync(db, user, Connected.AddDays(2), CardioActivityTypes.Running, CardioSessionSources.Manual,
            session =>
            {
                session.HeartRateBpm = [];
                session.SourceName = "Claude";
                session.DistanceKm = 5m;
                session.AverageHeartRateBpm = 140;
                session.Notes = "Locker";
            });
        Guid bike = await AddCardioAsync(db, user, Connected.AddDays(3), CardioActivityTypes.IndoorCycling,
            CardioSessionSources.Manual, session => session.HeartRateBpm = []);
        strava.Upload = _ => new StravaUploadState(1, 55, null, null);

        // The worker sends only the session recorded in Gainer: a logged one may already be on Strava.
        await RunAsync(db, user);
        Assert.AreEqual($"gainer-cardio-{recorded:N}", strava.Uploads.Single().ExternalId);
        Assert.IsEmpty(strava.Created);
        Assert.AreEqual(recorded, (await SingleExportAsync(db, user)).ResourceId);

        // Sent on request, it becomes a manual activity without a file; a refusal such as the rate limit created
        // nothing, so the entry waits for the pause like an upload.
        await RequestCardioExportAsync(db, user, run);
        strava.CreateActivity = _ => throw new StravaApiException(StravaFailure.RateLimited, "429", 429);
        time.Advance(TimeSpan.FromMinutes(1));
        await RunAsync(db, user);
        StravaExport waiting = await ExportOfAsync(db, user, run);
        Assert.AreEqual((StravaExportStatus.Pending, 0), (waiting.Status, waiting.Attempts));

        strava.CreateActivity = _ => 7001;
        time.Advance(TimeSpan.FromMinutes(16));
        await RunAsync(db, user);
        DateTime start = Connected.AddDays(2).AddMinutes(-30);
        string local = TimeZoneInfo.ConvertTimeFromUtc(start, Gainer.Core.Insights.LocalDays.Default)
            .ToString("yyyy-MM-dd'T'HH:mm:ss", System.Globalization.CultureInfo.InvariantCulture);
        Assert.AreEqual(
            new StravaManualActivity("Laufen", "Run", local, 1800, "Locker\nØ 140 bpm", 5000m, Trainer: false),
            strava.Created[^1]);
        StravaExport sent = await ExportOfAsync(db, user, run);
        Assert.AreEqual((StravaExportStatus.Completed, 7001L), (sent.Status, sent.ActivityId));
        Assert.HasCount(1, strava.Uploads, "No file is uploaded for a logged session.");
        Assert.IsEmpty(strava.SportTypes, "The type is part of the new activity.");

        // Indoor cycling becomes a trainer ride; a completed entry is never sent again.
        await RequestCardioExportAsync(db, user, bike);
        strava.CreateActivity = _ => 7002;
        time.Advance(TimeSpan.FromMinutes(10));
        await RunAsync(db, user);
        StravaManualActivity ride = strava.Created[^1];
        Assert.AreEqual(("Rad-Ergometer", "Ride", true, null, null), (ride.Name, ride.SportType, ride.Trainer, ride.Description, ride.DistanceMeters));
        time.Advance(TimeSpan.FromMinutes(10));
        await RunAsync(db, user);
        Assert.HasCount(3, strava.Created);
        Assert.AreEqual(7002, (await ExportOfAsync(db, user, bike)).ActivityId);
    }

    [TestMethod]
    public async Task LoggedSessionWithoutConfirmationFromStravaIsNeverCreatedTwice()
    {
        (string db, Guid user, Guid _) = await CreateDatabaseAsync();
        await ConnectAsync(db, user);
        Guid run = await AddCardioAsync(db, user, Connected.AddDays(1), CardioActivityTypes.Running,
            CardioSessionSources.Manual, session => session.HeartRateBpm = []);
        Guid walk = await AddCardioAsync(db, user, Connected.AddDays(2), CardioActivityTypes.Walking,
            CardioSessionSources.Manual, session => session.HeartRateBpm = []);
        Guid row = await AddCardioAsync(db, user, Connected.AddDays(3), CardioActivityTypes.Rowing,
            CardioSessionSources.Manual, session => session.HeartRateBpm = []);
        Guid ride = await AddCardioAsync(db, user, Connected.AddDays(4), CardioActivityTypes.IndoorCycling,
            CardioSessionSources.Manual, session => session.HeartRateBpm = []);

        // Strava may have created the activity before the answer got lost: the worker does not try again.
        await RequestCardioExportAsync(db, user, run);
        strava.CreateActivity = _ => throw new StravaApiException(StravaFailure.Transient, "Strava timed out.");
        time.Advance(TimeSpan.FromMinutes(1));
        await RunAsync(db, user);
        StravaExport unconfirmed = await ExportOfAsync(db, user, run);
        Assert.AreEqual((StravaExportStatus.Failed, StravaExportNames.UnconfirmedCode), (unconfirmed.Status, unconfirmed.LastErrorCode));
        strava.CreateActivity = _ => 7101;
        time.Advance(TimeSpan.FromHours(3));
        await RunAsync(db, user);
        Assert.HasCount(1, strava.Created);

        // A crash after the attempt was stored, before the ID was saved, ends the same way.
        await RequestCardioExportAsync(db, user, walk);
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(db, user))
        {
            StravaExport pending = await context.StravaExports.SingleAsync(item => item.ResourceId == walk, TestContext.CancellationToken);
            pending.Status = StravaExportStatus.Processing;
            await context.SaveChangesAsync(TestContext.CancellationToken);
        }
        time.Advance(TimeSpan.FromMinutes(1));
        await RunAsync(db, user);
        Assert.AreEqual(StravaExportNames.UnconfirmedCode, (await ExportOfAsync(db, user, walk)).LastErrorCode);
        Assert.HasCount(1, strava.Created);

        // A gateway or server error may come after Strava stored it, and an unreadable success answer means it did.
        await RequestCardioExportAsync(db, user, row);
        strava.CreateActivity = _ => throw new StravaApiException(StravaFailure.Transient, "502", 502);
        time.Advance(TimeSpan.FromMinutes(1));
        await RunAsync(db, user);
        await RequestCardioExportAsync(db, user, ride);
        strava.CreateActivity = _ => throw new StravaApiException(StravaFailure.Rejected, "Strava returned an unreadable activity.");
        time.Advance(TimeSpan.FromMinutes(1));
        await RunAsync(db, user);
        strava.CreateActivity = _ => 7102;
        time.Advance(TimeSpan.FromHours(3));
        await RunAsync(db, user);
        foreach (Guid unanswered in new[] { row, ride })
        {
            StravaExport export = await ExportOfAsync(db, user, unanswered);
            Assert.AreEqual((StravaExportStatus.Failed, StravaExportNames.UnconfirmedCode), (export.Status, export.LastErrorCode));
        }
        Assert.HasCount(3, strava.Created, "One attempt each, none repeated.");

        // Once the user found it missing on Strava, sending it again creates it.
        await RequestCardioExportAsync(db, user, run);
        time.Advance(TimeSpan.FromMinutes(1));
        await RunAsync(db, user);
        StravaExport sent = await ExportOfAsync(db, user, run);
        Assert.AreEqual((StravaExportStatus.Completed, 7102L, (string?)null), (sent.Status, sent.ActivityId, sent.LastErrorCode));
        Assert.HasCount(4, strava.Created);
    }

    private async Task RequestCardioExportAsync(string db, Guid user, Guid sessionId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(db, user);
        StravaExportState state = await Service(context, user).RequestExportAsync(
            StravaExportKind.Cardio, sessionId, TestContext.CancellationToken);
        Assert.AreEqual(StravaExportStatus.Pending, state.Status);
    }

    private async Task<StravaExport> ExportOfAsync(string db, Guid user, Guid resourceId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(db, user);
        return await context.StravaExports.AsNoTracking()
            .SingleAsync(item => item.ResourceId == resourceId, TestContext.CancellationToken);
    }

    [TestMethod]
    public async Task CallbackStoresTheConnectionOfTheStateOwnerOnlyOnce()
    {
        (string db, Guid first, Guid second) = await CreateDatabaseAsync();
        string url;
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(db, first))
        {
            url = Service(context, first).BeginAuthorization("https://gainer.example/cb");
        }
        Assert.StartsWith("https://www.strava.com/oauth/mobile/authorize?", url);
        Assert.Contains("scope=read%2Cactivity%3Awrite", url);
        string state = StateOf(url);
        strava.Exchange = _ => new StravaTokens("access", "refresh", time.Now.AddHours(6), Athlete, "Nic M");

        Assert.AreEqual(StravaAuthorizationResult.Failed, await CallbackAsync(db, state + "x", "read,activity:write"));
        Assert.AreEqual(StravaAuthorizationResult.Denied, await CallbackAsync(db, state, "read"));
        Assert.AreEqual(
            StravaAuthorizationResult.Failed,
            await CallbackAsync(db, state, "read,activity:write"),
            "A state is accepted only once.");

        string fresh;
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(db, first))
        {
            fresh = StateOf(Service(context, first).BeginAuthorization("https://gainer.example/cb"));
        }
        Assert.AreEqual(StravaAuthorizationResult.Connected, await CallbackAsync(db, fresh, "read,activity:write"));

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(db, first))
        {
            StravaStatus status = await Service(context, first).GetStatusAsync(TestContext.CancellationToken);
            Assert.IsTrue(status.Connected);
            Assert.AreEqual("Nic M", status.AthleteName);
            Assert.IsTrue(status.ExportCardio);
            Assert.IsFalse(status.ExportStrength);
        }
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(db, second))
        {
            Assert.IsFalse((await Service(context, second).GetStatusAsync(TestContext.CancellationToken)).Connected);
        }
    }

    [TestMethod]
    public async Task DisconnectRevokesAndDeletesTokens()
    {
        (string db, Guid user, Guid _) = await CreateDatabaseAsync();
        await ConnectAsync(db, user);

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(db, user))
        {
            await Service(context, user).DisconnectAsync(TestContext.CancellationToken);
        }

        Assert.AreEqual("access", strava.Deauthorized.Single());
        await using AppDbContext check = PostgreSqlTestFixture.CreateContext(db, user);
        Assert.AreEqual(0, await check.StravaConnections.CountAsync(TestContext.CancellationToken));
    }

    [TestMethod]
    public async Task DisconnectRefreshesAnExpiredTokenBeforeRevoking()
    {
        (string db, Guid user, Guid _) = await CreateDatabaseAsync();
        await ConnectAsync(db, user, expiresAtUtc: time.Now.AddMinutes(-1));
        strava.Refresh = _ => new StravaTokens("new-access", "new-refresh", time.Now.AddHours(6), null, null);

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(db, user))
        {
            await Service(context, user).DisconnectAsync(TestContext.CancellationToken);
        }

        Assert.AreEqual("new-access", strava.Deauthorized.Single());
        await using AppDbContext check = PostgreSqlTestFixture.CreateContext(db, user);
        Assert.AreEqual(0, await check.StravaConnections.CountAsync(TestContext.CancellationToken));
    }

    [TestMethod]
    public async Task DisconnectDeletesTheConnectionWhenTheRefreshFails()
    {
        (string db, Guid user, Guid _) = await CreateDatabaseAsync();
        await ConnectAsync(db, user, expiresAtUtc: time.Now.AddMinutes(-1));
        strava.Refresh = _ => throw new StravaApiException(StravaFailure.Unauthorized, "400", 400);

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(db, user))
        {
            await Service(context, user).DisconnectAsync(TestContext.CancellationToken);
        }

        Assert.IsEmpty(strava.Deauthorized);
        await using AppDbContext check = PostgreSqlTestFixture.CreateContext(db, user);
        Assert.AreEqual(0, await check.StravaConnections.CountAsync(TestContext.CancellationToken));
    }

    private static string StateOf(string url) =>
        Uri.UnescapeDataString(url.Split("state=")[1].Split('&')[0]);

    private async Task<StravaAuthorizationResult> CallbackAsync(string db, string state, string scope)
    {
        // Like the anonymous callback: the context only knows the user the service binds from the state.
        var scopeUser = new BackgroundUserScope();
        var userContext = new ScopedUserContext(scopeUser);
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(db, userContext);
        return await Service(context, userContext, scopeUser)
            .CompleteAuthorizationAsync(state, "code", scope, null, "https://gainer.example/cb", TestContext.CancellationToken);
    }

    [TestMethod]
    public async Task WorkerRunsEachConnectedUserInTheirOwnScope()
    {
        (string db, Guid first, Guid second) = await CreateDatabaseAsync();
        await ConnectAsync(db, first);
        await ConnectAsync(db, second);
        Guid firstSession = await AddCardioAsync(db, first, Connected.AddDays(1));
        Guid secondSession = await AddCardioAsync(db, second, Connected.AddDays(2));
        strava.Upload = _ => new StravaUploadState(1, 2, null, null);

        var services = new ServiceCollection();
        services.AddScoped<BackgroundUserScope>();
        services.AddScoped<IUserContext>(provider => new ScopedUserContext(provider.GetRequiredService<BackgroundUserScope>()));
        services.AddScoped(provider => PostgreSqlTestFixture.CreateContext(db, provider.GetRequiredService<IUserContext>()));
        services.AddScoped(provider => new StravaExportProcessor(
            provider.GetRequiredService<AppDbContext>(), strava, Vault(), Settings(), time, NullLogger<StravaExportProcessor>.Instance));
        await using ServiceProvider provider = services.BuildServiceProvider();
        var worker = new StravaExportWorker(
            provider.GetRequiredService<IServiceScopeFactory>(),
            new StravaExportSignal(),
            Settings(),
            time,
            NullLogger<StravaExportWorker>.Instance);

        await worker.RunOnceAsync(CancellationToken.None);

        Assert.AreSequenceEqual(
            new[] { $"gainer-cardio-{firstSession:N}", $"gainer-cardio-{secondSession:N}" }, strava.Uploads.Select(upload => upload.ExternalId).ToArray(), SequenceOrder.InAnyOrder);
    }

    [TestMethod]
    public async Task UnconfiguredWorkerStopsImmediately()
    {
        var worker = new StravaExportWorker(
            new ServiceCollection().BuildServiceProvider().GetRequiredService<IServiceScopeFactory>(),
            new StravaExportSignal(),
            Options.Create(new StravaOptions()),
            time,
            NullLogger<StravaExportWorker>.Instance);

        await worker.StartAsync(CancellationToken.None);
        await worker.ExecuteTask!;
        await worker.StopAsync(CancellationToken.None);

        Assert.IsTrue(worker.ExecuteTask!.IsCompletedSuccessfully);
    }

    [TestMethod]
    public async Task RateLimitPausesTheUserAndRejectionFails()
    {
        (string db, Guid user, Guid _) = await CreateDatabaseAsync();
        await ConnectAsync(db, user);
        await AddCardioAsync(db, user, Connected.AddDays(1));
        strava.Upload = _ => throw new StravaApiException(StravaFailure.RateLimited, "429", 429);

        await RunAsync(db, user);

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(db, user))
        {
            Assert.IsGreaterThan(time.Now, (await context.StravaConnections.SingleAsync(TestContext.CancellationToken)).PausedUntilUtc!.Value);
        }
        await RunAsync(db, user);
        Assert.HasCount(1, strava.Uploads, "A paused user is skipped.");

        time.Advance(TimeSpan.FromMinutes(20));
        strava.Upload = _ => throw new StravaApiException(StravaFailure.Rejected, "400", 400);
        await RunAsync(db, user);
        StravaExport export = await SingleExportAsync(db, user);
        Assert.AreEqual(StravaExportStatus.Failed, export.Status);
        Assert.AreEqual("strava_rejected", export.LastErrorCode);
    }

    [TestMethod]
    public async Task UploadErrorsAndEndlessProcessingFail()
    {
        (string db, Guid user, Guid _) = await CreateDatabaseAsync();
        await ConnectAsync(db, user);
        await AddCardioAsync(db, user, Connected.AddDays(1));
        strava.Upload = _ => new StravaUploadState(3, null, null, null);
        await RunAsync(db, user);

        for (int check = 0; check <= StravaExportProcessor.MaximumProcessingChecks; check++)
        {
            time.Advance(TimeSpan.FromSeconds(10));
            await RunAsync(db, user);
        }
        StravaExport timedOut = await SingleExportAsync(db, user);
        Assert.AreEqual(StravaExportStatus.Failed, timedOut.Status);
        Assert.AreEqual("strava_processing_timeout", timedOut.LastErrorCode);

        (string db2, Guid user2, Guid _) = await CreateDatabaseAsync();
        await ConnectAsync(db2, user2);
        await AddCardioAsync(db2, user2, Connected.AddDays(1));
        strava.Upload = _ => new StravaUploadState(4, null, "Improperly formatted data.", null);
        await RunAsync(db2, user2);
        Assert.AreEqual("strava_upload_error", (await SingleExportAsync(db2, user2)).LastErrorCode);
    }

    [TestMethod]
    public async Task DeletedRecordsAreDroppedAndStrengthTypeIsRetried()
    {
        (string db, Guid user, Guid _) = await CreateDatabaseAsync();
        await ConnectAsync(db, user);
        Guid workout = await AddWorkoutAsync(db, user, Connected.AddDays(1));
        Guid cardio = await AddCardioAsync(db, user, Connected.AddDays(-5));
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(db, user))
        {
            StravaIntegrationService service = Service(context, user);
            await service.RequestExportAsync(StravaExportKind.Strength, workout, TestContext.CancellationToken);
            await service.RequestExportAsync(StravaExportKind.Cardio, cardio, TestContext.CancellationToken);
            context.CardioSessions.Remove(await context.CardioSessions.SingleAsync(TestContext.CancellationToken));
            await context.SaveChangesAsync(TestContext.CancellationToken);
        }
        strava.Upload = _ => new StravaUploadState(1, 300, null, null);
        strava.SportTypeFailure = new StravaApiException(StravaFailure.Transient, "503", 503);

        await RunAsync(db, user);

        StravaExport pending = await SingleExportAsync(db, user);
        Assert.AreEqual(StravaExportKind.Strength, pending.Kind, "The deleted cardio entry is gone.");
        Assert.AreEqual(StravaExportStatus.Processing, pending.Status);
        Assert.AreEqual(300, pending.ActivityId);

        strava.SportTypeFailure = null;
        time.Advance(TimeSpan.FromMinutes(2));
        await RunAsync(db, user);
        Assert.AreEqual(StravaExportStatus.Completed, (await SingleExportAsync(db, user)).Status);
        Assert.HasCount(1, strava.Uploads);
        Assert.AreEqual((300L, "WeightTraining"), strava.SportTypes.Single());
    }

    [TestMethod]
    public async Task ServiceRejectsUnfinishedWorkoutsAndUnconfiguredServer()
    {
        (string db, Guid user, Guid _) = await CreateDatabaseAsync();
        await ConnectAsync(db, user);
        Guid workout = await AddWorkoutAsync(db, user, Connected.AddDays(1));
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(db, user);
        Workout stored = await context.Workouts.SingleAsync(TestContext.CancellationToken);
        stored.EndedAtUtc = null;
        await context.SaveChangesAsync(TestContext.CancellationToken);

        StravaIntegrationException unfinished = await Assert.ThrowsExactlyAsync<StravaIntegrationException>(() =>
            Service(context, user).RequestExportAsync(StravaExportKind.Strength, workout, TestContext.CancellationToken));
        Assert.AreEqual(StravaIntegrationException.ResourceNotFinished, unfinished.Code);

        var off = new StravaIntegrationService(
            context, new FixedUser(user), new BackgroundUserScope(), Collaborators(),
            Options.Create(new StravaOptions()), time, NullLogger<StravaIntegrationService>.Instance);
        Assert.IsFalse((await off.GetStatusAsync(TestContext.CancellationToken)).Configured);
        StravaIntegrationException notConfigured = Assert.ThrowsExactly<StravaIntegrationException>(() => off.BeginAuthorization("https://x.test/cb"));
        Assert.AreEqual(StravaIntegrationException.NotConfigured, notConfigured.Code);
        Assert.AreEqual(StravaAuthorizationResult.Failed, await off.CompleteAuthorizationAsync("s", "c", "activity:write", null, "https://x.test/cb", TestContext.CancellationToken));
    }

    private async Task RunAsync(string db, Guid user)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(db, user);
        await new StravaExportProcessor(
                context,
                strava,
                Vault(),
                Settings(),
                time,
                NullLogger<StravaExportProcessor>.Instance)
            .RunAsync(TestContext.CancellationToken);
    }

    private StravaIntegrationService Service(AppDbContext context, Guid user) =>
        Service(context, new FixedUser(user), new BackgroundUserScope());

    private StravaIntegrationService Service(AppDbContext context, IUserContext user, BackgroundUserScope scope) => new(
        context,
        user,
        scope,
        Collaborators(),
        Settings(),
        time,
        NullLogger<StravaIntegrationService>.Instance);

    private StravaIntegrationCollaborators Collaborators() => new(
        strava, Vault(), new StravaExportSignal(), new StravaAuthorizationState(dataProtection, usedStates));

    private StravaTokenVault Vault() => new(dataProtection, strava, time);

    private static IOptions<StravaOptions> Settings() => Options.Create(new StravaOptions
    {
        ClientId = "123",
        ClientSecret = "secret",
        SettleSeconds = 120,
    });

    private async Task ConnectAsync(string db, Guid user, DateTime? expiresAtUtc = null)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(db, user);
        var connection = new StravaConnection
        {
            AthleteId = Athlete,
            AthleteName = "Test",
            Scope = "read,activity:write",
            CardioExportSinceUtc = Connected,
            ConnectedAtUtc = Connected,
            UpdatedAtUtc = Connected,
        };
        Vault().Store(connection, new StravaTokens("access", "refresh", expiresAtUtc ?? time.Now.AddDays(30), Athlete, null));
        context.StravaConnections.Add(connection);
        await context.SaveChangesAsync(TestContext.CancellationToken);
    }

    private static async Task<Guid> AddCardioAsync(
        string db,
        Guid user,
        DateTime endedAtUtc,
        string activityType = CardioActivityTypes.IndoorCycling,
        string? source = null,
        Action<CardioSession>? adjust = null,
        bool trackRecorded = false)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(db, user);
        var session = new CardioSession
        {
            Id = Guid.NewGuid(),
            TrackRecorded = trackRecorded,
            DistanceKm = trackRecorded ? 0.011m : null,
            ActivityType = activityType,
            StartedAtUtc = endedAtUtc.AddMinutes(-30),
            EndedAtUtc = endedAtUtc,
            SampleIntervalSeconds = 5,
            HeartRateBpm = [120, 130],
            Source = source,
            SourceName = source is null ? null : "Apple Watch",
            CreatedAtUtc = endedAtUtc,
            UpdatedAtUtc = endedAtUtc,
            Version = 1,
        };
        adjust?.Invoke(session);
        context.CardioSessions.Add(session);
        await context.SaveChangesAsync();
        return session.Id;
    }

    /// <summary>Postgres keeps microseconds; the clock has ticks.</summary>
    private static void AssertNear(DateTime expected, DateTime actual) =>
        Assert.IsLessThan(TimeSpan.FromMilliseconds(1), (expected - actual).Duration(), $"{expected:O} vs {actual:O}");

    private static async Task AddTrackAsync(string db, Guid user, Guid sessionId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(db, user);
        context.CardioTracks.Add(new CardioTrack
        {
            SessionId = sessionId,
            OffsetsMs = [0, 5_000],
            LatitudesE6 = [52_520_000, 52_520_100],
            LongitudesE6 = [13_405_000, 13_405_000],
            CreatedAtUtc = DateTime.UtcNow,
        });
        await context.SaveChangesAsync();
    }

    private static async Task<Guid> AddWorkoutAsync(string db, Guid user, DateTime endedAtUtc)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(db, user);
        var exercise = new Exercise
        {
            Id = Guid.NewGuid(),
            OwnerUserId = user,
            Name = "Bankdrücken " + Guid.NewGuid().ToString("N")[..6],
            ExerciseType = ExerciseType.Strength,
            CreatedAtUtc = endedAtUtc,
            UpdatedAtUtc = endedAtUtc,
            Version = 1,
        };
        var workout = new Workout
        {
            Id = Guid.NewGuid(),
            Title = "Push",
            StartedAtUtc = endedAtUtc.AddHours(-1),
            EndedAtUtc = endedAtUtc,
            CreatedAtUtc = endedAtUtc,
            UpdatedAtUtc = endedAtUtc,
            Version = 1,
        };
        var workoutExercise = new WorkoutExercise
        {
            Id = Guid.NewGuid(),
            WorkoutId = workout.Id,
            SourceExerciseId = exercise.Id,
            ExerciseNameSnapshot = "Bankdrücken",
            ExerciseTypeSnapshot = ExerciseType.Strength,
        };
        context.Exercises.Add(exercise);
        context.Workouts.Add(workout);
        context.WorkoutExercises.Add(workoutExercise);
        for (int position = 0; position < 3; position++)
        {
            context.WorkoutSets.Add(new WorkoutSet
            {
                Id = Guid.NewGuid(),
                WorkoutId = workout.Id,
                WorkoutExerciseId = workoutExercise.Id,
                Position = position,
                WeightKg = 80m,
                Repetitions = 8,
            });
        }
        await context.SaveChangesAsync();
        return workout.Id;
    }

    private static async Task<StravaExport> SingleExportAsync(string db, Guid user)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(db, user);
        return await context.StravaExports.AsNoTracking().SingleAsync();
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

    private sealed record FixedUser(Guid Value) : IUserContext
    {
        Guid? IUserContext.UserId => Value;
    }

    private sealed class ScopedUserContext(BackgroundUserScope scope) : IUserContext
    {
        public Guid? UserId => scope.UserId;
    }

    private sealed class MutableTime(DateTime start) : TimeProvider
    {
        public DateTime Now { get; private set; } = start;

        public void Advance(TimeSpan by) => Now += by;

        public override DateTimeOffset GetUtcNow() => new(Now, TimeSpan.Zero);
    }

    private sealed record RecordedUpload(string AccessToken, string ExternalId, string? Description, byte[] TcxFile);

    private sealed class FakeStrava : IStravaApiClient
    {
        public Func<string, StravaTokens> Exchange { get; set; } = _ => throw new InvalidOperationException("Unexpected exchange.");
        public Func<string, StravaTokens> Refresh { get; set; } = _ => throw new InvalidOperationException("Unexpected refresh.");
        public Func<StravaUpload, StravaUploadState> Upload { get; set; } = _ => throw new InvalidOperationException("Unexpected upload.");
        public Func<long, StravaUploadState> Poll { get; set; } = id => new StravaUploadState(id, null, null, null);
        public List<RecordedUpload> Uploads { get; } = [];
        public List<(long ActivityId, string SportType)> SportTypes { get; } = [];
        public List<string> Deauthorized { get; } = [];

        public Task<StravaTokens> ExchangeCodeAsync(string code, CancellationToken cancellationToken = default) =>
            Task.FromResult(Exchange(code));

        public Task<StravaTokens> RefreshAsync(string refreshToken, CancellationToken cancellationToken = default) =>
            Task.FromResult(Refresh(refreshToken));

        public Task DeauthorizeAsync(string accessToken, CancellationToken cancellationToken = default)
        {
            Deauthorized.Add(accessToken);
            return Task.CompletedTask;
        }

        public Task<StravaUploadState> UploadAsync(string accessToken, StravaUpload upload, CancellationToken cancellationToken = default)
        {
            Uploads.Add(new RecordedUpload(accessToken, upload.ExternalId, upload.Description, upload.TcxFile));
            return Task.FromResult(Upload(upload));
        }

        public Task<StravaUploadState> GetUploadAsync(string accessToken, long uploadId, CancellationToken cancellationToken = default) =>
            Task.FromResult(Poll(uploadId));

        public StravaApiException? SportTypeFailure { get; set; }

        public Func<StravaManualActivity, long> CreateActivity { get; set; } =
            _ => throw new InvalidOperationException("Unexpected manual activity.");

        public List<StravaManualActivity> Created { get; } = [];

        public Task<long> CreateActivityAsync(
            string accessToken, StravaManualActivity activity, CancellationToken cancellationToken = default)
        {
            Created.Add(activity);
            return Task.FromResult(CreateActivity(activity));
        }

        public Task SetSportTypeAsync(string accessToken, long activityId, string sportType, CancellationToken cancellationToken = default)
        {
            if (SportTypeFailure is not null) throw SportTypeFailure;
            SportTypes.Add((activityId, sportType));
            return Task.CompletedTask;
        }
    }

    public TestContext TestContext { get; set; } = null!;
}
