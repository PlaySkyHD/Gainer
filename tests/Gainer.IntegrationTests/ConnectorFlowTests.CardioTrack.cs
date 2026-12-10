using System.Text.Json;
using Gainer.Contracts.Sync;
using Gainer.Core.Training;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using ModelContextProtocol.Client;
using ModelContextProtocol.Protocol;

namespace Gainer.IntegrationTests;

/// <summary>
/// Outdoor cardio with GPS (#823) in list_cardio_sessions and get_cardio_session: track flag, elevation, splits, best
/// efforts with personal bests, route summary and the thinned track, for the own sessions only.
/// </summary>
public sealed partial class ConnectorFlowTests
{
    private const int SeededTrackPoints = 1_500;

    [TestMethod]
    public async Task AssistantReadsSplitsBestEffortsAndTheRouteOfOwnSessionsOnly()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        Guid earlier = await SeedOutdoorRunAsync(owner, Started.AddDays(-7), [new CardioBestEffortValues(1_000, 280, 120)], track: false);
        Guid run = await SeedOutdoorRunAsync(
            owner,
            Started,
            [new CardioBestEffortValues(1_000, 290, 300), new CardioBestEffortValues(5_000, 1_500, 0)],
            track: true);
        Guid foreignRun = await SeedOutdoorRunAsync(other, Started, [new CardioBestEffortValues(1_000, 200, 0)], track: true);

        await using (McpClient mcp = await ConnectAsUserAsync(app, "owner@example.test"))
        {
            using (JsonDocument list = await JsonAsync(mcp, "list_cardio_sessions", []))
            {
                JsonElement[] sessions = list.RootElement.GetProperty("sessions").EnumerateArray().ToArray();
                Assert.AreSequenceEqual(new[] { run, earlier }, sessions.Select(item => item.GetProperty("sessionId").GetGuid()).ToArray());
                Assert.IsTrue(sessions[0].GetProperty("hasTrack").GetBoolean());
                Assert.AreEqual(42, sessions[0].GetProperty("elevationGainM").GetInt32());
            }

            using (JsonDocument detail = await JsonAsync(mcp, "get_cardio_session", new() { ["sessionId"] = run }))
            {
                JsonElement session = detail.RootElement;
                Assert.IsTrue(session.GetProperty("hasTrack").GetBoolean());
                Assert.AreEqual(42, session.GetProperty("elevationGainM").GetInt32());
                Assert.AreEqual(40, session.GetProperty("elevationLossM").GetInt32());
                JsonElement[] splits = session.GetProperty("splits").EnumerateArray().ToArray();
                Assert.HasCount(6, splits);
                Assert.AreEqual(200, splits[5].GetProperty("distanceM").GetInt32());
                Assert.AreEqual(152, splits[0].GetProperty("averageHeartRateBpm").GetInt32());
                JsonElement[] efforts = session.GetProperty("bestEfforts").EnumerateArray().ToArray();
                // 290 s for 1 km is slower than the 280 s a week before; the first 5 km is a personal best.
                Assert.IsFalse(efforts[0].GetProperty("isPersonalBest").GetBoolean());
                Assert.AreEqual(5_000, efforts[1].GetProperty("distanceM").GetInt32());
                Assert.IsTrue(efforts[1].GetProperty("isPersonalBest").GetBoolean());
                JsonElement route = session.GetProperty("routeSummary");
                Assert.AreEqual(SeededTrackPoints, route.GetProperty("pointCount").GetInt32());
                Assert.IsFalse(route.GetProperty("isLoop").GetBoolean());
                Assert.IsTrue(IsEmpty(session, "track"), "Coordinates only on request.");
            }

            IList<McpClientTool> tools = await mcp.ListToolsAsync(cancellationToken: TestContext.CancellationToken);
            JsonElement schema = tools.Single(tool => tool.Name == "get_cardio_session").ProtocolTool.OutputSchema!.Value;
            CallToolResult withTrack = await CallAsync(mcp, "get_cardio_session", new() { ["sessionId"] = run, ["includeTrack"] = true });
            Assert.IsFalse(withTrack.IsError ?? false, Text(withTrack));
            var schemaErrors = new List<string>();
            using (JsonDocument structured = JsonDocument.Parse(withTrack.StructuredContent!.Value.GetRawText()))
            {
                OutputSchemaChecker.Check(schema, schema, structured.RootElement, "get_cardio_session", schemaErrors);
            }
            Assert.IsEmpty(schemaErrors, string.Join("\n", schemaErrors));
            using (JsonDocument detail = JsonDocument.Parse(Text(withTrack)))
            {
                JsonElement[] points = detail.RootElement.GetProperty("track").EnumerateArray().ToArray();
                // Thinned like the app: at most 1,000 points, start and end kept.
                CardioTrackValues expected = GpsTrackThinning.Thin(SeededTrack(), null, GpsTrack.McpMaximumPoints);
                Assert.IsLessThanOrEqualTo(1_000, points.Length);
                Assert.IsGreaterThan(2, points.Length);
                Assert.HasCount(expected.Count, points);
                Assert.AreEqual(0m, points[0][0].GetDecimal());
                Assert.AreEqual(52.52m, points[0][1].GetDecimal());
                Assert.AreEqual(13.405m, points[0][2].GetDecimal());
                Assert.AreEqual(34.1m, points[0][3].GetDecimal());
                Assert.AreEqual((SeededTrackPoints - 1) * 1.2m, points[^1][0].GetDecimal());
                for (int index = 0; index < points.Length; index++)
                {
                    Assert.AreEqual(expected.OffsetsMs[index] / 1_000m, points[index][0].GetDecimal());
                    Assert.AreEqual(expected.LatitudesE6[index] / 1_000_000m, points[index][1].GetDecimal());
                    Assert.AreEqual(expected.LongitudesE6[index] / 1_000_000m, points[index][2].GetDecimal());
                    decimal? altitude = points[index][3].ValueKind == JsonValueKind.Null ? null : points[index][3].GetDecimal();
                    Assert.AreEqual(expected.AltitudesDm![index] / 10m, altitude);
                }
            }

            // The earlier session was recorded with GPS, but its track has not reached the server.
            using (JsonDocument pending = await JsonAsync(mcp, "get_cardio_session", new() { ["sessionId"] = earlier, ["includeTrack"] = true }))
            {
                Assert.IsTrue(pending.RootElement.GetProperty("hasTrack").GetBoolean());
                Assert.IsTrue(IsEmpty(pending.RootElement, "routeSummary"));
                Assert.IsTrue(IsEmpty(pending.RootElement, "track"));
                Assert.IsTrue(pending.RootElement.GetProperty("bestEfforts")[0].GetProperty("isPersonalBest").GetBoolean());
            }

            CallToolResult foreign = await CallAsync(mcp, "get_cardio_session", new() { ["sessionId"] = foreignRun, ["includeTrack"] = true });
            Assert.IsTrue(foreign.IsError);
            Assert.DoesNotContain("52.52", Text(foreign));
        }

        // The other user sees their own route, and their fast kilometre does not count against the owner.
        await using McpClient otherMcp = await ConnectAsUserAsync(app, "other@example.test");
        using (JsonDocument own = await JsonAsync(otherMcp, "get_cardio_session", new() { ["sessionId"] = foreignRun, ["includeTrack"] = true }))
        {
            Assert.IsTrue(own.RootElement.GetProperty("bestEfforts")[0].GetProperty("isPersonalBest").GetBoolean());
            Assert.AreEqual(SeededTrackPoints, own.RootElement.GetProperty("routeSummary").GetProperty("pointCount").GetInt32());
        }
        Assert.IsTrue((await CallAsync(otherMcp, "get_cardio_session", new() { ["sessionId"] = run })).IsError);
        using JsonDocument otherList = await JsonAsync(otherMcp, "list_cardio_sessions", []);
        Assert.AreEqual(foreignRun, otherList.RootElement.GetProperty("sessions").EnumerateArray().Single().GetProperty("sessionId").GetGuid());
    }

    [TestMethod]
    public async Task AssistantKeepsTheDistanceOfAGpsSessionAndShowsItsRouteAfterACorrection()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid run = await SeedOutdoorRunAsync(owner, Started, [new CardioBestEffortValues(1_000, 290, 300)], track: true);
        await using McpClient mcp = await ConnectWriterAsync(app, SyncProtocol.CurrentVersion);

        // The track sets the distance: neither a new value nor clearing it gets a token.
        const string kept = "Distanz einer Einheit mit GPS-Strecke";
        await AssertRefusedAsync(mcp, UpdateCardioTool, kept, new() { ["sessionId"] = run, ["distanceKm"] = 6m });
        await AssertRefusedAsync(mcp, UpdateCardioTool, kept, new() { ["sessionId"] = run, ["clear"] = Json(ClearDistance) });
        CardioSession unchanged = await StoredCardioAsync(owner, run);
        Assert.AreEqual(5.2m, unchanged.DistanceKm);

        // The note changes; the result carries best efforts and route like get_cardio_session, without coordinates.
        Dictionary<string, object?> note = new() { ["sessionId"] = run, ["notes"] = "Runde am Kanal" };
        string token = await ConfirmationTokenAsync(mcp, UpdateCardioTool, note);
        using (JsonDocument saved = await WriteAsync(mcp, UpdateCardioTool, new(note) { ["confirmationToken"] = token }))
        {
            JsonElement result = saved.RootElement.GetProperty("result");
            Assert.AreEqual(5.2m, result.GetProperty("distanceKm").GetDecimal());
            Assert.IsTrue(result.GetProperty("hasTrack").GetBoolean());
            Assert.AreEqual(1_000, result.GetProperty("bestEfforts")[0].GetProperty("distanceM").GetInt32());
            Assert.AreEqual(SeededTrackPoints, result.GetProperty("routeSummary").GetProperty("pointCount").GetInt32());
            Assert.IsTrue(IsEmpty(result, "track"));
        }

        CardioSession stored = await StoredCardioAsync(owner, run);
        Assert.AreEqual("Runde am Kanal", stored.Notes);
        Assert.AreEqual(5.2m, stored.DistanceKm);
        Assert.IsTrue(stored.TrackRecorded);
        Assert.HasCount(6, stored.Splits!);
    }

    private static CardioTrackValues SeededTrack() => new(
        Enumerable.Range(0, SeededTrackPoints).Select(index => index * 1_200).ToArray(),
        Enumerable.Range(0, SeededTrackPoints).Select(index => 52_520_000 + index * 30).ToArray(),
        Enumerable.Range(0, SeededTrackPoints).Select(index => 13_405_000 + (index % 7) * 25).ToArray(),
        Enumerable.Range(0, SeededTrackPoints).Select(index => index % 2 == 0 ? 341 + index % 50 : (int?)null).ToArray());

    /// <summary>
    /// A 5.2 km outdoor run with splits and the given best efforts; with <paramref name="track"/> also a stored track
    /// of 1,500 points every 1.2 s, zigzagging slightly, every second point without altitude.
    /// </summary>
    private async Task<Guid> SeedOutdoorRunAsync(
        Guid userId, DateTime startedAtUtc, IReadOnlyList<CardioBestEffortValues> bestEfforts, bool track)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        CardioSession session = Cardio(Guid.NewGuid(), startedAtUtc, null, DateTime.UtcNow, CardioActivityTypes.Running);
        session.AveragePowerWatts = null;
        session.DistanceKm = 5.2m;
        session.TrackRecorded = true;
        session.ElevationGainM = 42;
        session.ElevationLossM = 40;
        session.Splits = Enumerable.Range(1, 6)
            .Select(index => new CardioSplitValues(index, index < 6 ? 1_000 : 200, index < 6 ? 300 : 60, 7, 6, 152))
            .ToArray();
        session.BestEfforts = bestEfforts;
        context.CardioSessions.Add(session);
        if (track)
        {
            CardioTrackValues values = SeededTrack();
            context.CardioTracks.Add(new CardioTrack
            {
                SessionId = session.Id,
                OffsetsMs = values.OffsetsMs.ToArray(),
                LatitudesE6 = values.LatitudesE6.ToArray(),
                LongitudesE6 = values.LongitudesE6.ToArray(),
                AltitudesDm = values.AltitudesDm!.ToArray(),
                CreatedAtUtc = DateTime.UtcNow,
            });
        }
        await context.SaveChangesAsync(TestContext.CancellationToken);
        return session.Id;
    }
}
