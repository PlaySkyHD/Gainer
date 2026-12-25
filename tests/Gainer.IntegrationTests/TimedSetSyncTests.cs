using System.Text.Json;
using Gainer.Api.Controllers;
using Gainer.Contracts.Sync;
using Gainer.Contracts.Training;
using Gainer.Core.Security;
using Gainer.Core.Sync;
using Gainer.Core.Training;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace Gainer.IntegrationTests;

/// <summary>Exercises measured in time or distance (#1189): storing, syncing, older apps and the catalog.</summary>
[TestClass]
public sealed class TimedSetSyncTests
{
    private const string Plank = "Unterarmstütz (Plank)";
    private const string FarmersWalk = "Farmer's Walk (Kurzhantel)";
    private const int OldProtocol = SyncProtocol.TimedSetsVersion - 1;
    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);
    private static readonly DateTime Started = new(2026, 12, 1, 8, 0, 0, DateTimeKind.Utc);

    public TestContext TestContext { get; set; } = null!;

    [TestMethod]
    public async Task DurationAndDistanceAreStoredSyncedAndVisibleOnlyToTheirOwner()
    {
        (string connectionString, Guid owner, Guid other) = await SetupAsync();
        Guid workoutId = Guid.NewGuid();
        Guid walk = await ExerciseIdAsync(connectionString, owner, FarmersWalk);
        await RunAsync(connectionString, owner, 1, "createWorkout", workoutId, 0,
            new { workout = Workout(workoutId, walk, "carry", new { weightKg = 32m, distanceMeters = 30 }) });
        await RunAsync(connectionString, owner, 2, "saveWorkout", workoutId, 1, new
        {
            baseVersion = 1,
            workout = Workout(workoutId, walk, "carry", new { weightKg = 32m, distanceMeters = 40, durationSeconds = 45 }),
        });

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            WorkoutSet stored = await context.WorkoutSets.SingleAsync(TestContext.CancellationToken);
            Assert.AreEqual((32m, (int?)null, 45, 40), (stored.WeightKg, stored.Repetitions, stored.DurationSeconds, stored.DistanceMeters));
            SyncChangeFeedPage feed = await new SyncChangeFeed(context).GetAsync(0, 50, SyncProtocol.TimedSetsVersion, TestContext.CancellationToken);
            JsonElement set = feed.Batches[^1].Changes.Single().Snapshot!.Value.GetProperty("exercises")[0].GetProperty("sets")[0];
            Assert.AreEqual(45, set.GetProperty("durationSeconds").GetInt32());
            Assert.AreEqual(40, set.GetProperty("distanceMeters").GetInt32());
        }

        await using AppDbContext foreign = PostgreSqlTestFixture.CreateContext(connectionString, other);
        Assert.AreEqual(0, await foreign.WorkoutSets.CountAsync(TestContext.CancellationToken));
        SyncMutationConflictException refused = await Assert.ThrowsAsync<SyncMutationConflictException>(() =>
            RunAsync(connectionString, other, 1, "saveWorkout", workoutId, 2, new
            {
                baseVersion = 2,
                workout = Workout(workoutId, walk, "carry", new { weightKg = 1m, distanceMeters = 1 }),
            }));
        Assert.AreEqual("resource_not_found", refused.Code);
    }

    /// <summary>
    /// An app that switched the exercise can still hold values of the former type. They are kept so nothing gets lost; the
    /// figures ignore them.
    /// </summary>
    [TestMethod]
    public async Task ValuesOfAnotherMeasureAreKeptAndOnlyTheLimitsAreRejected()
    {
        (string connectionString, Guid owner, _) = await SetupAsync();
        Guid workoutId = Guid.NewGuid();
        Guid plank = await ExerciseIdAsync(connectionString, owner, Plank);
        await RunAsync(connectionString, owner, 1, "createWorkout", workoutId, 0,
            new { workout = Workout(workoutId, plank, "duration", new { repetitions = 60, durationSeconds = 7200, distanceMeters = 10000 }) });

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            WorkoutSet stored = await context.WorkoutSets.SingleAsync(TestContext.CancellationToken);
            Assert.AreEqual((60, 7200, 10000), (stored.Repetitions, stored.DurationSeconds, stored.DistanceMeters));
        }

        foreach (object values in new object[]
        {
            new { durationSeconds = 0 }, new { durationSeconds = 7201 }, new { distanceMeters = 0 }, new { distanceMeters = 10001 },
        })
        {
            Guid invalid = Guid.NewGuid();
            await Assert.ThrowsAsync<WorkoutValidationException>(() => RunAsync(
                connectionString, owner, 2, "createWorkout", invalid, 0, new { workout = Workout(invalid, plank, "duration", values) }));
        }
    }

    [TestMethod]
    public async Task AppsBeforeTimedSetsMustUpdateForWorkoutsAndOwnExercises()
    {
        (string connectionString, Guid owner, Guid other) = await SetupAsync();
        Guid workoutId = Guid.NewGuid();
        Guid plank = await ExerciseIdAsync(connectionString, owner, Plank);
        object payload = new { workout = Workout(workoutId, plank, "duration", new { durationSeconds = 60 }) };

        await Assert.ThrowsAsync<SyncUpgradeRequiredException>(() =>
            RunAsync(connectionString, owner, 1, "createWorkout", workoutId, 0, payload, OldProtocol));
        // The refused mutation left nothing behind and goes through after the update.
        await RunAsync(connectionString, owner, 1, "createWorkout", workoutId, 0, payload);

        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner);
        SyncChangeFeedPage old = await new SyncChangeFeed(context).GetAsync(0, 50, OldProtocol, TestContext.CancellationToken);
        Assert.IsTrue(old.UpgradeRequired);
        Assert.IsEmpty(old.Batches);

        // An account without workouts and own exercises keeps working with the older app.
        await using AppDbContext foreign = PostgreSqlTestFixture.CreateContext(connectionString, other);
        Assert.IsFalse((await new SyncChangeFeed(foreign).GetAsync(0, 50, OldProtocol, TestContext.CancellationToken)).UpgradeRequired);
    }

    [TestMethod]
    public async Task TheCatalogNamesNewTypesOnlyForAppsThatKnowThem()
    {
        (string connectionString, Guid owner, _) = await SetupAsync();
        (string Name, string Now, string Before)[] expected =
        [
            (Plank, "duration", "bodyweightOnly"),
            ("Unterarmstütz mit Zusatzgewicht", "durationLoaded", "bodyweightLoaded"),
            (FarmersWalk, "carry", "strength"),
            ("Bankdrücken (Langhantel)", "strength", "strength"),
        ];
        foreach ((string name, string now, string before) in expected)
        {
            Assert.AreEqual(now, await TypeAsync(connectionString, owner, name, SyncProtocol.TimedSetsVersion), name);
            Assert.AreEqual(before, await TypeAsync(connectionString, owner, name, OldProtocol), name);
            Assert.AreEqual(before, await TypeAsync(connectionString, owner, name, null), name);
        }
    }

    private async Task<string> TypeAsync(string connectionString, Guid userId, string name, int? protocolVersion)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        var controller = new ExerciseCatalogController(new ExerciseCatalogQueries(context, new CurrentUser(userId)));
        ActionResult<ExerciseCatalogResponse> result = await controller.Search(
            name, null, null, null, new() { Limit = 100, ProtocolVersion = protocolVersion }, TestContext.CancellationToken);
        var page = (ExerciseCatalogResponse)((OkObjectResult)result.Result!).Value!;
        return page.Items.Single(item => item.Name == name).ExerciseType;
    }

    private static object Workout(Guid workoutId, Guid exerciseId, string exerciseType, object values)
    {
        Dictionary<string, object?> set = JsonSerializer.SerializeToElement(values, JsonOptions)
            .EnumerateObject().ToDictionary(item => item.Name, item => (object?)item.Value);
        set["setId"] = Guid.NewGuid();
        set["setType"] = "normal";
        return new
        {
            workoutId,
            title = "Rumpf",
            startedAtUtc = Started,
            endedAtUtc = Started.AddHours(1),
            previousValueSource = "exercise",
            exercises = new[]
            {
                new
                {
                    workoutExerciseId = Guid.NewGuid(),
                    sourceExerciseId = exerciseId,
                    exerciseNameSnapshot = "Übung",
                    exerciseTypeSnapshot = exerciseType,
                    sets = new[] { set },
                },
            },
        };
    }

    private async Task RunAsync(
        string connectionString,
        Guid userId,
        long sequence,
        string operation,
        Guid workoutId,
        long baseVersion,
        object payload,
        int protocol = SyncProtocol.CurrentVersion)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        var user = new CurrentUser(userId);
        Guid clientId = (await context.UserSyncStates.AsNoTracking().SingleAsync(TestContext.CancellationToken)).ActiveClientId!.Value;
        var processor = new SyncMutationProcessor(
            context, user, new SyncMutationExecutor(context, user, TimeProvider.System), TimeProvider.System);
        await processor.ProcessAsync(new ProcessSyncMutationCommand(
            Guid.NewGuid(),
            new CanonicalMutationContent(
                protocol,
                clientId,
                sequence,
                operation,
                [new CanonicalResourceVersion("Workout", workoutId, baseVersion)],
                null,
                JsonSerializer.SerializeToElement(payload, JsonOptions))), TestContext.CancellationToken);
    }

    private async Task<Guid> ExerciseIdAsync(string connectionString, Guid userId, string name)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        return (await context.Exercises.SingleAsync(item => item.OwnerUserId == null && item.Name == name, TestContext.CancellationToken)).Id;
    }

    private async Task<(string ConnectionString, Guid Owner, Guid Other)> SetupAsync()
    {
        string connectionString = await PostgreSqlTestFixture.CreateMigratedDatabaseAsync();
        Guid[] users = [Guid.NewGuid(), Guid.NewGuid()];
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString))
        {
            context.Users.AddRange(users.Select(User));
            await context.SaveChangesAsync(TestContext.CancellationToken);
        }
        foreach (Guid user in users)
        {
            Guid client = Guid.NewGuid();
            await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
            context.SyncClients.Add(new SyncClient
            {
                Id = client,
                DisplayName = "Test device",
                ProtocolVersion = SyncProtocol.CurrentVersion,
                RegisteredAtUtc = Started,
                LastSeenAtUtc = Started,
            });
            context.UserSyncStates.Add(new UserSyncState { ActiveClientId = client, UpdatedAtUtc = Started, Version = 1 });
            await context.SaveChangesAsync(TestContext.CancellationToken);
        }
        return (connectionString, users[0], users[1]);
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

    private sealed record CurrentUser(Guid Value) : IUserContext
    {
        Guid? IUserContext.UserId => Value;
    }
}
