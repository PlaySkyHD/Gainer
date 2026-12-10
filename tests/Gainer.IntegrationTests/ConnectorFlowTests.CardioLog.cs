using System.Globalization;
using System.Text.Json;
using Gainer.Contracts.Sync;
using Gainer.Core.Access;
using Gainer.Core.Insights;
using Gainer.Core.Integrations;
using Gainer.Core.Training;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using Microsoft.EntityFrameworkCore;
using ModelContextProtocol.Client;
using ModelContextProtocol.Protocol;

namespace Gainer.IntegrationTests;

/// <summary>Logging a missing cardio session afterwards over MCP (#834): source, energy, overlap and isolation.</summary>
public sealed partial class ConnectorFlowTests
{
    private const string LogCardioTool = "log_cardio_session";

    [TestMethod]
    public async Task AssistantLogsMissingCardioSession()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        Guid foreign = await SeedCardioAsync(other, Started, CardioActivityTypes.Running);
        DateOnly day = Today.AddDays(-1);
        Dictionary<string, object?> run = new()
        {
            ["activityType"] = "running",
            ["date"] = Day(day),
            ["startTime"] = "18:00",
            ["durationMinutes"] = 30,
            ["distanceKm"] = 5m,
            ["averageHeartRateBpm"] = 140,
            ["notes"] = " Locker ",
        };

        Guid sessionId;
        await using (McpClient mcp = await ConnectWriterAsync(app, SyncProtocol.CurrentVersion))
        {
            // Without a check-in weight there is no estimate: energy and method stay empty, not 0.
            using (JsonDocument logged = await WriteAsync(mcp, LogCardioTool, run))
            {
                Assert.AreEqual(
                    $"Cardio-Einheit Laufen {LocalStart(day, "18:00")} nachgetragen: 30 min, 5 km, Ø 140 bpm, Energie leer " +
                    "(ohne Körpergewicht keine Schätzung).",
                    logged.RootElement.GetProperty("summary").GetString());
                JsonElement result = logged.RootElement.GetProperty("result");
                sessionId = result.GetProperty("sessionId").GetGuid();
                Assert.AreEqual(CardioActivityTypes.Running, result.GetProperty("activityType").GetString());
                Assert.AreEqual(CardioSessionSources.Manual, result.GetProperty("source").GetString());
                Assert.AreEqual(140, result.GetProperty("averageHeartRateBpm").GetInt32());
                Assert.AreEqual(140m, result.GetProperty("metrics").GetProperty("averageHeartRateBpm").GetDecimal());
                Assert.AreEqual(JsonValueKind.Null, result.GetProperty("maxHeartRateBpm").ValueKind);
                Assert.IsEmpty(result.GetProperty("heartRateBpm").EnumerateArray().ToArray());
                Assert.AreEqual(30, result.GetProperty("durationMinutes").GetInt32());
                Assert.AreEqual("Locker", result.GetProperty("notes").GetString());
                Assert.AreEqual(JsonValueKind.Null, result.GetProperty("energyKcal").ValueKind);
                Assert.AreEqual(JsonValueKind.Null, result.GetProperty("energyMethod").ValueKind);
            }

            // A repeat after a timeout returns the first result and logs nothing new.
            using (JsonDocument repeated = await JsonAsync(mcp, LogCardioTool, run))
            {
                Assert.AreEqual("AlreadyDone", repeated.RootElement.GetProperty("status").GetString());
                Assert.AreEqual(sessionId, repeated.RootElement.GetProperty("result").GetProperty("sessionId").GetGuid());
            }

            Assert.AreEqual(1, await CountAsync<CardioSession>(owner));

            // Both read tools show the source and the average given when logging.
            using (JsonDocument list = await JsonAsync(mcp, "list_cardio_sessions", new()))
            {
                JsonElement listed = list.RootElement.GetProperty("sessions").EnumerateArray().Single();
                Assert.AreEqual(sessionId, listed.GetProperty("sessionId").GetGuid());
                Assert.AreEqual(CardioSessionSources.Manual, listed.GetProperty("source").GetString());
                Assert.AreEqual(140, listed.GetProperty("averageHeartRateBpm").GetInt32());
                Assert.AreEqual(JsonValueKind.Null, listed.GetProperty("maxHeartRateBpm").ValueKind);
            }

            using (JsonDocument read = await JsonAsync(mcp, "get_cardio_session", new() { ["sessionId"] = sessionId }))
            {
                Assert.AreEqual(140, read.RootElement.GetProperty("averageHeartRateBpm").GetInt32());
                Assert.AreEqual(5, read.RootElement.GetProperty("sampleIntervalSeconds").GetInt32());
            }

            // Correcting the note keeps source, source name and the average.
            await ConfirmAndWriteAsync(mcp, UpdateCardioTool, new() { ["sessionId"] = sessionId, ["notes"] = "Locker, Wind" });
        }

        CardioSession stored = await StoredCardioAsync(owner, sessionId);
        Assert.AreEqual(CardioSessionSources.Manual, stored.Source);
        Assert.AreEqual(await ConnectorNameAsync(owner), stored.SourceName);
        Assert.AreEqual(140, stored.AverageHeartRateBpm);
        Assert.AreEqual("Locker, Wind", stored.Notes);
        Assert.IsEmpty(stored.HeartRateBpm);
        Assert.IsEmpty(stored.RrIntervalsMs);
        Assert.IsNull(stored.Pauses);
        Assert.IsNull(stored.Phases);
        Assert.IsNull(stored.TargetZoneLowBpm);
        Assert.AreEqual(TimeZoneInfo.ConvertTimeToUtc(day.ToDateTime(new TimeOnly(18, 0)), LocalDays.Default), stored.StartedAtUtc);
        Assert.AreEqual(stored.StartedAtUtc.AddMinutes(30), stored.EndedAtUtc);

        // The phone pulls the new session as a foreign change: a batch without an origin mutation.
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            Guid?[] mutations = await (
                from item in context.ChangeItems
                join batch in context.ChangeBatches on item.BatchId equals batch.Id
                where item.ResourceType == nameof(Gainer.Core.Mutations.ResourceKind.CardioSession) &&
                    item.ResourceId == sessionId
                select batch.MutationId).ToArrayAsync(TestContext.CancellationToken);
            Assert.IsNotEmpty(mutations);
            Assert.IsTrue(mutations.All(mutation => mutation is null));
        }

        // The other user neither sees the session nor the tool on a connection that may only read.
        await using McpClient reader = await ConnectStravaWriterAsync(app, "other@example.test", allowWrite: false);
        Assert.DoesNotContain(LogCardioTool, (await reader.ListToolsAsync(cancellationToken: TestContext.CancellationToken))
            .Select(tool => tool.Name));
        CallToolResult refused = await CallAsync(reader, LogCardioTool, run);
        Assert.IsTrue(refused.IsError);
        Assert.Contains("may only read", Text(refused));
        using (JsonDocument list = await JsonAsync(reader, "list_cardio_sessions", new()))
        {
            Assert.AreSequenceEqual(
                new[] { foreign },
                list.RootElement.GetProperty("sessions").EnumerateArray().Select(item => item.GetProperty("sessionId").GetGuid()).ToArray());
        }

        Assert.AreEqual(1, await CountAsync<CardioSession>(other));
        Assert.AreEqual(1, await CountAsync<CardioSession>(owner));
    }

    [TestMethod]
    public async Task AssistantLogsCardioEnergyLikeTheApp()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        DateOnly day = Today.AddDays(-1);
        await SeedCheckInAsync(owner, day.AddDays(-1), 80m);
        await using McpClient mcp = await ConnectWriterAsync(app, SyncProtocol.CurrentVersion);

        // A run of 5 km in 30 minutes (167 m/min) is estimated from its speed.
        using (JsonDocument logged = await WriteAsync(mcp, LogCardioTool, Log(day, "07:00", CardioActivityTypes.Running, 30, 5m)))
        {
            JsonElement result = logged.RootElement.GetProperty("result");
            Assert.AreEqual(UnitEnergyMethods.Speed, result.GetProperty("energyMethod").GetString());
            decimal kcal = result.GetProperty("energyKcal").GetDecimal();
            Assert.IsGreaterThan(0m, kcal);
            Assert.EndsWith(
                $"{kcal.ToString("#,##0.##", CultureInfo.GetCultureInfo("de-DE"))} kcal (aus Tempo geschätzt).",
                logged.RootElement.GetProperty("summary").GetString()!);
        }

        // The cross trainer has no speed rule: duration and weight. An average heart rate alone gives no heart rate estimate.
        Dictionary<string, object?> elliptical = Log(day, "09:00", CardioActivityTypes.Elliptical, 40, null);
        elliptical["averageHeartRateBpm"] = 150;
        using (JsonDocument logged = await WriteAsync(mcp, LogCardioTool, elliptical))
        {
            Assert.AreEqual(UnitEnergyMethods.Met, logged.RootElement.GetProperty("result").GetProperty("energyMethod").GetString());
            Assert.Contains("(aus Dauer und Gewicht geschätzt)", logged.RootElement.GetProperty("summary").GetString()!);
        }

        // Energy given counts as entered by hand.
        Dictionary<string, object?> manual = Log(day, "12:00", CardioActivityTypes.Running, 30, 5m);
        manual["energyKcal"] = 350m;
        using (JsonDocument logged = await WriteAsync(mcp, LogCardioTool, manual))
        {
            AssertEnergy(logged.RootElement.GetProperty("result"), 350m, UnitEnergyMethods.Manual);
            Assert.Contains("350 kcal (von Hand)", logged.RootElement.GetProperty("summary").GetString()!);
        }

        CardioSession[] stored = await StoredCardioSessionsAsync(owner);
        Assert.HasCount(3, stored);
        Assert.AreEqual(UnitEnergy.AlgorithmVersion, stored.Single(item => item.EnergyMethod == UnitEnergyMethods.Speed).EnergyAlgorithm);
        Assert.IsNull(stored.Single(item => item.EnergyMethod == UnitEnergyMethods.Manual).EnergyAlgorithm);
    }

    [TestMethod]
    public async Task AssistantCannotLogOverlappingOrInvalidCardio()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        DateOnly day = Today.AddDays(-2);
        DateTime watchStart = TimeZoneInfo.ConvertTimeToUtc(day.ToDateTime(new TimeOnly(18, 0)), LocalDays.Default);
        Guid watch = await SeedCardioAsync(owner, watchStart, CardioActivityTypes.Running, session =>
        {
            session.Source = CardioSessionSources.HealthKit;
            session.SourceName = "Apple Watch";
        });
        await using McpClient mcp = await ConnectWriterAsync(app, SyncProtocol.CurrentVersion);

        // 18:15–18:45 shares 15 of the 30 minutes with the watch run: refused with a pointer to the stored session.
        await AssertRefusedAsync(mcp, LogCardioTool,
            $"Nicht nachgetragen: Es gibt schon die Cardio-Einheit Laufen {LocalStart(day, "18:00")} (30 min, aus Apple " +
            $"Health importiert von Apple Watch, sessionId {watch}), die sich mindestens zur Hälfte mit dieser " +
            "überschneidet. Fehlen dort Werte, korrigiere sie mit update_cardio_session, statt eine zweite anzulegen.",
            Log(day, "18:15", CardioActivityTypes.Running, 30, 5m));
        Assert.AreEqual(1, await CountAsync<CardioSession>(owner));

        // 18:18–18:48 shares 12 minutes (40 %): a different session.
        Dictionary<string, object?> later = Log(day, "18:18", CardioActivityTypes.Walking, 30, null);
        (await WriteAsync(mcp, LogCardioTool, later)).Dispose();
        Assert.AreEqual(2, await CountAsync<CardioSession>(owner));

        // again skips only the repeat check; the logged session itself now overlaps.
        await AssertRefusedAsync(mcp, LogCardioTool,
            $"Gehen {LocalStart(day, "18:18")} (30 min, nachgetragen von {await ConnectorNameAsync(owner)}",
            new(later) { ["again"] = true });

        // Invalid values are tool errors, and nothing is saved.
        DateTime nowLocal = TimeZoneInfo.ConvertTimeFromUtc(DateTime.UtcNow, LocalDays.Default);
        Dictionary<string, object?> valid = Log(day, "06:00", CardioActivityTypes.Running, 30, 5m);
        await AssertRefusedAsync(mcp, LogCardioTool, "activityType must be one of",
            new(valid) { ["activityType"] = "Swimming" });
        await AssertRefusedAsync(mcp, LogCardioTool, "durationMinutes must be between 1 and 1440",
            new(valid) { ["durationMinutes"] = 0 });
        await AssertRefusedAsync(mcp, LogCardioTool, "durationMinutes must be between 1 and 1440",
            new(valid) { ["durationMinutes"] = 1441 });
        await AssertRefusedAsync(mcp, LogCardioTool, "date must lie between 30 days ago",
            new(valid) { ["date"] = Day(Today.AddDays(-31)) });
        await AssertRefusedAsync(mcp, LogCardioTool, "The session must be over",
            new(valid)
            {
                ["date"] = Day(DateOnly.FromDateTime(nowLocal)),
                ["startTime"] = nowLocal.ToString("HH:mm", CultureInfo.InvariantCulture),
                ["durationMinutes"] = 60,
            });
        await AssertRefusedAsync(mcp, LogCardioTool, "startTime must be a local time", new(valid) { ["startTime"] = "abends" });
        await AssertRefusedAsync(mcp, LogCardioTool, "distanceKm: The value must be between 0 and 1000",
            new(valid) { ["distanceKm"] = 1001m });
        await AssertRefusedAsync(mcp, LogCardioTool, "energyKcal: The energy must be between 0 and 20000",
            new(valid) { ["energyKcal"] = 20001m });
        await AssertRefusedAsync(mcp, LogCardioTool, "averageHeartRateBpm: The average heart rate must be between 25 and 250",
            new(valid) { ["averageHeartRateBpm"] = 251 });
        await AssertRefusedAsync(mcp, LogCardioTool, "notes: Notes cannot exceed 2000 characters",
            new(valid) { ["notes"] = new string('x', 2001) });
        Assert.AreEqual(2, await CountAsync<CardioSession>(owner));
    }

    [TestMethod]
    public async Task CardioLogWaitsForAnAppThatKnowsLoggedSessions()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        await using McpClient mcp = await ConnectWriterAsync(app, SyncProtocol.ManualCardioVersion - 1);

        // An app on protocol 16 would take the session for its own recording and export it to Apple Health.
        await AssertRefusedAsync(mcp, LogCardioTool, "update the app",
            Log(Today.AddDays(-1), "18:00", CardioActivityTypes.Running, 30, 5m));
        Assert.AreEqual(0, await CountAsync<CardioSession>(owner));
    }

    [TestMethod]
    public async Task LoggedCardioReachesStravaOnlyWhenSent()
    {
        var strava = new StravaApiFake();
        await using WebApplication app = await CreateApplicationAsync(services => UseStravaFake(services, strava));
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        await ConnectStravaAsync(app, owner);
        await using McpClient mcp = await ConnectWriterAsync(app, SyncProtocol.CurrentVersion);
        Guid sessionId;
        using (JsonDocument logged = await WriteAsync(mcp, LogCardioTool,
            Log(Today.AddDays(-1), "18:00", CardioActivityTypes.Running, 30, 5m)))
        {
            sessionId = logged.RootElement.GetProperty("result").GetProperty("sessionId").GetGuid();
        }

        // The worker leaves the logged session alone even with the automatic export switched on and the session settled.
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            StravaConnection connection = await context.StravaConnections.SingleAsync(TestContext.CancellationToken);
            connection.CardioExportSinceUtc = DateTime.UtcNow.AddDays(-10);
            CardioSession session = await context.CardioSessions.SingleAsync(TestContext.CancellationToken);
            session.UpdatedAtUtc = DateTime.UtcNow.AddHours(-1);
            await context.SaveChangesAsync(TestContext.CancellationToken);
        }

        await RunStravaExportAsync(app, owner);
        Assert.AreEqual(0, await CountStravaExportsAsync(owner));
        Assert.IsNull(await StravaStateAsync(mcp, sessionId));

        // Sent on request, it becomes a manual Strava activity without a file.
        await ConfirmAndWriteAsync(mcp, SendToStravaTool, new() { ["sessionId"] = sessionId });
        await RunStravaExportAsync(app, owner);
        StravaManualActivity created = strava.Created.Single();
        Assert.AreEqual(("Laufen", "Run", 1800, 5000m), (created.Name, created.SportType, created.ElapsedSeconds, created.DistanceMeters));
        Assert.IsEmpty(strava.Uploads);
        JsonElement? state = await StravaStateAsync(mcp, sessionId);
        Assert.AreEqual("Completed", state?.GetProperty("status").GetString());
        Assert.AreEqual(9101, state?.GetProperty("activityId").GetInt64());
    }

    private static Dictionary<string, object?> Log(
        DateOnly day, string startTime, string activityType, int durationMinutes, decimal? distanceKm) => new()
        {
            ["activityType"] = activityType,
            ["date"] = Day(day),
            ["startTime"] = startTime,
            ["durationMinutes"] = durationMinutes,
            ["distanceKm"] = distanceKm,
        };

    private static string Day(DateOnly day) => day.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);

    /// <summary>Date and local start time as the tool names them, e.g. „vom 09.12.2026 um 18:00“.</summary>
    private static string LocalStart(DateOnly day, string startTime) =>
        $"vom {day.ToString("dd.MM.yyyy", CultureInfo.InvariantCulture)} um {startTime}";

    private async Task<string?> ConnectorNameAsync(Guid userId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        return await context.DeviceSessions.AsNoTracking()
            .Where(item => item.UserId == userId && item.Kind == DeviceSessionKind.Connector)
            .Select(item => item.DeviceName)
            .SingleAsync(TestContext.CancellationToken);
    }

    private async Task<CardioSession[]> StoredCardioSessionsAsync(Guid userId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        return await context.CardioSessions.AsNoTracking().ToArrayAsync(TestContext.CancellationToken);
    }
}
