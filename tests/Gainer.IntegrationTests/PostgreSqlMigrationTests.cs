using System.Globalization;
using System.Text.Json;
using Gainer.Core.Nutrition;
using Gainer.Core.Security;
using Gainer.Core.Sync;
using Gainer.Core.Training;
using Gainer.Infrastructure.Catalog;
using Gainer.Infrastructure.HealthChecks;
using Gainer.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Migrations;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Diagnostics.HealthChecks;
using Npgsql;

namespace Gainer.IntegrationTests;

[TestClass]
public sealed class PostgreSqlMigrationTests
{
    public TestContext TestContext { get; set; } = null!;

    private string? connectionString;

    private string ConnectionString =>
        connectionString ?? throw new InvalidOperationException("The test database has not been reset.");

    [TestInitialize]
    public async Task ResetDatabaseAsync()
    {
        connectionString = await PostgreSqlTestFixture.CreateEmptyDatabaseAsync();
    }

    [TestMethod]
    public async Task EmptyDatabaseMigratesAndCreatesRequiredSchemasForTwoUsers()
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(ConnectionString);

        await context.Database.MigrateAsync(TestContext.CancellationToken);
        context.Users.AddRange(
            new AppUser { Id = Guid.NewGuid(), UserName = "user-a" },
            new AppUser { Id = Guid.NewGuid(), UserName = "user-b" });
        await context.SaveChangesAsync(TestContext.CancellationToken);

        Assert.AreEqual(2, await context.Users.CountAsync(TestContext.CancellationToken));
        Assert.AreSequenceEqual(DatabaseSchemas.All.ToArray(), await ReadSchemasAsync(), SequenceOrder.InAnyOrder);
        Assert.Contains(
            context.Database.GetMigrations().Last(), (await context.Database.GetAppliedMigrationsAsync(TestContext.CancellationToken)).ToArray());
    }

    [TestMethod]
    public async Task ApplyingMigrationsRepeatedlyKeepsExactlyTheDefinedHistoryEntries()
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(ConnectionString);

        await context.Database.MigrateAsync(TestContext.CancellationToken);
        await context.Database.MigrateAsync(TestContext.CancellationToken);
        string[] migrations = (await context.Database.GetAppliedMigrationsAsync(TestContext.CancellationToken)).ToArray();

        Assert.AreSequenceEqual(context.Database.GetMigrations().ToArray(), migrations);
    }

    [TestMethod]
    public async Task TestInitializationProvidesAResetDatabase()
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(ConnectionString);

        bool canConnect = await context.Database.CanConnectAsync(TestContext.CancellationToken);
        string[] appliedMigrations = (await context.Database.GetAppliedMigrationsAsync(TestContext.CancellationToken)).ToArray();

        Assert.IsTrue(canConnect);
        Assert.IsEmpty(appliedMigrations);
    }

    [TestMethod]
    public async Task SchemaReadinessRequiresEveryMigrationIncludingTheLatest()
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(ConnectionString);
        var healthCheck = new DatabaseSchemaReadinessHealthCheck(CreateConfiguration(("ConnectionStrings:gainer-db", ConnectionString)));
        string[] migrations = context.Database.GetMigrations().ToArray();
        string previousToLatest = migrations[^2];

        Assert.AreSequenceEqual(migrations, DatabaseSchemaVersion.ExpectedMigrations.ToArray());

        HealthCheckResult beforeMigration = await healthCheck.CheckHealthAsync(new HealthCheckContext(), TestContext.CancellationToken);
        Assert.AreEqual("Database schema is not at the required version.", beforeMigration.Description);
        await ((IInfrastructure<IServiceProvider>)context).Instance.GetRequiredService<IMigrator>()
            .MigrateAsync(previousToLatest, TestContext.CancellationToken);
        HealthCheckResult missingLatest = await healthCheck.CheckHealthAsync(new HealthCheckContext(), TestContext.CancellationToken);
        await context.Database.MigrateAsync(TestContext.CancellationToken);
        HealthCheckResult afterMigration = await healthCheck.CheckHealthAsync(new HealthCheckContext(), TestContext.CancellationToken);

        Assert.AreEqual(HealthStatus.Unhealthy, beforeMigration.Status);
        Assert.AreEqual(HealthStatus.Unhealthy, missingLatest.Status, $"The database lacks {migrations[^1]} and must not be ready.");
        Assert.AreEqual(HealthStatus.Healthy, afterMigration.Status);
    }

    [TestMethod]
    public async Task SchemaReadinessIsUnhealthyWithoutThrowingWhenTheDatabaseCannotBeReached()
    {
        (string Name, string? Value)[][] configurations =
        [
            [("ConnectionStrings:gainer-db", "not a connection string")],
            [("ConnectionStrings:gainer-db", "Host=127.0.0.1;Port=1;Database=gainer;Username=test;Password=test;Timeout=2")],
        ];

        foreach ((string Name, string? Value)[] settings in configurations)
        {
            var healthCheck = new DatabaseSchemaReadinessHealthCheck(CreateConfiguration(settings));

            HealthCheckResult result = await healthCheck.CheckHealthAsync(new HealthCheckContext(), TestContext.CancellationToken);

            Assert.AreEqual(HealthStatus.Unhealthy, result.Status);
            Assert.AreEqual("Database schema cannot be verified.", result.Description);
        }
    }

    [TestMethod]
    public async Task ReadinessChecksAreUnhealthyWithoutThrowingWhenNoConnectionIsConfigured()
    {
        string directory = Directory.CreateTempSubdirectory("gainer-password-").FullName;
        try
        {
            string emptyFile = Path.Combine(directory, "empty");
            await File.WriteAllTextAsync(emptyFile, "  \n", TestContext.CancellationToken);
            (string Name, string? Value)[][] configurations =
            [
                [],
                [("ConnectionStrings:gainer-db", "   ")],
                [("Database:PasswordFile", Path.Combine(directory, "missing"))],
                [("Database:PasswordFile", emptyFile)],
                [("Database:PasswordFile", directory)],
            ];

            foreach ((string Name, string? Value)[] settings in configurations)
            {
                IConfiguration configuration = CreateConfiguration(settings);

                HealthCheckResult schema = await new DatabaseSchemaReadinessHealthCheck(configuration)
                    .CheckHealthAsync(new HealthCheckContext(), TestContext.CancellationToken);
                HealthCheckResult postgres = await new PostgreSqlReadinessHealthCheck(configuration)
                    .CheckHealthAsync(new HealthCheckContext(), TestContext.CancellationToken);

                Assert.AreEqual(HealthStatus.Unhealthy, schema.Status);
                Assert.AreEqual("Database schema cannot be verified.", schema.Description);
                Assert.AreEqual(HealthStatus.Unhealthy, postgres.Status);
                Assert.AreEqual("PostgreSQL connection is not configured.", postgres.Description);
            }
        }
        finally
        {
            Directory.Delete(directory, recursive: true);
        }
    }

    [TestMethod]
    public void PersistenceFailsWithAClearMessageWhenNoConnectionIsConfigured()
    {
        HostApplicationBuilder builder = Host.CreateApplicationBuilder();
        builder.Services.AddScoped<IUserContext>(_ => new MigrationTestUserContext());
        builder.AddGainerPersistence();
        using IHost host = builder.Build();
        using IServiceScope scope = host.Services.CreateScope();

        InvalidOperationException exception = Assert.Throws<InvalidOperationException>(
            () => scope.ServiceProvider.GetRequiredService<AppDbContext>());

        Assert.Contains("ConnectionStrings:gainer-db", exception.Message);
        Assert.Contains("Database:PasswordFile", exception.Message);
    }

    private sealed class MigrationTestUserContext : IUserContext
    {
        public Guid? UserId => null;
    }

    [TestMethod]
    public async Task ConnectionStringIsBuiltFromAReadablePasswordFile()
    {
        string file = Path.Combine(Path.GetTempPath(), $"gainer-password-{Guid.NewGuid():N}");
        await File.WriteAllTextAsync(file, "secret-from-file\n", TestContext.CancellationToken);
        try
        {
            string? connectionString = GainerPersistenceExtensions.ResolveConnectionString(
                CreateConfiguration(("Database:PasswordFile", file), ("Database:Host", "db.example.test")),
                "gainer-db");

            var builder = new NpgsqlConnectionStringBuilder(connectionString);
            Assert.AreEqual("db.example.test", builder.Host);
            Assert.AreEqual("secret-from-file", builder.Password);
        }
        finally
        {
            File.Delete(file);
        }
    }

    private static IConfiguration CreateConfiguration(params (string Name, string? Value)[] settings) =>
        new ConfigurationBuilder()
            .AddInMemoryCollection(settings.Select(setting => new KeyValuePair<string, string?>(setting.Name, setting.Value)))
            .Build();

    [TestMethod]
    public async Task RebuildTrainingModelDropsLegacyTrainingDataAndKeepsCatalog()
    {
        const string previousMigration = "20261017081020_AddExerciseTypesAndCategories";
        Guid userId = Guid.NewGuid();
        Guid workoutId = Guid.NewGuid();
        Guid customExerciseId = Guid.NewGuid();
        Guid mutationId = Guid.NewGuid();
        Guid clientId = Guid.NewGuid();
        await using (AppDbContext previous = PostgreSqlTestFixture.CreateContext(ConnectionString))
        {
            await ((IInfrastructure<IServiceProvider>)previous).Instance.GetRequiredService<IMigrator>().MigrateAsync(previousMigration, TestContext.CancellationToken);
            previous.Users.Add(new AppUser
            {
                Id = userId,
                UserName = "legacy@example.test",
                NormalizedUserName = "LEGACY@EXAMPLE.TEST",
                Email = "legacy@example.test",
                NormalizedEmail = "LEGACY@EXAMPLE.TEST",
                IsActive = true,
                SecurityStamp = Guid.NewGuid().ToString("N"),
                ConcurrencyStamp = Guid.NewGuid().ToString("N"),
            });
            await previous.SaveChangesAsync(TestContext.CancellationToken);
        }

        await using (NpgsqlConnection connection = new(ConnectionString))
        {
            await connection.OpenAsync(TestContext.CancellationToken);
            await ExecuteAsync(connection, """
                INSERT INTO training.workout_templates ("Id", "Name", "IsArchived", "CreatedAtUtc", "UpdatedAtUtc", "Version", "UserId")
                VALUES (gen_random_uuid(), 'Legacy plan', FALSE, now(), now(), 1, @user);
                INSERT INTO training.workouts ("Id", "UserId", "SourceTemplateId", "TemplateNameSnapshot", "Status", "StartedAtUtc", "CompletedAtUtc", "UpdatedAtUtc", "Version")
                VALUES (@workout, @user, NULL, 'Legacy workout', 'Completed', now() - interval '2 hours', now() - interval '1 hour', now(), 2);
                INSERT INTO training.workout_exercises ("Id", "WorkoutId", "SourceExerciseId", "ExerciseNameSnapshot", "Position", "PlannedSets", "MinimumRepetitions", "MaximumRepetitions", "UserId")
                VALUES (gen_random_uuid(), @workout, NULL, 'Legacy bench', 0, 1, 6, 8, @user);
                INSERT INTO training.exercises ("Id", "OwnerUserId", "Name", "ExerciseType", "IsArchived", "CreatedAtUtc", "UpdatedAtUtc", "Version")
                VALUES (@exercise, @user, 'Legacy custom', 'strength', FALSE, now(), now(), 1);
                """, ("user", userId), ("workout", workoutId), ("exercise", customExerciseId));
        }

        await using (AppDbContext previous = PostgreSqlTestFixture.CreateContext(ConnectionString, userId))
        {
            previous.SyncClients.Add(new SyncClient
            {
                Id = clientId,
                DisplayName = "Legacy device",
                ProtocolVersion = 2,
                RegisteredAtUtc = DateTime.UtcNow,
                LastSeenAtUtc = DateTime.UtcNow,
            });
            await previous.SaveChangesAsync(TestContext.CancellationToken);
            previous.UserSyncStates.Add(new UserSyncState
            {
                CurrentRevision = 1,
                ActiveClientId = clientId,
                UpdatedAtUtc = DateTime.UtcNow,
                Version = 1,
            });
            previous.ProcessedMutations.Add(new ProcessedMutation
            {
                MutationId = mutationId,
                ClientId = clientId,
                ClientSequence = 1,
                ContentHash = Enumerable.Repeat((byte)9, 32).ToArray(),
                ResultJson = "{\"revision\":1,\"changes\":[{\"resourceType\":\"Workout\"}]}",
                Revision = 1,
                AppliedAtUtc = DateTime.UtcNow,
            });
            Guid batchId = Guid.NewGuid();
            previous.ChangeBatches.Add(new ChangeBatch
            {
                Id = batchId,
                Revision = 1,
                MutationId = mutationId,
                CreatedAtUtc = DateTime.UtcNow,
            });
            previous.ChangeItems.Add(new ChangeItem
            {
                Id = Guid.NewGuid(),
                BatchId = batchId,
                Position = 0,
                ResourceType = "Workout",
                ResourceId = workoutId,
                ResourceVersion = 2,
                SnapshotJson = "{\"version\":2}",
            });
            await previous.SaveChangesAsync(TestContext.CancellationToken);
        }

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(ConnectionString))
        {
            await context.Database.MigrateAsync(TestContext.CancellationToken);
        }

        await using (NpgsqlConnection connection = new(ConnectionString))
        {
            await connection.OpenAsync(TestContext.CancellationToken);
            Assert.AreEqual(0L, await ScalarAsync(connection, "SELECT COUNT(*) FROM training.workouts"));
            Assert.AreEqual(0L, await ScalarAsync(connection, "SELECT COUNT(*) FROM training.workout_exercises"));
            Assert.AreEqual(0L, await ScalarAsync(connection, "SELECT COUNT(*) FROM sync.change_items WHERE \"ResourceType\" = 'Workout'"));
            Assert.AreEqual(0L, await ScalarAsync(connection, "SELECT COUNT(*) FROM sync.processed_mutations"));
            Assert.AreEqual(0L, await ScalarAsync(connection, "SELECT COUNT(*) FROM training.exercises WHERE \"OwnerUserId\" IS NOT NULL"));
            Assert.IsGreaterThan(0L, await ScalarAsync(connection, "SELECT COUNT(*) FROM training.exercises WHERE \"OwnerUserId\" IS NULL"));
        }
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(ConnectionString, userId))
        {
            Assert.AreEqual(0, await context.TrainingPlans.CountAsync(TestContext.CancellationToken));
            Assert.AreEqual(0, await context.Workouts.CountAsync(TestContext.CancellationToken));
        }
    }

    [TestMethod]
    public async Task AddDailyActivityAndCardioSourceKeepsRecordedSessionsWithoutASource()
    {
        const string previousMigration = "20261201094151_AddUserMemory";
        Guid userId = Guid.NewGuid();
        Guid recordedId = Guid.NewGuid();
        await using (AppDbContext previous = PostgreSqlTestFixture.CreateContext(ConnectionString))
        {
            await ((IInfrastructure<IServiceProvider>)previous).Instance.GetRequiredService<IMigrator>().MigrateAsync(previousMigration, TestContext.CancellationToken);
        }
        await using (NpgsqlConnection connection = new(ConnectionString))
        {
            await connection.OpenAsync(TestContext.CancellationToken);
            await ExecuteAsync(connection, """
                INSERT INTO "identity".users ("Id", "UserName", "NormalizedUserName", "Email", "NormalizedEmail", "EmailConfirmed", "PhoneNumberConfirmed", "TwoFactorEnabled", "LockoutEnabled", "AccessFailedCount", "IsActive", "SecurityStamp", "ConcurrencyStamp")
                VALUES (@user, 'source@example.test', 'SOURCE@EXAMPLE.TEST', 'source@example.test', 'SOURCE@EXAMPLE.TEST', FALSE, FALSE, FALSE, FALSE, 0, TRUE, 'stamp', 'stamp');
                INSERT INTO training.cardio_sessions ("Id", "UserId", "ActivityType", "StartedAtUtc", "EndedAtUtc", "SampleIntervalSeconds", "HeartRateBpm", "RrIntervalsMs", "CreatedAtUtc", "UpdatedAtUtc", "Version")
                VALUES (@recorded, @user, 'Running', '2026-11-18T08:00:00Z', '2026-11-18T08:30:00Z', 5, '{120,125}', '{}', '2026-11-18T08:00:00Z', '2026-11-18T08:00:00Z', 2);
                """, ("user", userId), ("recorded", recordedId));
        }

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(ConnectionString))
        {
            await context.Database.MigrateAsync(TestContext.CancellationToken);
        }

        DateTime start = new(2026, 11, 19, 8, 0, 0, DateTimeKind.Utc);
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(ConnectionString, userId))
        {
            CardioSession stored = await context.CardioSessions.AsNoTracking().SingleAsync(TestContext.CancellationToken);
            Assert.AreEqual(recordedId, stored.Id);
            Assert.IsNull(stored.Source);
            Assert.IsNull(stored.SourceName);
            Assert.AreEqual(2, stored.Version);
            CardioSession imported = CardioRow(Guid.NewGuid(), CardioActivityTypes.Walking, start, null);
            imported.Source = CardioSessionSources.HealthKit;
            imported.SourceName = "Apple Watch";
            context.CardioSessions.Add(imported);
            context.DailyActivityDays.Add(new Gainer.Core.BodyTracking.DailyActivityDay
            {
                Id = Guid.NewGuid(),
                LocalDate = new DateOnly(2026, 11, 19),
                Steps = 8_000,
                CreatedAtUtc = start,
                UpdatedAtUtc = start,
                Version = 1,
            });
            await context.SaveChangesAsync(TestContext.CancellationToken);
        }
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(ConnectionString, userId))
        {
            CardioSession unknown = CardioRow(Guid.NewGuid(), CardioActivityTypes.Walking, start.AddDays(1), null);
            unknown.Source = "strava";
            context.CardioSessions.Add(unknown);
            await Assert.ThrowsAsync<DbUpdateException>(() => context.SaveChangesAsync(TestContext.CancellationToken));
        }
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(ConnectionString, userId))
        {
            context.DailyActivityDays.Add(new Gainer.Core.BodyTracking.DailyActivityDay
            {
                Id = Guid.NewGuid(),
                LocalDate = new DateOnly(2026, 11, 20),
                Steps = 200_001,
                CreatedAtUtc = start,
                UpdatedAtUtc = start,
                Version = 1,
            });
            await Assert.ThrowsAsync<DbUpdateException>(() => context.SaveChangesAsync(TestContext.CancellationToken));
        }
    }

    [TestMethod]
    public async Task AddCardioActivityTypesKeepsIndoorCyclingSessionsAndAcceptsTheNewTypes()
    {
        const string previousMigration = "20261201061458_AddMobilityCatalog";
        Guid userId = Guid.NewGuid();
        Guid cyclingId = Guid.NewGuid();
        DateTime start = new(2026, 10, 18, 8, 0, 0, DateTimeKind.Utc);
        await using (AppDbContext previous = PostgreSqlTestFixture.CreateContext(ConnectionString))
        {
            await ((IInfrastructure<IServiceProvider>)previous).Instance.GetRequiredService<IMigrator>().MigrateAsync(previousMigration, TestContext.CancellationToken);
            previous.Users.Add(new AppUser
            {
                Id = userId,
                UserName = "cardio@example.test",
                NormalizedUserName = "CARDIO@EXAMPLE.TEST",
                Email = "cardio@example.test",
                NormalizedEmail = "CARDIO@EXAMPLE.TEST",
                IsActive = true,
                SecurityStamp = Guid.NewGuid().ToString("N"),
                ConcurrencyStamp = Guid.NewGuid().ToString("N"),
            });
            await previous.SaveChangesAsync(TestContext.CancellationToken);
        }
        // SQL instead of the current model, which has columns added by later migrations.
        await using (NpgsqlConnection connection = new(ConnectionString))
        {
            await connection.OpenAsync(TestContext.CancellationToken);
            await ExecuteAsync(connection, """
                INSERT INTO training.cardio_sessions ("Id", "UserId", "ActivityType", "StartedAtUtc", "EndedAtUtc", "SampleIntervalSeconds", "HeartRateBpm", "RrIntervalsMs", "AveragePowerWatts", "CreatedAtUtc", "UpdatedAtUtc", "Version")
                VALUES (@cycling, @user, 'IndoorCycling', '2026-10-18T08:00:00Z', '2026-10-18T08:30:00Z', 5, '{120,125}', '{}', 165, '2026-10-18T08:00:00Z', '2026-10-18T08:00:00Z', 3);
                """, ("cycling", cyclingId), ("user", userId));
            _ = await Assert.ThrowsAsync<PostgresException>(() => ExecuteAsync(connection, """
                INSERT INTO training.cardio_sessions ("Id", "UserId", "ActivityType", "StartedAtUtc", "EndedAtUtc", "SampleIntervalSeconds", "HeartRateBpm", "RrIntervalsMs", "CreatedAtUtc", "UpdatedAtUtc", "Version")
                VALUES (gen_random_uuid(), @user, 'Running', '2026-10-19T08:00:00Z', '2026-10-19T08:30:00Z', 5, '{120,125}', '{}', '2026-10-19T08:00:00Z', '2026-10-19T08:00:00Z', 3);
                """, ("user", userId)));
        }

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(ConnectionString))
        {
            await context.Database.MigrateAsync(TestContext.CancellationToken);
        }

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(ConnectionString, userId))
        {
            CardioSession stored = await context.CardioSessions.AsNoTracking().SingleAsync(TestContext.CancellationToken);
            Assert.AreEqual(cyclingId, stored.Id);
            Assert.AreEqual(CardioActivityTypes.IndoorCycling, stored.ActivityType);
            Assert.AreEqual(165m, stored.AveragePowerWatts);
            Assert.AreEqual(3, stored.Version);
            foreach ((string type, int day) in CardioActivityTypes.Known.Skip(1).Select((type, index) => (type, index + 1)))
            {
                context.CardioSessions.Add(CardioRow(Guid.NewGuid(), type, start.AddDays(day), null));
            }
            await context.SaveChangesAsync(TestContext.CancellationToken);
            Assert.AreEqual(
                CardioActivityTypes.Known.Count,
                await context.CardioSessions.CountAsync(TestContext.CancellationToken));
        }
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(ConnectionString, userId))
        {
            context.CardioSessions.Add(CardioRow(Guid.NewGuid(), "Swimming", start.AddDays(20), null));
            await Assert.ThrowsAsync<DbUpdateException>(() => context.SaveChangesAsync(TestContext.CancellationToken));
        }
    }

    private static CardioSession CardioRow(Guid id, string activityType, DateTime start, decimal? powerWatts) => new()
    {
        Id = id,
        ActivityType = activityType,
        StartedAtUtc = start,
        EndedAtUtc = start.AddMinutes(30),
        SampleIntervalSeconds = 5,
        HeartRateBpm = [120, 125],
        AveragePowerWatts = powerWatts,
        CreatedAtUtc = start,
        UpdatedAtUtc = start,
        Version = 3,
    };

    [TestMethod]
    public async Task AddTrainingSchedulePurgesRotationHistoryAndReceiptsAndKeepsOtherChanges()
    {
        const string previousMigration = "20261021062600_AddStravaExport";
        Guid userId = Guid.NewGuid();
        Guid clientId = Guid.NewGuid();
        Guid rotationMutation = Guid.NewGuid();
        Guid workoutMutation = Guid.NewGuid();
        Guid workoutId = Guid.NewGuid();
        await using (AppDbContext previous = PostgreSqlTestFixture.CreateContext(ConnectionString))
        {
            await ((IInfrastructure<IServiceProvider>)previous).Instance.GetRequiredService<IMigrator>().MigrateAsync(previousMigration, TestContext.CancellationToken);
            previous.Users.Add(new AppUser
            {
                Id = userId,
                UserName = "rotation@example.test",
                NormalizedUserName = "ROTATION@EXAMPLE.TEST",
                Email = "rotation@example.test",
                NormalizedEmail = "ROTATION@EXAMPLE.TEST",
                IsActive = true,
                SecurityStamp = Guid.NewGuid().ToString("N"),
                ConcurrencyStamp = Guid.NewGuid().ToString("N"),
            });
            await previous.SaveChangesAsync(TestContext.CancellationToken);
        }

        await using (AppDbContext previous = PostgreSqlTestFixture.CreateContext(ConnectionString, userId))
        {
            previous.SyncClients.Add(new SyncClient
            {
                Id = clientId,
                DisplayName = "Rotation device",
                ProtocolVersion = 3,
                RegisteredAtUtc = DateTime.UtcNow,
                LastSeenAtUtc = DateTime.UtcNow,
            });
            await previous.SaveChangesAsync(TestContext.CancellationToken);
            previous.UserSyncStates.Add(new UserSyncState
            {
                CurrentRevision = 2,
                ActiveClientId = clientId,
                UpdatedAtUtc = DateTime.UtcNow,
                Version = 1,
            });
            (Guid MutationId, long Revision, string ResourceType, Guid ResourceId)[] seeded =
            [
                (rotationMutation, 1, "WorkoutRotation", Guid.NewGuid()),
                (workoutMutation, 2, "Workout", workoutId),
            ];
            foreach ((Guid mutationId, long revision, string resourceType, Guid resourceId) in seeded)
            {
                previous.ProcessedMutations.Add(new ProcessedMutation
                {
                    MutationId = mutationId,
                    ClientId = clientId,
                    ClientSequence = revision,
                    ContentHash = Enumerable.Repeat((byte)revision, 32).ToArray(),
                    ResultJson = $$"""{"revision":{{revision}},"changes":[{"resourceType":"{{resourceType}}","resourceId":"{{resourceId}}","version":1}]}""",
                    Revision = revision,
                    AppliedAtUtc = DateTime.UtcNow,
                });
                Guid batchId = Guid.NewGuid();
                previous.ChangeBatches.Add(new ChangeBatch
                {
                    Id = batchId,
                    Revision = revision,
                    MutationId = mutationId,
                    CreatedAtUtc = DateTime.UtcNow,
                });
                previous.ChangeItems.Add(new ChangeItem
                {
                    Id = Guid.NewGuid(),
                    BatchId = batchId,
                    Position = 0,
                    ResourceType = resourceType,
                    ResourceId = resourceId,
                    ResourceVersion = 1,
                    SnapshotJson = "{\"version\":1}",
                });
            }
            await previous.SaveChangesAsync(TestContext.CancellationToken);
        }

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(ConnectionString))
        {
            await context.Database.MigrateAsync(TestContext.CancellationToken);
        }

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(ConnectionString, userId))
        {
            SyncChangeFeedPage page = await new SyncChangeFeed(context).GetAsync(0, 200, Gainer.Contracts.Sync.SyncProtocol.CurrentVersion, TestContext.CancellationToken);
            List<SyncFeedChange> changes = page.Batches.SelectMany(batch => batch.Changes).ToList();
            Assert.DoesNotContain(change => change.ResourceType == "WorkoutRotation", changes);
            Assert.AreEqual(workoutId, changes.Single().ResourceId);
            Assert.AreEqual(2, page.NextCursor);
            Assert.IsFalse(await context.ProcessedMutations.AnyAsync(item => item.MutationId == rotationMutation, TestContext.CancellationToken));
            Assert.IsTrue(await context.ProcessedMutations.AnyAsync(item => item.MutationId == workoutMutation, TestContext.CancellationToken));
        }
    }

    [TestMethod]
    public async Task RemoveExerciseCategoriesPurgesCategoryHistoryAndStripsCategoryIdsFromExercises()
    {
        const string previousMigration = "20261128191412_CorrectButterflyMuscles";
        Guid userId = Guid.NewGuid();
        Guid clientId = Guid.NewGuid();
        Guid categoryMutation = Guid.NewGuid();
        Guid exerciseMutation = Guid.NewGuid();
        Guid categoryId = Guid.NewGuid();
        Guid exerciseId = Guid.NewGuid();
        await using (AppDbContext previous = PostgreSqlTestFixture.CreateContext(ConnectionString))
        {
            await ((IInfrastructure<IServiceProvider>)previous).Instance.GetRequiredService<IMigrator>().MigrateAsync(previousMigration, TestContext.CancellationToken);
            previous.Users.Add(new AppUser
            {
                Id = userId,
                UserName = "categories@example.test",
                NormalizedUserName = "CATEGORIES@EXAMPLE.TEST",
                Email = "categories@example.test",
                NormalizedEmail = "CATEGORIES@EXAMPLE.TEST",
                IsActive = true,
                SecurityStamp = Guid.NewGuid().ToString("N"),
                ConcurrencyStamp = Guid.NewGuid().ToString("N"),
            });
            await previous.SaveChangesAsync(TestContext.CancellationToken);
        }

        await using (AppDbContext previous = PostgreSqlTestFixture.CreateContext(ConnectionString, userId))
        {
            previous.SyncClients.Add(new SyncClient
            {
                Id = clientId,
                DisplayName = "Category device",
                ProtocolVersion = 4,
                RegisteredAtUtc = DateTime.UtcNow,
                LastSeenAtUtc = DateTime.UtcNow,
            });
            await previous.SaveChangesAsync(TestContext.CancellationToken);
            previous.UserSyncStates.Add(new UserSyncState
            {
                CurrentRevision = 2,
                ActiveClientId = clientId,
                UpdatedAtUtc = DateTime.UtcNow,
                Version = 1,
            });
            // Plain SQL: the current model has columns (EnglishName) that this older schema does not have yet.
            DateTime createdAt = DateTime.UtcNow;
            await previous.Database.ExecuteSqlInterpolatedAsync(
                $"""
                INSERT INTO training.exercises ("Id", "OwnerUserId", "Name", "ExerciseType", "IsArchived", "CreatedAtUtc", "UpdatedAtUtc", "Version")
                VALUES ({exerciseId}, {userId}, {"Eigene Übung"}, {"strength"}, {false}, {createdAt}, {createdAt}, {1L})
                """,
                TestContext.CancellationToken);
            string exerciseSnapshot = $$"""{"exerciseId":"{{exerciseId}}","values":{"name":"Eigene Übung","categoryIds":["{{categoryId}}"],"primaryMuscles":[]},"version":1}""";
            (Guid MutationId, long Revision, string ResourceType, Guid ResourceId, string Snapshot)[] seeded =
            [
                (categoryMutation, 1, "ExerciseCategory", categoryId, "{\"name\":\"Reha\",\"version\":1}"),
                (exerciseMutation, 2, "CustomExercise", exerciseId, exerciseSnapshot),
            ];
            foreach ((Guid mutationId, long revision, string resourceType, Guid resourceId, string snapshot) in seeded)
            {
                previous.ProcessedMutations.Add(new ProcessedMutation
                {
                    MutationId = mutationId,
                    ClientId = clientId,
                    ClientSequence = revision,
                    ContentHash = Enumerable.Repeat((byte)revision, 32).ToArray(),
                    ResultJson = $$"""{"revision":{{revision}},"changes":[{"resourceType":"{{resourceType}}","resourceId":"{{resourceId}}","version":1,"snapshot":{{snapshot}},"isTombstone":false}]}""",
                    Revision = revision,
                    AppliedAtUtc = DateTime.UtcNow,
                });
                Guid batchId = Guid.NewGuid();
                previous.ChangeBatches.Add(new ChangeBatch
                {
                    Id = batchId,
                    Revision = revision,
                    MutationId = mutationId,
                    CreatedAtUtc = DateTime.UtcNow,
                });
                previous.ChangeItems.Add(new ChangeItem
                {
                    Id = Guid.NewGuid(),
                    BatchId = batchId,
                    Position = 0,
                    ResourceType = resourceType,
                    ResourceId = resourceId,
                    ResourceVersion = 1,
                    SnapshotJson = snapshot,
                });
            }
            await previous.SaveChangesAsync(TestContext.CancellationToken);
        }

        // The category tables are no longer mapped, so the own category and its assignment are seeded directly.
        await using (var connection = new NpgsqlConnection(ConnectionString))
        {
            await connection.OpenAsync(TestContext.CancellationToken);
            await using NpgsqlCommand insert = new(
                """
                INSERT INTO training.exercise_categories
                    ("Id", "OwnerUserId", "Name", "IsArchived", "CreatedAtUtc", "UpdatedAtUtc", "Version")
                VALUES (@category, @user, 'Reha', FALSE, now(), now(), 1);
                INSERT INTO training.exercise_category_assignments ("ExerciseId", "CategoryId")
                VALUES (@exercise, @category);
                """,
                connection);
            insert.Parameters.AddWithValue("category", categoryId);
            insert.Parameters.AddWithValue("user", userId);
            insert.Parameters.AddWithValue("exercise", exerciseId);
            await insert.ExecuteNonQueryAsync(TestContext.CancellationToken);
        }

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(ConnectionString))
        {
            await context.Database.MigrateAsync(TestContext.CancellationToken);
            long categoryTables = await context.Database.SqlQueryRaw<long>(
                "SELECT count(*) AS \"Value\" FROM information_schema.tables WHERE table_schema = 'training' AND table_name LIKE 'exercise_categor%'")
                .SingleAsync(TestContext.CancellationToken);
            Assert.AreEqual(0, categoryTables);
        }

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(ConnectionString, userId))
        {
            SyncChangeFeedPage page = await new SyncChangeFeed(context).GetAsync(0, 200, Gainer.Contracts.Sync.SyncProtocol.CurrentVersion, TestContext.CancellationToken);
            SyncFeedChange change = page.Batches.SelectMany(batch => batch.Changes).Single();
            Assert.AreEqual(exerciseId, change.ResourceId);
            Assert.AreEqual(2, page.NextCursor);
            JsonElement values = change.Snapshot!.Value.GetProperty("values");
            Assert.IsFalse(values.TryGetProperty("categoryIds", out _));
            Assert.AreEqual("Eigene Übung", values.GetProperty("name").GetString());

            Assert.IsFalse(await context.ProcessedMutations.AnyAsync(item => item.MutationId == categoryMutation, TestContext.CancellationToken));
            string receipt = await context.ProcessedMutations
                .Where(item => item.MutationId == exerciseMutation)
                .Select(item => item.ResultJson)
                .SingleAsync(TestContext.CancellationToken);
            Assert.DoesNotContain("categoryIds", receipt);
            Assert.Contains("Eigene Übung", receipt);
            Assert.IsTrue(await context.Exercises.AnyAsync(item => item.Id == exerciseId, TestContext.CancellationToken));
        }
    }

    [TestMethod]
    public async Task StoreEveryDiscardedRefreshTokenKeepsTheDiscardedTokenOfRunningSessions()
    {
        const string previousMigration = "20261024232628_AddWaterTracking";
        Guid userId = Guid.NewGuid();
        Guid earlierRetrySession = Guid.NewGuid();
        Guid currentRetrySession = Guid.NewGuid();
        Guid plainSession = Guid.NewGuid();
        byte[] earlierHash = Enumerable.Repeat((byte)7, 32).ToArray();
        byte[] currentHash = Enumerable.Repeat((byte)8, 32).ToArray();
        var createdAt = new DateTimeOffset(2026, 10, 1, 8, 0, 0, TimeSpan.Zero);
        var rotatedAt = new DateTimeOffset(2026, 10, 20, 8, 0, 0, TimeSpan.Zero);
        DateTimeOffset retriedAt = rotatedAt.AddMinutes(5);
        await using (AppDbContext previous = PostgreSqlTestFixture.CreateContext(ConnectionString))
        {
            await ((IInfrastructure<IServiceProvider>)previous).Instance.GetRequiredService<IMigrator>().MigrateAsync(previousMigration, TestContext.CancellationToken);
            previous.Users.Add(new AppUser
            {
                Id = userId,
                UserName = "session@example.test",
                NormalizedUserName = "SESSION@EXAMPLE.TEST",
                Email = "session@example.test",
                NormalizedEmail = "SESSION@EXAMPLE.TEST",
                IsActive = true,
                SecurityStamp = Guid.NewGuid().ToString("N"),
                ConcurrencyStamp = Guid.NewGuid().ToString("N"),
            });
            await previous.SaveChangesAsync(TestContext.CancellationToken);
        }

        await using (var connection = new NpgsqlConnection(ConnectionString))
        {
            await connection.OpenAsync(TestContext.CancellationToken);
            const string insert = """
                INSERT INTO "identity".device_sessions
                    ("Id", "UserId", "DeviceName", "RefreshTokenHash", "PreviousRefreshTokenHash", "RotatedAt",
                     "DiscardedRefreshTokenHash", "DiscardedAt", "CreatedAt", "LastUsedAt", "ExpiresAt", "Version")
                VALUES (@id, @user, 'Phone', @current, @previous, @rotated, @discarded, @discardedAt, @created, @rotated, @expires, 3)
                """;
            var sessions = new (Guid Id, byte Seed, byte[]? Discarded, DateTimeOffset? DiscardedAt)[]
            {
                (earlierRetrySession, 1, earlierHash, null),
                (currentRetrySession, 3, currentHash, retriedAt),
                (plainSession, 5, null, null),
            };
            foreach ((Guid id, byte seed, byte[]? discarded, DateTimeOffset? discardedAt) in sessions)
            {
                await using var command = new NpgsqlCommand(insert, connection);
                command.Parameters.AddWithValue("id", id);
                command.Parameters.AddWithValue("user", userId);
                command.Parameters.AddWithValue("current", Enumerable.Repeat(seed, 32).ToArray());
                command.Parameters.AddWithValue("previous", Enumerable.Repeat((byte)(seed + 1), 32).ToArray());
                command.Parameters.AddWithValue("rotated", rotatedAt);
                command.Parameters.AddWithValue("created", createdAt);
                command.Parameters.Add(new NpgsqlParameter("discarded", NpgsqlTypes.NpgsqlDbType.Bytea) { Value = (object?)discarded ?? DBNull.Value });
                command.Parameters.Add(new NpgsqlParameter("discardedAt", NpgsqlTypes.NpgsqlDbType.TimestampTz) { Value = (object?)discardedAt ?? DBNull.Value });
                command.Parameters.AddWithValue("expires", rotatedAt.AddDays(60));
                await command.ExecuteNonQueryAsync(TestContext.CancellationToken);
            }
        }

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(ConnectionString))
        {
            await context.Database.MigrateAsync(TestContext.CancellationToken);
            List<DeviceSessionDiscardedToken> migrated = await context.DeviceSessionDiscardedTokens
                .OrderBy(item => item.DiscardedAt)
                .ToListAsync(TestContext.CancellationToken);
            Assert.HasCount(2, migrated);

            // A retry of an earlier rotation lands just before the current rotation, so it neither counts as a retry
            // of the current rotation nor ages out before the device could have presented the token.
            Assert.AreEqual(earlierRetrySession, migrated[0].SessionId);
            Assert.AreSequenceEqual(earlierHash, migrated[0].TokenHash);
            Assert.AreEqual(rotatedAt.AddTicks(-10), migrated[0].DiscardedAt);
            Assert.AreEqual(currentRetrySession, migrated[1].SessionId);
            Assert.AreSequenceEqual(currentHash, migrated[1].TokenHash);
            Assert.AreEqual(retriedAt, migrated[1].DiscardedAt);
        }
    }

    [TestMethod]
    public async Task AddAccountOwnerRoleMakesTheExistingOperatorTheOwnerAndNobodyElse()
    {
        const string previousMigration = "20261203015705_AddSequenceTrainingSchedule";
        Guid operatorId = Guid.NewGuid();
        Guid memberId = Guid.NewGuid();
        Guid operatorRoleId = Guid.NewGuid();
        await using (AppDbContext previous = PostgreSqlTestFixture.CreateContext(ConnectionString))
        {
            await ((IInfrastructure<IServiceProvider>)previous).Instance.GetRequiredService<IMigrator>().MigrateAsync(previousMigration, TestContext.CancellationToken);
        }
        await using (NpgsqlConnection connection = new(ConnectionString))
        {
            await connection.OpenAsync(TestContext.CancellationToken);
            await ExecuteAsync(connection, """
                INSERT INTO "identity".users ("Id", "UserName", "NormalizedUserName", "Email", "NormalizedEmail", "EmailConfirmed", "PhoneNumberConfirmed", "TwoFactorEnabled", "LockoutEnabled", "AccessFailedCount", "IsActive", "SecurityStamp", "ConcurrencyStamp")
                VALUES (@operator, 'operator@example.test', 'OPERATOR@EXAMPLE.TEST', 'operator@example.test', 'OPERATOR@EXAMPLE.TEST', TRUE, FALSE, FALSE, FALSE, 0, TRUE, 'stamp', 'stamp'),
                       (@member, 'member@example.test', 'MEMBER@EXAMPLE.TEST', 'member@example.test', 'MEMBER@EXAMPLE.TEST', TRUE, FALSE, FALSE, FALSE, 0, TRUE, 'stamp', 'stamp');
                INSERT INTO "identity".roles ("Id", "Name", "NormalizedName", "ConcurrencyStamp")
                VALUES (@role, 'AccountOperator', 'ACCOUNTOPERATOR', 'stamp');
                INSERT INTO "identity".user_roles ("UserId", "RoleId") VALUES (@operator, @role);
                """, ("operator", operatorId), ("member", memberId), ("role", operatorRoleId));
        }

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(ConnectionString))
        {
            await context.Database.MigrateAsync(TestContext.CancellationToken);
        }

        await using (NpgsqlConnection connection = new(ConnectionString))
        {
            await connection.OpenAsync(TestContext.CancellationToken);
            await using var owners = new NpgsqlCommand("""
                SELECT member."UserId" FROM "identity".user_roles AS member
                JOIN "identity".roles AS role ON role."Id" = member."RoleId"
                WHERE role."NormalizedName" = 'ACCOUNTOWNER'
                """, connection);
            Assert.AreEqual(operatorId, (Guid)(await owners.ExecuteScalarAsync(TestContext.CancellationToken))!);
            Assert.AreEqual(1L, await ScalarAsync(connection, """
                SELECT count(*) FROM "identity".user_roles AS member
                JOIN "identity".roles AS role ON role."Id" = member."RoleId"
                WHERE role."NormalizedName" = 'ACCOUNTOWNER'
                """));
            Assert.AreEqual(1L, await ScalarAsync(connection, """
                SELECT count(*) FROM "identity".user_roles AS member
                JOIN "identity".roles AS role ON role."Id" = member."RoleId"
                WHERE role."NormalizedName" = 'ACCOUNTOPERATOR'
                """));
            Assert.AreEqual(1L, await ScalarAsync(connection, """SELECT count(*) FROM "identity".roles WHERE "NormalizedName" = 'ACCOUNTOWNER'"""));
        }
    }

    [TestMethod]
    public async Task AddUnitEnergyGivesStoredCardioEnergyItsMethodAndRejectsAMethodWithoutEnergy()
    {
        const string previousMigration = "20261210044840_AddWorkoutHeartRate";
        Guid userId = Guid.NewGuid();
        Guid imported = Guid.NewGuid();
        Guid manual = Guid.NewGuid();
        Guid withoutEnergy = Guid.NewGuid();
        await using (AppDbContext previous = PostgreSqlTestFixture.CreateContext(ConnectionString))
        {
            await ((IInfrastructure<IServiceProvider>)previous).Instance.GetRequiredService<IMigrator>().MigrateAsync(previousMigration, TestContext.CancellationToken);
        }
        await using (NpgsqlConnection connection = new(ConnectionString))
        {
            await connection.OpenAsync(TestContext.CancellationToken);
            await ExecuteAsync(connection, """
                INSERT INTO "identity".users ("Id", "UserName", "NormalizedUserName", "Email", "NormalizedEmail", "EmailConfirmed", "PhoneNumberConfirmed", "TwoFactorEnabled", "LockoutEnabled", "AccessFailedCount", "IsActive", "SecurityStamp", "ConcurrencyStamp")
                VALUES (@user, 'energy@example.test', 'ENERGY@EXAMPLE.TEST', 'energy@example.test', 'ENERGY@EXAMPLE.TEST', FALSE, FALSE, FALSE, FALSE, 0, TRUE, 'stamp', 'stamp');
                INSERT INTO training.cardio_sessions ("Id", "UserId", "ActivityType", "StartedAtUtc", "EndedAtUtc", "SampleIntervalSeconds", "HeartRateBpm", "RrIntervalsMs", "EnergyKcal", "Source", "SourceName", "CreatedAtUtc", "UpdatedAtUtc", "Version")
                VALUES
                    (@imported, @user, 'Running', '2026-12-01T08:00:00Z', '2026-12-01T08:30:00Z', 5, '{}', '{}', 412, 'healthKit', 'Apple Watch', '2026-12-01T08:00:00Z', '2026-12-01T08:00:00Z', 2),
                    (@manual, @user, 'IndoorCycling', '2026-12-02T08:00:00Z', '2026-12-02T08:30:00Z', 5, '{120}', '{}', 250, NULL, NULL, '2026-12-02T08:00:00Z', '2026-12-02T08:00:00Z', 2),
                    (@none, @user, 'Walking', '2026-12-03T08:00:00Z', '2026-12-03T08:30:00Z', 5, '{100}', '{}', NULL, NULL, NULL, '2026-12-03T08:00:00Z', '2026-12-03T08:00:00Z', 2);
                """, ("user", userId), ("imported", imported), ("manual", manual), ("none", withoutEnergy));
        }

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(ConnectionString))
        {
            await context.Database.MigrateAsync(TestContext.CancellationToken);
        }

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(ConnectionString, userId))
        {
            Dictionary<Guid, CardioSession> stored = await context.CardioSessions.AsNoTracking()
                .ToDictionaryAsync(item => item.Id, TestContext.CancellationToken);
            Assert.AreEqual(UnitEnergyMethods.Imported, stored[imported].EnergyMethod);
            Assert.AreEqual(412m, stored[imported].EnergyKcal);
            Assert.AreEqual(UnitEnergyMethods.Manual, stored[manual].EnergyMethod);
            Assert.IsNull(stored[withoutEnergy].EnergyMethod);
            Assert.IsTrue(stored.Values.All(item => item.EnergyAlgorithm is null && item.Version == 2));
        }
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(ConnectionString, userId))
        {
            CardioSession methodOnly = CardioRow(Guid.NewGuid(), CardioActivityTypes.Walking, new DateTime(2026, 12, 4, 8, 0, 0, DateTimeKind.Utc), null);
            methodOnly.EnergyMethod = UnitEnergyMethods.Met;
            context.CardioSessions.Add(methodOnly);
            await Assert.ThrowsAsync<DbUpdateException>(() => context.SaveChangesAsync(TestContext.CancellationToken));
        }
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(ConnectionString, userId))
        {
            CardioSession unknown = CardioRow(Guid.NewGuid(), CardioActivityTypes.Walking, new DateTime(2026, 12, 5, 8, 0, 0, DateTimeKind.Utc), null);
            unknown.EnergyKcal = 100m;
            unknown.EnergyMethod = "guess";
            context.CardioSessions.Add(unknown);
            await Assert.ThrowsAsync<DbUpdateException>(() => context.SaveChangesAsync(TestContext.CancellationToken));
        }
    }

    [TestMethod]
    public async Task AddActivityAdjustmentLeavesStoredTargetVersionsOff()
    {
        const string previousMigration = "20261210065522_AddUnitEnergy";
        Guid userId = Guid.NewGuid();
        Guid scheduleId = Guid.NewGuid();
        Guid versionId = Guid.NewGuid();
        await using (AppDbContext previous = PostgreSqlTestFixture.CreateContext(ConnectionString))
        {
            await ((IInfrastructure<IServiceProvider>)previous).Instance.GetRequiredService<IMigrator>().MigrateAsync(previousMigration, TestContext.CancellationToken);
        }
        await using (NpgsqlConnection connection = new(ConnectionString))
        {
            await connection.OpenAsync(TestContext.CancellationToken);
            await ExecuteAsync(connection, """
                INSERT INTO "identity".users ("Id", "UserName", "NormalizedUserName", "Email", "NormalizedEmail", "EmailConfirmed", "PhoneNumberConfirmed", "TwoFactorEnabled", "LockoutEnabled", "AccessFailedCount", "IsActive", "SecurityStamp", "ConcurrencyStamp")
                VALUES (@user, 'targets@example.test', 'TARGETS@EXAMPLE.TEST', 'targets@example.test', 'TARGETS@EXAMPLE.TEST', FALSE, FALSE, FALSE, FALSE, 0, TRUE, 'stamp', 'stamp');
                INSERT INTO tracking.nutrition_target_schedules ("Id", "UserId", "CreatedAtUtc", "UpdatedAtUtc", "Version")
                VALUES (@schedule, @user, '2026-12-01T08:00:00Z', '2026-12-01T08:00:00Z', 1);
                INSERT INTO tracking.nutrition_target_versions ("Id", "UserId", "NutritionTargetScheduleId", "EffectiveFrom", "Kilocalories", "ProteinGrams", "CarbohydrateGrams", "FatGrams", "Origin")
                VALUES (@version, @user, @schedule, '2026-12-01', 2600, 180, 290, 80, 'Manual');
                """, ("user", userId), ("schedule", scheduleId), ("version", versionId));
        }

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(ConnectionString))
        {
            await context.Database.MigrateAsync(TestContext.CancellationToken);
        }

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(ConnectionString, userId))
        {
            NutritionTargetVersion stored = await context.NutritionTargetVersions.AsNoTracking()
                .SingleAsync(item => item.Id == versionId, TestContext.CancellationToken);
            Assert.IsFalse(stored.ActivityAdjustment);
            Assert.AreEqual(2600m, stored.Kilocalories);
        }
    }

    [TestMethod]
    public async Task AddTimedSetsKeepsStoredRepetitionsAndTheirTypeAndLimitsTheNewValues()
    {
        const string previousMigration = "20261225162119_AddDailyRecovery";
        Guid userId = Guid.NewGuid();
        Guid workoutId = Guid.NewGuid();
        Guid blockId = Guid.NewGuid();
        Guid setId = Guid.NewGuid();
        Guid plank = ExerciseCatalogSnapshot.Document.Entries.Single(item => item.Name == "Unterarmstütz (Plank)").Id;
        await using (AppDbContext previous = PostgreSqlTestFixture.CreateContext(ConnectionString))
        {
            await ((IInfrastructure<IServiceProvider>)previous).Instance.GetRequiredService<IMigrator>().MigrateAsync(previousMigration, TestContext.CancellationToken);
        }
        await using (NpgsqlConnection connection = new(ConnectionString))
        {
            await connection.OpenAsync(TestContext.CancellationToken);
            await ExecuteAsync(connection, """
                INSERT INTO "identity".users ("Id", "UserName", "NormalizedUserName", "Email", "NormalizedEmail", "EmailConfirmed", "PhoneNumberConfirmed", "TwoFactorEnabled", "LockoutEnabled", "AccessFailedCount", "IsActive", "SecurityStamp", "ConcurrencyStamp")
                VALUES (@user, 'plank@example.test', 'PLANK@EXAMPLE.TEST', 'plank@example.test', 'PLANK@EXAMPLE.TEST', FALSE, FALSE, FALSE, FALSE, 0, TRUE, 'stamp', 'stamp');
                INSERT INTO training.workouts ("Id", "UserId", "Title", "StartedAtUtc", "EndedAtUtc", "PreviousValueSource", "CreatedAtUtc", "UpdatedAtUtc", "Version")
                VALUES (@workout, @user, 'Rumpf', '2026-12-01T08:00:00Z', '2026-12-01T09:00:00Z', 'exercise', '2026-12-01T09:00:00Z', '2026-12-01T09:00:00Z', 3);
                INSERT INTO training.workout_exercises ("Id", "UserId", "WorkoutId", "SourceExerciseId", "ExerciseNameSnapshot", "ExerciseTypeSnapshot", "Position")
                VALUES (@block, @user, @workout, @plank, 'Unterarmstütz', 'bodyweightOnly', 0);
                INSERT INTO training.workout_sets ("Id", "UserId", "WorkoutId", "WorkoutExerciseId", "Position", "SetType", "Repetitions")
                VALUES (@set, @user, @workout, @block, 0, 'normal', 60);
                """, ("user", userId), ("workout", workoutId), ("block", blockId), ("plank", plank), ("set", setId));
        }

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(ConnectionString))
        {
            await context.Database.MigrateAsync(TestContext.CancellationToken);
        }

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(ConnectionString, userId))
        {
            Assert.AreEqual(ExerciseType.Duration, (await context.Exercises.SingleAsync(item => item.Id == plank, TestContext.CancellationToken)).ExerciseType);
            Assert.AreEqual(ExerciseType.BodyweightOnly, (await context.WorkoutExercises.SingleAsync(TestContext.CancellationToken)).ExerciseTypeSnapshot);
            WorkoutSet stored = await context.WorkoutSets.SingleAsync(TestContext.CancellationToken);
            Assert.AreEqual((60, (int?)null, (int?)null), (stored.Repetitions, stored.DurationSeconds, stored.DistanceMeters));
            Assert.AreEqual(3, (await context.Workouts.SingleAsync(TestContext.CancellationToken)).Version);
        }
        foreach ((int? seconds, int? meters) in new (int?, int?)[] { (0, null), (7201, null), (null, 0), (null, 10001) })
        {
            await using AppDbContext context = PostgreSqlTestFixture.CreateContext(ConnectionString, userId);
            WorkoutSet stored = await context.WorkoutSets.SingleAsync(TestContext.CancellationToken);
            stored.DurationSeconds = seconds;
            stored.DistanceMeters = meters;
            await Assert.ThrowsAsync<DbUpdateException>(() => context.SaveChangesAsync(TestContext.CancellationToken), $"{seconds} {meters}");
        }
    }

    [TestMethod]
    public async Task AddManualCardioKeepsStoredSessionsAndAcceptsLoggedOnesWithinTheHeartRateRange()
    {
        const string previousMigration = "20261210144644_AddTrainingSuggestionSettings";
        Guid userId = Guid.NewGuid();
        Guid imported = Guid.NewGuid();
        Guid recorded = Guid.NewGuid();
        await using (AppDbContext previous = PostgreSqlTestFixture.CreateContext(ConnectionString))
        {
            await ((IInfrastructure<IServiceProvider>)previous).Instance.GetRequiredService<IMigrator>().MigrateAsync(previousMigration, TestContext.CancellationToken);
        }
        await using (NpgsqlConnection connection = new(ConnectionString))
        {
            await connection.OpenAsync(TestContext.CancellationToken);
            await ExecuteAsync(connection, """
                INSERT INTO "identity".users ("Id", "UserName", "NormalizedUserName", "Email", "NormalizedEmail", "EmailConfirmed", "PhoneNumberConfirmed", "TwoFactorEnabled", "LockoutEnabled", "AccessFailedCount", "IsActive", "SecurityStamp", "ConcurrencyStamp")
                VALUES (@user, 'logged@example.test', 'LOGGED@EXAMPLE.TEST', 'logged@example.test', 'LOGGED@EXAMPLE.TEST', FALSE, FALSE, FALSE, FALSE, 0, TRUE, 'stamp', 'stamp');
                INSERT INTO training.cardio_sessions ("Id", "UserId", "ActivityType", "StartedAtUtc", "EndedAtUtc", "SampleIntervalSeconds", "HeartRateBpm", "RrIntervalsMs", "Source", "SourceName", "CreatedAtUtc", "UpdatedAtUtc", "Version")
                VALUES
                    (@imported, @user, 'Running', '2026-12-01T08:00:00Z', '2026-12-01T08:30:00Z', 5, '{130}', '{}', 'healthKit', 'Apple Watch', '2026-12-01T08:00:00Z', '2026-12-01T08:00:00Z', 2),
                    (@recorded, @user, 'IndoorCycling', '2026-12-02T08:00:00Z', '2026-12-02T08:30:00Z', 5, '{120}', '{}', NULL, NULL, '2026-12-02T08:00:00Z', '2026-12-02T08:00:00Z', 3);
                """, ("user", userId), ("imported", imported), ("recorded", recorded));
        }

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(ConnectionString))
        {
            await context.Database.MigrateAsync(TestContext.CancellationToken);
        }

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(ConnectionString, userId))
        {
            Dictionary<Guid, CardioSession> stored = await context.CardioSessions.AsNoTracking()
                .ToDictionaryAsync(item => item.Id, TestContext.CancellationToken);
            Assert.AreEqual((CardioSessionSources.HealthKit, "Apple Watch", 2L), (stored[imported].Source, stored[imported].SourceName, stored[imported].Version));
            Assert.AreEqual(((string?)null, 3L), (stored[recorded].Source, stored[recorded].Version));
            Assert.IsTrue(stored.Values.All(item => item.AverageHeartRateBpm is null));

            CardioSession lowest = CardioRow(Guid.NewGuid(), CardioActivityTypes.Running, new DateTime(2026, 12, 3, 8, 0, 0, DateTimeKind.Utc), null);
            lowest.Source = CardioSessionSources.Manual;
            lowest.AverageHeartRateBpm = 25;
            CardioSession highest = CardioRow(Guid.NewGuid(), CardioActivityTypes.Walking, new DateTime(2026, 12, 4, 8, 0, 0, DateTimeKind.Utc), null);
            highest.Source = CardioSessionSources.Manual;
            highest.AverageHeartRateBpm = 250;
            context.CardioSessions.AddRange(lowest, highest);
            await context.SaveChangesAsync(TestContext.CancellationToken);
        }
        foreach ((string? source, int? average) in new (string?, int?)[] { (CardioSessionSources.Manual, 24), (CardioSessionSources.Manual, 251), ("strava", null) })
        {
            await using AppDbContext context = PostgreSqlTestFixture.CreateContext(ConnectionString, userId);
            CardioSession invalid = CardioRow(Guid.NewGuid(), CardioActivityTypes.Running, new DateTime(2026, 12, 5, 8, 0, 0, DateTimeKind.Utc), null);
            invalid.Source = source;
            invalid.AverageHeartRateBpm = average;
            context.CardioSessions.Add(invalid);
            await Assert.ThrowsAsync<DbUpdateException>(() => context.SaveChangesAsync(TestContext.CancellationToken), $"{source} {average}");
        }
    }

    private static async Task ExecuteAsync(NpgsqlConnection connection, string sql, params (string Name, Guid Value)[] parameters)
    {
        await using var command = new NpgsqlCommand(sql, connection);
        foreach ((string name, Guid value) in parameters) command.Parameters.AddWithValue(name, value);
        await command.ExecuteNonQueryAsync();
    }

    private static async Task<long> ScalarAsync(NpgsqlConnection connection, string sql)
    {
        await using var command = new NpgsqlCommand(sql, connection);
        return Convert.ToInt64(await command.ExecuteScalarAsync(), CultureInfo.InvariantCulture);
    }

    private async Task<string[]> ReadSchemasAsync()
    {
        await using var connection = new NpgsqlConnection(ConnectionString);
        await connection.OpenAsync(TestContext.CancellationToken);
        const string query =
            "SELECT schema_name FROM information_schema.schemata " +
            "WHERE schema_name = ANY (@schemas) ORDER BY schema_name";
        await using var command = new NpgsqlCommand(query, connection);
        command.Parameters.AddWithValue("schemas", DatabaseSchemas.All.ToArray());
        await using NpgsqlDataReader reader = await command.ExecuteReaderAsync(TestContext.CancellationToken);
        var schemas = new List<string>();
        while (await reader.ReadAsync(TestContext.CancellationToken))
        {
            schemas.Add(reader.GetString(0));
        }

        return schemas.ToArray();
    }
}
