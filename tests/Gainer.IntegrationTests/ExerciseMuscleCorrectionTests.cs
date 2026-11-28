using System.Text.Json;
using Gainer.Api.Composition;
using Gainer.Api.Operations;
using Gainer.Api.Security;
using Gainer.Contracts.Sync;
using Gainer.Core.Mutations;
using Gainer.Core.Security;
using Gainer.Core.Sync;
using Gainer.Core.Training;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.TestHost;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;

namespace Gainer.IntegrationTests;

/// <summary>
/// The one-shot muscle correction runs through the custom-exercise update and the change feed like a sync push:
/// the version rises, the devices pull the change and a device on the old version cannot overwrite it.
/// </summary>
[TestClass]
[DoNotParallelize]
public sealed class ExerciseMuscleCorrectionTests
{
    private const string Owner = "owner@example.test";
    private const string Other = "other@example.test";
    private const string Exercise = "Latzug";

    private static readonly string[] Traps = ["traps"];
    private static readonly string[] Lats = ["lats"];
    private static readonly string[] BicepsAndForearms = ["biceps", "forearms"];
    private static readonly string[] NoMuscles = [];
    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);
    private static PostgreSqlTestFixture? fixture;
    private readonly List<string> temporaryPaths = [];

    public TestContext TestContext { get; set; } = null!;

    private static PostgreSqlTestFixture Fixture =>
        fixture ?? throw new InvalidOperationException("The PostgreSQL fixture has not started.");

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

    [TestCleanup]
    public void DeleteTemporaryFiles()
    {
        foreach (string path in temporaryPaths.Where(Directory.Exists))
        {
            Directory.Delete(path, recursive: true);
        }
    }

    [TestMethod]
    public async Task DryRunReportsTheChangeWithoutWritingAnything()
    {
        await using Scenario scenario = await CreateScenarioAsync();

        (int exitCode, string output) = await RunAsync(scenario, Payload(Owner, apply: false));

        Assert.AreEqual(0, exitCode, output);
        Assert.Contains("Mode: dry run", output);
        Assert.Contains("[matched] Latzug: primary [traps] -> [lats]; secondary [] -> [biceps, forearms]", output);
        Assert.Contains("Dry run: nothing was written.", output);
        Assert.IsFalse(output.Contains(Owner, StringComparison.Ordinal), output);
        await using AppDbContext check = PostgreSqlTestFixture.CreateContext(scenario.ConnectionString, scenario.OwnerId);
        Exercise stored = await check.Exercises.SingleAsync(item => item.Id == scenario.OwnerExerciseId, TestContext.CancellationToken);
        Assert.AreEqual(1, stored.Version);
        Assert.AreSequenceEqual(Traps, stored.PrimaryMuscles);
        Assert.AreEqual(1, (await check.UserSyncStates.SingleAsync(TestContext.CancellationToken)).CurrentRevision);
    }

    [TestMethod]
    public async Task ApplyUpdatesOnlyTheOwnExerciseAndCapturesItInTheChangeFeed()
    {
        await using Scenario scenario = await CreateScenarioAsync();

        (int exitCode, string output) = await RunAsync(scenario, Payload(Owner, apply: true));

        Assert.AreEqual(0, exitCode, output);
        Assert.Contains("Applied in change-feed revision 2.", output);
        Assert.IsFalse(output.Contains(Owner, StringComparison.Ordinal), output);
        await using (AppDbContext check = PostgreSqlTestFixture.CreateContext(scenario.ConnectionString, scenario.OwnerId))
        {
            Exercise stored = await check.Exercises.SingleAsync(item => item.Id == scenario.OwnerExerciseId, TestContext.CancellationToken);
            Assert.AreEqual(2, stored.Version);
            Assert.AreSequenceEqual(Lats, stored.PrimaryMuscles);
            Assert.AreSequenceEqual(BicepsAndForearms, stored.SecondaryMuscles);
            Assert.AreEqual("Kabelzug", stored.Equipment);

            SyncChangeFeedPage page = await new SyncChangeFeed(check).GetAsync(1, 50, SyncProtocol.CurrentVersion, TestContext.CancellationToken);
            SyncFeedBatch batch = page.Batches.Single();
            Assert.AreEqual(2, batch.Revision);
            Assert.IsNull(batch.OriginMutationId);
            SyncFeedChange change = batch.Changes.Single();
            Assert.AreEqual(nameof(ResourceKind.CustomExercise), change.ResourceType);
            Assert.AreEqual(scenario.OwnerExerciseId, change.ResourceId);
            Assert.AreEqual(2, change.Version);
            JsonElement values = change.Snapshot!.Value.GetProperty("values");
            Assert.AreEqual("lats", values.GetProperty("primaryMuscles")[0].GetString());
            Assert.AreEqual("Kabelzug", values.GetProperty("equipment").GetString());
        }

        await using (AppDbContext other = PostgreSqlTestFixture.CreateContext(scenario.ConnectionString, scenario.OtherId))
        {
            Exercise foreign = await other.Exercises.SingleAsync(item => item.Id == scenario.OtherExerciseId, TestContext.CancellationToken);
            Assert.AreEqual(1, foreign.Version);
            Assert.AreSequenceEqual(Traps, foreign.PrimaryMuscles);
            Assert.AreEqual(1, (await other.UserSyncStates.SingleAsync(TestContext.CancellationToken)).CurrentRevision);
        }

        // A device still on version 1 is rejected with the server's version and cannot overwrite the correction.
        SyncMutationConflictException stale = await Assert.ThrowsAsync<SyncMutationConflictException>(() => ProcessAsync(
            scenario.ConnectionString, scenario.OwnerId, UpdateCommand(scenario.OwnerClientId, 2, scenario.OwnerExerciseId, 1)));
        Assert.AreEqual("stale_base_version", stale.Code);
        Assert.AreEqual(2, stale.ServerVersion);

        (int secondExit, string secondOutput) = await RunAsync(scenario, Payload(Owner, apply: true));
        Assert.AreEqual(0, secondExit, secondOutput);
        Assert.Contains("[unchanged] Latzug", secondOutput);
        Assert.Contains("Nothing to change.", secondOutput);
    }

    [TestMethod]
    public async Task UnmatchedNameFailsAnApplyingRunAndWritesNothing()
    {
        await using Scenario scenario = await CreateScenarioAsync();
        string payload = JsonSerializer.Serialize(new
        {
            email = Owner,
            apply = true,
            changes = new object[]
            {
                new { name = Exercise, primary = Lats, secondary = NoMuscles },
                new { name = "Klimmzug", primary = Lats, secondary = NoMuscles },
            },
        });

        (int exitCode, string output) = await RunAsync(scenario, payload);

        Assert.AreEqual(1, exitCode, output);
        Assert.Contains("[unmatched] Klimmzug", output);
        await using AppDbContext check = PostgreSqlTestFixture.CreateContext(scenario.ConnectionString, scenario.OwnerId);
        Assert.AreEqual(1, (await check.Exercises.SingleAsync(item => item.Id == scenario.OwnerExerciseId, TestContext.CancellationToken)).Version);
        Assert.AreEqual(1, (await check.UserSyncStates.SingleAsync(TestContext.CancellationToken)).CurrentRevision);
    }

    [TestMethod]
    [DataRow("")]
    [DataRow("{\"email\":\"owner@example.test\",\"changes\":[{\"name\":\"Latzug\",\"primay\":[\"lats\"],\"secondary\":[]}]}")]
    [DataRow("{\"email\":\"owner@example.test\",\"changes\":[]}")]
    [DataRow("{\"email\":\"not-an-email\",\"changes\":[{\"name\":\"Latzug\",\"primary\":[\"lats\"],\"secondary\":[]}]}")]
    [DataRow("{\"email\":\"owner@example.test\",\"changes\":[{\"name\":\"Latzug\",\"primary\":[\"lats\"],\"secondary\":[\"lats\"]}]}")]
    [DataRow("{\"email\":\"nobody@example.test\",\"changes\":[{\"name\":\"Latzug\",\"primary\":[\"lats\"],\"secondary\":[]}]}")]
    [DataRow("{\"email\":")]
    public async Task InvalidPayloadsFailWithoutLeakingTheEmail(string payload)
    {
        await using Scenario scenario = await CreateScenarioAsync();

        (int exitCode, string output) = await RunAsync(scenario, payload);

        Assert.AreEqual(1, exitCode, output);
        Assert.IsFalse(output.Contains("@example.test", StringComparison.Ordinal), output);
    }

    private async Task<(int ExitCode, string Output)> RunAsync(Scenario scenario, string payload)
    {
        await using AsyncServiceScope scope = scenario.App.Services.CreateAsyncScope();
        ExerciseMuscleCorrectionRunner runner = scope.ServiceProvider.GetRequiredService<ExerciseMuscleCorrectionRunner>();
        await using var output = new StringWriter();
        int exitCode = await runner.RunAsync(payload, output, TestContext.CancellationToken);
        return (exitCode, output.ToString());
    }

    private static string Payload(string email, bool apply) => JsonSerializer.Serialize(new
    {
        email,
        apply,
        changes = new[] { new { name = " latzug ", primary = Lats, secondary = BicepsAndForearms } },
    });

    private async Task<Scenario> CreateScenarioAsync()
    {
        string connectionString = await Fixture.CreateIsolatedDatabaseAsync();
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString))
        {
            await context.Database.MigrateAsync(TestContext.CancellationToken);
        }

        WebApplication app = CreateApplication(connectionString);
        Guid ownerId = await CreateUserAsync(app, Owner);
        Guid otherId = await CreateUserAsync(app, Other);
        Guid ownerClient = await RegisterActiveClientAsync(connectionString, ownerId);
        Guid otherClient = await RegisterActiveClientAsync(connectionString, otherId);
        Guid ownerExercise = Guid.NewGuid();
        Guid otherExercise = Guid.NewGuid();
        await ProcessAsync(connectionString, ownerId, CreateCommand(ownerClient, ownerExercise));
        await ProcessAsync(connectionString, otherId, CreateCommand(otherClient, otherExercise));
        return new Scenario(app, connectionString, ownerId, otherId, ownerClient, ownerExercise, otherExercise);
    }

    private WebApplication CreateApplication(string connectionString)
    {
        string keyRingPath = Path.Combine(Path.GetTempPath(), $"gainer-muscle-fix-keys-{Guid.NewGuid():N}");
        temporaryPaths.Add(keyRingPath);
        var builder = WebApplication.CreateBuilder();
        builder.Logging.ClearProviders();
        builder.WebHost.UseTestServer();
        builder.Configuration["ConnectionStrings:gainer-db"] = connectionString;
        builder.Configuration[GainerIdentityOptions.DataProtectionKeysPathConfigurationKey] = keyRingPath;
        builder.AddGainerApi();
        builder.AddGainerPersistence();
        builder.AddGainerIdentity();
        return builder.Build();
    }

    private static async Task<Guid> CreateUserAsync(WebApplication app, string email)
    {
        await using AsyncServiceScope scope = app.Services.CreateAsyncScope();
        UserManager<AppUser> users = scope.ServiceProvider.GetRequiredService<UserManager<AppUser>>();
        var user = new AppUser { Id = Guid.NewGuid(), UserName = email, Email = email, EmailConfirmed = true, IsActive = true };
        IdentityResult result = await users.CreateAsync(user);
        Assert.IsTrue(result.Succeeded);
        return user.Id;
    }

    private static async Task<Guid> RegisterActiveClientAsync(string connectionString, Guid userId)
    {
        Guid clientId = Guid.NewGuid();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        context.SyncClients.Add(new SyncClient
        {
            Id = clientId,
            DisplayName = "Test phone",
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
        return clientId;
    }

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

    private static ProcessSyncMutationCommand CreateCommand(Guid clientId, Guid exerciseId) => Command(
        clientId, 1, "createCustomExercise", exerciseId, 0, new { exerciseId, values = Values() });

    private static ProcessSyncMutationCommand UpdateCommand(Guid clientId, long sequence, Guid exerciseId, long baseVersion) => Command(
        clientId, sequence, "updateCustomExercise", exerciseId, baseVersion, new { exerciseId, baseVersion, values = Values() });

    private static CustomExerciseValues Values() => new(
        Exercise,
        "strength",
        Equipment: "Kabelzug",
        PrimaryMuscles: ["traps"],
        SecondaryMuscles: []);

    private static ProcessSyncMutationCommand Command(
        Guid clientId,
        long sequence,
        string operation,
        Guid exerciseId,
        long baseVersion,
        object payload) => new(
        Guid.NewGuid(),
        new CanonicalMutationContent(
            SyncProtocol.CurrentVersion,
            clientId,
            sequence,
            operation,
            [new CanonicalResourceVersion(nameof(ResourceKind.CustomExercise), exerciseId, baseVersion)],
            null,
            JsonSerializer.SerializeToElement(payload, JsonOptions)));

    private sealed record Scenario(
        WebApplication App,
        string ConnectionString,
        Guid OwnerId,
        Guid OtherId,
        Guid OwnerClientId,
        Guid OwnerExerciseId,
        Guid OtherExerciseId) : IAsyncDisposable
    {
        public ValueTask DisposeAsync() => App.DisposeAsync();
    }

    private sealed record TestUserContext(Guid Value) : IUserContext
    {
        Guid? IUserContext.UserId => Value;
    }
}
