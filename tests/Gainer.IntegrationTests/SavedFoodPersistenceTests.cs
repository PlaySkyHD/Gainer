using Gainer.Core.Mutations;
using Gainer.Core.Nutrition;
using Gainer.Core.Security;
using Gainer.Infrastructure.Persistence;

namespace Gainer.IntegrationTests;

/// <summary>Saved foods in the database: queries of the session's user, barcode lookup and default amounts.</summary>
[TestClass]
public sealed class SavedFoodPersistenceTests
{
    private const string Skyr = "4006040000001";
    private const string Oats = "4006040000002";
    private static readonly DateTimeOffset ServerNow = new(2026, 12, 10, 9, 0, 0, TimeSpan.Zero);

    public TestContext TestContext { get; set; } = null!;

    [TestMethod]
    public async Task QueriesSeeOnlyTheOwnFoodsAndTheBarcodeLookupOnlyActiveOnes()
    {
        (string connectionString, Guid user, Guid other) = await CreateDatabaseAsync();
        Guid skyr = await SaveAsync(connectionString, user, Input("Skyr", SavedFoodCategory.DairyEggs, Skyr));
        Guid apple = await SaveAsync(connectionString, user, Input("Apfel", SavedFoodCategory.FruitVegetables));
        Guid oats = await SaveAsync(connectionString, user, Input("Haferflocken", SavedFoodCategory.BreadGrainsSides, Oats));
        await ArchiveAsync(connectionString, user, oats, 1);
        Guid foreign = await SaveAsync(connectionString, other, Input("Fremder Skyr", SavedFoodCategory.DairyEggs, Oats));

        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        var queries = new SavedFoodQueries(context);
        IReadOnlyList<SavedFoodSnapshot> all = await queries.ListAsync(TestContext.CancellationToken);
        Assert.AreSequenceEqual(new[] { apple, oats, skyr }, all.Select(food => food.SavedFoodId).ToArray());
        Assert.AreEqual(SavedFoodStatus.Archived, all[1].Status);

        Assert.AreEqual(skyr, (await queries.FindActiveByBarcodeAsync(Skyr, TestContext.CancellationToken))?.SavedFoodId);
        // The archived own food and the other account's active food with this barcode are not found.
        Assert.IsNull(await queries.FindActiveByBarcodeAsync(Oats, TestContext.CancellationToken));
        Assert.IsNull(await queries.GetAsync(foreign, TestContext.CancellationToken));
    }

    [TestMethod]
    public async Task DefaultAmountsComeFromTheNewestOwnEntryOrTheFirstPortion()
    {
        (string connectionString, Guid user, Guid other) = await CreateDatabaseAsync();
        Guid skyr = await SaveAsync(connectionString, user, Input("Skyr", SavedFoodCategory.DairyEggs, Skyr) with
        {
            Portions = [new SavedFoodPortionValue("Becher", 150m)],
        });
        Guid eggs = await SaveAsync(connectionString, user, Input("Ei", SavedFoodCategory.DairyEggs));
        Guid lentils = await SaveAsync(connectionString, user, Input("Linsen", SavedFoodCategory.LegumesNutsTofu));
        await LogAsync(connectionString, user, new DateOnly(2026, 12, 8), Entry("Skyr", 200m, Skyr));
        await LogAsync(connectionString, user, new DateOnly(2026, 12, 9), Entry("Skyr", 250m, Skyr), Entry(" ei ", 110m, null, 55m, 2m));
        // A newer entry of another account does not count.
        await LogAsync(connectionString, other, new DateOnly(2026, 12, 10), Entry("Skyr", 500m, Skyr));

        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        var queries = new SavedFoodQueries(context);
        IReadOnlyList<SavedFoodSnapshot> foods = await queries.ListAsync(TestContext.CancellationToken);
        IReadOnlyDictionary<Guid, SavedFoodAmount> amounts = await queries.DefaultAmountsAsync(foods.ToArray(), TestContext.CancellationToken);

        Assert.AreEqual(250m, amounts[skyr].Grams);
        Assert.IsNull(amounts[skyr].Portion);
        Assert.AreEqual(110m, amounts[eggs].Grams);
        Assert.AreEqual(2m, amounts[eggs].Portion?.PieceCount);
        Assert.AreEqual(55m, amounts[eggs].Portion?.PieceGrams);
        Assert.AreEqual(100m, amounts[lentils].Grams);
        Assert.IsNull(amounts[lentils].Portion);
    }

    [TestMethod]
    public async Task HandlerRequiresAnAuthenticatedUser()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        var handler = new SavedFoodMutationHandler(context, new AnonymousContext(), new FixedTimeProvider(ServerNow));

        _ = await Assert.ThrowsAsync<UnauthorizedAccessException>(() => handler.SaveAsync(
            SaveSavedFoodMutation.Create(Metadata(), Guid.NewGuid(), 0, SavedFoodDraft.Create(Input("Skyr", SavedFoodCategory.DairyEggs))),
            TestContext.CancellationToken));
        _ = await Assert.ThrowsAsync<UnauthorizedAccessException>(() => handler.ArchiveAsync(
            ArchiveSavedFoodMutation.Create(Metadata(), Guid.NewGuid(), 1),
            TestContext.CancellationToken));
    }

    private static SavedFoodInput Input(string name, SavedFoodCategory category, string? barcode = null) => new()
    {
        Name = name,
        Category = category,
        KilocaloriesPer100Grams = 100m,
        Barcodes = barcode is null ? [] : [barcode],
    };

    private async Task<Guid> SaveAsync(string connectionString, Guid user, SavedFoodInput input)
    {
        Guid id = Guid.NewGuid();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        _ = await Handler(context, user).SaveAsync(
            SaveSavedFoodMutation.Create(Metadata(), id, 0, SavedFoodDraft.Create(input)),
            TestContext.CancellationToken);
        return id;
    }

    private async Task ArchiveAsync(string connectionString, Guid user, Guid id, long baseVersion)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        _ = await Handler(context, user).ArchiveAsync(
            ArchiveSavedFoodMutation.Create(Metadata(), id, baseVersion),
            TestContext.CancellationToken);
    }

    private async Task LogAsync(string connectionString, Guid user, DateOnly date, params NutritionEntry[] entries)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        Guid day = Guid.NewGuid();
        context.NutritionDays.Add(new NutritionDay
        {
            Id = day,
            LocalDate = date,
            CreatedAtUtc = ServerNow.UtcDateTime,
            UpdatedAtUtc = ServerNow.UtcDateTime,
            Version = 1,
        });
        await context.SaveChangesAsync(TestContext.CancellationToken);
        foreach ((NutritionEntry entry, int position) in entries.Select((entry, position) => (entry, position)))
        {
            context.NutritionEntries.Add(new NutritionEntry
            {
                Id = Guid.NewGuid(),
                NutritionDayId = day,
                Meal = MealType.Breakfast,
                Position = position,
                ProductName = entry.ProductName,
                AmountGrams = entry.AmountGrams,
                PieceGrams = entry.PieceGrams,
                PieceCount = entry.PieceCount,
                Kilocalories = entry.AmountGrams,
                Provider = entry.Barcode is null ? null : "Open Food Facts",
                Barcode = entry.Barcode,
                BasisGrams = 100m,
                KilocaloriesPerBasis = 100m,
            });
        }
        await context.SaveChangesAsync(TestContext.CancellationToken);
    }

    private static NutritionEntry Entry(string name, decimal grams, string? barcode, decimal? pieceGrams = null, decimal? pieces = null) => new()
    {
        ProductName = name,
        AmountGrams = grams,
        Barcode = barcode,
        PieceGrams = pieceGrams,
        PieceCount = pieces,
    };

    private static SavedFoodMutationHandler Handler(AppDbContext context, Guid user) =>
        new(context, new UserContext(user), new FixedTimeProvider(ServerNow));

    private static MutationMetadata Metadata() => MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1);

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

    private sealed record UserContext(Guid Value) : IUserContext
    {
        Guid? IUserContext.UserId => Value;
    }

    private sealed class AnonymousContext : IUserContext
    {
        public Guid? UserId => null;
    }

    private sealed class FixedTimeProvider(DateTimeOffset utcNow) : TimeProvider
    {
        public override DateTimeOffset GetUtcNow() => utcNow;
    }
}
