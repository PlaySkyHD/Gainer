using System.Text.Json;
using Gainer.Contracts.Sync;
using Gainer.Core.Mutations;
using Gainer.Core.Nutrition;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using ModelContextProtocol.Client;
using ModelContextProtocol.Protocol;

namespace Gainer.IntegrationTests;

/// <summary>
/// list_saved_foods, save_saved_food and archive_saved_food, and saved foods as a source of get_food_by_barcode,
/// search_foods, log_food and save_saved_meal: own foods only, changes confirmed, written through the change feed.
/// </summary>
public sealed partial class ConnectorFlowTests
{
    [TestMethod]
    public async Task AssistantSavesChangesAndArchivesFoodsOnlyForItsOwner()
    {
        var catalog = new CountingFoodCatalog();
        await using WebApplication app = await CreateApplicationAsync(services => services.AddSingleton<IExternalFoodCatalog>(catalog));
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        Guid foreignMuesli = await SeedSavedFoodAsync(other, "Müsli Fremd", SavedFoodCategory.BreadGrainsSides);
        await SeedRecentDayAsync(owner, Today.AddDays(-1), RecentEntry(MealType.Breakfast, 0, "Haferflocken", 60m));
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            NutritionEntry oats = await context.NutritionEntries.SingleAsync(TestContext.CancellationToken);
            oats.Provider = "BLS 4.0";
            oats.KilocaloriesPerBasis = 370m;
            oats.ProteinGramsPerBasis = 13.5m;
            await context.SaveChangesAsync(TestContext.CancellationToken);
        }

        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        await RegisterWriterAsync(appClient, SyncProtocol.CurrentVersion);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: true);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        // A barcode bookmarks the Open Food Facts product once; the second call finds it.
        Guid skyr;
        using (JsonDocument saved = await WriteAsync(mcp, "save_saved_food", new() { ["fromBarcode"] = FakeFoodCatalog.Barcode }))
        {
            JsonElement food = saved.RootElement.GetProperty("result");
            skyr = food.GetProperty("savedFoodId").GetGuid();
            Assert.AreEqual("OpenFoodFacts", food.GetProperty("origin").GetString());
            Assert.AreEqual("Open Food Facts", food.GetProperty("sourceProvider").GetString());
            Assert.AreEqual(150m, food.GetProperty("portions")[0].GetProperty("grams").GetDecimal());
            Assert.AreEqual(FakeFoodCatalog.Barcode, food.GetProperty("barcodes")[0].GetString());
        }

        using (JsonDocument again = await JsonAsync(mcp, "save_saved_food", new() { ["fromBarcode"] = FakeFoodCatalog.Barcode }))
        {
            Assert.AreEqual("AlreadySaved", again.RootElement.GetProperty("status").GetString());
            Assert.AreEqual(skyr, again.RootElement.GetProperty("result").GetProperty("savedFoodId").GetGuid());
        }

        Assert.AreEqual(1, await CountAsync<SavedFood>(owner));

        // A logged BLS food becomes a bookmarked BLS food without code; an own food needs name and kcal.
        Guid oatsEntry;
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            oatsEntry = (await context.NutritionEntries.SingleAsync(TestContext.CancellationToken)).Id;
        }

        using (JsonDocument fromEntry = await WriteAsync(mcp, "save_saved_food", new() { ["fromRecentEntryId"] = oatsEntry }))
        {
            JsonElement food = fromEntry.RootElement.GetProperty("result");
            Assert.AreEqual("Bls", food.GetProperty("origin").GetString());
            Assert.AreEqual("BLS 4.0", food.GetProperty("sourceProvider").GetString());
            Assert.AreEqual(JsonValueKind.Null, food.GetProperty("sourceCode").ValueKind);
            Assert.AreEqual(370m, food.GetProperty("per100Grams").GetProperty("kilocalories").GetDecimal());
            Assert.IsFalse(food.GetProperty("valuesEditedByUser").GetBoolean());
        }

        CallToolResult incomplete = await CallAsync(mcp, "save_saved_food", new() { ["name"] = "Shake" });
        Assert.IsTrue(incomplete.IsError);
        Guid muesli;
        Dictionary<string, object?> ownMuesli = new()
        {
            ["name"] = "Müsli",
            ["category"] = "BreadGrainsSides",
            ["kcalPer100g"] = 370m,
            ["portions"] = new[] { new Dictionary<string, object?> { ["label"] = "Schale", ["grams"] = 60m } },
        };
        using (JsonDocument own = await WriteAsync(mcp, "save_saved_food", ownMuesli))
        {
            JsonElement food = own.RootElement.GetProperty("result");
            muesli = food.GetProperty("savedFoodId").GetGuid();
            Assert.AreEqual("Own", food.GetProperty("origin").GetString());
        }

        // The same call again after a timeout saves nothing twice.
        using (JsonDocument repeated = await JsonAsync(mcp, "save_saved_food", ownMuesli))
        {
            Assert.AreEqual("AlreadyDone", repeated.RootElement.GetProperty("status").GetString());
        }

        Assert.AreEqual(3, await CountAsync<SavedFood>(owner));

        // The list finds „Müsli“ with „muesli“, with its default amount, and never the other user's food.
        using (JsonDocument listed = await JsonAsync(mcp, "list_saved_foods", new() { ["query"] = "muesli" }))
        {
            Assert.AreEqual(1, listed.RootElement.GetProperty("total").GetInt32());
            JsonElement food = listed.RootElement.GetProperty("foods").EnumerateArray().Single();
            Assert.AreEqual(muesli, food.GetProperty("savedFoodId").GetGuid());
            Assert.AreEqual(60m, food.GetProperty("defaultAmount").GetProperty("grams").GetDecimal());
            Assert.AreEqual(1m, food.GetProperty("defaultAmount").GetProperty("pieces").GetDecimal());
            Assert.DoesNotContain("Fremd", listed.RootElement.GetRawText());
        }

        using (JsonDocument page = await JsonAsync(mcp, "list_saved_foods", new() { ["offset"] = 1, ["limit"] = 1 }))
        {
            Assert.AreEqual(3, page.RootElement.GetProperty("total").GetInt32());
            Assert.HasCount(1, page.RootElement.GetProperty("foods").EnumerateArray().ToArray());
        }

        // Changing asks first; the same values again change nothing.
        string question = await ConfirmationQuestionAsync(mcp, "save_saved_food", new() { ["savedFoodId"] = muesli, ["name"] = "Bircher-Müsli" });
        Assert.Contains("„Müsli“ ändern (Name)", question);
        await ConfirmAndWriteAsync(mcp, "save_saved_food", new() { ["savedFoodId"] = muesli, ["name"] = "Bircher-Müsli" });
        using (JsonDocument unchanged = await JsonAsync(mcp, "save_saved_food", new() { ["savedFoodId"] = muesli, ["name"] = "Bircher-Müsli" }))
        {
            Assert.AreEqual("Unchanged", unchanged.RootElement.GetProperty("status").GetString());
        }

        // A changed value of a bookmarked product marks it; its origin stays.
        await ConfirmAndWriteAsync(mcp, "save_saved_food", new() { ["savedFoodId"] = skyr, ["kcalPer100g"] = 65m });
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            SavedFood changed = await context.SavedFoods.SingleAsync(item => item.Id == skyr, TestContext.CancellationToken);
            Assert.IsTrue(changed.ValuesEditedByUser);
            Assert.AreEqual(SavedFoodOrigin.OpenFoodFacts, changed.Origin);
        }

        // The other user's food is unknown to every tool.
        foreach ((string tool, Dictionary<string, object?> arguments) in new (string, Dictionary<string, object?>)[]
                 {
                     ("save_saved_food", new() { ["savedFoodId"] = foreignMuesli, ["name"] = "Übernommen" }),
                     ("archive_saved_food", new() { ["savedFoodId"] = foreignMuesli }),
                     ("log_food", new() { ["meal"] = "Snacks", ["savedFoodId"] = foreignMuesli }),
                 })
        {
            CallToolResult foreign = await CallAsync(mcp, tool, arguments);
            Assert.IsTrue(foreign.IsError, tool);
            Assert.DoesNotContain("Fremd", Text(foreign), tool);
        }

        // The saved barcode is answered from the own foods without asking the catalog.
        int catalogCalls = catalog.Calls;
        using (JsonDocument scanned = await JsonAsync(mcp, "get_food_by_barcode", new() { ["barcode"] = FakeFoodCatalog.Barcode }))
        {
            Assert.AreEqual("Gespeichert", scanned.RootElement.GetProperty("source").GetString());
            Assert.AreEqual(skyr, scanned.RootElement.GetProperty("savedFoodId").GetGuid());
            Assert.AreEqual(65m, scanned.RootElement.GetProperty("per100Grams").GetProperty("kilocalories").GetDecimal());
        }

        Assert.AreEqual(catalogCalls, catalog.Calls);
        using (JsonDocument found = await JsonAsync(mcp, "search_foods", new() { ["query"] = "skyr" }))
        {
            Assert.AreEqual(skyr, found.RootElement.GetProperty("savedMatches")[0].GetProperty("savedFoodId").GetGuid());
            Assert.AreEqual(FakeFoodCatalog.Barcode, found.RootElement.GetProperty("products")[0].GetProperty("barcode").GetString());
        }

        // A saved food as the source of an entry and of a saved meal: a snapshot with the default amount.
        Guid shake;
        using (JsonDocument saved = await WriteAsync(mcp, "save_saved_food", new()
        {
            ["name"] = "Protein-Shake",
            ["category"] = "Supplements",
            ["kcalPer100g"] = 60m,
            ["proteinPer100g"] = 9m,
            ["portions"] = new[] { new Dictionary<string, object?> { ["label"] = "1 Shake", ["grams"] = 330m } },
        }))
        {
            shake = saved.RootElement.GetProperty("result").GetProperty("savedFoodId").GetGuid();
        }

        (await WriteAsync(mcp, "log_food", new() { ["meal"] = "Snacks", ["savedFoodId"] = shake })).Dispose();
        NutritionEntrySnapshot logged = (await DayAsync(owner, Today)).Entries.Single(entry => entry.ProductName == "Protein-Shake");
        Assert.AreEqual(330m, logged.AmountGrams);
        Assert.AreEqual(1m, logged.Portion?.PieceCount);
        Assert.AreEqual(SavedFoodRules.OwnFoodProvider, logged.Source?.Provider);
        (await WriteAsync(mcp, "log_food", new() { ["meal"] = "Snacks", ["savedFoodId"] = skyr, ["grams"] = 200m })).Dispose();
        NutritionEntrySnapshot bookmarked = (await DayAsync(owner, Today)).Entries.Single(entry => entry.ProductName == "Skyr Natur");
        Assert.AreEqual("Open Food Facts (von dir geändert)", bookmarked.Source?.Provider);
        Assert.AreEqual(FakeFoodCatalog.Barcode, bookmarked.Source?.Barcode);
        Assert.AreEqual(65m, bookmarked.Per100Grams.Kilocalories);

        (await WriteAsync(mcp, "save_saved_meal", new()
        {
            ["name"] = "Shake danach",
            ["components"] = new[] { new Dictionary<string, object?> { ["savedFoodId"] = shake } },
        })).Dispose();
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            ReusableMealComponent component = await context.ReusableMealComponents.SingleAsync(TestContext.CancellationToken);
            Assert.AreEqual("Protein-Shake", component.Name);
            Assert.AreEqual(330m, component.AmountGrams);
            Assert.AreEqual(SavedFoodRules.OwnFoodProvider, component.Provider);
        }

        // Archiving asks first; an archived food is no source and shows only with includeArchived.
        await ConfirmAndWriteAsync(mcp, "archive_saved_food", new() { ["savedFoodId"] = shake });
        CallToolResult archived = await CallAsync(mcp, "log_food", new() { ["meal"] = "Snacks", ["savedFoodId"] = shake });
        Assert.IsTrue(archived.IsError);
        using (JsonDocument active = await JsonAsync(mcp, "list_saved_foods", []))
        {
            Assert.DoesNotContain(shake, active.RootElement.GetProperty("foods").EnumerateArray().Select(food => food.GetProperty("savedFoodId").GetGuid()).ToArray());
        }

        using (JsonDocument all = await JsonAsync(mcp, "list_saved_foods", new() { ["includeArchived"] = true }))
        {
            Assert.AreEqual(4, all.RootElement.GetProperty("total").GetInt32());
        }

        // Saving the archived food restores it after a confirmation.
        Assert.Contains("wiederherstellen", await ConfirmationQuestionAsync(mcp, "save_saved_food", new() { ["savedFoodId"] = shake }));
        await ConfirmAndWriteAsync(mcp, "save_saved_food", new() { ["savedFoodId"] = shake });
        Assert.AreEqual(4, await CountAsync<SavedFood>(owner));
        Assert.AreEqual(1, await CountAsync<SavedFood>(other));
        Assert.AreEqual(0, await ServerBatchesAsync(other));
    }

    [TestMethod]
    public async Task AssistantComparesSavedFoodValuesAsStored()
    {
        await using WebApplication app = await CreateApplicationAsync(
            services => services.AddSingleton<IExternalFoodCatalog>(new UnroundedFoodCatalog()));
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        await RegisterWriterAsync(appClient, SyncProtocol.CurrentVersion);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: true);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        // The catalog states 10.666… g protein; the assistant repeats it as the stored 10.67 g, which edits nothing.
        Guid skyr;
        using (JsonDocument saved = await WriteAsync(mcp, "save_saved_food", new()
        {
            ["fromBarcode"] = FakeFoodCatalog.Barcode,
            ["proteinPer100g"] = 10.67m,
        }))
        {
            JsonElement food = saved.RootElement.GetProperty("result");
            skyr = food.GetProperty("savedFoodId").GetGuid();
            Assert.AreEqual(10.67m, food.GetProperty("per100Grams").GetProperty("proteinGrams").GetDecimal());
            Assert.IsFalse(food.GetProperty("valuesEditedByUser").GetBoolean());
        }

        // 3.574 g fat and a 150.004 g portion are the stored 3.57 g and 150 g: nothing to confirm or write.
        using (JsonDocument unchanged = await JsonAsync(mcp, "save_saved_food", new()
        {
            ["savedFoodId"] = skyr,
            ["fatPer100g"] = 3.574m,
            ["portions"] = new[] { new Dictionary<string, object?> { ["label"] = "1 Portion", ["grams"] = 150.004m } },
        }))
        {
            Assert.AreEqual("Unchanged", unchanged.RootElement.GetProperty("status").GetString());
        }

        Assert.AreEqual(1, await ServerBatchesAsync(owner));
    }

    [TestMethod]
    public async Task SavedFoodWritesWaitForAnAppWithProtocolThirteen()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        await RegisterWriterAsync(appClient, SyncProtocol.TrainingRestSettingsVersion);
        // Stored without a change batch, as a protocol-12 phone would not know it.
        Guid skyr = await SeedSavedFoodAsync(owner, "Skyr", SavedFoodCategory.DairyEggs);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: true);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        foreach ((string tool, Dictionary<string, object?> arguments) in new (string, Dictionary<string, object?>)[]
                 {
                     ("save_saved_food", new() { ["name"] = "Quark", ["kcalPer100g"] = 67m }),
                     ("log_food", new() { ["meal"] = "Snacks", ["savedFoodId"] = skyr }),
                     ("save_saved_meal", new()
                     {
                         ["name"] = "Skyr-Bowl",
                         ["components"] = new[] { new Dictionary<string, object?> { ["savedFoodId"] = skyr } },
                     }),
                 })
        {
            CallToolResult oldApp = await CallAsync(mcp, tool, arguments);
            Assert.IsTrue(oldApp.IsError, tool);
            Assert.Contains("update the app", Text(oldApp), tool);
        }

        string token = await ConfirmationTokenAsync(mcp, "archive_saved_food", new() { ["savedFoodId"] = skyr });
        CallToolResult archive = await CallAsync(mcp, "archive_saved_food", new() { ["savedFoodId"] = skyr, ["confirmationToken"] = token });
        Assert.IsTrue(archive.IsError);
        Assert.Contains("update the app", Text(archive));
        Assert.AreEqual(0, await ServerBatchesAsync(owner));

        // Reading works, and other foods are still logged for the protocol-12 phone.
        using (JsonDocument listed = await JsonAsync(mcp, "list_saved_foods", []))
        {
            Assert.AreEqual(1, listed.RootElement.GetProperty("total").GetInt32());
        }

        (await WriteAsync(mcp, "log_food", new() { ["meal"] = "Snacks", ["barcode"] = FakeFoodCatalog.Barcode })).Dispose();
        Assert.AreEqual(1, await CountAsync<SavedFood>(owner));
    }

    private async Task<Guid> SeedSavedFoodAsync(Guid userId, string name, SavedFoodCategory category)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        Guid id = Guid.NewGuid();
        await new SavedFoodMutationHandler(context, new CurrentUser(userId), TimeProvider.System).SaveAsync(
            SaveSavedFoodMutation.Create(
                MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1),
                id,
                0,
                SavedFoodDraft.Create(new SavedFoodInput { Name = name, Category = category, KilocaloriesPer100Grams = 100m })),
            TestContext.CancellationToken);
        return id;
    }

    /// <summary>One product with values as Open Food Facts computes them, with more than two decimals.</summary>
    private sealed class UnroundedFoodCatalog : IExternalFoodCatalog
    {
        private static readonly FoodCatalogProduct Skyr = new(
            FakeFoodCatalog.Barcode, "Skyr Vanille", "Testmolkerei", 100m,
            new NutritionPer100Grams(81.3333333m, 10.666666667m, 9.1m, 3.5714285m),
            [], DateTime.UtcNow, false, ServingGrams: 150m);

        public Task<FoodCatalogProduct> GetByBarcodeAsync(string barcode, CancellationToken cancellationToken = default) =>
            barcode == FakeFoodCatalog.Barcode
                ? Task.FromResult(Skyr)
                : throw new FoodCatalogException("product_not_found", "Not found.", isTemporary: false);

        public Task<FoodCatalogSearchResult> SearchAsync(
            string query, int page, int pageSize, CancellationToken cancellationToken = default) =>
            Task.FromResult(new FoodCatalogSearchResult([], page, false));
    }

    /// <summary>The food catalog of <see cref="FakeFoodCatalog"/> that counts every call.</summary>
    private sealed class CountingFoodCatalog : IExternalFoodCatalog
    {
        private readonly FakeFoodCatalog inner = new();
        private int calls;

        public int Calls => Volatile.Read(ref calls);

        public Task<FoodCatalogProduct> GetByBarcodeAsync(string barcode, CancellationToken cancellationToken = default)
        {
            Interlocked.Increment(ref calls);
            return inner.GetByBarcodeAsync(barcode, cancellationToken);
        }

        public Task<FoodCatalogSearchResult> SearchAsync(
            string query, int page, int pageSize, CancellationToken cancellationToken = default)
        {
            Interlocked.Increment(ref calls);
            return inner.SearchAsync(query, page, pageSize, cancellationToken);
        }
    }
}
