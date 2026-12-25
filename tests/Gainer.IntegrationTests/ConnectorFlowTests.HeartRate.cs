using System.Text.Json;
using Gainer.Contracts.Sync;
using Gainer.Core.Mutations;
using Gainer.Core.Training;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using Microsoft.EntityFrameworkCore;
using ModelContextProtocol.Client;
using ModelContextProtocol.Protocol;

namespace Gainer.IntegrationTests;

/// <summary>The heart rate of a strength workout in get_workout, get_workout_summary and update_workout.</summary>
public sealed partial class ConnectorFlowTests
{
    /// <summary>
    /// 44 values at 5 s from the start: set 1 at 60 s (start 95, peak 150, value 118 at +60 s), set 2 at 150 s
    /// (start 100 after set 1, peak 160, value 125 at +60 s). The mean of all values is exactly 112.
    /// </summary>
    private static readonly int[] StrengthHeartRate = StrengthHeartRateSeries();

    [TestMethod]
    public async Task GetWorkoutAndSummaryShowOwnHeartRatePerSetAndExercise()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        (Guid exerciseId, _) = await BaseStrengthExerciseAsync(owner);
        (Guid ownWorkout, Guid bench, Guid incline) = await SeedHeartRateWorkoutAsync(owner, "Push", exerciseId);
        (Guid foreignWorkout, _, _) = await SeedHeartRateWorkoutAsync(other, "Fremd", exerciseId);
        Guid plainWorkout = await SeedWorkoutAsync(owner, "Ohne Puls");
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        (_, OAuthTokens tokens) = await ConnectAsync(app, authenticator);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        using (JsonDocument workout = await JsonAsync(mcp, "get_workout", new() { ["workoutId"] = ownWorkout }))
        {
            JsonElement root = workout.RootElement;
            Assert.AreEqual(112, root.GetProperty("averageHeartRateBpm").GetInt32());
            Assert.AreEqual(160, root.GetProperty("maxHeartRateBpm").GetInt32());
            Assert.AreEqual(34, root.GetProperty("heartRateRecovery60AverageBpm").GetInt32());
            Assert.AreEqual("Polar H10", root.GetProperty("heartRateSensorName").GetString());
            Assert.AreEqual(5, root.GetProperty("sampleIntervalSeconds").GetInt32());
            Assert.AreSequenceEqual(StrengthHeartRate, root.GetProperty("heartRateBpm").Deserialize<int[]>()!);
            JsonElement first = root.GetProperty("exercises")[0].GetProperty("sets")[0];
            Assert.AreEqual(Started.AddSeconds(60), first.GetProperty("completedAtUtc").GetDateTime().ToUniversalTime());
            Assert.AreEqual(95, first.GetProperty("startHeartRateBpm").GetInt32());
            Assert.AreEqual(150, first.GetProperty("peakHeartRateBpm").GetInt32());
            Assert.AreEqual(55, first.GetProperty("heartRateRiseBpm").GetInt32());
            Assert.AreEqual(32, first.GetProperty("heartRateRecovery60Bpm").GetInt32());
            Assert.AreEqual(JsonValueKind.Null, first.GetProperty("heartRateNote").ValueKind);
            JsonElement untimed = root.GetProperty("exercises")[0].GetProperty("sets")[1];
            Assert.AreEqual(JsonValueKind.Null, untimed.GetProperty("completedAtUtc").ValueKind);
            Assert.AreEqual(JsonValueKind.Null, untimed.GetProperty("startHeartRateBpm").ValueKind);
            JsonElement second = root.GetProperty("exercises")[1].GetProperty("sets")[0];
            Assert.AreEqual(100, second.GetProperty("startHeartRateBpm").GetInt32());
            Assert.AreEqual(160, second.GetProperty("peakHeartRateBpm").GetInt32());
            Assert.AreEqual(35, second.GetProperty("heartRateRecovery60Bpm").GetInt32());
        }

        using (JsonDocument summary = await JsonAsync(mcp, "get_workout_summary", new() { ["workoutId"] = ownWorkout }))
        {
            JsonElement root = summary.RootElement;
            Assert.AreEqual(112, root.GetProperty("averageHeartRateBpm").GetInt32());
            Assert.AreEqual(160, root.GetProperty("maxHeartRateBpm").GetInt32());
            Assert.AreEqual(34, root.GetProperty("heartRateRecovery60AverageBpm").GetInt32());
            JsonElement[] exercises = [.. root.GetProperty("exerciseHeartRates").EnumerateArray()];
            Assert.HasCount(2, exercises);
            Assert.AreEqual(bench, exercises[0].GetProperty("workoutExerciseId").GetGuid());
            Assert.AreEqual("Bankdrücken", exercises[0].GetProperty("exerciseName").GetString());
            Assert.AreEqual(95, exercises[0].GetProperty("averageStartHeartRateBpm").GetInt32());
            Assert.AreEqual(55, exercises[0].GetProperty("averageHeartRateRiseBpm").GetInt32());
            Assert.AreEqual(incline, exercises[1].GetProperty("workoutExerciseId").GetGuid());
            Assert.AreEqual(160, exercises[1].GetProperty("averagePeakHeartRateBpm").GetInt32());
            Assert.AreEqual(35, exercises[1].GetProperty("averageHeartRateRecovery60Bpm").GetInt32());
        }

        using (JsonDocument plain = await JsonAsync(mcp, "get_workout", new() { ["workoutId"] = plainWorkout }))
        {
            Assert.AreEqual(0, plain.RootElement.GetProperty("heartRateBpm").GetArrayLength());
            Assert.AreEqual(JsonValueKind.Null, plain.RootElement.GetProperty("averageHeartRateBpm").ValueKind);
        }

        foreach (string tool in new[] { "get_workout", "get_workout_summary" })
        {
            CallToolResult foreign = await CallAsync(mcp, tool, new() { ["workoutId"] = foreignWorkout });
            Assert.IsTrue(foreign.IsError, tool);
            Assert.DoesNotContain("Fremd", Text(foreign));
            Assert.DoesNotContain("Polar", Text(foreign));
        }
    }

    [TestMethod]
    public async Task WorkoutWritesWaitForTheTimedSetsProtocolAndCorrectionsKeepSeriesAndSetTimes()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        (Guid exerciseId, _) = await BaseStrengthExerciseAsync(owner);
        (Guid workoutId, Guid bench, Guid incline) = await SeedHeartRateWorkoutAsync(owner, "Push", exerciseId);
        (Guid foreignWorkout, _, _) = await SeedHeartRateWorkoutAsync(other, "Fremd", exerciseId);
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        Guid writer = await RegisterWriterAsync(appClient, SyncProtocol.TimedSetsVersion - 1);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: true);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        // An app before TimedSetsVersion would drop values of a set (#1189): a logged workout waits for the update.
        CallToolResult oldApp = await CallAsync(mcp, "log_workout", new()
        {
            ["date"] = Iso(Today.AddDays(-1)),
            ["startTime"] = "18:00",
            ["durationMinutes"] = 60,
            ["exercises"] = Json(new[] { new { exerciseId, sets = new[] { new { weightKg = 60m, repetitions = 10 } } } }),
        });
        Assert.IsTrue(oldApp.IsError);
        Assert.Contains("update the app", Text(oldApp));
        Assert.AreEqual(0, await ServerBatchesAsync(owner));

        await RegisterWriterAsync(appClient, SyncProtocol.TimedSetsVersion, writer);
        await ConfirmAndWriteAsync(mcp, "update_workout", new()
        {
            ["workoutId"] = workoutId,
            ["title"] = "Push am Abend",
            ["exercises"] = Json(new object[]
            {
                new { workoutExerciseId = bench, sets = new[] { new { weightKg = 62.5m, repetitions = 8 }, new { weightKg = 62.5m, repetitions = 8 }, new { weightKg = 60m, repetitions = 10 } } },
                new { workoutExerciseId = incline, sets = new[] { new { weightKg = 40m, repetitions = 12 } } },
            }),
        });

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            Workout stored = await context.Workouts.AsNoTracking().SingleAsync(item => item.Id == workoutId, TestContext.CancellationToken);
            Assert.AreEqual("Push am Abend", stored.Title);
            Assert.AreSequenceEqual(StrengthHeartRate, stored.HeartRateBpm);
            Assert.AreEqual("Polar H10", stored.HeartRateSensorName);
            DateTime?[] benchTimes = await context.WorkoutSets.Where(item => item.WorkoutExerciseId == bench)
                .OrderBy(item => item.Position).Select(item => item.CompletedAtUtc).ToArrayAsync(TestContext.CancellationToken);
            Assert.AreSequenceEqual(new DateTime?[] { Started.AddSeconds(60), null, null }, benchTimes);
            Assert.AreEqual(Started.AddSeconds(150), await context.WorkoutSets.Where(item => item.WorkoutExerciseId == incline)
                .Select(item => item.CompletedAtUtc).SingleAsync(TestContext.CancellationToken));
        }

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, other))
        {
            Workout foreign = await context.Workouts.AsNoTracking().SingleAsync(item => item.Id == foreignWorkout, TestContext.CancellationToken);
            Assert.AreEqual(1, foreign.Version);
        }

        Assert.AreEqual(0, await ServerBatchesAsync(other));
    }

    private static int[] StrengthHeartRateSeries()
    {
        int[] series = Enumerable.Repeat(110, 44).ToArray();
        series[4] = 95;
        series[12] = 150;
        series[20] = 100;
        series[24] = 118;
        series[30] = 160;
        series[42] = 125;
        return series;
    }

    /// <summary>Bench press with a timed and an untimed set, incline press with one timed set, and the series above.</summary>
    private async Task<(Guid WorkoutId, Guid Bench, Guid Incline)> SeedHeartRateWorkoutAsync(Guid userId, string title, Guid exerciseId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        Guid workoutId = Guid.NewGuid();
        Guid bench = Guid.NewGuid();
        Guid incline = Guid.NewGuid();
        await new WorkoutMutationHandler(context, new CurrentUser(userId), TimeProvider.System, null).CreateAsync(
            CreateWorkoutMutation.Create(
                MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1),
                new WorkoutValues(workoutId, title, null, Started, Started.AddHours(1), "exercise", null, null,
                [
                    new WorkoutExerciseValues(bench, exerciseId, "Bankdrücken", "strength", null, null,
                    [
                        new WorkoutSetValues(Guid.NewGuid(), "normal", 60m, 10, null, null, Started.AddSeconds(60)),
                        new WorkoutSetValues(Guid.NewGuid(), "normal", 60m, 10, null, null),
                    ]),
                    new WorkoutExerciseValues(incline, exerciseId, "Schrägbank", "strength", null, null,
                    [
                        new WorkoutSetValues(Guid.NewGuid(), "normal", 40m, 12, null, null, Started.AddSeconds(150)),
                    ]),
                ],
                HeartRate: new WorkoutHeartRateValues(5, StrengthHeartRate, "Polar H10"))),
            TestContext.CancellationToken);
        return (workoutId, bench, incline);
    }
}
