using System.Text.Json;
using Gainer.Core.Insights;
using Gainer.Core.Mutations;
using Gainer.Core.Security;
using Gainer.Core.Sync;
using Gainer.Core.Training;
using Gainer.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace Gainer.IntegrationTests;

/// <summary>The block "Dehnen &amp; Mobilität" of a workout: null keeps, a list replaces, and it never counts as sets.</summary>
[TestClass]
public sealed class WorkoutMobilityEntryTests
{
    private static readonly DateTime Started = new(2026, 11, 20, 17, 0, 0, DateTimeKind.Utc);
    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);
    private static readonly string[] WireFields = ["durationSeconds", "mobilityEntryId", "mobilityExerciseId", "perSide"];
    private static readonly TimeZoneInfo Berlin = TimeZoneInfo.FindSystemTimeZoneById("Europe/Berlin");

    public TestContext TestContext { get; set; } = null!;

    [TestMethod]
    public async Task CreatesThreeEntriesAndReadsThemBackInOrder()
    {
        (string connectionString, Guid userId, _) = await CreateDatabaseAsync();
        Guid[] catalog = await MobilityIdsAsync(connectionString, 2);
        WorkoutMobilityEntryValues[] entries = [Entry(catalog[1], 60, true), Entry(catalog[0], 30), Entry(catalog[1], 45, true)];
        Guid workoutId = Guid.NewGuid();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        var collector = new ChangeCollector();

        WorkoutSnapshot created = await Handler(context, userId, collector).CreateAsync(
            CreateWorkoutMutation.Create(Metadata(), Values(workoutId, "Push", entries)), TestContext.CancellationToken);

        Assert.AreSequenceEqual(entries, created.MobilityEntries.ToArray());
        Assert.AreSequenceEqual(entries, ((WorkoutSnapshot)((UpsertedResourceChange)collector.Changes.Single()).Snapshot).MobilityEntries.ToArray());
        WorkoutSnapshot? read = await new WorkoutHistoryQueries(context).GetAsync(workoutId, TestContext.CancellationToken);
        Assert.IsNotNull(read);
        Assert.AreSequenceEqual(entries, read.MobilityEntries.ToArray());
    }

    [TestMethod]
    public async Task SaveWithoutFieldKeepsEntriesAndReturnsThem()
    {
        (string connectionString, Guid userId, _) = await CreateDatabaseAsync();
        Guid[] catalog = await MobilityIdsAsync(connectionString, 2);
        WorkoutMobilityEntryValues[] entries = [Entry(catalog[0], 30), Entry(catalog[1], 60, true)];
        Guid workoutId = Guid.NewGuid();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        WorkoutMutationHandler handler = Handler(context, userId);
        await handler.CreateAsync(CreateWorkoutMutation.Create(Metadata(), Values(workoutId, "Push", entries)), TestContext.CancellationToken);

        WorkoutSnapshot saved = await handler.SaveAsync(
            SaveWorkoutMutation.Create(Metadata(), 1, Values(workoutId, "Push neu", null)), TestContext.CancellationToken);

        Assert.AreEqual("Push neu", saved.Title);
        Assert.AreEqual(2, saved.Version);
        Assert.AreSequenceEqual(entries, saved.MobilityEntries.ToArray());
        Assert.AreEqual(2, await context.WorkoutMobilityEntries.CountAsync(TestContext.CancellationToken));
    }

    [TestMethod]
    public async Task EmptyListRemovesAndReorderWithSameIdsReplacesWithoutConflict()
    {
        (string connectionString, Guid userId, _) = await CreateDatabaseAsync();
        Guid[] catalog = await MobilityIdsAsync(connectionString, 2);
        WorkoutMobilityEntryValues first = Entry(catalog[0], 30);
        WorkoutMobilityEntryValues second = Entry(catalog[1], 60, true);
        Guid workoutId = Guid.NewGuid();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        WorkoutMutationHandler handler = Handler(context, userId);
        await handler.CreateAsync(CreateWorkoutMutation.Create(Metadata(), Values(workoutId, "Push", [first, second])), TestContext.CancellationToken);

        WorkoutSnapshot reordered = await handler.SaveAsync(
            SaveWorkoutMutation.Create(Metadata(), 1, Values(workoutId, "Push", [second, first with { DurationSeconds = 45 }])),
            TestContext.CancellationToken);
        Assert.AreSequenceEqual(new[] { second.MobilityEntryId, first.MobilityEntryId },
            reordered.MobilityEntries.Select(item => item.MobilityEntryId).ToArray());
        Assert.AreEqual(45, reordered.MobilityEntries[1].DurationSeconds);
        WorkoutSnapshot? read = await new WorkoutHistoryQueries(context).GetAsync(workoutId, TestContext.CancellationToken);
        Assert.AreSequenceEqual(reordered.MobilityEntries.ToArray(), read!.MobilityEntries.ToArray());

        WorkoutSnapshot emptied = await handler.SaveAsync(
            SaveWorkoutMutation.Create(Metadata(), 2, Values(workoutId, "Push", [])), TestContext.CancellationToken);
        Assert.IsEmpty(emptied.MobilityEntries);
        Assert.AreEqual(0, await context.WorkoutMobilityEntries.CountAsync(TestContext.CancellationToken));
    }

    [TestMethod]
    public async Task InvalidDurationOrUnknownCatalogEntryIsRejectedAndKeepsThePreviousState()
    {
        (string connectionString, Guid userId, _) = await CreateDatabaseAsync();
        Guid[] catalog = await MobilityIdsAsync(connectionString, 1);
        WorkoutMobilityEntryValues stored = Entry(catalog[0], 30);
        Guid workoutId = Guid.NewGuid();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        WorkoutMutationHandler handler = Handler(context, userId);
        await handler.CreateAsync(CreateWorkoutMutation.Create(Metadata(), Values(workoutId, "Push", [stored])), TestContext.CancellationToken);

        WorkoutValidationException tooShort = await Assert.ThrowsAsync<WorkoutValidationException>(() => handler.SaveAsync(
            SaveWorkoutMutation.Create(Metadata(), 1, Values(workoutId, "Push", [stored with { DurationSeconds = 3 }])),
            TestContext.CancellationToken));
        Assert.IsTrue(tooShort.Errors.ContainsKey("MobilityEntries[0].DurationSeconds"));
        WorkoutValidationException unknown = await Assert.ThrowsAsync<WorkoutValidationException>(() => handler.SaveAsync(
            SaveWorkoutMutation.Create(Metadata(), 1, Values(workoutId, "Push", [Entry(Guid.NewGuid(), 30)])),
            TestContext.CancellationToken));
        Assert.IsTrue(unknown.Errors.ContainsKey("MobilityEntries.MobilityExerciseId"));
        await Assert.ThrowsAsync<WorkoutValidationException>(() => handler.CreateAsync(
            CreateWorkoutMutation.Create(Metadata(), Values(Guid.NewGuid(), "Pull", [Entry(Guid.NewGuid(), 30)])),
            TestContext.CancellationToken));

        await using AppDbContext check = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        WorkoutSnapshot? read = await new WorkoutHistoryQueries(check).GetAsync(workoutId, TestContext.CancellationToken);
        Assert.AreEqual(1, read!.Version);
        Assert.AreSequenceEqual(new[] { stored }, read.MobilityEntries.ToArray());
        Assert.AreEqual(1, await check.Workouts.CountAsync(TestContext.CancellationToken));
    }

    [TestMethod]
    public async Task DeletingTheWorkoutRemovesItsEntriesAndOtherUsersNeverSeeThem()
    {
        (string connectionString, Guid owner, Guid other) = await CreateDatabaseAsync();
        Guid[] catalog = await MobilityIdsAsync(connectionString, 1);
        Guid kept = Guid.NewGuid();
        Guid deleted = Guid.NewGuid();
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            WorkoutMutationHandler handler = Handler(context, owner);
            await handler.CreateAsync(CreateWorkoutMutation.Create(Metadata(), Values(kept, "Push", [Entry(catalog[0], 30)])), TestContext.CancellationToken);
            await handler.CreateAsync(CreateWorkoutMutation.Create(Metadata(), Values(deleted, "Pull", [Entry(catalog[0], 40), Entry(catalog[0], 50)], 1)), TestContext.CancellationToken);
            await handler.DeleteAsync(DeleteWorkoutMutation.Create(Metadata(), deleted, 1), TestContext.CancellationToken);
            Assert.AreEqual(1, await context.WorkoutMobilityEntries.CountAsync(TestContext.CancellationToken));
        }

        await using AppDbContext foreign = PostgreSqlTestFixture.CreateContext(connectionString, other);
        Assert.AreEqual(0, await foreign.WorkoutMobilityEntries.CountAsync(TestContext.CancellationToken));
        Assert.IsNull(await new WorkoutHistoryQueries(foreign).GetAsync(kept, TestContext.CancellationToken));
        await Assert.ThrowsAsync<WorkoutNotFoundException>(() => Handler(foreign, other).SaveAsync(
            SaveWorkoutMutation.Create(Metadata(), 1, Values(kept, "Fremd", [])), TestContext.CancellationToken));
        await using AppDbContext own = PostgreSqlTestFixture.CreateContext(connectionString, owner);
        Assert.AreEqual(1, await own.WorkoutMobilityEntries.CountAsync(TestContext.CancellationToken));
    }

    [TestMethod]
    public async Task MobilityEntriesDoNotChangeSetsVolumeOrMuscleVolume()
    {
        (string connectionString, Guid plain, Guid stretched) = await CreateDatabaseAsync();
        Guid[] catalog = await MobilityIdsAsync(connectionString, 2);
        Guid exerciseId = await ChestExerciseAsync(connectionString, plain);
        Guid plainWorkout = await CreateBenchWorkoutAsync(connectionString, plain, exerciseId, null);
        Guid stretchedWorkout = await CreateBenchWorkoutAsync(connectionString, stretched, exerciseId,
            [Entry(catalog[0], 30), Entry(catalog[1], 60, true), Entry(catalog[0], 45)]);

        (TrainingSummary Summary, int HistorySets, string MuscleVolume) withoutBlock = await FiguresAsync(connectionString, plain, plainWorkout);
        (TrainingSummary Summary, int HistorySets, string MuscleVolume) withBlock = await FiguresAsync(connectionString, stretched, stretchedWorkout);

        Assert.AreEqual(2, withoutBlock.Summary.SetCount);
        Assert.AreEqual(1_200m, withoutBlock.Summary.VolumeKg);
        Assert.AreEqual(withoutBlock.Summary.SetCount, withBlock.Summary.SetCount);
        Assert.AreEqual(withoutBlock.Summary.TotalRepetitions, withBlock.Summary.TotalRepetitions);
        Assert.AreEqual(withoutBlock.Summary.VolumeKg, withBlock.Summary.VolumeKg);
        Assert.AreEqual(withoutBlock.HistorySets, withBlock.HistorySets);
        Assert.AreEqual(withoutBlock.MuscleVolume, withBlock.MuscleVolume);
    }

    [TestMethod]
    public async Task SyncCarriesThreeEntriesToASecondDeviceAndKeepsThemForPayloadsWithoutTheField()
    {
        (string connectionString, Guid userId, _) = await CreateDatabaseAsync();
        Guid writer = Guid.NewGuid();
        await RegisterClientAsync(connectionString, userId, writer);
        Guid[] catalog = await MobilityIdsAsync(connectionString, 2);
        Guid customExercise = await CreateCustomExerciseAsync(connectionString, userId);
        Guid baseExercise = await ChestExerciseAsync(connectionString, userId);
        Guid workoutId = Guid.NewGuid();
        WorkoutMobilityEntryValues[] entries = [Entry(catalog[0], 30), Entry(catalog[1], 60, true), Entry(catalog[0], 45)];

        await ProcessAsync(connectionString, userId, Command(writer, 1, "createWorkout", "Workout", workoutId, 0,
            new { workout = WorkoutPayload(workoutId, "Push", customExercise, entries) }));
        // An older app sends no mobilityEntries; the entries stay and the new snapshot carries them.
        await ProcessAsync(connectionString, userId, Command(writer, 2, "saveWorkout", "Workout", workoutId, 1,
            new { baseVersion = 1, workout = WorkoutPayload(workoutId, "Push alt", customExercise, null) }));
        await ProcessAsync(connectionString, userId, MergeCommand(writer, 3, customExercise, baseExercise));

        SyncChangeFeedPage page;
        await using (AppDbContext reader = PostgreSqlTestFixture.CreateContext(connectionString, userId))
        {
            page = await new SyncChangeFeed(reader).GetAsync(0, 200, Gainer.Contracts.Sync.SyncProtocol.CurrentVersion, TestContext.CancellationToken);
        }

        JsonElement[] workoutSnapshots = page.Batches.SelectMany(batch => batch.Changes)
            .Where(change => change.ResourceType == "Workout")
            .Select(change => change.Snapshot!.Value)
            .ToArray();
        Assert.HasCount(3, workoutSnapshots);
        foreach (JsonElement snapshot in workoutSnapshots)
        {
            JsonElement pulled = snapshot.GetProperty("mobilityEntries");
            Assert.AreSequenceEqual(entries, pulled.Deserialize<WorkoutMobilityEntryValues[]>(JsonOptions)!);
            Assert.AreSequenceEqual(WireFields, pulled[0].EnumerateObject().Select(item => item.Name).Order(StringComparer.Ordinal).ToArray());
        }
        Assert.AreEqual("Push alt", workoutSnapshots[^1].GetProperty("title").GetString());
        Assert.AreEqual(3, workoutSnapshots[^1].GetProperty("version").GetInt64());
    }

    private async Task<(TrainingSummary Summary, int HistorySets, string MuscleVolume)> FiguresAsync(
        string connectionString,
        Guid userId,
        Guid workoutId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        var user = new CurrentUser(userId);
        WorkoutSummarySnapshot? summary = await new InsightQueries(context, user)
            .WorkoutSummaryAsync(workoutId, Berlin, TestContext.CancellationToken);
        WorkoutHistorySummary history = (await new WorkoutHistoryQueries(context).ListAsync(0, 10, TestContext.CancellationToken)).Single();
        MuscleVolumeSnapshot volume = await new TrainingAnalysisQueries(context, user)
            .TrainedMuscleVolumeAsync(Started.AddDays(-1), Started.AddDays(1), 1, TestContext.CancellationToken);
        return (summary!.Summary, history.CompletedSetCount, JsonSerializer.Serialize(volume, JsonOptions));
    }

    private async Task<Guid> CreateBenchWorkoutAsync(
        string connectionString,
        Guid userId,
        Guid exerciseId,
        IReadOnlyList<WorkoutMobilityEntryValues>? mobility)
    {
        Guid workoutId = Guid.NewGuid();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        WorkoutExerciseValues bench = new(Guid.NewGuid(), exerciseId, "Bankdrücken", "strength", null, null,
        [
            new WorkoutSetValues(Guid.NewGuid(), "normal", 60m, 10, null, null),
            new WorkoutSetValues(Guid.NewGuid(), "normal", 60m, 10, null, null),
        ]);
        await Handler(context, userId).CreateAsync(CreateWorkoutMutation.Create(Metadata(),
            Values(workoutId, "Push", mobility) with { Exercises = [bench] }), TestContext.CancellationToken);
        return workoutId;
    }

    private static WorkoutMutationHandler Handler(AppDbContext context, Guid userId, ChangeCollector? collector = null) =>
        new(context, new CurrentUser(userId), TimeProvider.System, collector);

    private static WorkoutValues Values(
        Guid workoutId,
        string title,
        IReadOnlyList<WorkoutMobilityEntryValues>? mobility,
        int daysBefore = 0) => new(
        workoutId, title, null, Started.AddDays(-daysBefore), Started.AddDays(-daysBefore).AddHours(1), "exercise", null, null, [], mobility);

    private static WorkoutMobilityEntryValues Entry(Guid mobilityExerciseId, int seconds, bool perSide = false) =>
        new(Guid.NewGuid(), mobilityExerciseId, seconds, perSide);

    private static MutationMetadata Metadata() => MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1);

    private static Dictionary<string, object?> WorkoutPayload(
        Guid workoutId,
        string title,
        Guid exerciseId,
        IReadOnlyList<WorkoutMobilityEntryValues>? mobilityEntries)
    {
        var workout = new Dictionary<string, object?>
        {
            ["workoutId"] = workoutId,
            ["title"] = title,
            ["notes"] = null,
            ["startedAtUtc"] = Started,
            ["endedAtUtc"] = Started.AddHours(1),
            ["previousValueSource"] = "exercise",
            ["sourcePlanId"] = null,
            ["sourceWorkoutId"] = null,
            ["exercises"] = new[]
            {
                new
                {
                    workoutExerciseId = Guid.NewGuid(),
                    sourceExerciseId = exerciseId,
                    exerciseNameSnapshot = "Eigene Übung",
                    exerciseTypeSnapshot = "strength",
                    notes = (string?)null,
                    supersetId = (Guid?)null,
                    sets = new[]
                    {
                        new { setId = Guid.NewGuid(), setType = "normal", weightKg = (decimal?)60, repetitions = (int?)10, rir = (decimal?)null, notes = (string?)null },
                    },
                },
            },
        };
        if (mobilityEntries is not null) workout["mobilityEntries"] = mobilityEntries;
        return workout;
    }

    private static ProcessSyncMutationCommand Command(
        Guid clientId,
        long sequence,
        string operation,
        string resourceType,
        Guid resourceId,
        long baseVersion,
        object payload) => new(
        Guid.NewGuid(),
        new CanonicalMutationContent(
            Gainer.Contracts.Sync.SyncProtocol.CurrentVersion,
            clientId,
            sequence,
            operation,
            [new CanonicalResourceVersion(resourceType, resourceId, baseVersion)],
            null,
            JsonSerializer.SerializeToElement(payload, JsonOptions)));

    private static ProcessSyncMutationCommand MergeCommand(Guid clientId, long sequence, Guid sourceId, Guid targetId) => new(
        Guid.NewGuid(),
        new CanonicalMutationContent(
            Gainer.Contracts.Sync.SyncProtocol.CurrentVersion,
            clientId,
            sequence,
            "mergeExercises",
            [new CanonicalResourceVersion("CustomExercise", sourceId, 1)],
            null,
            JsonSerializer.SerializeToElement(
                new { sourceExerciseId = sourceId, sourceBaseVersion = 1, targetExerciseId = targetId }, JsonOptions)));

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
            ProtocolVersion = Gainer.Contracts.Sync.SyncProtocol.CurrentVersion,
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

    private static async Task<Guid> CreateCustomExerciseAsync(string connectionString, Guid userId)
    {
        Guid id = Guid.NewGuid();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        context.Exercises.Add(new Exercise
        {
            Id = id,
            OwnerUserId = userId,
            Name = "Eigene Übung",
            ExerciseType = ExerciseType.Strength,
            CreatedAtUtc = DateTime.UtcNow,
            UpdatedAtUtc = DateTime.UtcNow,
            Version = 1,
        });
        await context.SaveChangesAsync();
        return id;
    }

    private static async Task<Guid[]> MobilityIdsAsync(string connectionString, int count)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString);
        return await context.MobilityExercises.OrderBy(item => item.Name).Select(item => item.Id).Take(count).ToArrayAsync();
    }

    private static async Task<Guid> ChestExerciseAsync(string connectionString, Guid userId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        return await context.Exercises.AsNoTracking()
            .Where(item => item.OwnerUserId == null && item.ExerciseType == ExerciseType.Strength
                && item.BodyweightFactor == null && item.WeightFactor == null && item.PrimaryMuscles.Contains("chest"))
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
