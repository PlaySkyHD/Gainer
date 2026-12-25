using System.Text.Json;
using Gainer.Contracts.Sync;
using Gainer.Core.Training;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using Microsoft.EntityFrameworkCore;
using ModelContextProtocol.Client;

namespace Gainer.IntegrationTests;

/// <summary>Exercises measured in time or distance over MCP (#1189): log, read, figures, refusals and isolation.</summary>
public sealed partial class ConnectorFlowTests
{
    [TestMethod]
    public async Task AssistantLogsAndReadsHoldsAndCarries()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        _ = await CreateUserAsync(app, "other@example.test");
        Guid plank = await BaseExerciseIdAsync(owner, "Unterarmstütz (Plank)");
        Guid walk = await BaseExerciseIdAsync(owner, "Farmer's Walk (Kurzhantel)");
        await using McpClient mcp = await ConnectWriterAsync(app, SyncProtocol.CurrentVersion);

        await LogTimedWorkoutAsync(mcp, Today.AddDays(-3), plank, 50, walk, 30);
        Guid latest = await LogTimedWorkoutAsync(mcp, Today.AddDays(-1), plank, 60, walk, 40);

        using (JsonDocument workout = await JsonAsync(mcp, "get_workout", new() { ["workoutId"] = latest }))
        {
            JsonElement hold = workout.RootElement.GetProperty("exercises")[0].GetProperty("sets")[0];
            Assert.AreEqual(60, hold.GetProperty("durationSeconds").GetInt32());
            Assert.IsFalse(hold.TryGetProperty("repetitions", out JsonElement repetitions) && repetitions.ValueKind == JsonValueKind.Number);
            JsonElement carry = workout.RootElement.GetProperty("exercises")[1].GetProperty("sets")[0];
            Assert.AreEqual(40, carry.GetProperty("distanceMeters").GetInt32());
        }

        using (JsonDocument summary = await JsonAsync(mcp, "get_workout_summary", new() { ["workoutId"] = latest }))
        {
            Assert.AreEqual(2, summary.RootElement.GetProperty("countedSets").GetInt32());
            Assert.AreEqual(0m, summary.RootElement.GetProperty("volumeKgRepetitions").GetDecimal());
            JsonElement[] best = summary.RootElement.GetProperty("bestTimedSets").EnumerateArray().ToArray();
            Assert.AreEqual((60, 10), (best[0].GetProperty("durationSeconds").GetInt32(), best[0].GetProperty("durationChangeSeconds").GetInt32()));
            Assert.AreEqual((40, 10), (best[1].GetProperty("distanceMeters").GetInt32(), best[1].GetProperty("distanceChangeMeters").GetInt32()));
            Assert.AreEqual(32m, best[1].GetProperty("loadKg").GetDecimal());
        }

        using (JsonDocument progress = await JsonAsync(mcp, "get_exercise_progress", new() { ["exerciseId"] = plank }))
        {
            Assert.AreEqual(60m, progress.RootElement.GetProperty("records").GetProperty("maxDurationSeconds").GetDecimal());
        }

        using (JsonDocument analysis = await JsonAsync(mcp, "get_training_analysis", []))
        {
            Assert.AreEqual(0, analysis.RootElement.GetProperty("exercises").GetArrayLength());
        }

        await AssertForeignMeasuresAreRefusedAsync(mcp, plank, walk);

        // Changing a set keeps the exercise and shows the seconds in the question.
        Dictionary<string, object?> correction = new()
        {
            ["workoutId"] = latest,
            ["exercises"] = Json(new object[]
            {
                new { exerciseId = plank, sets = new[] { new { durationSeconds = 75 } } },
            }),
        };
        Assert.Contains("1:15 min", await ConfirmationQuestionAsync(mcp, "update_workout", correction));
        await ConfirmAndWriteAsync(mcp, "update_workout", correction);
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            WorkoutSet stored = await context.WorkoutSets.SingleAsync(item => item.WorkoutId == latest, TestContext.CancellationToken);
            Assert.AreEqual(75, stored.DurationSeconds);
        }

        await using McpClient reader = await ConnectStravaWriterAsync(app, "other@example.test", allowWrite: true);
        await AssertNotVisibleAsync(reader, latest);
    }

    [TestMethod]
    public async Task OwnExercisesTakeTheNewTypesAndAnOlderAppBlocksTheWrite()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        await using (McpClient outdated = await ConnectWriterAsync(app, SyncProtocol.TimedSetsVersion - 1))
        {
            Assert.IsTrue((await CallAsync(outdated, "save_exercise", new()
            {
                ["name"] = "Dead Hang",
                ["type"] = "Duration",
            })).IsError);
        }
        Assert.AreEqual(0, await ServerBatchesAsync(owner));

        await using WebApplication currentApp = await CreateApplicationAsync();
        Guid current = await CreateUserAsync(currentApp, "owner@example.test");
        await using McpClient mcp = await ConnectWriterAsync(currentApp, SyncProtocol.CurrentVersion);
        using JsonDocument saved = await WriteAsync(mcp, "save_exercise", new()
        {
            ["name"] = "Dead Hang",
            ["type"] = "Duration",
        });
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, current);
        Exercise exercise = await context.Exercises.SingleAsync(item => item.OwnerUserId == current, TestContext.CancellationToken);
        Assert.AreEqual(ExerciseType.Duration, exercise.ExerciseType);
    }

    /// <summary>The app loads its catalog over HTTP; an older one sends no protocol version and gets the former types.</summary>
    [TestMethod]
    public async Task TheCatalogEndpointKeepsItsDefaultsAndReadsTheProtocolVersion()
    {
        await using WebApplication app = await CreateApplicationAsync();
        _ = await CreateUserAsync(app, "owner@example.test");
        using HttpClient client = CreateClient(app);
        await client.AuthenticateAsync("owner@example.test", Password);

        using (JsonDocument page = await CatalogAsync(client, ""))
        {
            Assert.AreEqual(0, page.RootElement.GetProperty("offset").GetInt32());
            Assert.AreEqual(50, page.RootElement.GetProperty("limit").GetInt32());
            Assert.AreEqual(50, page.RootElement.GetProperty("items").GetArrayLength());
        }
        using (JsonDocument page = await CatalogAsync(client, "?offset=1&limit=2"))
        {
            Assert.AreEqual(1, page.RootElement.GetProperty("offset").GetInt32());
            Assert.AreEqual(2, page.RootElement.GetProperty("items").GetArrayLength());
        }

        foreach ((string version, string expected) in new[]
        {
            ("", "strength"), ($"&protocolVersion={SyncProtocol.TimedSetsVersion - 1}", "strength"),
            ($"&protocolVersion={SyncProtocol.TimedSetsVersion}", "carry"),
        })
        {
            using JsonDocument page = await CatalogAsync(client, "?search=Farmer" + version);
            Assert.AreEqual(
                expected, page.RootElement.GetProperty("items")[0].GetProperty("exerciseType").GetString(), version);
        }

        using HttpResponseMessage refused = await client.GetAsync("/api/v1/exercises?limit=101", TestContext.CancellationToken);
        Assert.AreEqual(System.Net.HttpStatusCode.BadRequest, refused.StatusCode);
    }

    private async Task<JsonDocument> CatalogAsync(HttpClient client, string query) => JsonDocument.Parse(
        await client.GetStringAsync("/api/v1/exercises" + query, TestContext.CancellationToken));

    private async Task AssertForeignMeasuresAreRefusedAsync(McpClient mcp, Guid plank, Guid walk)
    {
        (Guid Exercise, object Set, string Reason)[] refused =
        [
            (plank, new { repetitions = 12 }, "DurationSeconds"),
            (plank, new { durationSeconds = 60, distanceMeters = 5 }, "DurationSeconds"),
            (plank, new { weightKg = 10m, durationSeconds = 60 }, "without WeightKg"),
            (walk, new { weightKg = 32m, repetitions = 10 }, "DistanceMeters or DurationSeconds"),
        ];
        foreach ((Guid exercise, object set, string reason) in refused)
        {
            await AssertRefusedAsync(mcp, "log_workout", reason, new()
            {
                ["date"] = Iso(Today.AddDays(-2)),
                ["startTime"] = "10:00",
                ["durationMinutes"] = 30,
                ["title"] = "Rumpf",
                ["exercises"] = Json(new object[] { new { exerciseId = exercise, sets = new[] { set } } }),
            });
        }
    }

    private async Task<Guid> LogTimedWorkoutAsync(McpClient mcp, DateOnly day, Guid plank, int seconds, Guid walk, int meters)
    {
        using JsonDocument saved = await WriteAsync(mcp, "log_workout", new()
        {
            ["date"] = Iso(day),
            ["startTime"] = "18:00",
            ["durationMinutes"] = 30,
            ["title"] = "Rumpf",
            ["exercises"] = Json(new object[]
            {
                new { exerciseId = plank, sets = new[] { new { durationSeconds = seconds } } },
                new { exerciseId = walk, sets = new[] { new { weightKg = 32m, distanceMeters = meters } } },
            }),
        });
        return saved.RootElement.GetProperty("result").GetProperty("workoutId").GetGuid();
    }

    private async Task AssertNotVisibleAsync(McpClient reader, Guid workoutId)
    {
        using JsonDocument list = await JsonAsync(reader, "list_workouts", []);
        Assert.DoesNotContain(workoutId.ToString(), list.RootElement.GetRawText());
        Assert.IsTrue((await CallAsync(reader, "get_workout_summary", new() { ["workoutId"] = workoutId })).IsError);
    }

    private async Task<Guid> BaseExerciseIdAsync(Guid userId, string name)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        return (await context.Exercises.SingleAsync(item => item.OwnerUserId == null && item.Name == name, TestContext.CancellationToken)).Id;
    }
}
