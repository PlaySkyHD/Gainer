using System.Text.Json;
using Gainer.Core.Mutations;
using Gainer.Core.Security;
using Gainer.Core.Sync;
using Gainer.Core.Training;
using Gainer.Infrastructure.Catalog;
using Gainer.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace Gainer.IntegrationTests;

[TestClass]
[DoNotParallelize]
public sealed class ExerciseCatalogSyncPersistenceTests
{
    public TestContext TestContext { get; set; } = null!;

    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);
    private static PostgreSqlTestFixture? fixture;
    private static PostgreSqlTestFixture Fixture => fixture
        ?? throw new InvalidOperationException("The PostgreSQL fixture has not started.");

    [ClassInitialize]
    public static async Task StartAsync(TestContext context)
    {
        _ = context;
        fixture = new PostgreSqlTestFixture();
        await fixture.StartAsync();
    }

    [ClassCleanup]
    public static async Task StopAsync()
    {
        if (fixture is not null) await fixture.DisposeAsync();
    }

    [TestMethod]
    public async Task CustomExerciseWithTypeAndFactorsIsCreatedUpdatedAndReplacedAsAWhole()
    {
        (string connectionString, Guid userId, _) = await CreateDatabaseAsync();
        Guid clientId = Guid.NewGuid();
        await RegisterActiveClientAsync(connectionString, userId, clientId);
        Guid exerciseId = Guid.NewGuid();

        ProcessedSyncMutationResult created = await ProcessAsync(connectionString, userId, Command(
            Guid.NewGuid(), clientId, 1, "createCustomExercise", "CustomExercise", exerciseId, 0,
            new { exerciseId, values = Values("Assisted Pull-Up", "assisted", bodyweight: 0.9m, weight: 1.5m) }));
        CustomExerciseSnapshot createdSnapshot = (CustomExerciseSnapshot)created.Changes.Single().Snapshot!;
        Assert.AreEqual("assisted", createdSnapshot.Values.ExerciseType);
        Assert.AreEqual(0.9m, createdSnapshot.Values.BodyweightFactor);
        Assert.AreEqual(1.5m, createdSnapshot.Values.WeightFactor);

        ProcessedSyncMutationResult updated = await ProcessAsync(connectionString, userId, Command(
            Guid.NewGuid(), clientId, 2, "updateCustomExercise", "CustomExercise", exerciseId, 1,
            new { exerciseId, baseVersion = 1, values = Values("Assisted Pull-Up", "Strength", notes: "Band") }));
        CustomExerciseSnapshot updatedSnapshot = (CustomExerciseSnapshot)updated.Changes.Single().Snapshot!;
        Assert.AreEqual(2, updatedSnapshot.Version);
        Assert.AreEqual("strength", updatedSnapshot.Values.ExerciseType);
        Assert.AreEqual("Band", updatedSnapshot.Values.Notes);
        Assert.IsNull(updatedSnapshot.Values.BodyweightFactor);
    }

    [TestMethod]
    public async Task LegacyCategoryIdsInACustomExercisePayloadAreIgnored()
    {
        (string connectionString, Guid userId, _) = await CreateDatabaseAsync();
        Guid clientId = Guid.NewGuid();
        await RegisterActiveClientAsync(connectionString, userId, clientId);
        Guid exerciseId = Guid.NewGuid();

        ProcessedSyncMutationResult created = await ProcessAsync(connectionString, userId, Command(
            Guid.NewGuid(), clientId, 1, "createCustomExercise", "CustomExercise", exerciseId, 0,
            new { exerciseId, values = new { name = "Landmine Press", exerciseType = "strength", categoryIds = new[] { Guid.NewGuid() } } }));

        Assert.AreEqual("Landmine Press", ((CustomExerciseSnapshot)created.Changes.Single().Snapshot!).Values.Name);
        await using AppDbContext check = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        string snapshot = await check.ChangeItems.Select(item => item.SnapshotJson!).SingleAsync(TestContext.CancellationToken);
        Assert.DoesNotContain("categoryIds", snapshot);
    }

    [TestMethod]
    public async Task ProtocolFourClientsCannotSendCustomExercisesOrCategories()
    {
        (string connectionString, Guid userId, _) = await CreateDatabaseAsync();
        Guid clientId = Guid.NewGuid();
        await RegisterActiveClientAsync(connectionString, userId, clientId);
        Guid exerciseId = Guid.NewGuid();
        Guid categoryId = Guid.NewGuid();
        const int protocolFour = SyncResourceProtocol.ProtocolFour;

        SyncUpgradeRequiredException exercise = await Assert.ThrowsAsync<SyncUpgradeRequiredException>(() =>
            ProcessAsync(connectionString, userId, Command(
                Guid.NewGuid(), clientId, 1, "createCustomExercise", "CustomExercise", exerciseId, 0,
                new { exerciseId, values = new { name = "Old", exerciseType = "strength", categoryIds = Array.Empty<Guid>() } },
                protocolFour)));
        SyncUpgradeRequiredException category = await Assert.ThrowsAsync<SyncUpgradeRequiredException>(() =>
            ProcessAsync(connectionString, userId, Command(
                Guid.NewGuid(), clientId, 1, "createExerciseCategory", "ExerciseCategory", categoryId, 0,
                new { categoryId, name = "Reha" }, protocolFour)));
        SyncMutationValidationException removed = await Assert.ThrowsAsync<SyncMutationValidationException>(() =>
            ProcessAsync(connectionString, userId, Command(
                Guid.NewGuid(), clientId, 1, "createExerciseCategory", "ExerciseCategory", categoryId, 0,
                new { categoryId, name = "Reha" })));

        Assert.AreEqual("upgrade_required", exercise.Code);
        Assert.AreEqual("upgrade_required", category.Code);
        Assert.AreEqual("unsupported_operation", removed.Code);
        await using AppDbContext check = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        Assert.AreEqual(0, await check.ProcessedMutations.CountAsync(TestContext.CancellationToken));
        Assert.AreEqual(0, await check.Exercises.CountAsync(item => item.OwnerUserId == userId, TestContext.CancellationToken));
    }

    [TestMethod]
    public async Task AccountWithACustomExerciseRequiresProtocolFiveToRegisterAndPull()
    {
        (string connectionString, Guid userId, Guid otherUser) = await CreateDatabaseAsync();
        Guid clientId = Guid.NewGuid();
        await RegisterActiveClientAsync(connectionString, userId, clientId);
        Guid exerciseId = Guid.NewGuid();
        await ProcessAsync(connectionString, userId, Command(
            Guid.NewGuid(), clientId, 1, "createCustomExercise", "CustomExercise", exerciseId, 0,
            new { exerciseId, values = Values("Mine", "strength") }));
        const int protocolFour = SyncResourceProtocol.ProtocolFour;

        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        SyncChangeFeedPage old = await new SyncChangeFeed(context).GetAsync(0, 10, protocolFour, TestContext.CancellationToken);
        Assert.IsTrue(old.UpgradeRequired);
        Assert.IsEmpty(old.Batches);
        Assert.AreEqual(0, old.NextCursor);
        SyncChangeFeedPage current = await new SyncChangeFeed(context).GetAsync(
            0, 10, SyncResourceProtocol.ProtocolFive, TestContext.CancellationToken);
        Assert.IsFalse(current.UpgradeRequired);
        Assert.AreEqual(exerciseId, current.Batches.Single().Changes.Single().ResourceId);

        SyncUpgradeRequiredException upgrade = await Assert.ThrowsAsync<SyncUpgradeRequiredException>(() =>
            new SyncClientRegistry(context, new TestUserContext(userId), TimeProvider.System).RegisterAsync(
                new RegisterSyncClientCommand(Guid.NewGuid(), "Old phone", protocolFour, false),
                TestContext.CancellationToken));
        Assert.AreEqual("upgrade_required", upgrade.Code);

        await using AppDbContext other = PostgreSqlTestFixture.CreateContext(connectionString, otherUser);
        RegisteredSyncClient foreign = await new SyncClientRegistry(other, new TestUserContext(otherUser), TimeProvider.System)
            .RegisterAsync(new RegisterSyncClientCommand(Guid.NewGuid(), "Other account", protocolFour, false), TestContext.CancellationToken);
        Assert.AreEqual(protocolFour, foreign.ProtocolVersion);
    }

    [TestMethod]
    public async Task UnknownTypeAndInvalidFactorsAreReportedAgainstTheirFields()
    {
        (string connectionString, Guid userId, _) = await CreateDatabaseAsync();
        Guid clientId = Guid.NewGuid();
        await RegisterActiveClientAsync(connectionString, userId, clientId);
        Guid exerciseId = Guid.NewGuid();

        CustomExerciseValidationException unknown = await Assert.ThrowsAsync<CustomExerciseValidationException>(() =>
            ProcessAsync(connectionString, userId, Command(
                Guid.NewGuid(), clientId, 1, "createCustomExercise", "CustomExercise", exerciseId, 0,
                new { exerciseId, values = Values("Cardio", "cardio") })));
        Assert.IsTrue(unknown.Errors.ContainsKey(nameof(CustomExerciseValues.ExerciseType)));
        Assert.IsFalse(unknown.Errors.ContainsKey(nameof(CustomExerciseValues.Name)));

        CustomExerciseValidationException factors = await Assert.ThrowsAsync<CustomExerciseValidationException>(() =>
            ProcessAsync(connectionString, userId, Command(
                Guid.NewGuid(), clientId, 2, "createCustomExercise", "CustomExercise", exerciseId, 0,
                new { exerciseId, values = Values("Factors", "strength", bodyweight: 1.01m, weight: 0m) })));
        Assert.IsTrue(factors.Errors.ContainsKey(nameof(CustomExerciseValues.BodyweightFactor)));
        Assert.IsTrue(factors.Errors.ContainsKey(nameof(CustomExerciseValues.WeightFactor)));

        await using AppDbContext check = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        Assert.AreEqual(0, await check.Exercises.CountAsync(item => item.OwnerUserId == userId, TestContext.CancellationToken));
    }

    [TestMethod]
    public async Task RepeatedCustomExerciseMutationIdHasNoDoubleEffect()
    {
        (string connectionString, Guid userId, _) = await CreateDatabaseAsync();
        Guid clientId = Guid.NewGuid();
        await RegisterActiveClientAsync(connectionString, userId, clientId);
        Guid mutationId = Guid.NewGuid();
        Guid exerciseId = Guid.NewGuid();
        ProcessSyncMutationCommand command = Command(
            mutationId, clientId, 1, "createCustomExercise", "CustomExercise", exerciseId, 0,
            new { exerciseId, values = Values("Once", "strength") });

        ProcessedSyncMutationResult first = await ProcessAsync(connectionString, userId, command);
        ProcessedSyncMutationResult second = await ProcessAsync(connectionString, userId, command);

        Assert.IsFalse(first.Replayed);
        Assert.IsTrue(second.Replayed);
        await using AppDbContext check = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        Assert.AreEqual(1, await check.Exercises.CountAsync(item => item.OwnerUserId == userId, TestContext.CancellationToken));
        Assert.AreEqual(1, await check.ChangeBatches.CountAsync(TestContext.CancellationToken));
    }

    [TestMethod]
    public async Task InterceptorRejectsChangesToBaseAndForeignExercises()
    {
        (string connectionString, Guid owner, Guid other) = await CreateDatabaseAsync();
        Guid ownerClient = Guid.NewGuid();
        await RegisterActiveClientAsync(connectionString, owner, ownerClient);
        Guid ownerExercise = Guid.NewGuid();
        Guid baseExercise = ExerciseCatalogSnapshot.Document.Entries[0].Id;
        await ProcessAsync(connectionString, owner, Command(
            Guid.NewGuid(), ownerClient, 1, "createCustomExercise", "CustomExercise", ownerExercise, 0,
            new { exerciseId = ownerExercise, values = Values("Mine", "strength") }));

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            Exercise catalog = await context.Exercises.SingleAsync(item => item.Id == baseExercise, TestContext.CancellationToken);
            catalog.Name = "Changed";
            await Assert.ThrowsAsync<BaseExerciseImmutableException>(() => context.SaveChangesAsync(TestContext.CancellationToken));
        }
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, other))
        {
            Exercise foreign = await context.Exercises.IgnoreQueryFilters()
                .SingleAsync(item => item.Id == ownerExercise, TestContext.CancellationToken);
            foreign.Name = "Taken";
            await Assert.ThrowsAsync<UserIsolationViolationException>(() => context.SaveChangesAsync(TestContext.CancellationToken));
        }
    }

    [TestMethod]
    public async Task ExerciseCatalogResponseContainsBaseAndOwnItemsOnlyForTheAuthenticatedUser()
    {
        (string connectionString, Guid owner, Guid other) = await CreateDatabaseAsync();
        Guid ownerClient = Guid.NewGuid();
        Guid otherClient = Guid.NewGuid();
        await RegisterActiveClientAsync(connectionString, owner, ownerClient);
        await RegisterActiveClientAsync(connectionString, other, otherClient);
        Guid ownerExercise = Guid.NewGuid();
        Guid otherExercise = Guid.NewGuid();
        await ProcessAsync(connectionString, owner, Command(
            Guid.NewGuid(), ownerClient, 1, "createCustomExercise", "CustomExercise", ownerExercise, 0,
            new { exerciseId = ownerExercise, values = Values("Owner Movement", "assisted", bodyweight: 0.5m, notes: "Band") }));
        await ProcessAsync(connectionString, other, Command(
            Guid.NewGuid(), otherClient, 1, "createCustomExercise", "CustomExercise", otherExercise, 0,
            new { exerciseId = otherExercise, values = Values("Other Movement", "strength") }));

        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner);
        var controller = new Gainer.Api.Controllers.ExerciseCatalogController(new ExerciseCatalogQueries(context, new TestUserContext(owner)));
        // The base catalog has more than one page; search for the custom exercises by name.
        var result = (Microsoft.AspNetCore.Mvc.OkObjectResult)(await controller.Search("Movement", null, null, null, 0, 100, TestContext.CancellationToken)).Result!;
        var response = (Gainer.Contracts.Training.ExerciseCatalogResponse)result.Value!;
        var basePage = (Microsoft.AspNetCore.Mvc.OkObjectResult)(await controller.Search(null, null, null, null, 0, 100, TestContext.CancellationToken)).Result!;
        var baseResponse = (Gainer.Contracts.Training.ExerciseCatalogResponse)basePage.Value!;

        Assert.DoesNotContain(item => item.Name == "Other Movement", response.Items);
        Gainer.Contracts.Training.ExerciseCatalogItemResponse mine = response.Items.Single(item => item.Name == "Owner Movement");
        Assert.AreEqual("assisted", mine.ExerciseType);
        Assert.AreEqual("Band", mine.Notes);
        Assert.AreEqual(0.5m, mine.BodyweightFactor);
        Assert.Contains(item => !item.IsCustom && item.PrimaryMuscles.Count > 0, baseResponse.Items);
        string json = JsonSerializer.Serialize(baseResponse, JsonOptions);
        Assert.DoesNotContain("categor", json, StringComparison.OrdinalIgnoreCase);

        await using AppDbContext otherContext = PostgreSqlTestFixture.CreateContext(connectionString, other);
        var otherController = new Gainer.Api.Controllers.ExerciseCatalogController(new ExerciseCatalogQueries(otherContext, new TestUserContext(other)));
        var otherResult = (Microsoft.AspNetCore.Mvc.OkObjectResult)(await otherController.Search("Movement", null, null, null, 0, 100, TestContext.CancellationToken)).Result!;
        var otherResponse = (Gainer.Contracts.Training.ExerciseCatalogResponse)otherResult.Value!;
        Assert.DoesNotContain(item => item.Name == "Owner Movement", otherResponse.Items);
    }

    private static CustomExerciseValues Values(
        string name,
        string exerciseType,
        decimal? bodyweight = null,
        decimal? weight = null,
        string? notes = null) =>
        new(name, exerciseType, Notes: notes, BodyweightFactor: bodyweight, WeightFactor: weight);

    private static async Task<ProcessedSyncMutationResult> ProcessAsync(
        string connectionString,
        Guid userId,
        ProcessSyncMutationCommand command)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        var user = new TestUserContext(userId);
        var processor = new SyncMutationProcessor(
            context, user, new SyncMutationExecutor(context, user, TimeProvider.System), TimeProvider.System);
        return await processor.ProcessAsync(command);
    }

    private static ProcessSyncMutationCommand Command(
        Guid mutationId,
        Guid clientId,
        long sequence,
        string operation,
        string resourceType,
        Guid resourceId,
        long baseVersion,
        object payload,
        int protocolVersion = SyncResourceProtocol.CurrentVersion) =>
        new(
            mutationId,
            new CanonicalMutationContent(
                protocolVersion,
                clientId,
                sequence,
                operation,
                [new CanonicalResourceVersion(resourceType, resourceId, baseVersion)],
                null,
                JsonSerializer.SerializeToElement(payload, JsonOptions)));

    private static async Task<(string ConnectionString, Guid FirstUser, Guid SecondUser)> CreateDatabaseAsync()
    {
        string connectionString = await Fixture.CreateIsolatedDatabaseAsync();
        Guid first = Guid.NewGuid();
        Guid second = Guid.NewGuid();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString);
        await context.Database.MigrateAsync();
        context.Users.AddRange(User(first), User(second));
        await context.SaveChangesAsync();
        return (connectionString, first, second);
    }

    private static async Task RegisterActiveClientAsync(string connectionString, Guid userId, Guid clientId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        context.SyncClients.Add(new SyncClient
        {
            Id = clientId,
            DisplayName = "Test browser",
            ProtocolVersion = 1,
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

    private sealed record TestUserContext(Guid Value) : IUserContext
    {
        Guid? IUserContext.UserId => Value;
    }
}
