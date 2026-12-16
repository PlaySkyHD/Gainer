using System.Text.Json;
using Gainer.Contracts.Sync;
using Gainer.Core.Profile;
using Gainer.Core.Training;
using Microsoft.AspNetCore.Builder;
using ModelContextProtocol.Client;

namespace Gainer.IntegrationTests;

/// <summary>The treadmill with its average incline over MCP (#937): log, read, correct, plan blocks and isolation.</summary>
public sealed partial class ConnectorFlowTests
{
    private static readonly string[] ClearIncline = ["inclinePercent"];

    [TestMethod]
    public async Task AssistantLogsAndCorrectsTreadmillSessionsWithIncline()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        Guid foreign = await SeedCardioAsync(other, Started, CardioActivityTypes.Treadmill);
        (Guid baseExercise, _) = await BaseStrengthExerciseAsync(owner);
        DateOnly day = Today.AddDays(-1);
        await SeedProfileAsync(owner, new UserProfileValues(day.AddYears(-35).AddDays(-30), 180m, ProfileSex.Male));
        await SeedCheckInAsync(owner, day.AddDays(-1), 80m);
        await using McpClient mcp = await ConnectWriterAsync(app, SyncProtocol.CurrentVersion);

        // 5 km in 30 minutes at 2 %: ACSM running with grade, 441 kcal from speed (fixture laufband-5-km-2-prozent).
        Dictionary<string, object?> treadmill = Log(day, "07:00", CardioActivityTypes.Treadmill, 30, 5m);
        treadmill["inclinePercent"] = 2m;
        Guid sessionId;
        using (JsonDocument logged = await WriteAsync(mcp, LogCardioTool, treadmill))
        {
            JsonElement result = logged.RootElement.GetProperty("result");
            sessionId = result.GetProperty("sessionId").GetGuid();
            Assert.AreEqual(CardioActivityTypes.Treadmill, result.GetProperty("activityType").GetString());
            Assert.AreEqual("Laufband", result.GetProperty("activityLabel").GetString());
            Assert.AreEqual(2.0m, result.GetProperty("inclinePercent").GetDecimal());
            AssertEnergy(result, 441m, UnitEnergyMethods.Speed);
            Assert.Contains("Ø-Steigung 2,0 %", logged.RootElement.GetProperty("summary").GetString()!);
        }

        using (JsonDocument list = await JsonAsync(mcp, "list_cardio_sessions", []))
        {
            JsonElement listed = list.RootElement.GetProperty("sessions").EnumerateArray().Single();
            Assert.AreEqual(sessionId, listed.GetProperty("sessionId").GetGuid());
            Assert.AreEqual(2.0m, listed.GetProperty("inclinePercent").GetDecimal());
        }

        // An incline only fits the treadmill and lies between 0 and 30 %; nothing is saved otherwise.
        Dictionary<string, object?> running = Log(day, "12:00", CardioActivityTypes.Running, 30, 5m);
        running["inclinePercent"] = 2m;
        await AssertRefusedAsync(mcp, LogCardioTool, "inclinePercent: ", running);
        Dictionary<string, object?> steep = Log(day, "12:00", CardioActivityTypes.Treadmill, 30, 5m);
        steep["inclinePercent"] = 31m;
        await AssertRefusedAsync(mcp, LogCardioTool, "inclinePercent: ", steep);
        // Values just outside the range or with a second decimal are refused, not rounded into it.
        foreach (decimal invalid in new[] { 30.04m, -0.04m, 2.25m })
        {
            Dictionary<string, object?> imprecise = Log(day, "12:00", CardioActivityTypes.Treadmill, 30, 5m);
            imprecise["inclinePercent"] = invalid;
            await AssertRefusedAsync(mcp, LogCardioTool, "inclinePercent: ", imprecise);
        }
        Assert.AreEqual(1, await CountAsync<CardioSession>(owner));

        // Correcting the incline shows it old → new and estimates the energy anew; clear removes it.
        Dictionary<string, object?> correction = new() { ["sessionId"] = sessionId, ["inclinePercent"] = 3m };
        Assert.Contains("Ø-Steigung 2,0 % → 3,0 %", await ConfirmationQuestionAsync(mcp, UpdateCardioTool, correction));
        await ConfirmAndWriteAsync(mcp, UpdateCardioTool, correction);
        CardioSession corrected = await StoredCardioAsync(owner, sessionId);
        Assert.AreEqual(3.0m, corrected.InclinePercent);
        Assert.AreEqual(459m, corrected.EnergyKcal);
        await ConfirmAndWriteAsync(mcp, UpdateCardioTool, new()
        {
            ["sessionId"] = sessionId,
            ["clear"] = Json(ClearIncline),
        });
        CardioSession cleared = await StoredCardioAsync(owner, sessionId);
        Assert.IsNull(cleared.InclinePercent);
        Assert.AreEqual(405m, cleared.EnergyKcal);
        await AssertRefusedAsync(mcp, UpdateCardioTool, "inclinePercent: ", new() { ["sessionId"] = sessionId, ["inclinePercent"] = -31m });
        await AssertRefusedAsync(mcp, UpdateCardioTool, "inclinePercent: ", new() { ["sessionId"] = sessionId, ["inclinePercent"] = 30.04m });

        // A plan takes a treadmill block by its wire or German name.
        using (JsonDocument saved = await WriteAsync(mcp, "save_training_plan", new()
        {
            ["name"] = "Beine",
            ["entries"] = Json(new[] { new { exerciseId = baseExercise } }),
            ["cardioBlocks"] = Json(new object[] { new { kind = "warmup", activity = "Laufband", targetMinutes = 10 } }),
        }))
        {
            JsonElement block = saved.RootElement.GetProperty("result").GetProperty("cardioBlocks").EnumerateArray().Single();
            Assert.AreEqual(CardioActivityTypes.Treadmill, block.GetProperty("activityType").GetString());
        }

        // The other user neither sees nor changes the session.
        await using McpClient reader = await ConnectStravaWriterAsync(app, "other@example.test", allowWrite: true);
        using (JsonDocument list = await JsonAsync(reader, "list_cardio_sessions", []))
        {
            Assert.AreSequenceEqual(
                new[] { foreign },
                list.RootElement.GetProperty("sessions").EnumerateArray().Select(item => item.GetProperty("sessionId").GetGuid()).ToArray());
        }
        await AssertRefusedAsync(reader, UpdateCardioTool, CardioNotFound, new() { ["sessionId"] = sessionId, ["inclinePercent"] = 1m });
        Assert.IsNull((await StoredCardioAsync(owner, sessionId)).InclinePercent);
    }
}
