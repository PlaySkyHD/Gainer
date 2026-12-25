using System.Text.Json;
using Gainer.Core.Insights;
using Gainer.Core.Mutations;
using Gainer.Core.Security;
using Gainer.Core.Sync;
using Gainer.Core.Training;
using Gainer.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace Gainer.IntegrationTests;

/// <summary>Cardio blocks of plans and workouts: null keeps, a list replaces, every snapshot carries them.</summary>
[TestClass]
public sealed class CardioBlockPersistenceTests
{
    private static readonly DateTime Started = new(2026, 12, 9, 17, 0, 0, DateTimeKind.Utc);
    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);
    private static readonly string[] PlanWireFields = ["activityType", "cardioBlockId", "intensity", "kind", "placement", "target", "targetMinutes"];
    private static readonly TimeZoneInfo Berlin = TimeZoneInfo.FindSystemTimeZoneById("Europe/Berlin");

    public TestContext TestContext { get; set; } = null!;

    [TestMethod]
    public async Task PlanEmptyListRemovesAndReorderWithSameIdsIsNoConflict()
    {
        (string connectionString, Guid userId, _) = await CreateDatabaseAsync();
        Guid exerciseId = await BaseExerciseIdAsync(connectionString, userId);
        Guid planId = Guid.NewGuid();
        TrainingPlanCardioBlockValues a = PlanBlock("before", "warmup", "Elliptical", 5, null);
        TrainingPlanCardioBlockValues b = PlanBlock("after", "cooldown", "Rowing", 10, null);
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        TrainingPlanMutationHandler handler = PlanHandler(context, userId);
        await handler.CreateAsync(CreateTrainingPlanMutation.Create(Metadata(), Plan(planId, "Push", exerciseId, [a, b])), TestContext.CancellationToken);

        TrainingPlanSnapshot reordered = await handler.UpdateAsync(
            UpdateTrainingPlanMutation.Create(Metadata(), 1, Plan(planId, "Push", exerciseId, [b, a with { TargetMinutes = 7 }])),
            TestContext.CancellationToken);
        Assert.AreSequenceEqual(new[] { b.CardioBlockId, a.CardioBlockId }, reordered.CardioBlocks.Select(item => item.CardioBlockId).ToArray());
        Assert.AreEqual(7, reordered.CardioBlocks[1].TargetMinutes);

        TrainingPlanSnapshot cleared = await handler.UpdateAsync(
            UpdateTrainingPlanMutation.Create(Metadata(), 2, Plan(planId, "Push", exerciseId, [])), TestContext.CancellationToken);
        Assert.IsEmpty(cleared.CardioBlocks);
        Assert.AreEqual(0, await context.TrainingPlanCardioBlocks.CountAsync(TestContext.CancellationToken));
    }

    [TestMethod]
    public async Task InvalidBlockIsRejectedAndOtherUsersNeverSeeBlocks()
    {
        (string connectionString, Guid owner, Guid stranger) = await CreateDatabaseAsync();
        Guid exerciseId = await BaseExerciseIdAsync(connectionString, owner);
        Guid planId = Guid.NewGuid();
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            TrainingPlanMutationHandler handler = PlanHandler(context, owner);
            await handler.CreateAsync(CreateTrainingPlanMutation.Create(Metadata(),
                Plan(planId, "Push", exerciseId, [PlanBlock("before", "warmup", "Elliptical", 5, null)])), TestContext.CancellationToken);
            await Assert.ThrowsAsync<TrainingPlanValidationException>(() => handler.UpdateAsync(
                UpdateTrainingPlanMutation.Create(Metadata(), 1,
                    Plan(planId, "Push", exerciseId, [PlanBlock("before", "warmup", "Elliptical", 0, null)])),
                TestContext.CancellationToken));
        }

        await using AppDbContext foreign = PostgreSqlTestFixture.CreateContext(connectionString, stranger);
        Assert.AreEqual(0, await foreign.TrainingPlanCardioBlocks.CountAsync(TestContext.CancellationToken));
        Assert.IsNull(await new TrainingPlanQueries(foreign, new CurrentUser(stranger)).GetAsync(planId, TestContext.CancellationToken));
        await Assert.ThrowsAsync<TrainingPlanNotFoundException>(() => PlanHandler(foreign, stranger).UpdateAsync(
            UpdateTrainingPlanMutation.Create(Metadata(), 1, Plan(planId, "Fremd", exerciseId, [])), TestContext.CancellationToken));
        await using AppDbContext own = PostgreSqlTestFixture.CreateContext(connectionString, owner);
        TrainingPlanCardioBlock stored = await own.TrainingPlanCardioBlocks.SingleAsync(TestContext.CancellationToken);
        Assert.AreEqual(5, stored.TargetMinutes);
    }

    [TestMethod]
    public async Task WorkoutKeepsBlocksWithoutTheFieldReplacesWithAListAndDeletesThemWithTheWorkout()
    {
        (string connectionString, Guid userId, _) = await CreateDatabaseAsync();
        Guid workoutId = Guid.NewGuid();
        WorkoutCardioBlockValues warmup = WorkoutBlock("before", "warmup", "Elliptical", 5, completed: false);
        WorkoutCardioBlockValues cooldown = WorkoutBlock("after", "cooldown", "IndoorCycling", 10, completed: false);
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        WorkoutMutationHandler handler = WorkoutHandler(context, userId);
        await handler.CreateAsync(CreateWorkoutMutation.Create(Metadata(), Workout(workoutId, "Push", [warmup, cooldown])), TestContext.CancellationToken);

        WorkoutSnapshot kept = await handler.SaveAsync(
            SaveWorkoutMutation.Create(Metadata(), 1, Workout(workoutId, "Push neu", null)), TestContext.CancellationToken);
        Assert.AreSequenceEqual(new[] { warmup, cooldown }, kept.CardioBlocks.ToArray());

        WorkoutSnapshot ticked = await handler.SaveAsync(
            SaveWorkoutMutation.Create(Metadata(), 2, Workout(workoutId, "Push neu", [warmup with { Completed = true }, cooldown])),
            TestContext.CancellationToken);
        Assert.IsTrue(ticked.CardioBlocks[0].Completed);
        WorkoutSnapshot? read = await new WorkoutHistoryQueries(context).GetAsync(workoutId, TestContext.CancellationToken);
        Assert.IsTrue(read!.CardioBlocks[0].Completed);
        Assert.IsFalse(read.CardioBlocks[1].Completed);

        await handler.DeleteAsync(DeleteWorkoutMutation.Create(Metadata(), workoutId, 3), TestContext.CancellationToken);
        Assert.AreEqual(0, await context.WorkoutCardioBlocks.CountAsync(TestContext.CancellationToken));
    }

    [TestMethod]
    public async Task CardioBlocksDoNotChangeSetsOrVolume()
    {
        (string connectionString, Guid plain, Guid withCardio) = await CreateDatabaseAsync();
        Guid exerciseId = await BaseExerciseIdAsync(connectionString, plain);
        Guid plainWorkout = await CreateBenchWorkoutAsync(connectionString, plain, exerciseId, null);
        Guid cardioWorkout = await CreateBenchWorkoutAsync(connectionString, withCardio, exerciseId,
            [WorkoutBlock("before", "warmup", "Elliptical", 5, true), WorkoutBlock("after", "cooldown", "Rowing", 10, true)]);

        TrainingSummary without = await SummaryAsync(connectionString, plain, plainWorkout);
        TrainingSummary with = await SummaryAsync(connectionString, withCardio, cardioWorkout);

        Assert.AreEqual(2, without.SetCount);
        Assert.AreEqual(without.SetCount, with.SetCount);
        Assert.AreEqual(without.TotalRepetitions, with.TotalRepetitions);
        Assert.AreEqual(without.VolumeKg, with.VolumeKg);
    }

    [TestMethod]
    public async Task SyncSnapshotsCarryBlocksForPayloadsWithoutTheFieldAndAfterAnExerciseMerge()
    {
        (string connectionString, Guid userId, _) = await CreateDatabaseAsync();
        Guid writer = Guid.NewGuid();
        await RegisterClientAsync(connectionString, userId, writer);
        Guid customExercise = await CreateCustomExerciseAsync(connectionString, userId);
        Guid baseExercise = await BaseExerciseIdAsync(connectionString, userId);
        Guid planId = Guid.NewGuid();
        Guid workoutId = Guid.NewGuid();
        TrainingPlanCardioBlockValues[] planBlocks = [PlanBlock("before", "warmup", "Elliptical", 5, "locker")];
        WorkoutCardioBlockValues[] workoutBlocks = [WorkoutBlock("before", "warmup", "Elliptical", 5, completed: true)];

        await ProcessAsync(connectionString, userId, Command(writer, 1, "createTrainingPlan", "TrainingPlan", planId, 0,
            new { plan = PlanPayload(planId, "Push", customExercise, planBlocks) }));
        // An older app sends no cardioBlocks; the blocks stay and the new snapshot carries them.
        await ProcessAsync(connectionString, userId, Command(writer, 2, "updateTrainingPlan", "TrainingPlan", planId, 1,
            new { baseVersion = 1, plan = PlanPayload(planId, "Push alt", customExercise, null) }));
        await ProcessAsync(connectionString, userId, Command(writer, 3, "createWorkout", "Workout", workoutId, 0,
            new { workout = WorkoutPayload(workoutId, customExercise, workoutBlocks) }));
        await ProcessAsync(connectionString, userId, MergeCommand(writer, 4, customExercise, baseExercise));

        SyncChangeFeedPage page;
        await using (AppDbContext reader = PostgreSqlTestFixture.CreateContext(connectionString, userId))
        {
            page = await new SyncChangeFeed(reader).GetAsync(0, 200, Gainer.Contracts.Sync.SyncProtocol.CurrentVersion, TestContext.CancellationToken);
        }

        JsonElement[] plans = Snapshots(page, "TrainingPlan");
        Assert.HasCount(3, plans);
        foreach (JsonElement snapshot in plans)
        {
            JsonElement pulled = snapshot.GetProperty("cardioBlocks");
            Assert.AreSequenceEqual(planBlocks, pulled.Deserialize<TrainingPlanCardioBlockValues[]>(JsonOptions)!);
            Assert.AreSequenceEqual(PlanWireFields, pulled[0].EnumerateObject().Select(item => item.Name).Order(StringComparer.Ordinal).ToArray());
        }
        Assert.AreEqual("Push alt", plans[^1].GetProperty("name").GetString());
        JsonElement[] workouts = Snapshots(page, "Workout");
        Assert.HasCount(2, workouts);
        foreach (JsonElement snapshot in workouts)
        {
            Assert.AreSequenceEqual(workoutBlocks,
                snapshot.GetProperty("cardioBlocks").Deserialize<WorkoutCardioBlockValues[]>(JsonOptions)!);
        }
    }

    [TestMethod]
    public async Task BlocksOfOlderAppsKeepTargetAndPlanBlockUntilNoneRemovesTheTarget()
    {
        (string connectionString, Guid userId, _) = await CreateDatabaseAsync();
        Guid writer = Guid.NewGuid();
        await RegisterClientAsync(connectionString, userId, writer);
        Guid exerciseId = await CreateCustomExerciseAsync(connectionString, userId);
        Guid planId = Guid.NewGuid();
        Guid workoutId = Guid.NewGuid();
        TrainingPlanCardioBlockValues planBlock =
            PlanBlock("before", "warmup", "Elliptical", 5, null) with { Target = CardioBlockTarget.ForZone(2) };
        WorkoutCardioBlockValues workoutBlock = WorkoutBlock("before", "warmup", "Elliptical", 5, completed: false) with
        {
            Target = CardioBlockTarget.ForBpm(110, 130),
            PlanCardioBlockId = planBlock.CardioBlockId,
        };
        // The fields an app without targets knows; it sends neither target nor planCardioBlockId.
        object oldPlanBlock = new { planBlock.CardioBlockId, planBlock.Placement, planBlock.Kind, planBlock.ActivityType, targetMinutes = 7 };
        object oldWorkoutBlock = new
        {
            workoutBlock.CardioBlockId,
            workoutBlock.Placement,
            workoutBlock.Kind,
            workoutBlock.ActivityType,
            targetMinutes = 5,
            completed = true,
        };
        Dictionary<string, object?> oldPlan = PlanPayload(planId, "Push", exerciseId, null);
        oldPlan["cardioBlocks"] = new[] { oldPlanBlock };
        Dictionary<string, object?> oldWorkout = WorkoutPayload(workoutId, exerciseId, []);
        oldWorkout["cardioBlocks"] = new[] { oldWorkoutBlock };

        await ProcessAsync(connectionString, userId, Command(writer, 1, "createTrainingPlan", "TrainingPlan", planId, 0,
            new { plan = PlanPayload(planId, "Push", exerciseId, [planBlock]) }));
        await ProcessAsync(connectionString, userId, Command(writer, 2, "createWorkout", "Workout", workoutId, 0,
            new { workout = WorkoutPayload(workoutId, exerciseId, [workoutBlock]) }));
        await ProcessAsync(connectionString, userId, Command(writer, 3, "updateTrainingPlan", "TrainingPlan", planId, 1,
            new { baseVersion = 1, plan = oldPlan }));
        await ProcessAsync(connectionString, userId, Command(writer, 4, "saveWorkout", "Workout", workoutId, 1,
            new { baseVersion = 1, workout = oldWorkout }));

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId))
        {
            TrainingPlanCardioBlock plan = await context.TrainingPlanCardioBlocks.SingleAsync(TestContext.CancellationToken);
            Assert.AreEqual(7, plan.TargetMinutes);
            Assert.AreEqual(planBlock.Target, plan.Target);
            WorkoutCardioBlock workout = await context.WorkoutCardioBlocks.SingleAsync(TestContext.CancellationToken);
            Assert.IsTrue(workout.Completed);
            Assert.AreEqual(workoutBlock.Target, workout.Target);
            Assert.AreEqual(planBlock.CardioBlockId, workout.PlanCardioBlockId);
        }

        await ProcessAsync(connectionString, userId, Command(writer, 5, "updateTrainingPlan", "TrainingPlan", planId, 2,
            new { baseVersion = 2, plan = PlanPayload(planId, "Push", exerciseId, [planBlock with { Target = CardioBlockTarget.None }]) }));

        await using AppDbContext cleared = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        Assert.IsNull((await cleared.TrainingPlanCardioBlocks.SingleAsync(TestContext.CancellationToken)).Target);
    }

    [TestMethod]
    public async Task TreadmillBlocksReachOnlyAppsThatKnowTheTreadmill()
    {
        (string connectionString, Guid userId, Guid otherId) = await CreateDatabaseAsync();
        Guid writer = Guid.NewGuid();
        await RegisterClientAsync(connectionString, userId, writer);
        Guid customExercise = await CreateCustomExerciseAsync(connectionString, userId);
        Guid planId = Guid.NewGuid();
        TrainingPlanCardioBlockValues[] planBlocks = [PlanBlock("before", "warmup", "Treadmill", 10, null)];

        await ProcessAsync(connectionString, userId, Command(writer, 1, "createTrainingPlan", "TrainingPlan", planId, 0,
            new { plan = PlanPayload(planId, "Beine", customExercise, planBlocks) }));

        await using (AppDbContext reader = PostgreSqlTestFixture.CreateContext(connectionString, userId))
        {
            var feed = new SyncChangeFeed(reader);
            SyncChangeFeedPage old = await feed.GetAsync(
                0, 200, Gainer.Contracts.Sync.SyncProtocol.TreadmillVersion - 1, TestContext.CancellationToken);
            Assert.IsTrue(old.UpgradeRequired);
            Assert.IsEmpty(old.Batches);
            SyncChangeFeedPage current = await feed.GetAsync(
                0, 200, Gainer.Contracts.Sync.SyncProtocol.TreadmillVersion, TestContext.CancellationToken);
            Assert.IsFalse(current.UpgradeRequired);
            Assert.AreSequenceEqual(planBlocks,
                Snapshots(current, "TrainingPlan").Single().GetProperty("cardioBlocks")
                    .Deserialize<TrainingPlanCardioBlockValues[]>(JsonOptions)!);
        }

        await using AppDbContext foreign = PostgreSqlTestFixture.CreateContext(connectionString, otherId);
        Assert.AreEqual(0, await foreign.TrainingPlanCardioBlocks.CountAsync(TestContext.CancellationToken));
    }

    private static JsonElement[] Snapshots(SyncChangeFeedPage page, string resourceType) =>
        page.Batches.SelectMany(batch => batch.Changes)
            .Where(change => change.ResourceType == resourceType)
            .Select(change => change.Snapshot!.Value)
            .ToArray();

    private async Task<TrainingSummary> SummaryAsync(string connectionString, Guid userId, Guid workoutId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        WorkoutSummarySnapshot? summary = await new InsightQueries(context, new CurrentUser(userId))
            .WorkoutSummaryAsync(workoutId, Berlin, TestContext.CancellationToken);
        return summary!.Summary;
    }

    private async Task<Guid> CreateBenchWorkoutAsync(
        string connectionString,
        Guid userId,
        Guid exerciseId,
        IReadOnlyList<WorkoutCardioBlockValues>? blocks)
    {
        Guid workoutId = Guid.NewGuid();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        WorkoutExerciseValues bench = new(Guid.NewGuid(), exerciseId, "Bankdrücken", "strength", null, null,
        [
            new WorkoutSetValues(Guid.NewGuid(), "normal", 60m, 10, null, null),
            new WorkoutSetValues(Guid.NewGuid(), "normal", 60m, 10, null, null),
        ]);
        await WorkoutHandler(context, userId).CreateAsync(CreateWorkoutMutation.Create(Metadata(),
            Workout(workoutId, "Push", blocks) with { Exercises = [bench] }), TestContext.CancellationToken);
        return workoutId;
    }

    private static TrainingPlanMutationHandler PlanHandler(AppDbContext context, Guid userId) =>
        new(context, new CurrentUser(userId), TimeProvider.System);

    private static WorkoutMutationHandler WorkoutHandler(AppDbContext context, Guid userId) =>
        new(context, new CurrentUser(userId), TimeProvider.System);

    private static TrainingPlanValues Plan(
        Guid planId,
        string name,
        Guid exerciseId,
        IReadOnlyList<TrainingPlanCardioBlockValues>? blocks) =>
        new(planId, name, null, "exercise", [new TrainingPlanEntryValues(Guid.NewGuid(), exerciseId, 0, 3, null, null)], blocks);

    private static WorkoutValues Workout(Guid workoutId, string title, IReadOnlyList<WorkoutCardioBlockValues>? blocks) =>
        new(workoutId, title, null, Started, Started.AddHours(1), "exercise", null, null, [], null, blocks);

    private static TrainingPlanCardioBlockValues PlanBlock(string placement, string kind, string activity, int minutes, string? intensity) =>
        new(Guid.NewGuid(), placement, kind, activity, minutes, intensity);

    private static WorkoutCardioBlockValues WorkoutBlock(string placement, string kind, string activity, int minutes, bool completed) =>
        new(Guid.NewGuid(), placement, kind, activity, minutes, null, completed);

    private static MutationMetadata Metadata() => MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1);

    private static Dictionary<string, object?> PlanPayload(
        Guid planId,
        string name,
        Guid exerciseId,
        IReadOnlyList<TrainingPlanCardioBlockValues>? blocks)
    {
        var plan = new Dictionary<string, object?>
        {
            ["planId"] = planId,
            ["name"] = name,
            ["notes"] = null,
            ["previousValueSource"] = "exercise",
            ["entries"] = new[]
            {
                new { entryId = Guid.NewGuid(), exerciseId, warmupSets = 0, workingSets = 3, notes = (string?)null, supersetId = (Guid?)null },
            },
        };
        if (blocks is not null) plan["cardioBlocks"] = blocks;
        return plan;
    }

    private static Dictionary<string, object?> WorkoutPayload(Guid workoutId, Guid exerciseId, IReadOnlyList<WorkoutCardioBlockValues> blocks) => new()
    {
        ["workoutId"] = workoutId,
        ["title"] = "Push",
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
        ["cardioBlocks"] = blocks,
    };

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
            Name = "Eigene Übung Cardio-Test",
            ExerciseType = ExerciseType.Strength,
            CreatedAtUtc = DateTime.UtcNow,
            UpdatedAtUtc = DateTime.UtcNow,
            Version = 1,
        });
        await context.SaveChangesAsync();
        return id;
    }

    private static async Task<Guid> BaseExerciseIdAsync(string connectionString, Guid userId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        return await context.Exercises.AsNoTracking()
            .Where(item => item.OwnerUserId == null && item.ExerciseType == ExerciseType.Strength
                && item.BodyweightFactor == null && item.WeightFactor == null)
            .OrderBy(item => item.Id)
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
