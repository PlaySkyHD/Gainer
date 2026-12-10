using System.Text.Json;
using Gainer.Contracts.Sync;
using Gainer.Core.Mutations;
using Gainer.Core.Security;
using Gainer.Core.Sync;
using Gainer.Core.Training;
using Gainer.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace Gainer.IntegrationTests;

/// <summary>
/// The heart rate series of a workout and the time each set was ticked off: saved and synced under protocol 13,
/// kept when a write leaves the series out, rejected when out of bounds, and invisible to other users.
/// </summary>
[TestClass]
public sealed class WorkoutHeartRateSyncTests
{
    private static readonly DateTime Started = new(2026, 12, 1, 17, 0, 0, DateTimeKind.Utc);
    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);
    private static readonly string[] HeartRateWireFields = ["heartRateBpm", "sampleIntervalSeconds", "sensorName"];
    private static readonly int[] Series = [0, 92, 95, 0, 0, 140, 148, 131];
    private static readonly int[] OtherSeries = [100, 101];

    public TestContext TestContext { get; set; } = null!;

    [TestMethod]
    public async Task HandlerStoresSeriesAndSetTimesAndKeepsThemWhenTheSaveLeavesTheSeriesOut()
    {
        (string connectionString, Guid userId, _) = await CreateDatabaseAsync();
        Guid exerciseId = await ChestExerciseAsync(connectionString, userId);
        Guid workoutId = Guid.NewGuid();
        DateTime completed = Started.AddMinutes(3).AddSeconds(5);
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        WorkoutMutationHandler handler = Handler(context, userId);

        WorkoutSnapshot created = await handler.CreateAsync(CreateWorkoutMutation.Create(Metadata(),
            Values(workoutId, "Push", exerciseId, completed, new WorkoutHeartRateValues(5, Series, " Polar H10 "))),
            TestContext.CancellationToken);
        Assert.AreEqual(5, created.HeartRate!.SampleIntervalSeconds);
        Assert.AreSequenceEqual(Series, created.HeartRate.HeartRateBpm.ToArray());
        Assert.AreEqual("Polar H10", created.HeartRate.SensorName);
        Assert.AreEqual(completed, created.Exercises[0].Sets[0].CompletedAtUtc);
        Assert.IsNull(created.Exercises[0].Sets[1].CompletedAtUtc);

        WorkoutSnapshot saved = await handler.SaveAsync(
            SaveWorkoutMutation.Create(Metadata(), 1, Values(workoutId, "Push neu", exerciseId, completed, null)),
            TestContext.CancellationToken);
        Assert.AreEqual("Push neu", saved.Title);
        Assert.AreSequenceEqual(Series, saved.HeartRate!.HeartRateBpm.ToArray());
        Assert.AreEqual("Polar H10", saved.HeartRate.SensorName);

        WorkoutSnapshot replaced = await handler.SaveAsync(
            SaveWorkoutMutation.Create(Metadata(), 2, Values(workoutId, "Push neu", exerciseId, null, new WorkoutHeartRateValues(10, OtherSeries, null))),
            TestContext.CancellationToken);
        Assert.AreEqual(10, replaced.HeartRate!.SampleIntervalSeconds);
        Assert.AreSequenceEqual(OtherSeries, replaced.HeartRate.HeartRateBpm.ToArray());
        Assert.IsNull(replaced.HeartRate.SensorName);
        Assert.IsNull(replaced.Exercises[0].Sets[0].CompletedAtUtc);

        WorkoutSnapshot? read = await new WorkoutHistoryQueries(context).GetAsync(workoutId, TestContext.CancellationToken);
        Assert.AreEqual(10, read!.HeartRate!.SampleIntervalSeconds);
        Assert.AreSequenceEqual(OtherSeries, read.HeartRate.HeartRateBpm.ToArray());
    }

    [TestMethod]
    public async Task EmptySeriesWithoutSensorRemovesTheSeriesAndAWorkoutWithoutOneHasNone()
    {
        (string connectionString, Guid userId, _) = await CreateDatabaseAsync();
        Guid exerciseId = await ChestExerciseAsync(connectionString, userId);
        Guid workoutId = Guid.NewGuid();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        WorkoutMutationHandler handler = Handler(context, userId);
        await handler.CreateAsync(CreateWorkoutMutation.Create(Metadata(),
            Values(workoutId, "Push", exerciseId, null, new WorkoutHeartRateValues(5, Series, "Gurt"))), TestContext.CancellationToken);

        WorkoutSnapshot cleared = await handler.SaveAsync(
            SaveWorkoutMutation.Create(Metadata(), 1, Values(workoutId, "Push", exerciseId, null, new WorkoutHeartRateValues(5, [], null))),
            TestContext.CancellationToken);

        Assert.IsNull(cleared.HeartRate);
        WorkoutSnapshot plain = await handler.CreateAsync(CreateWorkoutMutation.Create(Metadata(),
            Values(Guid.NewGuid(), "Pull", exerciseId, null, null)), TestContext.CancellationToken);
        Assert.IsNull(plain.HeartRate);
    }

    [TestMethod]
    public async Task OutOfBoundSeriesIsRejectedAndKeepsTheStoredSeries()
    {
        (string connectionString, Guid userId, _) = await CreateDatabaseAsync();
        Guid exerciseId = await ChestExerciseAsync(connectionString, userId);
        Guid workoutId = Guid.NewGuid();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        WorkoutMutationHandler handler = Handler(context, userId);
        await handler.CreateAsync(CreateWorkoutMutation.Create(Metadata(),
            Values(workoutId, "Push", exerciseId, null, new WorkoutHeartRateValues(5, Series, null))), TestContext.CancellationToken);

        WorkoutHeartRateValues[] invalid =
        [
            new(0, Series, null),
            new(5, [90, 300], null),
            new(60, new int[(86_400 / 60) + 2], null),
            new(5, Series, new string('x', 101)),
        ];
        string[] keys = ["HeartRate.SampleIntervalSeconds", "HeartRate.HeartRateBpm", "HeartRate.HeartRateBpm", "HeartRate.SensorName"];
        for (int index = 0; index < invalid.Length; index++)
        {
            WorkoutValidationException error = await Assert.ThrowsAsync<WorkoutValidationException>(() => handler.SaveAsync(
                SaveWorkoutMutation.Create(Metadata(), 1, Values(workoutId, "Push", exerciseId, null, invalid[index])),
                TestContext.CancellationToken));
            Assert.IsTrue(error.Errors.ContainsKey(keys[index]), keys[index]);
        }

        await using AppDbContext check = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        WorkoutSnapshot? read = await new WorkoutHistoryQueries(check).GetAsync(workoutId, TestContext.CancellationToken);
        Assert.AreEqual(1, read!.Version);
        Assert.AreSequenceEqual(Series, read.HeartRate!.HeartRateBpm.ToArray());
    }

    [TestMethod]
    public async Task OtherUsersNeitherReadNorOverwriteTheSeries()
    {
        (string connectionString, Guid owner, Guid other) = await CreateDatabaseAsync();
        Guid exerciseId = await ChestExerciseAsync(connectionString, owner);
        Guid workoutId = Guid.NewGuid();
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            await Handler(context, owner).CreateAsync(CreateWorkoutMutation.Create(Metadata(),
                Values(workoutId, "Push", exerciseId, Started.AddMinutes(2), new WorkoutHeartRateValues(5, Series, "Gurt"))),
                TestContext.CancellationToken);
        }

        await using AppDbContext foreign = PostgreSqlTestFixture.CreateContext(connectionString, other);
        Assert.IsNull(await new WorkoutHistoryQueries(foreign).GetAsync(workoutId, TestContext.CancellationToken));
        Assert.AreEqual(0, await foreign.Workouts.CountAsync(item => item.HeartRateBpm.Length > 0, TestContext.CancellationToken));
        await Assert.ThrowsAsync<WorkoutNotFoundException>(() => Handler(foreign, other).SaveAsync(
            SaveWorkoutMutation.Create(Metadata(), 1, Values(workoutId, "Fremd", exerciseId, null, new WorkoutHeartRateValues(5, OtherSeries, null))),
            TestContext.CancellationToken));

        await using AppDbContext own = PostgreSqlTestFixture.CreateContext(connectionString, owner);
        WorkoutSnapshot? read = await new WorkoutHistoryQueries(own).GetAsync(workoutId, TestContext.CancellationToken);
        Assert.AreSequenceEqual(Series, read!.HeartRate!.HeartRateBpm.ToArray());
    }

    [TestMethod]
    public async Task SyncCarriesSeriesAndSetTimesUnderProtocolThirteenAndAskesOlderAppsToUpgrade()
    {
        (string connectionString, Guid userId, _) = await CreateDatabaseAsync();
        Guid writer = Guid.NewGuid();
        await RegisterClientAsync(connectionString, userId, writer);
        Guid exerciseId = await ChestExerciseAsync(connectionString, userId);
        Guid workoutId = Guid.NewGuid();
        DateTime completed = Started.AddMinutes(4);

        await ProcessAsync(connectionString, userId, Command(writer, 1, SyncProtocol.CurrentVersion, "createWorkout", workoutId, 0,
            new { workout = WorkoutPayload(workoutId, "Push", exerciseId, completed, new { sampleIntervalSeconds = 5, heartRateBpm = Series, sensorName = "Polar H10" }) }));
        // The app sends heartRate: null while it has no draft; the stored series stays.
        await ProcessAsync(connectionString, userId, Command(writer, 2, SyncProtocol.CurrentVersion, "saveWorkout", workoutId, 1,
            new { baseVersion = 1, workout = WorkoutPayload(workoutId, "Push neu", exerciseId, completed, null) }));
        await Assert.ThrowsAsync<SyncUpgradeRequiredException>(() => ProcessAsync(connectionString, userId,
            Command(writer, 3, SyncProtocol.TrainingRestSettingsVersion, "saveWorkout", workoutId, 2,
                new { baseVersion = 2, workout = WorkoutPayload(workoutId, "Alt", exerciseId, null, null) })));

        await using AppDbContext reader = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        SyncChangeFeedPage page = await new SyncChangeFeed(reader).GetAsync(0, 200, SyncProtocol.WorkoutHeartRateVersion, TestContext.CancellationToken);
        Assert.IsFalse(page.UpgradeRequired);
        JsonElement[] snapshots = page.Batches.SelectMany(batch => batch.Changes)
            .Where(change => change.ResourceType == "Workout")
            .Select(change => change.Snapshot!.Value)
            .ToArray();
        Assert.HasCount(2, snapshots);
        foreach (JsonElement snapshot in snapshots)
        {
            JsonElement heartRate = snapshot.GetProperty("heartRate");
            Assert.AreSequenceEqual(HeartRateWireFields, heartRate.EnumerateObject().Select(item => item.Name).Order(StringComparer.Ordinal).ToArray());
            Assert.AreEqual(5, heartRate.GetProperty("sampleIntervalSeconds").GetInt32());
            Assert.AreSequenceEqual(Series, heartRate.GetProperty("heartRateBpm").Deserialize<int[]>(JsonOptions)!);
            Assert.AreEqual("Polar H10", heartRate.GetProperty("sensorName").GetString());
            JsonElement sets = snapshot.GetProperty("exercises")[0].GetProperty("sets");
            Assert.AreEqual(completed, sets[0].GetProperty("completedAtUtc").GetDateTime().ToUniversalTime());
            Assert.AreEqual(JsonValueKind.Null, sets[1].GetProperty("completedAtUtc").ValueKind);
        }
        Assert.AreEqual("Push neu", snapshots[^1].GetProperty("title").GetString());

        SyncChangeFeedPage old = await new SyncChangeFeed(reader).GetAsync(0, 200, SyncProtocol.TrainingRestSettingsVersion, TestContext.CancellationToken);
        Assert.IsTrue(old.UpgradeRequired);
        Assert.IsEmpty(old.Batches);
    }

    private static WorkoutMutationHandler Handler(AppDbContext context, Guid userId) =>
        new(context, new CurrentUser(userId), TimeProvider.System);

    private static WorkoutValues Values(
        Guid workoutId,
        string title,
        Guid exerciseId,
        DateTime? firstSetCompleted,
        WorkoutHeartRateValues? heartRate) => new(
        workoutId, title, null, Started, Started.AddHours(1), "exercise", null, null,
        [
            new WorkoutExerciseValues(Guid.NewGuid(), exerciseId, "Bankdrücken", "strength", null, null,
            [
                new WorkoutSetValues(Guid.NewGuid(), "normal", 60m, 10, null, null, firstSetCompleted),
                new WorkoutSetValues(Guid.NewGuid(), "normal", 60m, 10, null, null),
            ]),
        ],
        HeartRate: heartRate);

    private static MutationMetadata Metadata() => MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1);

    private static Dictionary<string, object?> WorkoutPayload(
        Guid workoutId,
        string title,
        Guid exerciseId,
        DateTime? firstSetCompleted,
        object? heartRate) => new()
        {
            ["workoutId"] = workoutId,
            ["title"] = title,
            ["notes"] = null,
            ["startedAtUtc"] = Started,
            ["endedAtUtc"] = Started.AddHours(1),
            ["previousValueSource"] = "exercise",
            ["sourcePlanId"] = null,
            ["sourceWorkoutId"] = null,
            ["heartRate"] = heartRate,
            ["exercises"] = new[]
            {
                new
                {
                    workoutExerciseId = Guid.NewGuid(),
                    sourceExerciseId = exerciseId,
                    exerciseNameSnapshot = "Bankdrücken",
                    exerciseTypeSnapshot = "strength",
                    notes = (string?)null,
                    supersetId = (Guid?)null,
                    sets = new[]
                    {
                        new { setId = Guid.NewGuid(), setType = "normal", weightKg = (decimal?)60, repetitions = (int?)10, rir = (decimal?)null, notes = (string?)null, completedAtUtc = firstSetCompleted },
                        new { setId = Guid.NewGuid(), setType = "normal", weightKg = (decimal?)60, repetitions = (int?)10, rir = (decimal?)null, notes = (string?)null, completedAtUtc = (DateTime?)null },
                    },
                },
            },
        };

    private static ProcessSyncMutationCommand Command(
        Guid clientId,
        long sequence,
        int protocol,
        string operation,
        Guid workoutId,
        long baseVersion,
        object payload) => new(
        Guid.NewGuid(),
        new CanonicalMutationContent(
            protocol,
            clientId,
            sequence,
            operation,
            [new CanonicalResourceVersion("Workout", workoutId, baseVersion)],
            null,
            JsonSerializer.SerializeToElement(payload, JsonOptions)));

    private static async Task ProcessAsync(string connectionString, Guid userId, ProcessSyncMutationCommand command)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        var user = new CurrentUser(userId);
        var processor = new SyncMutationProcessor(context, user, new SyncMutationExecutor(context, user, TimeProvider.System), TimeProvider.System);
        await processor.ProcessAsync(command);
    }

    private static async Task RegisterClientAsync(string connectionString, Guid userId, Guid clientId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        context.SyncClients.Add(new SyncClient
        {
            Id = clientId,
            DisplayName = "Test device",
            ProtocolVersion = SyncProtocol.CurrentVersion,
            RegisteredAtUtc = DateTime.UtcNow,
            LastSeenAtUtc = DateTime.UtcNow,
        });
        context.UserSyncStates.Add(new UserSyncState
        {
            CurrentRevision = 0,
            ActiveClientId = clientId,
            UpdatedAtUtc = DateTime.UtcNow,
            Version = 1,
        });
        await context.SaveChangesAsync();
    }

    private static async Task<Guid> ChestExerciseAsync(string connectionString, Guid userId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        return await context.Exercises.AsNoTracking()
            .Where(item => item.OwnerUserId == null && item.ExerciseType == ExerciseType.Strength && item.PrimaryMuscles.Contains("chest"))
            .OrderBy(item => item.Name)
            .Select(item => item.Id)
            .FirstAsync();
    }

    private static async Task<(string ConnectionString, Guid FirstUser, Guid SecondUser)> CreateDatabaseAsync()
    {
        string connectionString = await PostgreSqlTestFixture.CreateMigratedDatabaseAsync();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString);
        Guid first = Guid.NewGuid();
        Guid second = Guid.NewGuid();
        context.Users.AddRange(User(first), User(second));
        await context.SaveChangesAsync();
        return (connectionString, first, second);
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
