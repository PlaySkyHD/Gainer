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

/// <summary>The block "Dehnen &amp; Mobilität" of a workout in get_workout, log_workout and update_workout.</summary>
public sealed partial class ConnectorFlowTests
{
    [TestMethod]
    public async Task GetWorkoutShowsOwnMobilityEntriesWithNamesAndTotalDuration()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        (Guid stretchId, string stretchName, Guid drillId, string drillName) = await MobilityPairAsync();
        Guid ownWorkout = await SeedMobilityWorkoutAsync(owner, "Push",
            [new(Guid.NewGuid(), stretchId, 60, true), new(Guid.NewGuid(), drillId, 30, false)]);
        Guid foreignWorkout = await SeedMobilityWorkoutAsync(other, "Fremd", [new(Guid.NewGuid(), drillId, 90, false)]);
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        (_, OAuthTokens tokens) = await ConnectAsync(app, authenticator);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        using (JsonDocument workout = await JsonAsync(mcp, "get_workout", new() { ["workoutId"] = ownWorkout }))
        {
            JsonElement[] entries = [.. workout.RootElement.GetProperty("mobilityEntries").EnumerateArray()];
            Assert.HasCount(2, entries);
            Assert.AreEqual(stretchId, entries[0].GetProperty("mobilityExerciseId").GetGuid());
            Assert.AreEqual(stretchName, entries[0].GetProperty("name").GetString());
            Assert.AreEqual(60, entries[0].GetProperty("durationSeconds").GetInt32());
            Assert.IsTrue(entries[0].GetProperty("perSide").GetBoolean());
            Assert.AreEqual(drillId, entries[1].GetProperty("mobilityExerciseId").GetGuid());
            Assert.AreEqual(drillName, entries[1].GetProperty("name").GetString());
            Assert.AreEqual(30, entries[1].GetProperty("durationSeconds").GetInt32());
            Assert.IsFalse(entries[1].GetProperty("perSide").GetBoolean());
            Assert.AreEqual(150, workout.RootElement.GetProperty("mobilitySeconds").GetInt32());
        }

        CallToolResult foreign = await CallAsync(mcp, "get_workout", new() { ["workoutId"] = foreignWorkout });
        Assert.IsTrue(foreign.IsError);
        Assert.Contains("not found", Text(foreign));
        Assert.DoesNotContain("Fremd", Text(foreign));
    }

    [TestMethod]
    public async Task AssistantWritesMobilityEntriesOfOwnWorkoutsOnly()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        (Guid exerciseId, _) = await BaseStrengthExerciseAsync(owner);
        (Guid stretchId, string stretchName, Guid drillId, string drillName) = await MobilityPairAsync();
        int drillSeconds = await MobilityDefaultSecondsAsync(drillId);
        Guid foreignWorkout = await SeedMobilityWorkoutAsync(other, "Fremd", [new(Guid.NewGuid(), drillId, 90, false)]);
        await using McpClient mcp = await ConnectWriterAsync(app, SyncProtocol.CurrentVersion);

        // Logged in order; "je Seite" comes from the catalog, so the stretch counts twice: 2 × 60 s + 30 s = 150 s.
        Guid logged;
        using (JsonDocument saved = await WriteAsync(mcp, "log_workout", new()
        {
            ["date"] = Iso(Today.AddDays(-1)),
            ["startTime"] = "18:00",
            ["exercises"] = Json(new[]
            {
                new { exerciseId, sets = new[] { new { weightKg = 60m, repetitions = 10 } } },
                new { exerciseId, sets = new[] { new { weightKg = 50m, repetitions = 12 } } },
            }),
            ["mobilityEntries"] = Json(new object[] { new { mobilityExerciseId = stretchId, durationSeconds = 60 }, new { mobilityExerciseId = drillId, durationSeconds = 30 } }),
        }))
        {
            JsonElement result = saved.RootElement.GetProperty("result");
            logged = result.GetProperty("workoutId").GetGuid();
            AssertMobility(result, (stretchName, 60, true), (drillName, 30, false));
            Assert.AreEqual(150, result.GetProperty("mobilitySeconds").GetInt32());
            Assert.Contains($"Dehnen & Mobilität: {stretchName} 60 s je Seite", saved.RootElement.GetProperty("summary").GetString()!);
        }

        Guid[] ids;
        using (JsonDocument workout = await JsonAsync(mcp, "get_workout", new() { ["workoutId"] = logged }))
        {
            AssertMobility(workout.RootElement, (stretchName, 60, true), (drillName, 30, false));
            ids = MobilityEntryIds(workout.RootElement);
        }

        // Without the argument a correction keeps the entries and their IDs.
        await ConfirmAndWriteAsync(mcp, "update_workout", new() { ["workoutId"] = logged, ["title"] = "Push mit Dehnen" });
        Assert.AreSequenceEqual(ids, await MobilityEntryIdsAsync(mcp, logged));

        // A kept entry keeps its ID and every omitted field; a new one without duration takes the catalog's default.
        Dictionary<string, object?> shorten = new()
        {
            ["workoutId"] = logged,
            ["mobilityEntries"] = Json(new object[]
            {
                new { mobilityEntryId = ids[0], durationSeconds = 45 }, new { mobilityEntryId = ids[1] }, new { mobilityExerciseId = drillId },
            }),
        };
        Assert.Contains($"Dehnen & Mobilität: {stretchName} 45 s je Seite, {drillName} {drillSeconds} s",
            await ConfirmationQuestionAsync(mcp, "update_workout", shorten));
        await ConfirmAndWriteAsync(mcp, "update_workout", shorten);
        Guid[] kept;
        using (JsonDocument workout = await JsonAsync(mcp, "get_workout", new() { ["workoutId"] = logged }))
        {
            AssertMobility(workout.RootElement, (stretchName, 45, true), (drillName, 30, false), (drillName, drillSeconds, false));
            kept = MobilityEntryIds(workout.RootElement);
            Assert.AreSequenceEqual(ids, kept[..2]);
        }

        // The stored entries again change nothing.
        using (JsonDocument same = await JsonAsync(mcp, "update_workout", new()
        {
            ["workoutId"] = logged,
            ["mobilityEntries"] = Json(kept.Select(id => new { mobilityEntryId = id }).ToArray()),
        }))
        {
            Assert.AreEqual("Unchanged", same.RootElement.GetProperty("status").GetString());
        }

        // Only a new order of exercises or entries is asked as such.
        Guid[] exerciseIds;
        using (JsonDocument workout = await JsonAsync(mcp, "get_workout", new() { ["workoutId"] = logged }))
        {
            exerciseIds = [.. workout.RootElement.GetProperty("exercises").EnumerateArray()
                .Select(exercise => exercise.GetProperty("workoutExerciseId").GetGuid())];
        }

        Dictionary<string, object?> reorder = new()
        {
            ["workoutId"] = logged,
            ["exercises"] = Json(new[] { exerciseIds[1], exerciseIds[0] }.Select(id => new { workoutExerciseId = id }).ToArray()),
            ["mobilityEntries"] = Json(new[] { kept[2], kept[0], kept[1] }.Select(id => new { mobilityEntryId = id }).ToArray()),
        };
        string reordered = await ConfirmationQuestionAsync(mcp, "update_workout", reorder);
        Assert.Contains("Reihenfolge der Übungen", reordered);
        Assert.Contains("Dehnen & Mobilität: Reihenfolge", reordered);
        await ConfirmAndWriteAsync(mcp, "update_workout", reorder);
        Assert.AreSequenceEqual(new[] { kept[2], kept[0], kept[1] }, await MobilityEntryIdsAsync(mcp, logged));

        // A kept entry with another exercise keeps its ID and duration and takes "je Seite" from the catalog.
        Dictionary<string, object?> swap = new()
        {
            ["workoutId"] = logged,
            ["mobilityEntries"] = Json(new object[]
            {
                new { mobilityEntryId = kept[2] }, new { mobilityEntryId = kept[0] }, new { mobilityEntryId = kept[1], mobilityExerciseId = stretchId },
            }),
        };
        Assert.Contains($"Dehnen & Mobilität: {stretchName} 30 s je Seite", await ConfirmationQuestionAsync(mcp, "update_workout", swap));
        await ConfirmAndWriteAsync(mcp, "update_workout", swap);
        using (JsonDocument workout = await JsonAsync(mcp, "get_workout", new() { ["workoutId"] = logged }))
        {
            AssertMobility(workout.RootElement, (drillName, drillSeconds, false), (stretchName, 45, true), (stretchName, 30, true));
            Assert.AreSequenceEqual(new[] { kept[2], kept[0], kept[1] }, MobilityEntryIds(workout.RootElement));
        }

        Guid unknown = Guid.NewGuid();
        await AssertRefusedAsync(mcp, "update_workout", unknown.ToString("D"), new()
        {
            ["workoutId"] = logged,
            ["mobilityEntries"] = Json(new[] { new { mobilityExerciseId = unknown } }),
        });
        await AssertRefusedAsync(mcp, "update_workout", "at most 50", new()
        {
            ["workoutId"] = logged,
            ["mobilityEntries"] = Json(Enumerable.Repeat(new { mobilityExerciseId = drillId }, 51).ToArray()),
        });
        await AssertRefusedAsync(mcp, "update_workout", "between 5 and 1800", new()
        {
            ["workoutId"] = logged,
            ["mobilityEntries"] = Json(new[] { new { mobilityExerciseId = drillId, durationSeconds = 4 } }),
        });
        await AssertRefusedAsync(mcp, "update_workout", "needs mobilityExerciseId", new()
        {
            ["workoutId"] = logged,
            ["mobilityEntries"] = Json(new[] { new { durationSeconds = 30 } }),
        });
        await AssertRefusedAsync(mcp, "update_workout", "no mobility entry with this ID", new()
        {
            ["workoutId"] = logged,
            ["mobilityEntries"] = Json(new[] { new { mobilityEntryId = Guid.NewGuid() } }),
        });
        await AssertRefusedAsync(mcp, "log_workout", "belongs to update_workout", new()
        {
            ["date"] = Iso(Today.AddDays(-1)),
            ["startTime"] = "07:00",
            ["exercises"] = Json(new[] { new { exerciseId, sets = new[] { new { repetitions = 10 } } } }),
            ["mobilityEntries"] = Json(new[] { new { mobilityEntryId = ids[0], mobilityExerciseId = drillId } }),
        });
        await AssertRefusedAsync(mcp, "update_workout", "No workout", new()
        {
            ["workoutId"] = foreignWorkout,
            ["mobilityEntries"] = Json(Array.Empty<object>()),
        });

        // An empty list removes the whole block after the user agreed to the named entries; the duration tells
        // two entries of the same exercise apart.
        Dictionary<string, object?> clear = new() { ["workoutId"] = logged, ["mobilityEntries"] = Json(Array.Empty<object>()) };
        string question = await ConfirmationQuestionAsync(mcp, "update_workout", clear);
        Assert.Contains($"{drillName} {drillSeconds} s entfernen", question);
        Assert.Contains($"{stretchName} 45 s je Seite entfernen", question);
        Assert.Contains($"{stretchName} 30 s je Seite entfernen", question);
        await ConfirmAndWriteAsync(mcp, "update_workout", clear);
        using (JsonDocument workout = await JsonAsync(mcp, "get_workout", new() { ["workoutId"] = logged }))
        {
            Assert.AreEqual(0, workout.RootElement.GetProperty("mobilityEntries").GetArrayLength());
            Assert.AreEqual(0, workout.RootElement.GetProperty("mobilitySeconds").GetInt32());
        }

        await using AppDbContext others = PostgreSqlTestFixture.CreateContext(connectionString, other);
        Assert.AreEqual(1, (await others.Workouts.SingleAsync(item => item.Id == foreignWorkout, TestContext.CancellationToken)).Version);
        Assert.AreEqual(90, (await others.WorkoutMobilityEntries.SingleAsync(TestContext.CancellationToken)).DurationSeconds);
    }

    /// <summary>The mobility entries of a workout result in order, with the total that counts per side twice.</summary>
    private static void AssertMobility(JsonElement workout, params (string Name, int Seconds, bool PerSide)[] expected)
    {
        JsonElement[] entries = [.. workout.GetProperty("mobilityEntries").EnumerateArray()];
        Assert.HasCount(expected.Length, entries);
        for (int index = 0; index < expected.Length; index++)
        {
            Assert.AreEqual(expected[index].Name, entries[index].GetProperty("name").GetString());
            Assert.AreEqual(expected[index].Seconds, entries[index].GetProperty("durationSeconds").GetInt32());
            Assert.AreEqual(expected[index].PerSide, entries[index].GetProperty("perSide").GetBoolean());
        }

        Assert.AreEqual(expected.Sum(entry => entry.PerSide ? entry.Seconds * 2 : entry.Seconds),
            workout.GetProperty("mobilitySeconds").GetInt32());
    }

    private static Guid[] MobilityEntryIds(JsonElement workout) =>
        [.. workout.GetProperty("mobilityEntries").EnumerateArray().Select(entry => entry.GetProperty("mobilityEntryId").GetGuid())];

    private async Task<Guid[]> MobilityEntryIdsAsync(McpClient mcp, Guid workoutId)
    {
        using JsonDocument workout = await JsonAsync(mcp, "get_workout", new() { ["workoutId"] = workoutId });
        return MobilityEntryIds(workout.RootElement);
    }

    private async Task<int> MobilityDefaultSecondsAsync(Guid mobilityExerciseId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString);
        return (await context.MobilityExercises.AsNoTracking()
            .SingleAsync(item => item.Id == mobilityExerciseId, TestContext.CancellationToken)).DefaultDurationSeconds;
    }

    /// <summary>A per-side stretch and a mobility drill without sides from the static catalog.</summary>
    private async Task<(Guid StretchId, string StretchName, Guid DrillId, string DrillName)> MobilityPairAsync()
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString);
        MobilityExercise stretch = await context.MobilityExercises.AsNoTracking()
            .Where(item => item.Kind == MobilityExerciseKind.Stretch && item.PerSide)
            .OrderBy(item => item.Name).FirstAsync(TestContext.CancellationToken);
        MobilityExercise drill = await context.MobilityExercises.AsNoTracking()
            .Where(item => item.Kind == MobilityExerciseKind.Mobility && !item.PerSide)
            .OrderBy(item => item.Name).FirstAsync(TestContext.CancellationToken);
        return (stretch.Id, stretch.Name, drill.Id, drill.Name);
    }

    private async Task<Guid> SeedMobilityWorkoutAsync(Guid userId, string title, IReadOnlyList<WorkoutMobilityEntryValues> entries)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        Guid workoutId = Guid.NewGuid();
        await new WorkoutMutationHandler(context, new CurrentUser(userId), TimeProvider.System, null).CreateAsync(
            CreateWorkoutMutation.Create(
                MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1),
                new WorkoutValues(workoutId, title, null, Started, Started.AddHours(1), "exercise", null, null, [], entries)),
            TestContext.CancellationToken);
        return workoutId;
    }
}
