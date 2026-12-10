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
/// The energy of a training unit (#820): stored and synced with method and algorithm under protocol 15, checked
/// before saving, given an implied method when an older outbox entry has none, and invisible to other users.
/// </summary>
[TestClass]
public sealed class UnitEnergySyncTests
{
    private static readonly DateTime Started = new(2026, 12, 1, 17, 0, 0, DateTimeKind.Utc);
    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);

    public TestContext TestContext { get; set; } = null!;

    [TestMethod]
    public async Task SyncCarriesTheEnergyOfWorkoutsAndCardioSessionsOnlyToTheirOwner()
    {
        (string connectionString, Guid owner, Guid other) = await CreateDatabaseAsync();
        Guid writer = Guid.NewGuid();
        await RegisterClientAsync(connectionString, owner, writer);
        Guid exerciseId = await ChestExerciseAsync(connectionString, owner);
        Guid workoutId = Guid.NewGuid();
        Guid sessionId = Guid.NewGuid();

        await ProcessAsync(connectionString, owner, Command(writer, 1, SyncProtocol.CurrentVersion, "createWorkout", "Workout", workoutId, 0,
            new { workout = WorkoutPayload(workoutId, exerciseId, 200m, UnitEnergyMethods.Met, UnitEnergy.AlgorithmVersion) }));
        await ProcessAsync(connectionString, owner, Command(writer, 2, SyncProtocol.CurrentVersion, "saveCardioSession", "CardioSession", sessionId, 0,
            new { baseVersion = 0, session = Session(sessionId) with { EnergyKcal = 412m, EnergyMethod = UnitEnergyMethods.Imported, Source = CardioSessionSources.HealthKit } }));

        await using (AppDbContext reader = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            SyncChangeFeedPage page = await new SyncChangeFeed(reader).GetAsync(0, 200, SyncProtocol.CurrentVersion, TestContext.CancellationToken);
            JsonElement workout = Snapshot(page, "Workout");
            Assert.AreEqual(200m, workout.GetProperty("energyKcal").GetDecimal());
            Assert.AreEqual("met", workout.GetProperty("energyMethod").GetString());
            Assert.AreEqual("unit-energy-v1", workout.GetProperty("energyAlgorithm").GetString());
            JsonElement session = Snapshot(page, "CardioSession");
            Assert.AreEqual(412m, session.GetProperty("energyKcal").GetDecimal());
            Assert.AreEqual("imported", session.GetProperty("energyMethod").GetString());
            Assert.AreEqual(JsonValueKind.Null, session.GetProperty("energyAlgorithm").ValueKind);

            WorkoutHistorySummary listed = (await new WorkoutHistoryQueries(reader).ListAsync(null, 0, 10, TestContext.CancellationToken)).Single();
            Assert.AreEqual(200m, listed.EnergyKcal);
            Assert.AreEqual(UnitEnergyMethods.Met, listed.EnergyMethod);
            CardioSessionSummary cardio = (await new CardioSessionQueries(reader).ListAsync(
                new DateOnly(2026, 12, 1), new DateOnly(2026, 12, 1), TimeZoneInfo.Utc, TestContext.CancellationToken)).Single();
            Assert.AreEqual(UnitEnergyMethods.Imported, cardio.EnergyMethod);

            SyncChangeFeedPage old = await new SyncChangeFeed(reader).GetAsync(0, 200, SyncProtocol.UnitEnergyVersion - 1, TestContext.CancellationToken);
            Assert.IsTrue(old.UpgradeRequired);
            Assert.IsEmpty(old.Batches);
        }
        await Assert.ThrowsAsync<SyncUpgradeRequiredException>(() => ProcessAsync(connectionString, owner,
            Command(writer, 3, SyncProtocol.UnitEnergyVersion - 1, "saveCardioSession", "CardioSession", sessionId, 1,
                new { baseVersion = 1, session = Session(sessionId) })));

        await using AppDbContext foreign = PostgreSqlTestFixture.CreateContext(connectionString, other);
        Assert.IsNull(await new WorkoutHistoryQueries(foreign).GetAsync(workoutId, TestContext.CancellationToken));
        Assert.IsNull(await new CardioSessionQueries(foreign).GetAsync(sessionId, TestContext.CancellationToken));
        Assert.IsEmpty((await new SyncChangeFeed(foreign).GetAsync(0, 200, SyncProtocol.CurrentVersion, TestContext.CancellationToken)).Batches);
    }

    [TestMethod]
    public async Task HandlersRejectInvalidEnergyAndKeepTheStoredState()
    {
        (string connectionString, Guid owner, _) = await CreateDatabaseAsync();
        Guid exerciseId = await ChestExerciseAsync(connectionString, owner);
        Guid workoutId = Guid.NewGuid();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner);
        WorkoutMutationHandler workouts = new(context, new CurrentUser(owner), TimeProvider.System);
        await workouts.CreateAsync(CreateWorkoutMutation.Create(Metadata(), Workout(workoutId, exerciseId, 200m, UnitEnergyMethods.Met, UnitEnergy.AlgorithmVersion)),
            TestContext.CancellationToken);

        WorkoutValidationException unknown = await Assert.ThrowsAsync<WorkoutValidationException>(() => workouts.SaveAsync(
            SaveWorkoutMutation.Create(Metadata(), 1, Workout(workoutId, exerciseId, 200m, "guess", null)), TestContext.CancellationToken));
        Assert.IsTrue(unknown.Errors.ContainsKey(UnitEnergyValidation.EnergyMethodKey));
        WorkoutValidationException methodOnly = await Assert.ThrowsAsync<WorkoutValidationException>(() => workouts.SaveAsync(
            SaveWorkoutMutation.Create(Metadata(), 1, Workout(workoutId, exerciseId, null, UnitEnergyMethods.Met, null)), TestContext.CancellationToken));
        Assert.IsTrue(methodOnly.Errors.ContainsKey(UnitEnergyValidation.EnergyMethodKey));
        WorkoutValidationException tooMuch = await Assert.ThrowsAsync<WorkoutValidationException>(() => workouts.SaveAsync(
            SaveWorkoutMutation.Create(Metadata(), 1, Workout(workoutId, exerciseId, 20_001m, UnitEnergyMethods.Manual, null)), TestContext.CancellationToken));
        Assert.IsTrue(tooMuch.Errors.ContainsKey(UnitEnergyValidation.EnergyKcalKey));
        WorkoutValidationException longAlgorithm = await Assert.ThrowsAsync<WorkoutValidationException>(() => workouts.SaveAsync(
            SaveWorkoutMutation.Create(Metadata(), 1, Workout(workoutId, exerciseId, 200m, UnitEnergyMethods.Met, new string('a', 33))), TestContext.CancellationToken));
        Assert.IsTrue(longAlgorithm.Errors.ContainsKey(UnitEnergyValidation.EnergyAlgorithmKey));
        WorkoutValidationException withoutAlgorithm = await Assert.ThrowsAsync<WorkoutValidationException>(() => workouts.SaveAsync(
            SaveWorkoutMutation.Create(Metadata(), 1, Workout(workoutId, exerciseId, 210m, UnitEnergyMethods.Met, " ")), TestContext.CancellationToken));
        Assert.IsTrue(withoutAlgorithm.Errors.ContainsKey(UnitEnergyValidation.EnergyAlgorithmKey));

        CardioSessionMutationHandler cardio = new(context, new CurrentUser(owner), TimeProvider.System);
        CardioSessionValidationException negative = await Assert.ThrowsAsync<CardioSessionValidationException>(() => cardio.SaveAsync(
            SaveCardioSessionMutation.Create(Metadata(), 0, Session(Guid.NewGuid()) with { EnergyKcal = -1m, EnergyMethod = UnitEnergyMethods.Manual }),
            TestContext.CancellationToken));
        Assert.IsTrue(negative.Errors.ContainsKey(UnitEnergyValidation.EnergyKcalKey));
        CardioSessionValidationException estimateWithoutAlgorithm = await Assert.ThrowsAsync<CardioSessionValidationException>(() => cardio.SaveAsync(
            SaveCardioSessionMutation.Create(Metadata(), 0, Session(Guid.NewGuid()) with { EnergyKcal = 295m, EnergyMethod = UnitEnergyMethods.Power }),
            TestContext.CancellationToken));
        Assert.IsTrue(estimateWithoutAlgorithm.Errors.ContainsKey(UnitEnergyValidation.EnergyAlgorithmKey));

        context.ChangeTracker.Clear();
        WorkoutSnapshot stored = (await new WorkoutHistoryQueries(context).GetAsync(workoutId, TestContext.CancellationToken))!;
        Assert.AreEqual(1, stored.Version);
        Assert.AreEqual(new UnitEnergyValue(200m, UnitEnergyMethods.Met, UnitEnergy.AlgorithmVersion), stored.Energy);
        Assert.AreEqual(0, await context.CardioSessions.CountAsync(TestContext.CancellationToken));
    }

    [TestMethod]
    public async Task EnergyWithoutMethodGetsTheImpliedMethodAndTheAlgorithmStaysOnlyWithEstimates()
    {
        (string connectionString, Guid owner, _) = await CreateDatabaseAsync();
        Guid exerciseId = await ChestExerciseAsync(connectionString, owner);
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner);
        CardioSessionMutationHandler cardio = new(context, new CurrentUser(owner), TimeProvider.System);
        WorkoutMutationHandler workouts = new(context, new CurrentUser(owner), TimeProvider.System);

        CardioSessionSnapshot imported = await cardio.SaveAsync(SaveCardioSessionMutation.Create(Metadata(), 0,
            Session(Guid.NewGuid()) with { EnergyKcal = 412m, Source = CardioSessionSources.HealthKit }), TestContext.CancellationToken);
        Assert.AreEqual(UnitEnergyMethods.Imported, imported.EnergyMethod);
        CardioSessionSnapshot recorded = await cardio.SaveAsync(SaveCardioSessionMutation.Create(Metadata(), 0,
            Session(Guid.NewGuid()) with { EnergyKcal = 250m, EnergyAlgorithm = UnitEnergy.AlgorithmVersion }), TestContext.CancellationToken);
        Assert.AreEqual(UnitEnergyMethods.Manual, recorded.EnergyMethod);
        Assert.IsNull(recorded.EnergyAlgorithm);
        CardioSessionSnapshot estimated = await cardio.SaveAsync(SaveCardioSessionMutation.Create(Metadata(), 0,
            Session(Guid.NewGuid()) with { EnergyKcal = 295m, EnergyMethod = UnitEnergyMethods.Power, EnergyAlgorithm = " unit-energy-v1 " }),
            TestContext.CancellationToken);
        Assert.AreEqual(UnitEnergy.AlgorithmVersion, estimated.EnergyAlgorithm);

        WorkoutSnapshot workout = await workouts.CreateAsync(CreateWorkoutMutation.Create(Metadata(),
            Workout(Guid.NewGuid(), exerciseId, 180m, null, null)), TestContext.CancellationToken);
        Assert.AreEqual(new UnitEnergyValue(180m, UnitEnergyMethods.Manual, null), workout.Energy);
        WorkoutSnapshot without = await workouts.SaveAsync(SaveWorkoutMutation.Create(Metadata(), 1,
            Workout(workout.WorkoutId, exerciseId, null, null, UnitEnergy.AlgorithmVersion)), TestContext.CancellationToken);
        Assert.AreEqual(UnitEnergyValue.None, without.Energy);
    }

    private static JsonElement Snapshot(SyncChangeFeedPage page, string resourceType) => page.Batches
        .SelectMany(batch => batch.Changes)
        .Single(change => change.ResourceType == resourceType)
        .Snapshot!.Value;

    private static WorkoutValues Workout(Guid workoutId, Guid exerciseId, decimal? kcal, string? method, string? algorithm) => new(
        workoutId, "Push", null, Started, Started.AddMinutes(58), "exercise", null, null,
        [
            new WorkoutExerciseValues(Guid.NewGuid(), exerciseId, "Bankdrücken", "strength", null, null,
            [
                new WorkoutSetValues(Guid.NewGuid(), "normal", 60m, 10, null, null),
            ]),
        ],
        EnergyKcal: kcal,
        EnergyMethod: method,
        EnergyAlgorithm: algorithm);

    private static CardioSessionValues Session(Guid id) => new(
        id, CardioActivityTypes.Running, Started, Started.AddMinutes(30), null, 5, [120, 125], [], null, null, null, null, null);

    private static Dictionary<string, object?> WorkoutPayload(Guid workoutId, Guid exerciseId, decimal kcal, string method, string algorithm) => new()
    {
        ["workoutId"] = workoutId,
        ["title"] = "Push",
        ["notes"] = null,
        ["startedAtUtc"] = Started,
        ["endedAtUtc"] = Started.AddMinutes(58),
        ["previousValueSource"] = "exercise",
        ["sourcePlanId"] = null,
        ["sourceWorkoutId"] = null,
        ["heartRate"] = null,
        ["energyKcal"] = kcal,
        ["energyMethod"] = method,
        ["energyAlgorithm"] = algorithm,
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
                    new { setId = Guid.NewGuid(), setType = "normal", weightKg = (decimal?)60, repetitions = (int?)10, rir = (decimal?)null, notes = (string?)null },
                },
            },
        },
    };

    private static MutationMetadata Metadata() => MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1);

    private static ProcessSyncMutationCommand Command(
        Guid clientId,
        long sequence,
        int protocol,
        string operation,
        string resourceType,
        Guid resourceId,
        long baseVersion,
        object payload) => new(
        Guid.NewGuid(),
        new CanonicalMutationContent(
            protocol,
            clientId,
            sequence,
            operation,
            [new CanonicalResourceVersion(resourceType, resourceId, baseVersion)],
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
