using System.Security.Cryptography;
using Gainer.Core.Access;
using Gainer.Core.Ai;
using Gainer.Core.BodyTracking;
using Gainer.Core.Integrations;
using Gainer.Core.Feedback;
using Gainer.Core.Memory;
using Gainer.Core.Nutrition;
using Gainer.Core.Profile;
using Gainer.Core.Sharing;
using Gainer.Core.Sync;
using Gainer.Core.Training;
using Gainer.Infrastructure.Integrations;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.DataProtection;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Logging.Abstractions;
using Microsoft.Extensions.Options;
using Npgsql;

namespace Gainer.IntegrationTests;

/// <summary>
/// Deletion of a deactivated account against Postgres: two accounts with rows in every account table, one deleted.
/// The tables come from the EF model (<see cref="AccountDeletionTables"/>), so a new table without seed data fails here.
/// </summary>
[TestClass]
public sealed class AccountDeletionTests
{
    private static readonly string[] MarkerColumns = ["Id", "AccountId", "RefreshTokenHash", "PreviousRefreshTokenHash", "DeletedAt"];
    private static readonly DateTimeOffset Start = new(2026, 11, 20, 9, 0, 0, TimeSpan.Zero);
    private readonly MutableTimeProvider time = new(Start);
    private readonly IDataProtectionProvider dataProtection = new EphemeralDataProtectionProvider();
    private readonly FakeStrava strava = new();
    private string connectionString = string.Empty;

    public TestContext TestContext { get; set; } = null!;

    [TestInitialize]
    public async Task CreateDatabaseAsync() =>
        connectionString = await PostgreSqlTestFixture.CreateMigratedDatabaseAsync();

    [TestMethod]
    public async Task DeletionRemovesEveryRowOfTheAccountKeepsOnlyAppSessionMarkersAndLeavesTheOtherAccountUnchanged()
    {
        IReadOnlyList<AccountTable> tables = AccountDeletionTables.All(AccountDeletionTables.Model());
        AccountTable[] dataTables = tables.Where(table => table.EntityType.ClrType != AccountDeletionTables.AllowedRemainder).ToArray();
        AccountTable markers = tables.Single(table => table.EntityType.ClrType == AccountDeletionTables.AllowedRemainder);
        Guid roleId = await AddRoleAsync();
        SeededAccount deleted = await SeedAccountAsync("a", roleId, athleteId: 4101);
        SeededAccount kept = await SeedAccountAsync("b", roleId, athleteId: 4102);

        IReadOnlyDictionary<string, long> before = await CountAsync(dataTables, deleted.Id);
        string[] empty = before.Where(item => item.Value == 0).Select(item => item.Key).ToArray();
        Assert.IsEmpty(empty, $"The seed misses account tables, so the test would not prove their deletion: {string.Join(", ", empty)}.");
        IReadOnlyDictionary<string, long> otherBefore = await CountAsync(tables, kept.Id);
        Assert.AreEqual(1, await CountDiscardedTokensAsync(deleted.AppSessionId));
        await DeactivateAsync(deleted.Id);

        AccountDeletionResult result = await DeleteAsync(deleted.Id);

        Assert.AreEqual(AccountDeletionResult.Deleted, result);
        IReadOnlyDictionary<string, long> after = await CountAsync(dataTables, deleted.Id);
        string[] left = after.Where(item => item.Value != 0).Select(item => $"{item.Key} ({item.Value})").ToArray();
        Assert.IsEmpty(left, $"Rows of the deleted account are left: {string.Join(", ", left)}.");
        // Discarded tokens reference the account only through their session; they go with it.
        Assert.AreEqual(0, await CountDiscardedTokensAsync(deleted.AppSessionId));
        await AssertMarkersAsync(deleted);
        Assert.AreEqual(1, (await CountAsync([markers], deleted.Id))[markers.Name]);
        Assert.AreSequenceEqual(
            otherBefore.ToArray(),
            (await CountAsync(tables, kept.Id)).ToArray(),
            SequenceOrder.InAnyOrder,
            "The other account's rows must stay unchanged.");
        Assert.AreEqual(1, await CountDiscardedTokensAsync(kept.AppSessionId));
        Assert.AreSequenceEqual(new[] { deleted.StravaAccessToken }, strava.Deauthorized.ToArray());
    }

    [TestMethod]
    public async Task StravaIsDisconnectedExactlyOnceBeforeTheDeletion()
    {
        Guid account = await AddUserAsync("strava-ok", isActive: false, emailConfirmed: true);
        string accessToken = await ConnectStravaAsync(account, athleteId: 4201);

        AccountDeletionResult result = await DeleteAsync(account);

        Assert.AreEqual(AccountDeletionResult.Deleted, result);
        Assert.AreSequenceEqual(new[] { accessToken }, strava.Deauthorized.ToArray());
        Assert.IsFalse(await UserExistsAsync(account));
        Assert.IsFalse(await StravaConnectedAsync(account));
    }

    [TestMethod]
    public async Task AFailedStravaDisconnectDoesNotStopTheDeletion()
    {
        Guid account = await AddUserAsync("strava-fails", isActive: false, emailConfirmed: true);
        await ConnectStravaAsync(account, athleteId: 4301);
        strava.DeauthorizeFailure = new StravaApiException(StravaFailure.Transient, "Strava is unavailable.");

        AccountDeletionResult result = await DeleteAsync(account);

        Assert.AreEqual(AccountDeletionResult.Deleted, result);
        Assert.HasCount(1, strava.Deauthorized);
        Assert.IsFalse(await UserExistsAsync(account));
        Assert.IsFalse(await StravaConnectedAsync(account));
    }

    [TestMethod]
    public async Task UnknownAccountIsNotFound()
    {
        Assert.AreEqual(AccountDeletionResult.NotFound, await DeleteAsync(Guid.NewGuid()));
        Assert.IsEmpty(strava.Deauthorized);
    }

    [TestMethod]
    [DataRow(true, true, DisplayName = "active")]
    [DataRow(false, false, DisplayName = "pending")]
    [DataRow(true, false, DisplayName = "pending and active")]
    public async Task OnlyADeactivatedAccountIsDeleted(bool isActive, bool emailConfirmed)
    {
        IReadOnlyList<AccountTable> tables = AccountDeletionTables.All(AccountDeletionTables.Model());
        Guid account = await AddUserAsync("refused", isActive, emailConfirmed);
        await ConnectStravaAsync(account, athleteId: 4401);
        await AddMemoryAsync(account);
        IReadOnlyDictionary<string, long> before = await CountAsync(tables, account);

        AccountDeletionResult result = await DeleteAsync(account);

        Assert.AreEqual(AccountDeletionResult.NotDeactivated, result);
        Assert.IsEmpty(strava.Deauthorized, "A refused deletion must not disconnect Strava.");
        Assert.AreSequenceEqual(before.ToArray(), (await CountAsync(tables, account)).ToArray(), SequenceOrder.InAnyOrder);
        Assert.IsTrue(await UserExistsAsync(account));
    }

    [TestMethod]
    public async Task DevicesOfADeletedAccountLearnAboutTheDeletionFor90Days()
    {
        Guid account = await AddUserAsync("deleted-signal", isActive: true, emailConfirmed: true);
        string previous = await SignInAsync(account);
        string current = await RefreshedAsync(previous);
        await DeactivateAsync(account);
        Assert.AreEqual(AccountDeletionResult.Deleted, await DeleteAsync(account));

        time.Advance(TimeSpan.FromDays(89));
        Assert.AreEqual(DeviceSessionRefreshStatus.AccountDeleted, (await RefreshAsync(current)).Status);
        Assert.AreEqual(DeviceSessionRefreshStatus.AccountDeleted, (await RefreshAsync(previous)).Status);

        time.Advance(TimeSpan.FromDays(1) + TimeSpan.FromSeconds(1));
        Assert.AreEqual(DeviceSessionRefreshStatus.Invalid, (await RefreshAsync(current)).Status);
        Assert.AreEqual(DeviceSessionRefreshStatus.Invalid, (await RefreshAsync(previous)).Status);
    }

    [TestMethod]
    public async Task DevicesOfADeactivatedAccountLearnAboutTheLockFor90Days()
    {
        Guid account = await AddUserAsync("deactivated-signal", isActive: true, emailConfirmed: true);
        string token = await SignInAsync(account);
        await DeactivateAsync(account);

        time.Advance(TimeSpan.FromDays(89));
        Assert.AreEqual(DeviceSessionRefreshStatus.AccountDeactivated, (await RefreshAsync(token)).Status);

        time.Advance(TimeSpan.FromDays(1) + TimeSpan.FromSeconds(1));
        Assert.AreEqual(DeviceSessionRefreshStatus.Invalid, (await RefreshAsync(token)).Status);
    }

    [TestMethod]
    public async Task ExpiredSignalsAreRemovedAndYoungerOnesKept()
    {
        Guid account = await AddUserAsync("signals", isActive: false, emailConfirmed: true);
        DateTimeOffset now = time.GetUtcNow();
        Guid oldMarker = Guid.NewGuid();
        Guid youngMarker = Guid.NewGuid();
        Guid oldRevoked = Guid.NewGuid();
        Guid youngRevoked = Guid.NewGuid();
        Guid oldActive = Guid.NewGuid();
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString))
        {
            context.DeletedAccountSessions.AddRange(
                Marker(oldMarker, now - TimeSpan.FromDays(90) - TimeSpan.FromSeconds(1)),
                Marker(youngMarker, now - TimeSpan.FromDays(89)));
            context.DeviceSessions.AddRange(
                Session(oldRevoked, account, now - TimeSpan.FromDays(120), revokedAt: now - TimeSpan.FromDays(91)),
                Session(youngRevoked, account, now - TimeSpan.FromDays(120), revokedAt: now - TimeSpan.FromDays(89)),
                Session(oldActive, account, now - TimeSpan.FromDays(120), revokedAt: null));
            await context.SaveChangesAsync(TestContext.CancellationToken);
        }

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString))
        {
            await CreateSessions(context).RemoveExpiredSignalsAsync(TestContext.CancellationToken);
        }

        await using AppDbContext check = PostgreSqlTestFixture.CreateContext(connectionString);
        Assert.AreSequenceEqual(
            new[] { youngMarker },
            await check.DeletedAccountSessions.Select(item => item.Id).ToArrayAsync(TestContext.CancellationToken));
        Assert.AreSequenceEqual(
            new[] { youngRevoked, oldActive },
            await check.DeviceSessions.Select(item => item.Id).ToArrayAsync(TestContext.CancellationToken),
            SequenceOrder.InAnyOrder);
    }

    [TestMethod]
    public async Task AReactivationBeforeTheLockStopsTheDeletion()
    {
        IReadOnlyList<AccountTable> tables = AccountDeletionTables.All(AccountDeletionTables.Model());
        Guid account = await AddUserAsync("reactivated", isActive: true, emailConfirmed: true);
        await SignInAsync(account);
        await ConnectStravaAsync(account, athleteId: 4402);
        await AddMemoryAsync(account);
        await DeactivateAsync(account);
        IReadOnlyDictionary<string, long> before = await CountAsync(tables, account);
        // Another admin reactivates the account while this deletion talks to Strava, before it takes the lock.
        strava.DuringDeauthorize = async () =>
        {
            await using AppDbContext other = PostgreSqlTestFixture.CreateContext(connectionString);
            await other.Users.Where(item => item.Id == account)
                .ExecuteUpdateAsync(update => update.SetProperty(item => item.IsActive, true), TestContext.CancellationToken);
        };

        AccountDeletionResult result = await DeleteAsync(account);

        Assert.AreEqual(AccountDeletionResult.NotDeactivated, result);
        Assert.AreSequenceEqual(before.ToArray(), (await CountAsync(tables, account)).ToArray(), SequenceOrder.InAnyOrder);
        await using AppDbContext check = PostgreSqlTestFixture.CreateContext(connectionString);
        Assert.IsFalse(await check.DeletedAccountSessions.AnyAsync(item => item.AccountId == account, TestContext.CancellationToken));
    }

    [TestMethod]
    public async Task ConnectorTokensNeverCarryAnAccountSignal()
    {
        const string client = "assistant-client";
        Guid account = await AddUserAsync("connector-signal", isActive: true, emailConfirmed: true);
        string connectorToken;
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, account))
        {
            connectorToken = (await CreateSessions(context)
                .CreateConnectorAsync(account, "Assistant", client, cancellationToken: TestContext.CancellationToken)).RefreshToken;
        }

        await DeactivateAsync(account);
        Assert.AreEqual(DeviceSessionRefreshStatus.Invalid, (await RefreshConnectorAsync(connectorToken, client)).Status);
        // An app refresh with the connector token is rejected before the account's state is read.
        Assert.AreEqual(DeviceSessionRefreshStatus.Invalid, (await RefreshAsync(connectorToken)).Status);

        Assert.AreEqual(AccountDeletionResult.Deleted, await DeleteAsync(account));
        Assert.AreEqual(DeviceSessionRefreshStatus.Invalid, (await RefreshConnectorAsync(connectorToken, client)).Status);
        await using AppDbContext check = PostgreSqlTestFixture.CreateContext(connectionString);
        Assert.IsFalse(await check.DeletedAccountSessions.AnyAsync(item => item.AccountId == account, TestContext.CancellationToken));
    }

    [TestMethod]
    public async Task TheDailyCleanupRemovesExpiredSignalsAndSurvivesFailures()
    {
        DateTimeOffset now = time.GetUtcNow();
        Guid oldMarker = Guid.NewGuid();
        Guid youngMarker = Guid.NewGuid();
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString))
        {
            context.DeletedAccountSessions.AddRange(
                Marker(oldMarker, now - TimeSpan.FromDays(91)),
                Marker(youngMarker, now - TimeSpan.FromDays(1)));
            await context.SaveChangesAsync(TestContext.CancellationToken);
        }

        var services = new ServiceCollection();
        services.AddScoped(_ => PostgreSqlTestFixture.CreateContext(connectionString));
        services.AddScoped<IDeviceSessionService>(provider => CreateSessions(provider.GetRequiredService<AppDbContext>()));
        await using (ServiceProvider provider = services.BuildServiceProvider())
        {
            await new AccountSignalCleanupWorker(
                    provider.GetRequiredService<IServiceScopeFactory>(),
                    time,
                    NullLogger<AccountSignalCleanupWorker>.Instance)
                .RunOnceAsync(TestContext.CancellationToken);
        }

        await using (AppDbContext check = PostgreSqlTestFixture.CreateContext(connectionString))
        {
            Assert.AreSequenceEqual(
                new[] { youngMarker },
                await check.DeletedAccountSessions.Select(item => item.Id).ToArrayAsync(TestContext.CancellationToken));
        }

        // A failing pass is logged and the worker keeps running.
        await using ServiceProvider broken = new ServiceCollection().BuildServiceProvider();
        var log = new RecordingLogger<AccountSignalCleanupWorker>();
        await new AccountSignalCleanupWorker(broken.GetRequiredService<IServiceScopeFactory>(), time, log)
            .RunOnceAsync(TestContext.CancellationToken);
        Assert.AreSequenceEqual(new[] { LogLevel.Warning }, log.Levels);
    }

    private async Task AssertMarkersAsync(SeededAccount deleted)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString);
        DeletedAccountSession marker = await context.DeletedAccountSessions.SingleAsync(TestContext.CancellationToken);
        Assert.AreEqual(deleted.AppSessionId, marker.Id, "Only the app session leaves a marker, not the connector session.");
        Assert.AreNotEqual(deleted.ConnectorSessionId, marker.Id);
        Assert.AreEqual(deleted.Id, marker.AccountId);
        Assert.AreSequenceEqual(Hash(deleted.AppRefreshToken), marker.RefreshTokenHash);
        Assert.AreEqual(Start, marker.DeletedAt);

        // A marker holds hashes, the account GUID and the time only: no device name or other session detail.
        await using var connection = new NpgsqlConnection(connectionString);
        await connection.OpenAsync(TestContext.CancellationToken);
        await using var command = new NpgsqlCommand(
            "SELECT column_name FROM information_schema.columns WHERE table_schema = 'identity' AND table_name = 'deleted_account_sessions'",
            connection);
        var columns = new List<string>();
        await using (NpgsqlDataReader reader = await command.ExecuteReaderAsync(TestContext.CancellationToken))
        {
            while (await reader.ReadAsync(TestContext.CancellationToken)) columns.Add(reader.GetString(0));
        }

        Assert.AreSequenceEqual(MarkerColumns, columns.ToArray(), SequenceOrder.InAnyOrder);
    }

    private async Task<SeededAccount> SeedAccountAsync(string label, Guid roleId, long athleteId)
    {
        Guid id = await AddUserAsync($"deletion-{label}", isActive: true, emailConfirmed: true);
        DateTime now = Start.UtcDateTime;
        var today = DateOnly.FromDateTime(now);
        await AddMemoryAsync(id);
        await AddFeedbackAsync(id);
        await AddShareLinkAsync(id);

        // Sync: two clients, a handover between them, a processed mutation with its change batch and item.
        Guid sourceClient = Guid.NewGuid();
        Guid targetClient = Guid.NewGuid();
        Guid mutation = Guid.NewGuid();
        Guid batch = Guid.NewGuid();
        await SaveAsync(id, context => context.SyncClients.AddRange(
            new SyncClient { Id = sourceClient, DisplayName = $"{label} phone", ProtocolVersion = 8, RegisteredAtUtc = now, LastSeenAtUtc = now },
            new SyncClient { Id = targetClient, DisplayName = $"{label} tablet", ProtocolVersion = 8, RegisteredAtUtc = now, LastSeenAtUtc = now }));
        await SaveAsync(id, context =>
        {
            context.UserSyncStates.Add(new UserSyncState { CurrentRevision = 1, ActiveClientId = sourceClient, UpdatedAtUtc = now, Version = 1 });
            context.SyncHandovers.Add(new SyncHandover
            {
                Id = Guid.NewGuid(),
                RequestId = Guid.NewGuid(),
                SourceClientId = sourceClient,
                TargetClientId = targetClient,
                FrozenRevision = 1,
                CodeHash = RandomNumberGenerator.GetBytes(32),
                ExpiresAtUtc = now.AddMinutes(10),
                CreatedAtUtc = now,
            });
            context.ProcessedMutations.Add(new ProcessedMutation
            {
                MutationId = mutation,
                ClientId = sourceClient,
                ClientSequence = 1,
                ContentHash = RandomNumberGenerator.GetBytes(32),
                ResultJson = "{}",
                Revision = 1,
                AppliedAtUtc = now,
            });
        });
        await SaveAsync(id, context =>
        {
            context.ChangeBatches.Add(new ChangeBatch { Id = batch, Revision = 1, MutationId = mutation, CreatedAtUtc = now });
            context.ChangeItems.Add(new ChangeItem
            {
                Id = Guid.NewGuid(),
                BatchId = batch,
                ResourceType = "Workout",
                ResourceId = Guid.NewGuid(),
                ResourceVersion = 1,
                SnapshotJson = "{}",
            });
        });

        // Training: a custom exercise used by a plan and a workout, a rhythm on the plan, and a workout repeated from
        // another workout of the same account.
        Guid exercise = Guid.NewGuid();
        Guid plan = Guid.NewGuid();
        Guid schedule = Guid.NewGuid();
        Guid firstWorkout = Guid.NewGuid();
        Guid repeatedWorkout = Guid.NewGuid();
        Guid workoutExercise = Guid.NewGuid();
        Guid mobility = await FirstMobilityExerciseAsync();
        await SaveAsync(id, context =>
        {
            context.Exercises.Add(new Exercise
            {
                Id = exercise,
                OwnerUserId = id,
                Name = $"Deletion Movement {label}",
                PrimaryMuscles = ["chest"],
                SecondaryMuscles = [],
                CreatedAtUtc = now,
                UpdatedAtUtc = now,
                Version = 1,
            });
            context.TrainingPlans.Add(new TrainingPlan
            {
                Id = plan,
                Name = $"Plan {label}",
                PreviousValueSource = PreviousValueSource.Plan,
                CreatedAtUtc = now,
                UpdatedAtUtc = now,
                Version = 1,
            });
            context.TrainingRestSettings.Add(new TrainingRestSettings
            {
                Id = TrainingRestSettingsIdentity.For(id),
                WarmupRestSeconds = 60,
                NormalRestSeconds = 120,
                CreatedAtUtc = now,
                UpdatedAtUtc = now,
                Version = 1,
            });
            context.TrainingSchedules.Add(new TrainingSchedule
            {
                Id = schedule,
                Mode = TrainingScheduleMode.Weekly,
                ValidFrom = today,
                CreatedAtUtc = now,
                UpdatedAtUtc = now,
                Version = 1,
            });
            Guid outdoorRun = Guid.NewGuid();
            context.CardioSessions.Add(new CardioSession
            {
                Id = outdoorRun,
                StartedAtUtc = now.AddHours(-2),
                EndedAtUtc = now.AddHours(-1),
                SampleIntervalSeconds = 5,
                HeartRateBpm = [120, 130],
                ActivityType = CardioActivityTypes.Running,
                DistanceKm = 0.1m,
                TrackRecorded = true,
                CreatedAtUtc = now,
                UpdatedAtUtc = now,
                Version = 1,
            });
            context.CardioTemplates.Add(new CardioTemplate
            {
                Id = Guid.NewGuid(),
                Name = $"Template {label}",
                Phases = [new CardioTemplatePhase("Belastung", 240, CardioTemplateTarget.ForZone(4))],
                CreatedAtUtc = now,
                UpdatedAtUtc = now,
                Version = 1,
            });
            context.CardioTracks.Add(new CardioTrack
            {
                SessionId = outdoorRun,
                OffsetsMs = [0, 30_000],
                LatitudesE6 = [52_520_000, 52_520_900],
                LongitudesE6 = [13_405_000, 13_405_000],
                AltitudesDm = [341, 342],
                CreatedAtUtc = now,
            });
        });
        await SaveAsync(id, context =>
        {
            context.TrainingPlanEntries.Add(new TrainingPlanEntry
            {
                Id = Guid.NewGuid(),
                PlanId = plan,
                Position = 0,
                ExerciseId = exercise,
                WarmupSets = 1,
                WorkingSets = 3,
            });
            context.TrainingPlanCardioBlocks.Add(new TrainingPlanCardioBlock
            {
                Id = Guid.NewGuid(),
                PlanId = plan,
                Position = 0,
                Placement = CardioBlockPlacements.Before,
                Kind = CardioBlockKinds.Warmup,
                ActivityType = CardioActivityTypes.Elliptical,
                TargetMinutes = 5,
            });
            context.TrainingScheduleSlots.Add(new TrainingScheduleSlot { Id = Guid.NewGuid(), ScheduleId = schedule, Position = 0, PlanId = plan });
            context.TrainingScheduleShifts.Add(new TrainingScheduleShift
            {
                Id = Guid.NewGuid(),
                ScheduleId = schedule,
                Position = 0,
                FromDate = today,
                Days = 1,
            });
            context.TrainingScheduleExceptions.Add(new TrainingScheduleDeviation
            {
                Id = Guid.NewGuid(),
                ScheduleId = schedule,
                Position = 0,
                Date = today,
                PlanId = plan,
            });
            context.TrainingScheduleBreaks.Add(new TrainingScheduleBreak
            {
                Id = Guid.NewGuid(),
                ScheduleId = schedule,
                FromDate = today,
                ThroughDate = today,
            });
            context.TrainingScheduleGoalPeriods.Add(new TrainingScheduleGoalPeriod
            {
                Id = Guid.NewGuid(),
                ScheduleId = schedule,
                ThroughWeek = today,
                Goal = 3,
            });
            context.Workouts.Add(Workout(firstWorkout, $"First {label}", now.AddDays(-7), plan, sourceWorkout: null));
        });
        await SaveAsync(id, context =>
        {
            context.Workouts.Add(Workout(repeatedWorkout, $"Repeated {label}", now.AddDays(-1), plan, firstWorkout));
            context.WorkoutExercises.Add(new WorkoutExercise
            {
                Id = workoutExercise,
                WorkoutId = repeatedWorkout,
                SourceExerciseId = exercise,
                ExerciseNameSnapshot = $"Deletion Movement {label}",
                ExerciseTypeSnapshot = ExerciseType.Strength,
                Position = 0,
            });
            context.WorkoutMobilityEntries.Add(new WorkoutMobilityEntry
            {
                Id = Guid.NewGuid(),
                WorkoutId = repeatedWorkout,
                MobilityExerciseId = mobility,
                Position = 1,
                DurationSeconds = 60,
            });
            context.WorkoutCardioBlocks.Add(new WorkoutCardioBlock
            {
                Id = Guid.NewGuid(),
                WorkoutId = repeatedWorkout,
                Position = 0,
                Placement = CardioBlockPlacements.After,
                Kind = CardioBlockKinds.Cooldown,
                ActivityType = CardioActivityTypes.IndoorCycling,
                TargetMinutes = 10,
                Completed = true,
            });
        });
        await SaveAsync(id, context => context.WorkoutSets.Add(new WorkoutSet
        {
            Id = Guid.NewGuid(),
            WorkoutId = repeatedWorkout,
            WorkoutExerciseId = workoutExercise,
            Position = 0,
            SetType = WorkoutSetType.Normal,
            WeightKg = 60,
            Repetitions = 8,
        }));

        // Nutrition: a day with an entry, a day template, a saved meal and a target schedule with one version.
        Guid nutritionDay = Guid.NewGuid();
        Guid dayTemplate = Guid.NewGuid();
        Guid meal = Guid.NewGuid();
        Guid targetSchedule = Guid.NewGuid();
        Guid savedFood = Guid.NewGuid();
        await SaveAsync(id, context =>
        {
            context.NutritionDays.Add(new NutritionDay { Id = nutritionDay, LocalDate = today, CreatedAtUtc = now, UpdatedAtUtc = now, Version = 1 });
            context.NutritionDayTemplates.Add(new NutritionDayTemplate
            {
                Id = dayTemplate,
                Name = $"Template {label}",
                CreatedAtUtc = now,
                UpdatedAtUtc = now,
                Version = 1,
            });
            context.ReusableMeals.Add(new ReusableMeal
            {
                Id = meal,
                Name = $"Meal {label}",
                StandardPortion = 1,
                Status = ReusableMealStatus.Active,
                CreatedAtUtc = now,
                UpdatedAtUtc = now,
                Version = 1,
            });
            context.SavedFoods.Add(new SavedFood
            {
                Id = savedFood,
                Origin = SavedFoodOrigin.Own,
                Name = $"Food {label}",
                Category = SavedFoodCategory.Other,
                KilocaloriesPer100Grams = 100,
                Status = SavedFoodStatus.Active,
                CreatedAtUtc = now,
                UpdatedAtUtc = now,
                Version = 1,
            });
            context.NutritionTargetSchedules.Add(new NutritionTargetSchedule
            {
                Id = targetSchedule,
                CreatedAtUtc = now,
                UpdatedAtUtc = now,
                Version = 1,
            });
            context.WaterIntakeDays.Add(new WaterIntakeDay { Id = Guid.NewGuid(), LocalDate = today, AmountMl = 500, CreatedAtUtc = now, UpdatedAtUtc = now, Version = 1 });
        });
        await SaveAsync(id, context =>
        {
            context.NutritionEntries.Add(new NutritionEntry
            {
                Id = Guid.NewGuid(),
                NutritionDayId = nutritionDay,
                Meal = MealType.Lunch,
                ProductName = "Oats",
                AmountGrams = 80,
                Kilocalories = 300,
                BasisGrams = 100,
                KilocaloriesPerBasis = 375,
            });
            context.NutritionDayTemplateEntries.Add(new NutritionDayTemplateEntry
            {
                Id = Guid.NewGuid(),
                NutritionDayTemplateId = dayTemplate,
                Meal = MealType.Breakfast,
                ProductName = "Oats",
                AmountGrams = 80,
                Kilocalories = 300,
                BasisGrams = 100,
                KilocaloriesPerBasis = 375,
            });
            context.ReusableMealComponents.Add(new ReusableMealComponent
            {
                Id = Guid.NewGuid(),
                ReusableMealId = meal,
                Name = "Rice",
                AmountGrams = 100,
                Kilocalories = 130,
                KilocaloriesPer100Grams = 130,
            });
            context.SavedFoodPortions.Add(new SavedFoodPortion { SavedFoodId = savedFood, Position = 0, Label = "Becher", Grams = 150 });
            context.SavedFoodBarcodes.Add(new SavedFoodBarcode { SavedFoodId = savedFood, Position = 0, Barcode = "4006040000001" });
            context.NutritionTargetVersions.Add(new NutritionTargetVersion
            {
                Id = Guid.NewGuid(),
                NutritionTargetScheduleId = targetSchedule,
                EffectiveFrom = today,
                Name = "Target",
                Category = NutritionGoalCategory.Custom,
                InputMode = NutritionTargetInputMode.Grams,
                Kilocalories = 2500,
                ProteinGrams = 180,
                CarbohydrateGrams = 250,
                FatGrams = 80,
                Origin = NutritionTargetOrigin.Manual,
            });
        });

        // Body, profile, consent.
        await SaveAsync(id, context =>
        {
            context.DailyActivityDays.Add(new DailyActivityDay { Id = Guid.NewGuid(), LocalDate = today, Steps = 8000, CreatedAtUtc = now, UpdatedAtUtc = now, Version = 1 });
            context.DailyRecoveryDays.Add(new DailyRecoveryDay { Id = Guid.NewGuid(), LocalDate = today, SleepMinutes = 440, CreatedAtUtc = now, UpdatedAtUtc = now, Version = 1 });
            var measurements = new BodyMeasurementDay { Id = Guid.NewGuid(), LocalDate = today, CreatedAtUtc = now, UpdatedAtUtc = now, Version = 1 };
            measurements.Set(new BodyMeasurementValues(WaistCm: 82.5m));
            context.BodyMeasurementDays.Add(measurements);
            context.DailyCheckIns.Add(new DailyCheckIn { Id = Guid.NewGuid(), LocalDate = today, WeightKg = 80, CreatedAtUtc = now, UpdatedAtUtc = now, Version = 1 });
            context.BodyGoals.Add(new BodyGoal
            {
                Id = Guid.NewGuid(),
                Kind = BodyGoalKind.Bulk,
                StartWeightKg = 80,
                TargetWeightKg = 84,
                StartDate = today,
                CreatedAtUtc = now,
                Version = 1,
            });
            context.UserProfiles.Add(new UserProfile
            {
                Id = Guid.NewGuid(),
                HeightCm = 180,
                InitializedFields = UserProfileFields.HeightCm,
                CreatedAtUtc = now,
                UpdatedAtUtc = now,
                Version = 1,
            });
            context.AiConsents.Add(new AiConsent { Version = AiConsentPolicy.CurrentVersion, GrantedAtUtc = now });
            // health_consents: the template trigger already gave the account its consent row.
            context.AccountDeletionRequests.Add(new AccountDeletionRequest
            {
                Reason = AccountDeletionRequestReason.DeletionRequested,
                RequestedAtUtc = now,
            });
        });

        // Strava: a connection with an export.
        string stravaAccessToken = await ConnectStravaAsync(id, athleteId);
        await SaveAsync(id, context => context.StravaExports.Add(new StravaExport
        {
            Id = Guid.NewGuid(),
            Kind = StravaExportKind.Strength,
            ResourceId = repeatedWorkout,
            AthleteId = athleteId,
            Status = StravaExportStatus.Pending,
            NextAttemptAtUtc = now,
            CreatedAtUtc = now,
            UpdatedAtUtc = now,
        }));

        // Access: an app session with a discarded token, a connector session, an invitation and Identity rows.
        IssuedDeviceSession app;
        IssuedDeviceSession connector;
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, id))
        {
            DeviceSessionService sessions = CreateSessions(context);
            app = await sessions.CreateAsync(id, $"iPhone {label}", TestContext.CancellationToken);
            connector = await sessions.CreateConnectorAsync(id, "Claude", "https://claude.example.test/callback", canWrite: true, TestContext.CancellationToken);
        }

        await SaveAsync(id, context =>
        {
            context.DeviceSessionDiscardedTokens.Add(new DeviceSessionDiscardedToken
            {
                SessionId = app.SessionId,
                TokenHash = RandomNumberGenerator.GetBytes(32),
                DiscardedAt = Start,
            });
            context.Set<AccountInvitation>().Add(new AccountInvitation
            {
                Id = Guid.NewGuid(),
                UserId = id,
                TokenHash = RandomNumberGenerator.GetBytes(32),
                CreatedAt = Start.AddDays(-10),
                ExpiresAt = Start.AddDays(-3),
                UsedAt = Start.AddDays(-9),
                Version = 1,
            });
            context.Set<IdentityUserClaim<Guid>>().Add(new IdentityUserClaim<Guid> { UserId = id, ClaimType = "deletion-test", ClaimValue = label });
            context.Set<IdentityUserLogin<Guid>>().Add(new IdentityUserLogin<Guid>
            {
                UserId = id,
                LoginProvider = "deletion-test",
                ProviderKey = $"key-{label}",
                ProviderDisplayName = "Test",
            });
            context.Set<IdentityUserPasskey<Guid>>().Add(new IdentityUserPasskey<Guid>
            {
                UserId = id,
                CredentialId = RandomNumberGenerator.GetBytes(16),
                Data = new IdentityPasskeyData
                {
                    PublicKey = RandomNumberGenerator.GetBytes(32),
                    Name = $"Passkey {label}",
                    CreatedAt = Start,
                    SignCount = 1,
                    AttestationObject = RandomNumberGenerator.GetBytes(8),
                    ClientDataJson = RandomNumberGenerator.GetBytes(8),
                },
            });
            context.Set<IdentityUserRole<Guid>>().Add(new IdentityUserRole<Guid> { UserId = id, RoleId = roleId });
            context.Set<IdentityUserToken<Guid>>().Add(new IdentityUserToken<Guid>
            {
                UserId = id,
                LoginProvider = "deletion-test",
                Name = "AuthenticatorKey",
                Value = label,
            });
        });

        return new SeededAccount(id, app.SessionId, app.RefreshToken, connector.SessionId, stravaAccessToken);
    }

    private static Workout Workout(Guid id, string title, DateTime startedAtUtc, Guid plan, Guid? sourceWorkout) => new()
    {
        Id = id,
        Title = title,
        StartedAtUtc = startedAtUtc,
        EndedAtUtc = startedAtUtc.AddHours(1),
        PreviousValueSource = PreviousValueSource.Workout,
        SourcePlanId = plan,
        SourceWorkoutId = sourceWorkout,
        CreatedAtUtc = startedAtUtc,
        UpdatedAtUtc = startedAtUtc,
        Version = 1,
    };

    private static DeletedAccountSession Marker(Guid id, DateTimeOffset deletedAt) => new()
    {
        Id = id,
        AccountId = Guid.NewGuid(),
        RefreshTokenHash = RandomNumberGenerator.GetBytes(32),
        DeletedAt = deletedAt,
    };

    private static DeviceSession Session(Guid id, Guid account, DateTimeOffset createdAt, DateTimeOffset? revokedAt) => new()
    {
        Id = id,
        UserId = account,
        DeviceName = "Old phone",
        Kind = DeviceSessionKind.App,
        RefreshTokenHash = RandomNumberGenerator.GetBytes(32),
        CreatedAt = createdAt,
        LastUsedAt = createdAt,
        ExpiresAt = createdAt.AddDays(365),
        RevokedAt = revokedAt,
        Version = 1,
    };

    private async Task<Guid> AddRoleAsync()
    {
        Guid id = Guid.NewGuid();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString);
        context.Roles.Add(new IdentityRole<Guid> { Id = id, Name = "DeletionTestRole", NormalizedName = "DELETIONTESTROLE" });
        await context.SaveChangesAsync(TestContext.CancellationToken);
        return id;
    }

    private async Task<Guid> AddUserAsync(string label, bool isActive, bool emailConfirmed)
    {
        Guid id = Guid.NewGuid();
        string email = $"{label}@example.test";
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString);
        context.Users.Add(new AppUser
        {
            Id = id,
            UserName = email,
            NormalizedUserName = email.ToUpperInvariant(),
            Email = email,
            NormalizedEmail = email.ToUpperInvariant(),
            EmailConfirmed = emailConfirmed,
            IsActive = isActive,
            SecurityStamp = Guid.NewGuid().ToString("N"),
            ConcurrencyStamp = Guid.NewGuid().ToString("N"),
        });
        await context.SaveChangesAsync(TestContext.CancellationToken);
        return id;
    }

    private Task AddMemoryAsync(Guid account) => SaveAsync(account, context => context.UserMemoryEntries.Add(new UserMemoryEntry
    {
        Id = Guid.NewGuid(),
        Category = UserMemoryCategory.Equipment,
        Text = "Kurzhanteln bis 24 kg",
        CreatedAtUtc = Start.UtcDateTime,
        UpdatedAtUtc = Start.UtcDateTime,
        Version = 1,
    }));

    private Task AddShareLinkAsync(Guid account) => SaveAsync(account, context => context.ShareLinks.Add(new ShareLink
    {
        Id = Guid.NewGuid(),
        TokenHash = ShareLinkRules.HashToken(ShareLinkRules.NewToken()),
        Kind = ShareLinkKind.Day,
        LocalDate = new DateOnly(2026, 10, 1),
        Title = "Tag",
        Snapshot = "{}",
        CreatedAtUtc = Start.UtcDateTime,
        ExpiresAtUtc = Start.UtcDateTime.AddDays(7),
    }));

    private Task AddFeedbackAsync(Guid account) => SaveAsync(account, context => context.FeedbackEntries.Add(new FeedbackEntry
    {
        Id = Guid.NewGuid(),
        Category = FeedbackCategory.Bug,
        Text = "Absturz beim Speichern",
        Source = FeedbackSource.App,
        Status = FeedbackStatus.New,
        CreatedAtUtc = Start.UtcDateTime,
        StatusChangedAtUtc = Start.UtcDateTime,
    }));

    private async Task<string> ConnectStravaAsync(Guid account, long athleteId)
    {
        string accessToken = $"access-{athleteId}";
        DateTime now = Start.UtcDateTime;
        var connection = new StravaConnection
        {
            AthleteId = athleteId,
            AthleteName = "Test",
            Scope = "read,activity:write",
            ConnectedAtUtc = now,
            UpdatedAtUtc = now,
        };
        CreateVault().Store(connection, new StravaTokens(accessToken, $"refresh-{athleteId}", now.AddDays(30), athleteId, null));
        await SaveAsync(account, context => context.StravaConnections.Add(connection));
        return accessToken;
    }

    private async Task SaveAsync(Guid account, Action<AppDbContext> add)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, account);
        add(context);
        await context.SaveChangesAsync(TestContext.CancellationToken);
    }

    private async Task<Guid> FirstMobilityExerciseAsync()
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString);
        return await context.Set<MobilityExercise>().OrderBy(item => item.Id).Select(item => item.Id).FirstAsync(TestContext.CancellationToken);
    }

    /// <summary>What a deactivation does to the account: locked, its sessions revoked (see AccountStatusService).</summary>
    private async Task DeactivateAsync(Guid account)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString);
        await context.Users.Where(item => item.Id == account)
            .ExecuteUpdateAsync(update => update.SetProperty(item => item.IsActive, false), TestContext.CancellationToken);
        await CreateSessions(context).RevokeAllAsync(account, TestContext.CancellationToken);
    }

    private async Task<AccountDeletionResult> DeleteAsync(Guid account)
    {
        // The deletion runs in the admin's request, so the context belongs to another account.
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, Guid.NewGuid());
        var service = new AccountDeletionService(
            context,
            strava,
            CreateVault(),
            CreateSessions(context),
            time,
            NullLogger<AccountDeletionService>.Instance);
        return await service.DeleteAsync(account, TestContext.CancellationToken);
    }

    private async Task<string> SignInAsync(Guid account)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, account);
        return (await CreateSessions(context).CreateAsync(account, "Test-iPhone", TestContext.CancellationToken)).RefreshToken;
    }

    private async Task<string> RefreshedAsync(string refreshToken)
    {
        DeviceSessionRefreshResult result = await RefreshAsync(refreshToken);
        Assert.AreEqual(DeviceSessionRefreshStatus.Refreshed, result.Status);
        return result.Session!.RefreshToken;
    }

    private async Task<DeviceSessionRefreshResult> RefreshConnectorAsync(string refreshToken, string client)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString);
        return await CreateSessions(context).RefreshConnectorAsync(refreshToken, client, TestContext.CancellationToken);
    }

    private async Task<DeviceSessionRefreshResult> RefreshAsync(string refreshToken)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString);
        return await CreateSessions(context).RefreshAsync(refreshToken, TestContext.CancellationToken);
    }

    private DeviceSessionService CreateSessions(AppDbContext context) =>
        new(context, Options.Create(new DeviceSessionOptions()), time);

    private StravaTokenVault CreateVault() => new(dataProtection, strava, time);

    private Task<IReadOnlyDictionary<string, long>> CountAsync(IEnumerable<AccountTable> tables, Guid account) =>
        AccountDeletionTables.CountRowsAsync(connectionString, tables, account, TestContext.CancellationToken);

    private async Task<int> CountDiscardedTokensAsync(Guid session)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString);
        return await context.DeviceSessionDiscardedTokens.CountAsync(item => item.SessionId == session, TestContext.CancellationToken);
    }

    private async Task<bool> UserExistsAsync(Guid account)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString);
        return await context.Users.AnyAsync(item => item.Id == account, TestContext.CancellationToken);
    }

    private async Task<bool> StravaConnectedAsync(Guid account)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString);
        return await context.StravaConnections.IgnoreQueryFilters().AnyAsync(item => item.UserId == account, TestContext.CancellationToken);
    }

    private static byte[] Hash(string token) => SHA256.HashData(System.Text.Encoding.UTF8.GetBytes(token));

    private sealed record SeededAccount(
        Guid Id,
        Guid AppSessionId,
        string AppRefreshToken,
        Guid ConnectorSessionId,
        string StravaAccessToken);

    private sealed class RecordingLogger<T> : ILogger<T>
    {
        public List<LogLevel> Levels { get; } = [];

        public IDisposable? BeginScope<TState>(TState state)
            where TState : notnull => null;

        public bool IsEnabled(LogLevel logLevel) => true;

        public void Log<TState>(
            LogLevel logLevel,
            EventId eventId,
            TState state,
            Exception? exception,
            Func<TState, Exception?, string> formatter) => Levels.Add(logLevel);
    }

    private sealed class MutableTimeProvider(DateTimeOffset utcNow) : TimeProvider
    {
        private DateTimeOffset currentUtc = utcNow;

        public override DateTimeOffset GetUtcNow() => currentUtc;

        public void Advance(TimeSpan duration) => currentUtc += duration;
    }

    private sealed class FakeStrava : IStravaApiClient
    {
        public List<string> Deauthorized { get; } = [];

        public StravaApiException? DeauthorizeFailure { get; set; }

        /// <summary>Runs during the deauthorization, before the deletion takes its lock.</summary>
        public Func<Task>? DuringDeauthorize { get; set; }

        public async Task DeauthorizeAsync(string accessToken, CancellationToken cancellationToken = default)
        {
            Deauthorized.Add(accessToken);
            if (DuringDeauthorize is { } during)
            {
                await during();
            }

            if (DeauthorizeFailure is not null)
            {
                throw DeauthorizeFailure;
            }
        }

        public Task<StravaTokens> ExchangeCodeAsync(string code, CancellationToken cancellationToken = default) =>
            throw new InvalidOperationException("Unexpected exchange.");

        public Task<StravaTokens> RefreshAsync(string refreshToken, CancellationToken cancellationToken = default) =>
            throw new InvalidOperationException("Unexpected refresh.");

        public Task<StravaUploadState> UploadAsync(string accessToken, StravaUpload upload, CancellationToken cancellationToken = default) =>
            throw new InvalidOperationException("Unexpected upload.");

        public Task<StravaUploadState> GetUploadAsync(string accessToken, long uploadId, CancellationToken cancellationToken = default) =>
            throw new InvalidOperationException("Unexpected poll.");

        public Task SetSportTypeAsync(string accessToken, long activityId, string sportType, CancellationToken cancellationToken = default) =>
            throw new InvalidOperationException("Unexpected sport type.");

        public Task<long> CreateActivityAsync(
            string accessToken, StravaManualActivity activity, CancellationToken cancellationToken = default) =>
            throw new InvalidOperationException("Unexpected manual activity.");
    }
}
