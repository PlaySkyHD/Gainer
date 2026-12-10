using System.Globalization;
using System.Text.Json;
using Gainer.Contracts.Sync;
using Gainer.Core.Insights;
using Gainer.Core.Profile;
using Gainer.Core.Training;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using Microsoft.EntityFrameworkCore;
using ModelContextProtocol.Client;
using ModelContextProtocol.Protocol;

namespace Gainer.IntegrationTests;

/// <summary>Correcting and deleting cardio sessions over MCP (#833): confirmation, energy like the app and isolation.</summary>
public sealed partial class ConnectorFlowTests
{
    private const string UpdateCardioTool = "update_cardio_session";
    private const string DeleteCardioTool = "delete_cardio_session";
    private const string CardioNotFound = "The cardio session was not found.";
    private static readonly string[] CardioWriteTools = [UpdateCardioTool, DeleteCardioTool];
    private static readonly string[] ClearNotes = ["notes"];
    private static readonly string[] ClearDistance = ["distanceKm"];
    private static readonly string[] ClearEnergy = ["energyKcal"];
    private static readonly string[] ClearPower = ["averagePowerWatts"];
    private static readonly string[] ClearUnknown = ["pace"];

    [TestMethod]
    public async Task AssistantChangesOwnCardioSessions()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        Guid run = await SeedCardioAsync(owner, Started, CardioActivityTypes.Running, session =>
        {
            session.TemplateName = "Intervalle";
            session.Phases = [new CardioPhaseValues(0, 600, "Warm-up", 100, 120)];
            session.Pauses = [new CardioPauseValues(600, 660)];
            session.Source = CardioSessionSources.HealthKit;
            session.SourceName = "Apple Watch";
        });
        Guid row = await SeedCardioAsync(owner, Started.AddHours(-3), CardioActivityTypes.Rowing);
        Guid foreign = await SeedCardioAsync(other, Started, CardioActivityTypes.Running);
        await using McpClient mcp = await ConnectWriterAsync(app, SyncProtocol.CurrentVersion);
        string start = CardioStart(Started);

        // The first call only previews the change with old and new value; nothing is saved.
        Dictionary<string, object?> distance = new() { ["sessionId"] = run, ["distanceKm"] = 6m };
        Assert.AreEqual(
            $"Cardio-Einheit Laufen {start} ändern: Distanz 12,5 km → 6 km?",
            await ConfirmationQuestionAsync(mcp, UpdateCardioTool, distance));
        Assert.AreEqual(1, (await StoredCardioAsync(owner, run)).Version);

        // With the token exactly that value changes; heart rate, phases, pauses, source and the note stay.
        string token = await ConfirmationTokenAsync(mcp, UpdateCardioTool, distance);
        using (JsonDocument saved = await WriteAsync(mcp, UpdateCardioTool, new(distance) { ["confirmationToken"] = token }))
        {
            JsonElement result = saved.RootElement.GetProperty("result");
            Assert.AreEqual(6m, result.GetProperty("distanceKm").GetDecimal());
            AssertEnergy(result, 300m, UnitEnergyMethods.Manual);
        }

        using (JsonDocument read = await JsonAsync(mcp, "get_cardio_session", new() { ["sessionId"] = run }))
        {
            JsonElement session = read.RootElement;
            Assert.AreEqual(6m, session.GetProperty("distanceKm").GetDecimal());
            Assert.AreEqual("Locker", session.GetProperty("notes").GetString());
            Assert.AreEqual(CardioSessionSources.HealthKit, session.GetProperty("source").GetString());
            Assert.AreEqual("Apple Watch", session.GetProperty("sourceName").GetString());
            Assert.AreSequenceEqual(ExpectedHeartRate, session.GetProperty("heartRateBpm").EnumerateArray().Select(value => value.GetInt32()).ToArray());
            Assert.AreEqual("Warm-up", session.GetProperty("phases")[0].GetProperty("name").GetString());
            Assert.AreEqual(600, session.GetProperty("pauses")[0].GetProperty("startOffsetSeconds").GetInt32());
        }

        CardioSession stored = await StoredCardioAsync(owner, run);
        Assert.AreEqual(2, stored.Version);
        Assert.AreSequenceEqual(ExpectedRrIntervals, stored.RrIntervalsMs);
        Assert.AreEqual("Gurt", stored.SensorName);
        Assert.AreEqual(150, stored.RecoveryStartBpm);

        // A note and an emptied distance in one call; the question names both changes.
        Dictionary<string, object?> noteAndDistance = new()
        {
            ["sessionId"] = run,
            ["notes"] = "  Intervalle hart ",
            ["clear"] = Json(ClearDistance),
        };
        Assert.AreEqual(
            $"Cardio-Einheit Laufen {start} ändern: Distanz 6 km → leer; Notiz „Locker“ → „Intervalle hart“?",
            await ConfirmationQuestionAsync(mcp, UpdateCardioTool, noteAndDistance));
        await ConfirmAndWriteAsync(mcp, UpdateCardioTool, noteAndDistance);
        stored = await StoredCardioAsync(owner, run);
        Assert.IsNull(stored.DistanceKm);
        Assert.AreEqual("Intervalle hart", stored.Notes);

        // clear empties the note; clearing it again, also with an empty note, changes nothing and needs no confirmation.
        await ConfirmAndWriteAsync(mcp, UpdateCardioTool, new() { ["sessionId"] = run, ["clear"] = Json(ClearNotes) });
        Assert.IsNull((await StoredCardioAsync(owner, run)).Notes);
        using (JsonDocument unchanged = await JsonAsync(mcp, UpdateCardioTool, new() { ["sessionId"] = run, ["clear"] = Json(ClearNotes) }))
        {
            Assert.AreEqual("Unchanged", unchanged.RootElement.GetProperty("status").GetString());
            Assert.AreEqual("Die Cardio-Einheit hatte schon diese Werte.", unchanged.RootElement.GetProperty("summary").GetString());
            Assert.AreEqual(run, unchanged.RootElement.GetProperty("result").GetProperty("sessionId").GetGuid());
        }

        using (JsonDocument unchanged = await JsonAsync(mcp, UpdateCardioTool, new() { ["sessionId"] = run, ["notes"] = " " }))
        {
            Assert.AreEqual("Unchanged", unchanged.RootElement.GetProperty("status").GetString());
        }

        // A long note is shortened in the question only.
        Assert.AreEqual(
            $"Cardio-Einheit Laufen {start} ändern: Notiz leer → „{new string('a', 80)}…“?",
            await ConfirmationQuestionAsync(mcp, UpdateCardioTool, new() { ["sessionId"] = run, ["notes"] = new string('a', 81) }));

        // Power only where the activity has it, rounded to the stored precision; clearing it empties it.
        await ConfirmAndWriteAsync(mcp, UpdateCardioTool, new() { ["sessionId"] = row, ["averagePowerWatts"] = 210.456m });
        Assert.AreEqual(210.46m, (await StoredCardioAsync(owner, row)).AveragePowerWatts);
        await ConfirmAndWriteAsync(mcp, UpdateCardioTool, new() { ["sessionId"] = row, ["clear"] = Json(ClearPower) });
        Assert.IsNull((await StoredCardioAsync(owner, row)).AveragePowerWatts);

        // An empty note clears it like clear.
        await ConfirmAndWriteAsync(mcp, UpdateCardioTool, new() { ["sessionId"] = row, ["notes"] = "" });
        Assert.IsNull((await StoredCardioAsync(owner, row)).Notes);

        // Refused values and arguments: a tool error, no token, no change.
        await AssertRefusedAsync(mcp, UpdateCardioTool, "Diese Sportart hat keine Ø-Leistung.",
            new() { ["sessionId"] = run, ["averagePowerWatts"] = 200m });
        await AssertRefusedAsync(mcp, UpdateCardioTool, "1000", new() { ["sessionId"] = run, ["distanceKm"] = 1001m });
        await AssertRefusedAsync(mcp, UpdateCardioTool, "20000", new() { ["sessionId"] = run, ["energyKcal"] = 20001m });
        await AssertRefusedAsync(mcp, UpdateCardioTool, "2000", new() { ["sessionId"] = run, ["notes"] = new string('x', 2001) });
        await AssertRefusedAsync(mcp, UpdateCardioTool, "Unknown field to clear: pace",
            new() { ["sessionId"] = run, ["clear"] = Json(ClearUnknown) });
        await AssertRefusedAsync(mcp, UpdateCardioTool, "set and cleared at once",
            new() { ["sessionId"] = run, ["distanceKm"] = 5m, ["clear"] = Json(ClearDistance) });
        await AssertRefusedAsync(mcp, UpdateCardioTool, "Give at least one value", new() { ["sessionId"] = run });
        await AssertRefusedAsync(mcp, UpdateCardioTool, CardioNotFound, new() { ["sessionId"] = foreign, ["distanceKm"] = 3m });
        Assert.AreEqual(4, (await StoredCardioAsync(owner, run)).Version);

        // The other user cannot change or delete the owner's session, not even with the owner's tokens.
        Dictionary<string, object?> change = new() { ["sessionId"] = run, ["distanceKm"] = 7m };
        Dictionary<string, object?> remove = new() { ["sessionId"] = run };
        string changeToken = await ConfirmationTokenAsync(mcp, UpdateCardioTool, change);
        string removeToken = await ConfirmationTokenAsync(mcp, DeleteCardioTool, remove);
        await using (McpClient stranger = await ConnectStravaWriterAsync(app, "other@example.test", allowWrite: true))
        {
            await AssertRefusedAsync(stranger, UpdateCardioTool, CardioNotFound, new(change) { ["confirmationToken"] = changeToken });
            await AssertRefusedAsync(stranger, DeleteCardioTool, CardioNotFound, new(remove) { ["confirmationToken"] = removeToken });
        }

        stored = await StoredCardioAsync(owner, run);
        Assert.AreEqual(4, stored.Version);
        Assert.IsNull(stored.DistanceKm);
        Assert.AreEqual(1, (await StoredCardioAsync(other, foreign)).Version);
    }

    [TestMethod]
    public async Task AssistantCorrectsCardioEnergyLikeTheApp()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        DateOnly day = LocalDays.DateOf(Started, LocalDays.Default);
        await SeedCheckInAsync(owner, day.AddDays(-1), 80m);
        // 30 minutes of running without distance; four heart rate samples are far below 80 % of the active time.
        Guid run = await SeedCardioAsync(owner, Started, CardioActivityTypes.Running, session => session.DistanceKm = null);
        Guid early = await SeedCardioAsync(owner, Started.AddDays(-3), CardioActivityTypes.Running);
        await using McpClient mcp = await ConnectWriterAsync(app, SyncProtocol.CurrentVersion);
        string start = CardioStart(Started);

        // Clearing the energy restores the estimate: 9.3 MET · 80 kg − 80 kcal per hour (1 MET without profile) for 0.5 h.
        await ConfirmAndWriteAsync(mcp, UpdateCardioTool, new() { ["sessionId"] = run, ["clear"] = Json(ClearEnergy) });
        await AssertCardioEnergyAsync(mcp, run, 332m, UnitEnergyMethods.Met);

        // A distance at 200 m/min calculates anew with the ACSM running equation: 0.5 · (43.5 · 80 · 0.3 − 80).
        Dictionary<string, object?> distance = new() { ["sessionId"] = run, ["distanceKm"] = 6m };
        Assert.AreEqual(
            $"Cardio-Einheit Laufen {start} ändern: Distanz leer → 6 km; Energie 332 kcal (geschätzt) → 482 kcal (geschätzt)?",
            await ConfirmationQuestionAsync(mcp, UpdateCardioTool, distance));
        await ConfirmAndWriteAsync(mcp, UpdateCardioTool, distance);
        await AssertCardioEnergyAsync(mcp, run, 482m, UnitEnergyMethods.Speed);
        Assert.AreEqual(UnitEnergy.AlgorithmVersion, (await StoredCardioAsync(owner, run)).EnergyAlgorithm);

        // Energy given by the user counts as entered by hand and stays when the distance changes.
        Assert.AreEqual(
            $"Cardio-Einheit Laufen {start} ändern: Energie 482 kcal (geschätzt) → 300 kcal (von Hand)?",
            await ConfirmationQuestionAsync(mcp, UpdateCardioTool, new() { ["sessionId"] = run, ["energyKcal"] = 300m }));
        await ConfirmAndWriteAsync(mcp, UpdateCardioTool, new() { ["sessionId"] = run, ["energyKcal"] = 300m });
        await AssertCardioEnergyAsync(mcp, run, 300m, UnitEnergyMethods.Manual);
        Assert.IsNull((await StoredCardioAsync(owner, run)).EnergyAlgorithm);
        await ConfirmAndWriteAsync(mcp, UpdateCardioTool, new() { ["sessionId"] = run, ["distanceKm"] = 5m });
        await AssertCardioEnergyAsync(mcp, run, 300m, UnitEnergyMethods.Manual);

        // Energy from the watch stays too; the same energy again is no change.
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            CardioSession session = await context.CardioSessions.SingleAsync(item => item.Id == run, TestContext.CancellationToken);
            session.EnergyKcal = 412m;
            session.EnergyMethod = UnitEnergyMethods.Watch;
            await context.SaveChangesAsync(TestContext.CancellationToken);
        }

        await ConfirmAndWriteAsync(mcp, UpdateCardioTool, new() { ["sessionId"] = run, ["distanceKm"] = 7m });
        await AssertCardioEnergyAsync(mcp, run, 412m, UnitEnergyMethods.Watch);
        using (JsonDocument same = await JsonAsync(mcp, UpdateCardioTool, new() { ["sessionId"] = run, ["energyKcal"] = 412m }))
        {
            Assert.AreEqual("Unchanged", same.RootElement.GetProperty("status").GetString());
        }

        Assert.AreEqual(
            $"Cardio-Einheit Laufen {start} ändern: Energie 412 kcal (von der Uhr) → 400 kcal (von Hand)?",
            await ConfirmationQuestionAsync(mcp, UpdateCardioTool, new() { ["sessionId"] = run, ["energyKcal"] = 400m }));

        // Without a check-in on or before its day, a cleared energy is missing, not zero.
        await ConfirmAndWriteAsync(mcp, UpdateCardioTool, new() { ["sessionId"] = early, ["clear"] = Json(ClearEnergy) });
        using (JsonDocument missing = await JsonAsync(mcp, "get_cardio_session", new() { ["sessionId"] = early }))
        {
            Assert.IsTrue(IsEmpty(missing.RootElement, "energyKcal"));
            Assert.IsTrue(IsEmpty(missing.RootElement, "energyMethod"));
        }

        // Without a weight, clearing the missing energy again changes nothing and needs no confirmation.
        using (JsonDocument same = await JsonAsync(mcp, UpdateCardioTool, new() { ["sessionId"] = early, ["clear"] = Json(ClearEnergy) }))
        {
            Assert.AreEqual("Unchanged", same.RootElement.GetProperty("status").GetString());
        }

        Assert.AreEqual(2, (await StoredCardioAsync(owner, early)).Version);

        // Once a weight for that day is logged, clearing the missing energy again restores the estimate: 12.5 km in
        // 30 minutes are 416.7 m/min, 0.5 h · ((0.2 · 416.7 + 3.5) · 80 · 0.3 − 80 kcal per hour) ≈ 1002.
        await SeedCheckInAsync(owner, day.AddDays(-3), 80m);
        Dictionary<string, object?> restore = new() { ["sessionId"] = early, ["clear"] = Json(ClearEnergy) };
        Assert.AreEqual(
            $"Cardio-Einheit Laufen {CardioStart(Started.AddDays(-3))} ändern: Energie leer → 1.002 kcal (geschätzt)?",
            await ConfirmationQuestionAsync(mcp, UpdateCardioTool, restore));
        await ConfirmAndWriteAsync(mcp, UpdateCardioTool, restore);
        await AssertCardioEnergyAsync(mcp, early, 1002m, UnitEnergyMethods.Speed);
    }

    [TestMethod]
    public async Task AssistantRecalculatesCardioEnergyFromPowerHeartRateAndWeight()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        DateOnly day = LocalDays.DateOf(Started, LocalDays.Default);
        await SeedCheckInAsync(owner, day.AddDays(-1), 80m);
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            // Sex and age without height: the heart rate equation applies, the basal rate stays 1 kcal per kg and hour.
            context.UserProfiles.Add(new UserProfile
            {
                Id = Guid.NewGuid(),
                Sex = ProfileSex.Male,
                BirthDate = day.AddYears(-40),
                CreatedAtUtc = DateTime.UtcNow,
                UpdatedAtUtc = DateTime.UtcNow,
                Version = 1,
            });
            await context.SaveChangesAsync(TestContext.CancellationToken);
        }

        // 30 minutes on the bike at 180 W with one minute of pause: 29 active minutes.
        Guid bike = await SeedCardioAsync(owner, Started, CardioActivityTypes.IndoorCycling,
            session => session.Pauses = [new CardioPauseValues(600, 660)]);
        Guid row = await SeedCardioAsync(owner, Started.AddHours(-3), CardioActivityTypes.Rowing, session =>
        {
            session.AveragePowerWatts = null;
            session.HeartRateBpm = [.. Enumerable.Repeat(140, 360)];
        });
        Guid imported = await SeedCardioAsync(owner, Started.AddHours(-6), CardioActivityTypes.Running, session =>
        {
            session.Source = CardioSessionSources.HealthKit;
            session.EnergyKcal = 250m;
            session.EnergyMethod = UnitEnergyMethods.Imported;
        });
        await using McpClient mcp = await ConnectWriterAsync(app, SyncProtocol.CurrentVersion);

        // ACSM leg ergometry over the active time: 29/60 h · ((1.8 · 180 · 6.12 + 7 · 80) · 0.3 − 80 kcal per hour) ≈ 330.
        await ConfirmAndWriteAsync(mcp, UpdateCardioTool, new() { ["sessionId"] = bike, ["clear"] = Json(ClearEnergy) });
        await AssertCardioEnergyAsync(mcp, bike, 330m, UnitEnergyMethods.Power);

        // Clearing it again resolves the same estimate: nothing to confirm or save.
        using (JsonDocument same = await JsonAsync(mcp, UpdateCardioTool, new() { ["sessionId"] = bike, ["clear"] = Json(ClearEnergy) }))
        {
            Assert.AreEqual("Unchanged", same.RootElement.GetProperty("status").GetString());
        }

        Assert.AreEqual(2, (await StoredCardioAsync(owner, bike)).Version);
        Assert.StartsWith(
            $"Cardio-Einheit Rad-Ergometer {CardioStart(Started)} (29 min) löschen?",
            await ConfirmationQuestionAsync(mcp, DeleteCardioTool, new() { ["sessionId"] = bike }));
        await AssertRefusedAsync(mcp, UpdateCardioTool, "3000", new() { ["sessionId"] = bike, ["averagePowerWatts"] = 3001m });

        // Keytel for a 40-year-old man at 140 bpm: 0.5 h · ((−55.0969 + 0.6309 · 140 + 0.1988 · 80 + 0.2017 · 40)
        // kJ per minute / 4.184 · 60 − 80) ≈ 370.
        await ConfirmAndWriteAsync(mcp, UpdateCardioTool, new() { ["sessionId"] = row, ["clear"] = Json(ClearEnergy) });
        await AssertCardioEnergyAsync(mcp, row, 370m, UnitEnergyMethods.HeartRate);

        // Energy imported from Apple Health stays like the watch's; the question names its origin.
        await ConfirmAndWriteAsync(mcp, UpdateCardioTool, new() { ["sessionId"] = imported, ["distanceKm"] = 8m });
        await AssertCardioEnergyAsync(mcp, imported, 250m, UnitEnergyMethods.Imported);
        Assert.AreEqual(
            $"Cardio-Einheit Laufen {CardioStart(Started.AddHours(-6))} ändern: Energie 250 kcal (aus Apple Health) → 200 kcal (von Hand)?",
            await ConfirmationQuestionAsync(mcp, UpdateCardioTool, new() { ["sessionId"] = imported, ["energyKcal"] = 200m }));

        // The token covers the estimate the question showed: a new weight on that day makes it outdated.
        Dictionary<string, object?> distance = new() { ["sessionId"] = bike, ["distanceKm"] = 20m };
        string token = await ConfirmationTokenAsync(mcp, UpdateCardioTool, distance);
        await SeedCheckInAsync(owner, day, 70m);
        using (JsonDocument outdated = await JsonAsync(mcp, UpdateCardioTool, new(distance) { ["confirmationToken"] = token }))
        {
            Assert.AreEqual("ConfirmationRequired", outdated.RootElement.GetProperty("status").GetString());
            Assert.Contains("Energie 330 kcal (geschätzt) → 325 kcal (geschätzt)", outdated.RootElement.GetProperty("summary").GetString()!);
            Assert.Contains("passt nicht mehr", outdated.RootElement.GetProperty("summary").GetString()!);
        }

        Assert.AreEqual(12.5m, (await StoredCardioAsync(owner, bike)).DistanceKm);

        // A change on the phone in between outdates the token too; nothing is saved with it.
        token = await ConfirmationTokenAsync(mcp, UpdateCardioTool, distance);
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            CardioSession session = await context.CardioSessions.SingleAsync(item => item.Id == bike, TestContext.CancellationToken);
            session.Notes = "Vom Telefon";
            session.Version++;
            await context.SaveChangesAsync(TestContext.CancellationToken);
        }

        using (JsonDocument outdated = await JsonAsync(mcp, UpdateCardioTool, new(distance) { ["confirmationToken"] = token }))
        {
            Assert.AreEqual("ConfirmationRequired", outdated.RootElement.GetProperty("status").GetString());
        }

        CardioSession stored = await StoredCardioAsync(owner, bike);
        Assert.AreEqual(12.5m, stored.DistanceKm);
        Assert.AreEqual("Vom Telefon", stored.Notes);
    }

    [TestMethod]
    public async Task AssistantDeletesOwnCardioSessionsOnlyAfterConfirmation()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        Guid recorded = await SeedCardioAsync(owner, Started, CardioActivityTypes.IndoorCycling);
        Guid imported = await SeedCardioAsync(owner, Started.AddHours(-3), CardioActivityTypes.Running, session =>
        {
            session.AveragePowerWatts = null;
            session.Source = CardioSessionSources.HealthKit;
            session.SourceName = "Apple Watch";
        });
        Guid foreign = await SeedCardioAsync(other, Started, CardioActivityTypes.Running);

        await using (McpClient mcp = await ConnectWriterAsync(app, SyncProtocol.CurrentVersion))
        {
            Dictionary<string, object?> deleteRecorded = new() { ["sessionId"] = recorded };
            Assert.AreEqual(
                $"Cardio-Einheit Rad-Ergometer {CardioStart(Started)} (30 min) löschen? Sie verschwindet aus Gainer; die App " +
                "löscht sie auch aus Apple Health, falls sie dorthin exportiert wurde. Eine schon an Strava gesendete " +
                "Aktivität bleibt dort bestehen.",
                await ConfirmationQuestionAsync(mcp, DeleteCardioTool, deleteRecorded));
            Assert.AreEqual(
                $"Cardio-Einheit Laufen {CardioStart(Started.AddHours(-3))} (30 min) löschen? Sie verschwindet aus Gainer und " +
                "wird nicht erneut aus Apple Health importiert; das Workout in Apple Health bleibt bestehen. Eine schon an " +
                "Strava gesendete Aktivität bleibt dort bestehen.",
                await ConfirmationQuestionAsync(mcp, DeleteCardioTool, new() { ["sessionId"] = imported }));
            Assert.AreEqual(3, await CountAsync<CardioSession>(owner) + await CountAsync<CardioSession>(other));

            using (JsonDocument deleted = await WriteAsync(mcp, DeleteCardioTool, new(deleteRecorded)
            {
                ["confirmationToken"] = await ConfirmationTokenAsync(mcp, DeleteCardioTool, deleteRecorded),
            }))
            {
                Assert.AreEqual(
                    $"Cardio-Einheit Rad-Ergometer {CardioStart(Started)} gelöscht.",
                    deleted.RootElement.GetProperty("summary").GetString());
            }

            await ConfirmAndWriteAsync(mcp, DeleteCardioTool, new() { ["sessionId"] = imported });
            using (JsonDocument list = await JsonAsync(mcp, "list_cardio_sessions", new()))
            {
                Assert.IsEmpty(list.RootElement.GetProperty("sessions").EnumerateArray().ToArray());
            }

            await AssertRefusedAsync(mcp, DeleteCardioTool, CardioNotFound, new() { ["sessionId"] = recorded });
            await AssertRefusedAsync(mcp, DeleteCardioTool, CardioNotFound, new() { ["sessionId"] = foreign });
        }

        // The phone pulls both deletions as foreign changes: tombstones in batches without an origin mutation.
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            Assert.AreEqual(0, await context.CardioSessions.CountAsync(TestContext.CancellationToken));
            var tombstones = await (
                from item in context.ChangeItems
                join batch in context.ChangeBatches on item.BatchId equals batch.Id
                where item.ResourceType == nameof(Gainer.Core.Mutations.ResourceKind.CardioSession) && item.IsTombstone
                select new { item.ResourceId, batch.MutationId }).ToListAsync(TestContext.CancellationToken);
            Assert.HasCount(2, tombstones);
            Assert.IsTrue(tombstones.All(item => item.MutationId == null));
            Assert.Contains(recorded, tombstones.Select(item => item.ResourceId));
            Assert.Contains(imported, tombstones.Select(item => item.ResourceId));
        }

        Assert.AreEqual(1, (await StoredCardioAsync(other, foreign)).Version);

        // A connection that may only read sees neither tool, and calling one changes nothing.
        await using McpClient reader = await ConnectStravaWriterAsync(app, "other@example.test", allowWrite: false);
        string[] listed = [.. (await reader.ListToolsAsync(cancellationToken: TestContext.CancellationToken)).Select(tool => tool.Name)];
        Assert.IsTrue(CardioWriteTools.All(name => !listed.Contains(name)));
        CallToolResult refused = await CallAsync(reader, DeleteCardioTool, new() { ["sessionId"] = foreign });
        Assert.IsTrue(refused.IsError);
        Assert.Contains("may only read", Text(refused));
        Assert.AreEqual(1, await CountAsync<CardioSession>(other));
    }

    /// <summary>A finished 30-minute session from <paramref name="startedAtUtc"/> with 300 kcal entered by hand.</summary>
    private async Task<Guid> SeedCardioAsync(
        Guid userId, DateTime startedAtUtc, string activityType, Action<CardioSession>? adjust = null)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        CardioSession session = Cardio(Guid.NewGuid(), startedAtUtc, null, DateTime.UtcNow, activityType);
        if (!CardioActivityTypes.HasPower(activityType))
        {
            session.AveragePowerWatts = null;
        }

        adjust?.Invoke(session);
        context.CardioSessions.Add(session);
        await context.SaveChangesAsync(TestContext.CancellationToken);
        return session.Id;
    }

    private async Task<CardioSession> StoredCardioAsync(Guid userId, Guid sessionId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        return await context.CardioSessions.AsNoTracking().SingleAsync(item => item.Id == sessionId, TestContext.CancellationToken);
    }

    private async Task AssertCardioEnergyAsync(McpClient mcp, Guid sessionId, decimal kcal, string method)
    {
        using JsonDocument read = await JsonAsync(mcp, "get_cardio_session", new() { ["sessionId"] = sessionId });
        AssertEnergy(read.RootElement, kcal, method);
    }

    /// <summary>Date and start time as the questions name them, e.g. „vom 09.12.2026 um 08:00“.</summary>
    private static string CardioStart(DateTime startedAtUtc)
    {
        DateTime local = TimeZoneInfo.ConvertTimeFromUtc(startedAtUtc, LocalDays.Default);
        return $"vom {local.ToString("dd.MM.yyyy", CultureInfo.InvariantCulture)} um " +
            $"{local.ToString("HH:mm", CultureInfo.InvariantCulture)}";
    }
}
