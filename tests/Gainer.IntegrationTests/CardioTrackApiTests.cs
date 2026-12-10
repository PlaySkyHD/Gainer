using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using Gainer.Api.Security;
using Gainer.Api.Composition;
using Gainer.Contracts.Training;
using Gainer.Core.Training;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.TestHost;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;

namespace Gainer.IntegrationTests;

/// <summary>
/// The GPS track of a cardio session (#823) through <c>PUT</c>/<c>GET /api/v1/cardio-sessions/{id}/track</c>: stored
/// once, unchangeable, checked, and visible to its owner only.
/// </summary>
[TestClass]
public sealed class CardioTrackApiTests
{
    private const string TestOrigin = "https://tracks.gainer.test";
    private const string OwnerEmail = "track-owner@example.test";
    private const string OtherEmail = "track-other@example.test";
    private const string Password = "Track-test-password-42!";
    private static readonly DateTime Start = new(2026, 11, 7, 6, 30, 0, DateTimeKind.Utc);
    private readonly List<string> keyRingPaths = [];
    private string connectionString = string.Empty;

    public TestContext TestContext { get; set; } = null!;

    [TestCleanup]
    public void DeleteKeyRings()
    {
        foreach (string path in keyRingPaths)
            if (Directory.Exists(path)) Directory.Delete(path, recursive: true);
        keyRingPaths.Clear();
    }

    [TestMethod]
    public async Task TrackIsStoredOnceAndReadOnlyByItsOwner()
    {
        await using WebApplication app = await CreateApplicationAsync();
        (Guid owner, HttpClient ownerClient) = await SignInAsync(app, OwnerEmail);
        (Guid other, HttpClient otherClient) = await SignInAsync(app, OtherEmail);
        using HttpClient ownerHttp = ownerClient;
        using HttpClient otherHttp = otherClient;
        Guid sessionId = await AddSessionAsync(owner, trackRecorded: true);
        Guid otherSession = await AddSessionAsync(other, trackRecorded: true);
        CardioTrackRequest track = Track(3, [341, null, 345]);

        Assert.AreEqual(HttpStatusCode.NoContent, await PutStatusAsync(ownerHttp, sessionId, track));
        // The app retries an upload whose answer it did not get: the same track is accepted again.
        Assert.AreEqual(HttpStatusCode.NoContent, await PutStatusAsync(ownerHttp, sessionId, track));

        using (HttpResponseMessage changed = await PutAsync(ownerHttp, sessionId, track with { LatitudesE6 = [52_520_000, 52_520_100, 52_520_300] }))
        {
            Assert.AreEqual(HttpStatusCode.Conflict, changed.StatusCode);
            Assert.AreEqual("track_immutable", await ProblemCodeAsync(changed));
        }

        using (HttpResponseMessage read = await ownerHttp.GetAsync(TrackPath(sessionId), TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.OK, read.StatusCode);
            CardioTrackResponse stored = (await read.Content.ReadFromJsonAsync<CardioTrackResponse>(TestContext.CancellationToken))!;
            Assert.AreSequenceEqual(track.OffsetsMs.ToArray(), stored.OffsetsMs.ToArray());
            Assert.AreSequenceEqual(track.LatitudesE6.ToArray(), stored.LatitudesE6.ToArray());
            Assert.AreSequenceEqual(track.LongitudesE6.ToArray(), stored.LongitudesE6.ToArray());
            Assert.AreSequenceEqual(track.AltitudesDm!.ToArray(), stored.AltitudesDm!.ToArray());
        }

        // The other user neither reads nor writes the owner's track, and the owner never sees theirs.
        using (HttpResponseMessage foreignRead = await otherHttp.GetAsync(TrackPath(sessionId), TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.NotFound, foreignRead.StatusCode);
            Assert.AreEqual("resource_not_found", await ProblemCodeAsync(foreignRead));
        }
        using (HttpResponseMessage foreignWrite = await PutAsync(otherHttp, sessionId, Track(3, null)))
        {
            Assert.AreEqual(HttpStatusCode.NotFound, foreignWrite.StatusCode);
            Assert.AreEqual("resource_not_found", await ProblemCodeAsync(foreignWrite));
        }
        Assert.AreEqual(HttpStatusCode.NoContent, await PutStatusAsync(otherHttp, otherSession, Track(2, null)));
        Assert.AreEqual(HttpStatusCode.NotFound, await GetStatusAsync(ownerHttp, otherSession));
        Assert.AreEqual(HttpStatusCode.NotFound, await GetStatusAsync(ownerHttp, Guid.NewGuid()));
        Assert.AreEqual(HttpStatusCode.NotFound, await PutStatusAsync(ownerHttp, Guid.NewGuid(), track));

        await using AppDbContext ownerContext = PostgreSqlTestFixture.CreateContext(connectionString, owner);
        CardioTrack row = await ownerContext.CardioTracks.AsNoTracking().SingleAsync(TestContext.CancellationToken);
        Assert.AreEqual(sessionId, row.SessionId);
        Assert.AreEqual(owner, row.UserId);
    }

    [TestMethod]
    public async Task InvalidTracksAndSessionsWithoutTrackAreRejected()
    {
        await using WebApplication app = await CreateApplicationAsync();
        (Guid owner, HttpClient client) = await SignInAsync(app, OwnerEmail);
        using HttpClient http = client;
        Guid sessionId = await AddSessionAsync(owner, trackRecorded: true);
        Guid withoutTrack = await AddSessionAsync(owner, trackRecorded: false);

        await AssertValidationFailedAsync(http, withoutTrack, Track(2, null));
        await AssertValidationFailedAsync(http, sessionId, new CardioTrackRequest([], [], [], null));
        await AssertValidationFailedAsync(http, sessionId, Track(2, null) with { LatitudesE6 = [52_520_000] });
        await AssertValidationFailedAsync(http, sessionId, Track(2, [10]));
        await AssertValidationFailedAsync(http, sessionId, Track(2, null) with { OffsetsMs = [5_000, 5_000] });
        await AssertValidationFailedAsync(http, sessionId, Track(2, null) with { OffsetsMs = [-1, 5_000] });
        // The session lasts 10 min; offsets may reach its end + 1 s.
        await AssertValidationFailedAsync(http, sessionId, Track(2, null) with { OffsetsMs = [0, 601_001] });
        await AssertValidationFailedAsync(http, sessionId, Track(2, null) with { LatitudesE6 = [90_000_001, 0] });
        await AssertValidationFailedAsync(http, sessionId, Track(2, null) with { LongitudesE6 = [0, -180_000_001] });
        await AssertValidationFailedAsync(http, sessionId, Track(2, [341, 90_001]));
        int tooMany = CardioTrackValidation.MaximumPoints + 1;
        await AssertValidationFailedAsync(http, sessionId, new CardioTrackRequest(
            Enumerable.Range(0, tooMany).ToArray(),
            Enumerable.Repeat(52_520_000, tooMany).ToArray(),
            Enumerable.Repeat(13_405_000, tooMany).ToArray(),
            null));
        Assert.AreEqual(HttpStatusCode.NotFound, await GetStatusAsync(http, sessionId));

        // 15,000 points at the end of the session + 1 s fit; altitudes without a value are stored as none.
        int most = CardioTrackValidation.MaximumPoints;
        var largest = new CardioTrackRequest(
            Enumerable.Range(0, most).Select(index => index * 40).Append(601_000).Skip(1).ToArray(),
            Enumerable.Range(0, most).Select(index => 52_520_000 + index).ToArray(),
            Enumerable.Repeat(13_405_000, most).ToArray(),
            Enumerable.Repeat<int?>(null, most).ToArray());
        Assert.AreEqual(HttpStatusCode.NoContent, await PutStatusAsync(http, sessionId, largest));
        using HttpResponseMessage read = await http.GetAsync(TrackPath(sessionId), TestContext.CancellationToken);
        CardioTrackResponse stored = (await read.Content.ReadFromJsonAsync<CardioTrackResponse>(TestContext.CancellationToken))!;
        Assert.HasCount(most, stored.OffsetsMs);
        Assert.IsNull(stored.AltitudesDm);
    }

    private async Task AssertValidationFailedAsync(HttpClient client, Guid sessionId, CardioTrackRequest track)
    {
        using HttpResponseMessage response = await PutAsync(client, sessionId, track);
        Assert.AreEqual(HttpStatusCode.BadRequest, response.StatusCode, await response.Content.ReadAsStringAsync(TestContext.CancellationToken));
        Assert.AreEqual("validation_failed", await ProblemCodeAsync(response));
    }

    private static CardioTrackRequest Track(int points, int?[]? altitudes) => new(
        Enumerable.Range(0, points).Select(index => index * 5_000).ToArray(),
        Enumerable.Range(0, points).Select(index => 52_520_000 + index * 100).ToArray(),
        Enumerable.Repeat(13_405_000, points).ToArray(),
        altitudes);

    private static string TrackPath(Guid sessionId) => $"/api/v1/cardio-sessions/{sessionId}/track";

    private async Task<HttpResponseMessage> PutAsync(HttpClient client, Guid sessionId, CardioTrackRequest track) =>
        await client.PutAsJsonAsync(TrackPath(sessionId), track, TestContext.CancellationToken);

    private async Task<HttpStatusCode> PutStatusAsync(HttpClient client, Guid sessionId, CardioTrackRequest track)
    {
        using HttpResponseMessage response = await PutAsync(client, sessionId, track);
        return response.StatusCode;
    }

    private async Task<HttpStatusCode> GetStatusAsync(HttpClient client, Guid sessionId)
    {
        using HttpResponseMessage response = await client.GetAsync(TrackPath(sessionId), TestContext.CancellationToken);
        return response.StatusCode;
    }

    private async Task<Guid> AddSessionAsync(Guid userId, bool trackRecorded)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        var session = new CardioSession
        {
            Id = Guid.NewGuid(),
            ActivityType = CardioActivityTypes.Running,
            StartedAtUtc = Start,
            EndedAtUtc = Start.AddMinutes(10),
            SampleIntervalSeconds = 5,
            HeartRateBpm = [120, 130],
            DistanceKm = trackRecorded ? 0.022m : null,
            TrackRecorded = trackRecorded,
            CreatedAtUtc = Start,
            UpdatedAtUtc = Start,
            Version = 1,
        };
        context.CardioSessions.Add(session);
        await context.SaveChangesAsync(TestContext.CancellationToken);
        return session.Id;
    }

    private static async Task<(Guid UserId, HttpClient Client)> SignInAsync(WebApplication app, string email)
    {
        Guid userId = Guid.NewGuid();
        await using (AsyncServiceScope scope = app.Services.CreateAsyncScope())
        {
            UserManager<AppUser> users = scope.ServiceProvider.GetRequiredService<UserManager<AppUser>>();
            IdentityResult result = await users.CreateAsync(new AppUser
            {
                Id = userId,
                UserName = email,
                Email = email,
                EmailConfirmed = true,
                IsActive = true,
            }, Password);
            Assert.IsTrue(result.Succeeded, string.Join(", ", result.Errors.Select(error => error.Code)));
        }
        HttpClient client = app.GetTestClient();
        client.BaseAddress = new Uri(TestOrigin);
        await client.AuthenticateAsync(email, Password);
        return (userId, client);
    }

    private async Task<WebApplication> CreateApplicationAsync()
    {
        connectionString = await PostgreSqlTestFixture.CreateMigratedDatabaseAsync();
        string keyRingPath = Path.Combine(Path.GetTempPath(), $"gainer-cardio-track-api-{Guid.NewGuid():N}");
        keyRingPaths.Add(keyRingPath);
        var builder = WebApplication.CreateBuilder();
        builder.Logging.ClearProviders();
        builder.WebHost.UseTestServer();
        builder.Configuration["ConnectionStrings:gainer-db"] = connectionString;
        builder.Configuration[GainerIdentityOptions.DataProtectionKeysPathConfigurationKey] = keyRingPath;
        builder.AddGainerApi();
        builder.AddGainerPersistence();
        builder.AddGainerIdentity();
        WebApplication app = builder.Build();
        app.MapGainerApi();
        await app.StartAsync(TestContext.CancellationToken);
        return app;
    }

    private static async Task<string?> ProblemCodeAsync(HttpResponseMessage response)
    {
        using JsonDocument problem = JsonDocument.Parse(await response.Content.ReadAsStringAsync());
        return problem.RootElement.TryGetProperty("code", out JsonElement code) ? code.GetString() : null;
    }
}
