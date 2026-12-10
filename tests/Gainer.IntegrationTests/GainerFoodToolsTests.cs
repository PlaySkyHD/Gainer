using Gainer.Api.Mcp;
using Gainer.Core.Nutrition;
using ModelContextProtocol;

namespace Gainer.IntegrationTests;

[TestClass]
public sealed class GainerFoodToolsTests
{
    [TestMethod]
    [DataRow("provider_unavailable", true, "temporarily unavailable")]
    [DataRow("provider_timeout", true, "did not answer in time")]
    [DataRow("provider_rate_limited", true, "Too many food searches")]
    [DataRow("invalid_provider_response", true, "unusable data")]
    [DataRow("provider_error", false, "could not process this search text")]
    public async Task SearchFailuresNameTheirCauseWithoutProviderDetails(string code, bool temporary, string expected)
    {
        // Every search failure used to read "not reachable", even when only our own budget was exhausted.
        var tools = new GainerFoodTools(new FailingCatalog(new FoodCatalogException(code, "provider detail", temporary, 503)), null!, new NoSavedFoods());

        McpException exception = await Assert.ThrowsAsync<McpException>(() =>
            tools.SearchFoods("Erbsen Karotten", cancellationToken: TestContext.CancellationToken));

        Assert.Contains(expected, exception.Message);
        Assert.DoesNotContain("provider detail", exception.Message);
        Assert.DoesNotContain("503", exception.Message);
    }

    [TestMethod]
    public async Task BarcodeFailuresKeepTheirMessages()
    {
        var missing = new GainerFoodTools(new FailingCatalog(new FoodCatalogException("product_not_found", "x", false, 404)), null!, new NoSavedFoods());
        var down = new GainerFoodTools(new FailingCatalog(new FoodCatalogException("provider_unavailable", "x", true, 503)), null!, new NoSavedFoods());

        McpException notFound = await Assert.ThrowsAsync<McpException>(() =>
            missing.GetFoodByBarcode("4311501720585", TestContext.CancellationToken));
        McpException unavailable = await Assert.ThrowsAsync<McpException>(() =>
            down.GetFoodByBarcode("4311501720585", TestContext.CancellationToken));

        Assert.AreEqual("No product with this barcode is in the food catalog.", notFound.Message);
        Assert.AreEqual("The food catalog is not reachable right now; try again later.", unavailable.Message);
    }

    private sealed class FailingCatalog(FoodCatalogException exception) : IExternalFoodCatalog
    {
        public Task<FoodCatalogProduct> GetByBarcodeAsync(string barcode, CancellationToken cancellationToken = default) =>
            Task.FromException<FoodCatalogProduct>(exception);

        public Task<FoodCatalogSearchResult> SearchAsync(string query, int page, int pageSize, CancellationToken cancellationToken = default) =>
            Task.FromException<FoodCatalogSearchResult>(exception);
    }

    private sealed class NoSavedFoods : ISavedFoodQueries
    {
        public Task<IReadOnlyList<SavedFoodSnapshot>> ListAsync(CancellationToken cancellationToken = default) =>
            Task.FromResult<IReadOnlyList<SavedFoodSnapshot>>([]);

        public Task<SavedFoodSnapshot?> GetAsync(Guid savedFoodId, CancellationToken cancellationToken = default) =>
            Task.FromResult<SavedFoodSnapshot?>(null);

        public Task<SavedFoodSnapshot?> FindActiveByBarcodeAsync(string barcode, CancellationToken cancellationToken = default) =>
            Task.FromResult<SavedFoodSnapshot?>(null);

        public Task<IReadOnlyDictionary<Guid, SavedFoodAmount>> DefaultAmountsAsync(
            IReadOnlyCollection<SavedFoodSnapshot> foods,
            CancellationToken cancellationToken = default) =>
            Task.FromResult<IReadOnlyDictionary<Guid, SavedFoodAmount>>(new Dictionary<Guid, SavedFoodAmount>());
    }

    public TestContext TestContext { get; set; } = null!;
}
