using System.Text.Json;
using Gainer.Contracts.Sync;
using Gainer.Core.Mutations;
using Gainer.Core.Nutrition;
using Gainer.Core.Security;
using Gainer.Core.Sync;
using Gainer.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace Gainer.IntegrationTests;

/// <summary>Saved foods as a sync resource from protocol 13: create, change, archive, restore and conflicts.</summary>
[TestClass]
public sealed class SavedFoodSyncTests
{
    private const string ResourceType = "SavedFood";
    private const string Barcode = "4006040000001";
    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);
    private static readonly string[] SnapshotFields =
    [
        "savedFoodId", "origin", "sourceProvider", "sourceCode", "sourceRetrievedAtUtc", "valuesEditedByUser", "name",
        "brand", "category", "per100Grams", "portions", "barcodes", "status", "createdAtUtc", "updatedAtUtc", "version",
    ];
    private static readonly string[] PortionOrder = ["Glas", "Becher"];
    private static readonly DateTimeOffset ServerNow = new(2026, 12, 10, 9, 0, 0, TimeSpan.Zero);

    public TestContext TestContext { get; set; } = null!;

    [TestMethod]
    public async Task CreateChangeArchiveAndRestoreKeepTheOriginAndMarkChangedCatalogValues()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid phone = Guid.NewGuid();
        await RegisterAsync(connectionString, user, phone);
        Guid id = Guid.NewGuid();

        SavedFoodSnapshot created = await Apply(connectionString, user, phone, 1, Save(id, 0, Catalog()));
        Assert.AreEqual(1, created.Version);
        Assert.AreEqual(SavedFoodOrigin.OpenFoodFacts, created.Origin);
        Assert.IsFalse(created.ValuesEditedByUser);
        Assert.AreEqual("Becher", created.Portions.Single().Label);
        Assert.AreEqual(Barcode, created.Barcodes.Single());

        // Another device pulls the snapshot with the agreed field names; values per 100 g stay one object.
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            SyncChangeFeedPage feed = await new SyncChangeFeed(context).GetAsync(
                0, 50, SyncProtocol.CurrentVersion, TestContext.CancellationToken);
            SyncFeedChange change = feed.Batches.SelectMany(batch => batch.Changes).Single();
            Assert.AreEqual(ResourceType, change.ResourceType);
            JsonElement snapshot = change.Snapshot ?? throw new AssertFailedException("Snapshot missing.");
            CollectionAssert.IsSubsetOf(SnapshotFields, snapshot.EnumerateObject().Select(property => property.Name).ToArray());
            Assert.AreEqual("OpenFoodFacts", snapshot.GetProperty("origin").GetString());
            Assert.AreEqual("DairyEggs", snapshot.GetProperty("category").GetString());
            Assert.AreEqual("Active", snapshot.GetProperty("status").GetString());
            Assert.AreEqual(63m, snapshot.GetProperty("per100Grams").GetProperty("kilocalories").GetDecimal());
            Assert.AreEqual(JsonValueKind.Null, snapshot.GetProperty("per100Grams").GetProperty("saltGrams").ValueKind);
            Assert.AreEqual(150m, snapshot.GetProperty("portions")[0].GetProperty("grams").GetDecimal());
        }

        // Category, portions and barcodes do not count as changed values.
        SavedFoodSnapshot sorted = await Apply(connectionString, user, phone, 2, Save(id, 1, Catalog() with
        {
            Category = "Other",
            Portions = [new PortionPayload("Glas", 250m), new PortionPayload("Becher", 150m)],
            Barcodes = [Barcode, "4006040000002"],
        }));
        Assert.AreEqual(2, sorted.Version);
        Assert.IsFalse(sorted.ValuesEditedByUser);
        Assert.AreSequenceEqual(PortionOrder, sorted.Portions.Select(item => item.Label).ToArray());

        // A new name marks the catalog values as changed; the origin and source stay as created.
        SavedFoodSnapshot renamed = await Apply(connectionString, user, phone, 3, Save(id, 2, Catalog() with
        {
            Origin = "Own",
            SourceProvider = null,
            SourceRetrievedAtUtc = null,
            Name = "Skyr Natur",
        }));
        Assert.AreEqual(3, renamed.Version);
        Assert.IsTrue(renamed.ValuesEditedByUser);
        Assert.AreEqual(SavedFoodOrigin.OpenFoodFacts, renamed.Origin);
        Assert.AreEqual("Open Food Facts", renamed.SourceProvider);
        Assert.AreEqual(Barcode, renamed.Barcodes.Single());

        SavedFoodSnapshot archived = await Apply(connectionString, user, phone, 4, Archive(id, 3));
        Assert.AreEqual(SavedFoodStatus.Archived, archived.Status);
        Assert.AreEqual(4, archived.Version);

        // Saving an archived food restores it; the flag stays true.
        SavedFoodSnapshot restored = await Apply(connectionString, user, phone, 5, Save(id, 4, Catalog()));
        Assert.AreEqual(SavedFoodStatus.Active, restored.Status);
        Assert.AreEqual(5, restored.Version);
        Assert.IsTrue(restored.ValuesEditedByUser);

        await ExpectConflict(connectionString, user, phone, 6, Save(id, 3, Catalog()), "stale_base_version");
        await ExpectConflict(connectionString, user, phone, 6, Archive(id, 4), "stale_base_version");
        await ExpectConflict(connectionString, user, phone, 6, Save(Guid.NewGuid(), 2, Catalog()), "resource_not_found");
        await ExpectConflict(connectionString, user, phone, 6, Archive(Guid.NewGuid(), 1), "resource_not_found");
    }

    [TestMethod]
    public async Task ABarcodeOfAnotherActiveFoodIsAConflictNamingThatFood()
    {
        (string connectionString, Guid user, Guid other) = await CreateDatabaseAsync();
        Guid phone = Guid.NewGuid();
        Guid otherPhone = Guid.NewGuid();
        await RegisterAsync(connectionString, user, phone);
        await RegisterAsync(connectionString, other, otherPhone);
        Guid skyr = Guid.NewGuid();
        Guid quark = Guid.NewGuid();
        _ = await Apply(connectionString, user, phone, 1, Save(skyr, 0, Catalog()));

        SyncMutationConflictException taken = await ExpectConflict(connectionString, user, phone, 2,
            Save(quark, 0, Own("Quark") with { Barcodes = ["4006040000009", Barcode] }), "saved_food_barcode_taken");
        Assert.AreEqual(skyr, taken.Details["savedFoodId"]);
        Assert.AreEqual("Skyr", taken.Details["name"]);
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            Assert.AreEqual(1, await context.SavedFoods.CountAsync(TestContext.CancellationToken));
            Assert.AreEqual(1, await context.ChangeBatches.CountAsync(TestContext.CancellationToken));
        }

        // Another account may hold the same barcode.
        _ = await Apply(connectionString, other, otherPhone, 1, Save(Guid.NewGuid(), 0, Catalog()));

        // An archived food frees its barcode; restoring it then conflicts with the new holder.
        _ = await Apply(connectionString, user, phone, 2, Archive(skyr, 1));
        _ = await Apply(connectionString, user, phone, 3, Save(quark, 0, Own("Quark") with { Barcodes = [Barcode] }));
        SyncMutationConflictException restore = await ExpectConflict(
            connectionString, user, phone, 4, Save(skyr, 2, Catalog()), "saved_food_barcode_taken");
        Assert.AreEqual(quark, restore.Details["savedFoodId"]);
        Assert.AreEqual("Quark", restore.Details["name"]);

        // The archived food keeps its barcode and can be restored without it.
        SavedFoodSnapshot withoutBarcode = await Apply(connectionString, user, phone, 4, Save(skyr, 2, Catalog() with { Barcodes = [] }));
        Assert.AreEqual(SavedFoodStatus.Active, withoutBarcode.Status);
        Assert.IsEmpty(withoutBarcode.Barcodes);
    }

    [TestMethod]
    public async Task TheThousandFirstActiveFoodIsAConflictAndArchivedFoodsDoNotCount()
    {
        (string connectionString, Guid user, Guid other) = await CreateDatabaseAsync();
        Guid phone = Guid.NewGuid();
        await RegisterAsync(connectionString, user, phone);
        Guid archived = Guid.NewGuid();
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            context.SavedFoods.AddRange(Enumerable.Range(0, NutritionLimits.MaxSavedFoods - 1).Select(index => Stored(Guid.NewGuid(), $"Food {index}")));
            context.SavedFoods.Add(Stored(archived, "Archived", SavedFoodStatus.Archived));
            await context.SaveChangesAsync(TestContext.CancellationToken);
        }
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, other))
        {
            context.SavedFoods.AddRange(Enumerable.Range(0, 5).Select(index => Stored(Guid.NewGuid(), $"Other {index}")));
            await context.SaveChangesAsync(TestContext.CancellationToken);
        }

        Guid thousandth = Guid.NewGuid();
        _ = await Apply(connectionString, user, phone, 1, Save(thousandth, 0, Own("Number 1000")));
        await ExpectConflict(connectionString, user, phone, 2, Save(Guid.NewGuid(), 0, Own("Number 1001")), "saved_food_limit_reached");
        await ExpectConflict(connectionString, user, phone, 2, Save(archived, 1, Own("Archived")), "saved_food_limit_reached");

        // Changing an active food is still possible at the limit; archiving one frees a place.
        _ = await Apply(connectionString, user, phone, 2, Save(thousandth, 1, Own("Number 1000 changed")));
        _ = await Apply(connectionString, user, phone, 3, Archive(thousandth, 2));
        SavedFoodSnapshot back = await Apply(connectionString, user, phone, 4, Save(archived, 1, Own("Archived")));
        Assert.AreEqual(SavedFoodStatus.Active, back.Status);
    }

    [TestMethod]
    public async Task ReplayReturnsTheStoredResultWithoutANewVersion()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid phone = Guid.NewGuid();
        await RegisterAsync(connectionString, user, phone);
        Guid id = Guid.NewGuid();
        ProcessSyncMutationCommand save = For(Save(id, 0, Own("Haferflocken")), phone, 1);

        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        ProcessedSyncMutationResult first = await Processor(context, user).ProcessAsync(save, TestContext.CancellationToken);
        ProcessedSyncMutationResult again = await Processor(context, user).ProcessAsync(save, TestContext.CancellationToken);

        Assert.IsFalse(first.Replayed);
        Assert.IsTrue(again.Replayed);
        Assert.AreEqual(first.Revision, again.Revision);
        context.ChangeTracker.Clear();
        Assert.AreEqual(1, (await context.SavedFoods.SingleAsync(TestContext.CancellationToken)).Version);
        Assert.AreEqual(1, await context.ChangeBatches.CountAsync(TestContext.CancellationToken));
    }

    private static IEnumerable<object> InvalidPayloads(Guid id) =>
    [
        new { savedFoodId = id, baseVersion = 0, origin = "Own", name = "Skyr", per100Grams = new { kilocalories = 951 } },
        new { savedFoodId = id, baseVersion = 0, origin = "Own", name = "Skyr", per100Grams = new { kilocalories = 63, proteinGrams = 60, carbohydrateGrams = 46 } },
        new { savedFoodId = id, baseVersion = 0, origin = "Own", name = "Skyr", per100Grams = new { proteinGrams = 11 } },
        new { savedFoodId = id, baseVersion = 0, origin = "Own", name = " ", per100Grams = new { kilocalories = 63 } },
        new { savedFoodId = id, baseVersion = 0, origin = "Own", name = "Skyr", category = "Fruits", per100Grams = new { kilocalories = 63 } },
        new { savedFoodId = id, baseVersion = 0, origin = "own", name = "Skyr", per100Grams = new { kilocalories = 63 } },
        new { savedFoodId = id, baseVersion = 0, name = "Skyr", per100Grams = new { kilocalories = 63 } },
        new { savedFoodId = id, baseVersion = 0, origin = "OpenFoodFacts", name = "Skyr", per100Grams = new { kilocalories = 63 } },
        new { savedFoodId = id, baseVersion = 0, origin = "Own", name = "Skyr", per100Grams = new { kilocalories = 63 }, barcodes = new[] { "12" } },
        new { savedFoodId = id, baseVersion = 0, origin = "Own", name = "Skyr", per100Grams = new { kilocalories = 63 }, portions = new[] { new { label = "Becher", grams = 0 } } },
        new { savedFoodId = id, baseVersion = -1, origin = "Own", name = "Skyr", per100Grams = new { kilocalories = 63 } },
        new { baseVersion = 0, origin = "Own", name = "Skyr", per100Grams = new { kilocalories = 63 } },
        new { savedFoodId = id, baseVersion = 0, origin = "Own", name = "Skyr", per100Grams = new { kilocalories = true } },
    ];

    [TestMethod]
    public async Task InvalidPayloadsAreRejectedWithoutStoringAnything()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid phone = Guid.NewGuid();
        await RegisterAsync(connectionString, user, phone);
        Guid id = Guid.NewGuid();

        foreach (object payload in InvalidPayloads(id))
        {
            await ExpectInvalid(connectionString, user, phone, 1, Command("saveSavedFood", id, 0, payload));
        }
        await ExpectInvalid(connectionString, user, phone, 1,
            Command("archiveSavedFood", id, 0, new { savedFoodId = id, baseVersion = 0 }));

        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        Assert.AreEqual(0, await context.SavedFoods.CountAsync(TestContext.CancellationToken));
        Assert.AreEqual(0, await context.ChangeBatches.CountAsync(TestContext.CancellationToken));
    }

    [TestMethod]
    public async Task ProtocolTwelveAppsMustUpdateForSavedFoods()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid phone = Guid.NewGuid();
        await RegisterAsync(connectionString, user, phone);
        const int protocolTwelve = SyncProtocol.TrainingRestSettingsVersion;

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            ProcessSyncMutationCommand old = For(Save(Guid.NewGuid(), 0, Own("Skyr")), phone, 1);
            old = old with { Content = old.Content with { ProtocolVersion = protocolTwelve } };
            SyncUpgradeRequiredException rejected = await Assert.ThrowsAsync<SyncUpgradeRequiredException>(
                () => Processor(context, user).ProcessAsync(old, TestContext.CancellationToken));
            Assert.AreEqual("upgrade_required", rejected.Code);
            Assert.IsFalse((await new SyncChangeFeed(context).GetAsync(0, 50, protocolTwelve, TestContext.CancellationToken)).UpgradeRequired);
        }

        _ = await Apply(connectionString, user, phone, 1, Save(Guid.NewGuid(), 0, Own("Skyr")));

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            SyncChangeFeedPage old = await new SyncChangeFeed(context).GetAsync(0, 50, protocolTwelve, TestContext.CancellationToken);
            Assert.IsTrue(old.UpgradeRequired);
            Assert.IsEmpty(old.Batches);
            SyncChangeFeedPage current = await new SyncChangeFeed(context).GetAsync(
                0, 50, SyncProtocol.SavedFoodsVersion, TestContext.CancellationToken);
            Assert.IsFalse(current.UpgradeRequired);
            Assert.HasCount(1, current.Batches);
        }
    }

    [TestMethod]
    public async Task AccountsAreIsolatedAndExportAndDeletionIncludeTheFoods()
    {
        (string connectionString, Guid user, Guid other) = await CreateDatabaseAsync();
        Guid phone = Guid.NewGuid();
        Guid otherPhone = Guid.NewGuid();
        await RegisterAsync(connectionString, user, phone);
        await RegisterAsync(connectionString, other, otherPhone);
        Guid id = Guid.NewGuid();
        _ = await Apply(connectionString, user, phone, 1, Save(id, 0, Catalog()));
        _ = await Apply(connectionString, other, otherPhone, 1, Save(Guid.NewGuid(), 0, Own("Reis")));

        // The other account can neither change nor archive the food, nor take over its id.
        await ExpectConflict(connectionString, other, otherPhone, 2, Save(id, 1, Own("Fremd")), "resource_not_found");
        await ExpectConflict(connectionString, other, otherPhone, 2, Archive(id, 1), "resource_not_found");
        await ExpectInvalid(connectionString, other, otherPhone, 2, Save(id, 0, Own("Fremd")));

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            SavedFoodSnapshot own = (await new SavedFoodQueries(context).ListAsync(TestContext.CancellationToken)).Single();
            Assert.AreEqual("Skyr", own.Name);
            AccountDataExport export = await new AccountDataExportQuery(context).ExportAsync(TestContext.CancellationToken);
            AccountExportResource food = export.Resources.Single(item => item.ResourceType == ResourceType);
            Assert.AreEqual(id, food.ResourceId);
            Assert.AreEqual("Skyr", food.Snapshot.GetProperty("name").GetString());
            Assert.AreEqual(Barcode, food.Snapshot.GetProperty("barcodes")[0].GetString());
        }

        await using AppDbContext admin = PostgreSqlTestFixture.CreateContext(connectionString);
        admin.Users.Remove(await admin.Users.SingleAsync(item => item.Id == user, TestContext.CancellationToken));
        await admin.SaveChangesAsync(TestContext.CancellationToken);
        Assert.AreEqual(0, await admin.SavedFoods.IgnoreQueryFilters().CountAsync(item => item.UserId == user, TestContext.CancellationToken));
        Assert.AreEqual(0, await admin.SavedFoodPortions.IgnoreQueryFilters().CountAsync(item => item.UserId == user, TestContext.CancellationToken));
        Assert.AreEqual(0, await admin.SavedFoodBarcodes.IgnoreQueryFilters().CountAsync(item => item.UserId == user, TestContext.CancellationToken));
        Assert.AreEqual("Reis", (await admin.SavedFoods.IgnoreQueryFilters().SingleAsync(TestContext.CancellationToken)).Name);
    }

    private static SavePayload Catalog() => new("OpenFoodFacts", "Skyr")
    {
        SourceProvider = "Open Food Facts",
        SourceRetrievedAtUtc = new DateTime(2026, 12, 1, 8, 30, 0, DateTimeKind.Utc),
        Brand = "Arla",
        Category = "DairyEggs",
        Portions = [new PortionPayload("Becher", 150m)],
        Barcodes = [Barcode],
    };

    private static SavePayload Own(string name) => new("Own", name) { Category = "Other" };

    private static SavedFood Stored(Guid id, string name, SavedFoodStatus status = SavedFoodStatus.Active) => new()
    {
        Id = id,
        Origin = SavedFoodOrigin.Own,
        Name = name,
        Category = SavedFoodCategory.Other,
        KilocaloriesPer100Grams = 100m,
        Status = status,
        CreatedAtUtc = ServerNow.UtcDateTime,
        UpdatedAtUtc = ServerNow.UtcDateTime,
        Version = 1,
    };

    private static ProcessSyncMutationCommand Save(Guid id, long baseVersion, SavePayload values)
    {
        Dictionary<string, object?> payload = JsonSerializer.SerializeToElement(values, JsonOptions)
            .EnumerateObject()
            .ToDictionary(property => property.Name, property => (object?)property.Value.Clone(), StringComparer.Ordinal);
        payload["savedFoodId"] = id;
        payload["baseVersion"] = baseVersion;
        return Command("saveSavedFood", id, baseVersion, payload);
    }

    private static ProcessSyncMutationCommand Archive(Guid id, long baseVersion) =>
        Command("archiveSavedFood", id, baseVersion, new { savedFoodId = id, baseVersion });

    private static ProcessSyncMutationCommand Command(string operation, Guid id, long baseVersion, object payload) => new(
        Guid.NewGuid(),
        new CanonicalMutationContent(
            SyncProtocol.CurrentVersion,
            Guid.Empty,
            0,
            operation,
            [new CanonicalResourceVersion(ResourceType, id, baseVersion)],
            null,
            JsonSerializer.SerializeToElement(payload, JsonOptions)));

    private static ProcessSyncMutationCommand For(ProcessSyncMutationCommand command, Guid client, long sequence) =>
        command with { Content = command.Content with { ClientId = client, ClientSequence = sequence } };

    private static async Task<SavedFoodSnapshot> Apply(
        string connectionString, Guid user, Guid client, long sequence, ProcessSyncMutationCommand command)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        ProcessedSyncMutationResult result = await Processor(context, user).ProcessAsync(For(command, client, sequence));
        ExecutedSyncChange change = result.Changes.Single();
        Assert.IsFalse(change.IsTombstone);
        return (SavedFoodSnapshot)(change.Snapshot ?? throw new AssertFailedException("Snapshot missing."));
    }

    private static async Task<SyncMutationConflictException> ExpectConflict(
        string connectionString, Guid user, Guid client, long sequence, ProcessSyncMutationCommand command, string code)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        SyncMutationConflictException conflict = await Assert.ThrowsAsync<SyncMutationConflictException>(() =>
            Processor(context, user).ProcessAsync(For(command, client, sequence)));
        Assert.AreEqual(code, conflict.Code);
        return conflict;
    }

    private static async Task ExpectInvalid(
        string connectionString, Guid user, Guid client, long sequence, ProcessSyncMutationCommand command)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        SyncMutationValidationException invalid = await Assert.ThrowsAsync<SyncMutationValidationException>(() =>
            Processor(context, user).ProcessAsync(For(command, client, sequence)));
        Assert.AreEqual("invalid_payload", invalid.Code, command.Content.Payload.GetRawText());
    }

    private static SyncMutationProcessor Processor(AppDbContext context, Guid userId)
    {
        var user = new UserContext(userId);
        var time = new FixedTimeProvider(ServerNow);
        return new SyncMutationProcessor(context, user, new SyncMutationExecutor(context, user, time), time);
    }

    private static async Task RegisterAsync(string connectionString, Guid userId, Guid clientId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        context.SyncClients.Add(new SyncClient
        {
            Id = clientId,
            DisplayName = "Saved food test",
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

    private static async Task<(string ConnectionString, Guid FirstUser, Guid SecondUser)> CreateDatabaseAsync()
    {
        string connectionString = await PostgreSqlTestFixture.CreateMigratedDatabaseAsync();
        Guid first = Guid.NewGuid();
        Guid second = Guid.NewGuid();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString);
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

    /// <summary>The working copy as the app sends it: everything but status and timestamps, values per 100 g nested.</summary>
    private sealed record SavePayload(string? Origin, string Name)
    {
        public string? SourceProvider { get; init; }
        public DateTime? SourceRetrievedAtUtc { get; init; }
        public string? Brand { get; init; }
        public string? Category { get; init; }
        public object Per100Grams { get; init; } = new { kilocalories = 63m, proteinGrams = 11m, carbohydrateGrams = 4m, fatGrams = 0.2m };
        public IReadOnlyList<PortionPayload> Portions { get; init; } = [];
        public IReadOnlyList<string> Barcodes { get; init; } = [];
    }

    private sealed record PortionPayload(string Label, decimal Grams);

    private sealed record UserContext(Guid Value) : IUserContext
    {
        Guid? IUserContext.UserId => Value;
    }

    private sealed class FixedTimeProvider(DateTimeOffset utcNow) : TimeProvider
    {
        public override DateTimeOffset GetUtcNow() => utcNow;
    }
}
