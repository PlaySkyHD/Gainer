using System.Globalization;
using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using Gainer.Api.Controllers;
using Gainer.Contracts.Sync;
using Gainer.Contracts.Sharing;
using Gainer.Core.Access;
using Gainer.Core.Sharing;
using Gainer.Core.Training;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Extensions.DependencyInjection;

namespace Gainer.IntegrationTests;

/// <summary>Share links of cardio sessions over REST with two users: route without coordinates, heart rate only on request (#844).</summary>
[TestClass]
public sealed class ShareLinksCardioTests
{
    public TestContext TestContext { get; set; } = null!;

    [TestMethod]
    public async Task OwnerSharesOwnRunWithTheHiddenRouteAndNobodyElseCan()
    {
        // The creation time contains "47.1", the latitude the snapshot is searched for below (#1278).
        var clock = new FixedTimeProvider(ShareLinkTestHost.YesterdayAt(20, 54).AddTicks(471_293_961));
        await using ShareLinkTestHost host = await ShareLinkTestHost.StartAsync(
            TestContext.CancellationToken, builder => builder.Services.AddSingleton<TimeProvider>(clock));
        (Guid owner, HttpClient client) = await host.SignedInAsync("owner@example.test");
        (Guid other, HttpClient otherClient) = await host.SignedInAsync("admin@example.test", AccountRoles.Operator);
        Guid run = await host.SeedRunAsync(owner, ShareLinkTestHost.YesterdayAt(7), track: true, heartRate: true);

        (Guid id, string path) = await ShareLinkTestHost.CreatedLinkAsync(client, ShareLinkTestHost.CardioLink(run));

        using (JsonDocument snapshot = await host.SnapshotAsync(owner, id))
        {
            JsonElement root = snapshot.RootElement;
            Assert.AreEqual("cardio", root.GetProperty("kind").GetString());
            Assert.AreEqual("Laufen über 5,2 km mit neuer Bestzeit über 5 km", root.GetProperty("headline").GetString());
            JsonElement include = root.GetProperty("include");
            Assert.IsFalse(include.GetProperty("bodyWeight").GetBoolean());
            Assert.IsFalse(include.GetProperty("meals").GetBoolean());
            Assert.IsFalse(include.GetProperty("heartRate").GetBoolean(), "a missing switch is off for cardio");
            JsonElement cardio = root.GetProperty("cardio");
            Assert.IsFalse(cardio.TryGetProperty("heartRate", out _));
            Assert.IsFalse(cardio.TryGetProperty("notes", out _));
            Assert.IsTrue(cardio.GetProperty("splits").EnumerateArray().All(split => !split.TryGetProperty("averageBpm", out _)));
            JsonElement route = cardio.GetProperty("route");
            int[] y = route.GetProperty("pieces").EnumerateArray().SelectMany(piece => piece.GetProperty("y").EnumerateArray())
                .Select(value => value.GetInt32()).ToArray();
            Assert.IsGreaterThan(4_000, y.Max(), "the visible part runs over about 4.8 km");
            Assert.IsLessThan(5_000, route.GetProperty("heightM").GetInt32());
            Assert.IsGreaterThan(100, cardio.GetProperty("elevation").GetProperty("distanceM").GetArrayLength());
            string createdAt = root.GetProperty("createdAtUtc").GetRawText();
            Assert.Contains("47.1", createdAt, "the clock of this test looks like the latitude");
            string json = root.GetRawText().Replace(createdAt, "null", StringComparison.Ordinal);
            Assert.DoesNotContain("atitude", json);
            Assert.DoesNotContain(ShareLinkTestHost.TrackLatitudeE6.ToString(CultureInfo.InvariantCulture), json);
            Assert.DoesNotContain(ShareLinkTestHost.TrackLongitudeE6.ToString(CultureInfo.InvariantCulture), json);
            Assert.DoesNotContain("47.1", json);
            Assert.DoesNotContain("Brustgurt", json);
            Assert.DoesNotContain("Kanal", json);
        }

        using HttpClient anonymous = host.Client();
        string page = await anonymous.GetStringAsync(path, TestContext.CancellationToken);
        Assert.Contains("<h2>Strecke</h2>", page);
        Assert.Contains("<polyline class=\"rt t", page);
        Assert.DoesNotContain("bpm", page);

        ShareLinkResponse item = (await client.GetFromJsonAsync<ShareLinkListResponse>(ShareLinkTestHost.LinksPath, TestContext.CancellationToken))!
            .Items.Single();
        Assert.AreEqual("cardio", item.Kind);
        Assert.AreEqual(run, item.CardioSessionId);
        Assert.IsNull(item.WorkoutId);
        Assert.IsNull(item.LocalDate);
        Assert.IsFalse(item.IncludeBodyWeight);
        Assert.IsFalse(item.IncludeMeals);
        Assert.IsFalse(item.IncludeHeartRate);

        // Another account, even an account operator, neither shares nor sees the run or its link.
        using (HttpResponseMessage foreign = await ShareLinkTestHost.CreateLinkAsync(otherClient, ShareLinkTestHost.CardioLink(run)))
        {
            Assert.AreEqual(HttpStatusCode.NotFound, foreign.StatusCode);
            Assert.AreEqual(ShareLinkException.NotFound, await ShareLinkTestHost.ProblemCodeAsync(foreign));
        }

        Assert.IsEmpty((await otherClient.GetFromJsonAsync<ShareLinkListResponse>(ShareLinkTestHost.LinksPath, TestContext.CancellationToken))!.Items);
        Guid foreignRun = await host.SeedRunAsync(other, ShareLinkTestHost.YesterdayAt(9), track: false);
        using (HttpResponseMessage notOwn = await ShareLinkTestHost.CreateLinkAsync(client, ShareLinkTestHost.CardioLink(foreignRun)))
        {
            Assert.AreEqual(HttpStatusCode.NotFound, notOwn.StatusCode);
        }

        await using AppDbContext context = host.Context(owner);
        var controller = new AccountExportController(new AccountDataExportQuery(context), TimeProvider.System)
        {
            ControllerContext = new ControllerContext { HttpContext = new DefaultHttpContext() },
        };
        ActionResult<AccountExportResponse> action = await controller.Get(TestContext.CancellationToken);
        ShareLinkExportResponse exported = ((AccountExportResponse)((OkObjectResult)action.Result!).Value!).ShareLinks!.Single();
        Assert.AreEqual("cardio", exported.Kind);
        Assert.AreEqual(run, exported.CardioSessionId);
    }

    [TestMethod]
    public async Task HeartRateAndNotesOfARunOnlyWithTheirSwitches()
    {
        await using ShareLinkTestHost host = await ShareLinkTestHost.StartAsync(TestContext.CancellationToken);
        (Guid owner, HttpClient client) = await host.SignedInAsync("owner@example.test");
        Guid measured = await host.SeedRunAsync(owner, ShareLinkTestHost.YesterdayAt(7), track: false, heartRate: true);
        Guid plain = await host.SeedRunAsync(owner, ShareLinkTestHost.YesterdayAt(17), track: false);

        (Guid on, string path) = await ShareLinkTestHost.CreatedLinkAsync(client, ShareLinkTestHost.CardioLink(measured, heartRate: true, notes: true));
        (Guid off, _) = await ShareLinkTestHost.CreatedLinkAsync(client, ShareLinkTestHost.CardioLink(measured, heartRate: false));
        (Guid withoutSeries, _) = await ShareLinkTestHost.CreatedLinkAsync(client, ShareLinkTestHost.CardioLink(plain, heartRate: true));

        using (JsonDocument snapshot = await host.SnapshotAsync(owner, on))
        {
            JsonElement cardio = snapshot.RootElement.GetProperty("cardio");
            JsonElement heartRate = cardio.GetProperty("heartRate");
            Assert.AreEqual(164, heartRate.GetProperty("maximumBpm").GetInt32());
            Assert.AreEqual("Brustgurt Test", heartRate.GetProperty("sensorName").GetString());
            Assert.AreEqual(140, heartRate.GetProperty("targetZone").GetProperty("lowBpm").GetInt32());
            Assert.AreEqual(600, heartRate.GetProperty("curve").GetProperty("bpm").GetArrayLength() * heartRate.GetProperty("curve").GetProperty("intervalSeconds").GetInt32() / 5);
            Assert.AreEqual(152, cardio.GetProperty("splits")[0].GetProperty("averageBpm").GetInt32());
            Assert.AreEqual("Runde am Kanal", cardio.GetProperty("notes").GetString());
            Assert.IsFalse(cardio.TryGetProperty("route", out _), "no track, no route");
        }

        using (JsonDocument snapshot = await host.SnapshotAsync(owner, off))
        {
            Assert.DoesNotContain("bpm", snapshot.RootElement.GetRawText(), StringComparison.OrdinalIgnoreCase);
        }

        using HttpClient anonymous = host.Client();
        string page = await anonymous.GetStringAsync(path, TestContext.CancellationToken);
        Assert.Contains("<h2>Puls</h2>", page);
        Assert.Contains("Gemessen mit Brustgurt Test", page);
        Assert.DoesNotContain("<h2>Strecke</h2>", page);
        Assert.Contains("<li><b>5,2 km</b><span>Distanz</span></li>", page);

        ShareLinkListResponse list = (await client.GetFromJsonAsync<ShareLinkListResponse>(ShareLinkTestHost.LinksPath, TestContext.CancellationToken))!;
        Assert.IsTrue(list.Items.Single(item => item.Id == on).IncludeHeartRate);
        Assert.IsFalse(list.Items.Single(item => item.Id == off).IncludeHeartRate);
        Assert.IsFalse(list.Items.Single(item => item.Id == withoutSeries).IncludeHeartRate, "stored on only with heart rate data");
    }

    [TestMethod]
    public async Task SessionsWithoutDistanceAndRecentRunsWithoutTheirTrackAreRefused()
    {
        await using ShareLinkTestHost host = await ShareLinkTestHost.StartAsync(TestContext.CancellationToken);
        (Guid owner, HttpClient client) = await host.SignedInAsync("owner@example.test");
        Guid rowing = await host.SeedRunAsync(owner, ShareLinkTestHost.YesterdayAt(7), track: false, configure: session =>
        {
            session.ActivityType = CardioActivityTypes.Rowing;
            session.DistanceKm = null;
        });
        Guid pending = await host.SeedRunAsync(owner, ShareLinkTestHost.YesterdayAt(9), track: false, configure: session => session.TrackRecorded = true);
        Guid lost = await host.SeedRunAsync(owner, DateTime.UtcNow.AddDays(-9), track: false, configure: session => session.TrackRecorded = true);

        using (HttpResponseMessage noDistance = await ShareLinkTestHost.CreateLinkAsync(client, ShareLinkTestHost.CardioLink(rowing)))
        {
            Assert.AreEqual(HttpStatusCode.BadRequest, noDistance.StatusCode);
            Assert.AreEqual(ShareLinkException.Invalid, await ShareLinkTestHost.ProblemCodeAsync(noDistance));
        }

        using (HttpResponseMessage waiting = await ShareLinkTestHost.CreateLinkAsync(client, ShareLinkTestHost.CardioLink(pending)))
        {
            Assert.AreEqual(HttpStatusCode.NotFound, waiting.StatusCode, "the track may still be on its way");
            Assert.AreEqual(ShareLinkException.NotFound, await ShareLinkTestHost.ProblemCodeAsync(waiting));
        }

        using (HttpResponseMessage unknown = await ShareLinkTestHost.CreateLinkAsync(client, ShareLinkTestHost.CardioLink(Guid.NewGuid())))
        {
            Assert.AreEqual(HttpStatusCode.NotFound, unknown.StatusCode);
        }

        using (HttpResponseMessage both = await ShareLinkTestHost.CreateLinkAsync(client, new
        {
            kind = "cardio",
            cardioSessionId = lost,
            workoutId = Guid.NewGuid(),
            expiresInDays = 7,
            includeNotes = false,
            includeBodyWeight = false,
            includeMeals = false,
        }))
        {
            Assert.AreEqual(HttpStatusCode.BadRequest, both.StatusCode);
        }

        // After seven days the track is not coming anymore: the link shows the session without a route.
        (Guid id, string path) = await ShareLinkTestHost.CreatedLinkAsync(client, ShareLinkTestHost.CardioLink(lost));
        using (JsonDocument snapshot = await host.SnapshotAsync(owner, id))
        {
            JsonElement cardio = snapshot.RootElement.GetProperty("cardio");
            Assert.IsFalse(cardio.TryGetProperty("route", out _));
            Assert.IsTrue(cardio.GetProperty("distanceFromGps").GetBoolean());
        }

        using HttpClient anonymous = host.Client();
        string page = await anonymous.GetStringAsync(path, TestContext.CancellationToken);
        Assert.Contains("<li><b>5,2 km</b><span>Distanz · GPS</span></li>", page);
        Assert.DoesNotContain("<h2>Strecke</h2>", page);
    }

    private sealed class FixedTimeProvider(DateTimeOffset utcNow) : TimeProvider
    {
        public override DateTimeOffset GetUtcNow() => utcNow;
    }
}
