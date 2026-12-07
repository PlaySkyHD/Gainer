using Gainer.Api.Controllers;
using Gainer.Contracts.Nutrition;
using Gainer.Core.Access;
using Gainer.Core.Ai;
using Gainer.Core.Nutrition;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.DataProtection;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.TestHost;
using Microsoft.Extensions.Options;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.DependencyInjection;
using System.Net;
using System.Net.Http.Json;
using System.Security.Claims;
using System.Text.Encodings.Web;
using Gainer.Api.Composition;
using Gainer.Api.Security;
using Gainer.Contracts.Security;

namespace Gainer.IntegrationTests;

[TestClass]
public sealed class NutritionApiControllerTests
{
    [TestMethod]
    public async Task FoodEndpointsAreAuthenticatedBoundedAndReturnStableProviderErrors()
    {
        Assert.IsNotNull(typeof(FoodCatalogController).GetCustomAttributes(typeof(AuthorizeAttribute), true).SingleOrDefault());
        var catalog = new StubCatalog(new FoodCatalogProduct(
            "12345678", "Oats", "Brand", 100m, new NutritionPer100Grams(370m, 13m, 60m, 7m),
            [], new DateTime(2026, 8, 19, 12, 0, 0, DateTimeKind.Utc), false));
        var controller = WithHttpContext(new FoodCatalogController(catalog));

        FoodCatalogProductResponse product = Value(await controller.Barcode("12345678", TestContext.CancellationToken));
        Assert.AreEqual("Oats", product.ProductName);
        Assert.AreEqual(370m, product.KilocaloriesPer100Grams);
        Assert.IsNull(catalog.LastSearch);

        ActionResult<FoodCatalogSearchResponse> invalid = await controller.Search("x", 1, 10, TestContext.CancellationToken);
        ValidationProblemDetails validation = (ValidationProblemDetails)((ObjectResult)invalid.Result!).Value!;
        Assert.IsTrue(validation.Errors.ContainsKey("query"));

        var failureController = WithHttpContext(new FoodCatalogController(
            new StubCatalog(new FoodCatalogException("provider_rate_limited", "later", true, 429))));
        ObjectResult failure = (ObjectResult)(await failureController.Search("oats", 1, 10, TestContext.CancellationToken)).Result!;
        Assert.AreEqual(StatusCodes.Status429TooManyRequests, failure.StatusCode);
        Assert.AreEqual("provider_rate_limited", ((ProblemDetails)failure.Value!).Extensions["code"]);
    }

    [TestMethod]
    public async Task NutritionDayAndRecentContractsContainNoUserIdentifierAndRepresentEmptyDay()
    {
        Assert.IsNotNull(typeof(NutritionController).GetCustomAttributes(typeof(AuthorizeAttribute), true).SingleOrDefault());
        DateOnly date = new(2026, 8, 19);
        var controller = Controller(new StubNutritionQueries(null, []), StubSmartNutritionQueries.Empty);

        NutritionDayResponse empty = Value(await controller.Day(date, TestContext.CancellationToken));

        Assert.IsNull(empty.NutritionDayId);
        Assert.AreEqual(date, empty.LocalDate);
        Assert.AreEqual(0m, empty.Totals.Kilocalories);
        Assert.IsEmpty(empty.Entries);
        Assert.DoesNotContain(property => property.Name == "UserId", typeof(NutritionDayResponse).GetProperties());
        Assert.DoesNotContain(property => property.Name == "UserId", typeof(FoodCatalogProductResponse).GetProperties());
    }

    [TestMethod]
    public async Task NutritionResponsesPreserveMealSnapshotSourceAndMissingMacros()
    {
        DateOnly date = new(2026, 8, 19);
        var entry = new NutritionEntrySnapshot(
            Guid.NewGuid(), MealType.Breakfast, 0, "Oats", null, 150m,
            new NutritionTotals(555m, 19.5m, null, 10.5m),
            new NutritionPer100Grams(370m, 13m, null, 7m),
            new NutritionSourceSnapshot("Open Food Facts", "12345678", DateTime.UtcNow, 100m),
            LocalTime: new TimeOnly(7, 5));
        var day = new NutritionDaySnapshot(
            Guid.NewGuid(), date, [entry], entry.Totals, DateTime.UtcNow, DateTime.UtcNow, 1);
        var target = NutritionTargetVersionDraft.Create(Guid.NewGuid(), date, new NutritionMacroTargets(500m, 150m, 250m, 60m));
        var controller = Controller(
            new StubNutritionQueries(day, [entry]),
            new StubSmartNutritionQueries([], null, null, target));

        NutritionDayResponse response = Value(await controller.Day(date, TestContext.CancellationToken));
        RecentNutritionEntriesResponse recent = Value(await controller.Recent(10, TestContext.CancellationToken));

        Assert.AreEqual("Breakfast", response.Entries.Single().Meal);
        Assert.IsNull(response.Entries.Single().Totals.CarbohydrateGrams);
        Assert.AreEqual("Open Food Facts", response.Entries.Single().Source?.Provider);
        Assert.AreEqual("07:05", response.Entries.Single().LocalTime);
        Assert.AreEqual(entry.EntryId, recent.Entries.Single().EntryId);
        Assert.AreEqual(-55m, response.Progress?.Kilocalories.RemainingOrOver);
        Assert.IsTrue(response.Progress?.Kilocalories.IsComplete);
        Assert.IsFalse(response.Progress?.Carbohydrates.IsComplete);
    }

    [TestMethod]
    public async Task SmartNutritionQueriesReturnStableEmptyStatesAndOrderedSnapshots()
    {
        Guid mealId = Guid.NewGuid();
        var component = ReusableMealComponentDraft.Create(
            Guid.NewGuid(), 0, "Oats", 100m,
            new NutritionPer100Grams(370m, 13m, 60m, 7m));
        var meal = new ReusableMealSnapshot(
            mealId, "Breakfast", null, 1m, ReusableMealStatus.Active, [component],
            DateTime.UtcNow, DateTime.UtcNow, 1, "190 °C\n26 Min.");
        var target = NutritionTargetVersionDraft.Create(Guid.NewGuid(), new DateOnly(2026, 8, 1), new NutritionMacroTargets(2500m, 180m, 300m, 65m));
        var smart = new StubSmartNutritionQueries([meal], meal, null, target);
        var controller = Controller(new StubNutritionQueries(null, []), smart);

        ReusableMealsResponse meals = Value(await controller.ReusableMeals(cancellationToken: TestContext.CancellationToken));
        ReusableMealResponse detail = Value(await controller.ReusableMealById(mealId, TestContext.CancellationToken));
        NutritionTargetScheduleResponse schedule = Value(await controller.TargetSchedule(TestContext.CancellationToken));
        EffectiveNutritionTargetResponse effective = Value(await controller.EffectiveTarget(new DateOnly(2026, 8, 19), TestContext.CancellationToken));

        Assert.AreEqual("Breakfast", meals.Meals.Single().Name);
        Assert.AreEqual("Oats", detail.Components.Single().Name);
        Assert.AreEqual("190 °C\n26 Min.", detail.PreparationNotes);
        Assert.AreEqual("190 °C\n26 Min.", meals.Meals.Single().PreparationNotes);
        Assert.IsNull(schedule.NutritionTargetScheduleId);
        Assert.IsEmpty(schedule.Versions);
        Assert.AreEqual(2500m, effective.Target?.Kilocalories);
        Assert.DoesNotContain(property => property.Name == "UserId", typeof(ReusableMealResponse).GetProperties());
    }

    [TestMethod]
    public async Task HttpPipelineRequiresAuthenticationAndKeepsTwoUsersIsolated()
    {
        await using WebApplication app = await CreateApplicationAsync();
        using HttpClient client = app.GetTestClient();
        Assert.AreEqual(HttpStatusCode.Unauthorized, (await client.GetAsync("/api/v1/nutrition/days/2026-08-19", TestContext.CancellationToken)).StatusCode);

        Guid firstUser = Guid.NewGuid();
        Guid secondUser = Guid.NewGuid();
        client.DefaultRequestHeaders.Add("X-Test-User", firstUser.ToString());
        NutritionDayResponse first = (await client.GetFromJsonAsync<NutritionDayResponse>(
            $"/api/v1/nutrition/days/2026-08-19?userId={secondUser}", TestContext.CancellationToken))!;
        client.DefaultRequestHeaders.Remove("X-Test-User");
        client.DefaultRequestHeaders.Add("X-Test-User", secondUser.ToString());
        NutritionDayResponse second = (await client.GetFromJsonAsync<NutritionDayResponse>(
            $"/api/v1/nutrition/days/2026-08-19?userId={firstUser}", TestContext.CancellationToken))!;

        Assert.AreEqual(firstUser.ToString(), first.Entries.Single().ProductName);
        Assert.AreEqual(secondUser.ToString(), second.Entries.Single().ProductName);
    }

    [TestMethod]
    public async Task MealEstimateHttpEndpointRequiresAuthenticationConsentAndBoundedSingleImage()
    {
        var estimator = new StubMealEstimator();
        await using WebApplication app = await CreateApplicationAsync(estimator);
        using HttpClient client = app.GetTestClient();
        client.BaseAddress = new Uri("https://localhost");
        using var anonymous = new MultipartFormDataContent { { new StringContent("oats"), "text" } };
        using var anonymousRequest = MealEstimateRequest(anonymous);
        Assert.AreEqual(HttpStatusCode.Unauthorized, (await client.SendAsync(anonymousRequest, TestContext.CancellationToken)).StatusCode);

        client.DefaultRequestHeaders.Add("X-Test-User", Guid.NewGuid().ToString());
        using var textOnly = new MultipartFormDataContent { { new StringContent("oats"), "text" } };
        using HttpResponseMessage success = await client.SendAsync(MealEstimateRequest(textOnly), TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.OK, success.StatusCode, await success.Content.ReadAsStringAsync(TestContext.CancellationToken));
        Assert.IsTrue(success.Headers.CacheControl?.NoStore);
        Assert.IsTrue(success.Headers.CacheControl?.Private);
        Assert.AreEqual(1, estimator.Calls);

        using var missingConsent = new MultipartFormDataContent();
        missingConsent.Add(new ByteArrayContent([0x89, 0x50, 0x4E, 0x47]), "image", "meal.png");
        using HttpResponseMessage consentFailure = await client.SendAsync(MealEstimateRequest(missingConsent), TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.BadRequest, consentFailure.StatusCode);
        Assert.AreEqual("image_consent_required", (await consentFailure.Content.ReadFromJsonAsync<ProblemDetails>(TestContext.CancellationToken))!.Extensions["code"]?.ToString());
        Assert.AreEqual(1, estimator.Calls);

        using var multipleImages = new MultipartFormDataContent();
        multipleImages.Add(new ByteArrayContent([1]), "image", "first.png");
        multipleImages.Add(new ByteArrayContent([2]), "otherImage", "second.png");
        multipleImages.Add(new StringContent("true"), "imageConsent");
        using HttpResponseMessage multipleFailure = await client.SendAsync(MealEstimateRequest(multipleImages), TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.BadRequest, multipleFailure.StatusCode);
        Assert.AreEqual("too_many_images", (await multipleFailure.Content.ReadFromJsonAsync<ProblemDetails>(TestContext.CancellationToken))!.Extensions["code"]?.ToString());

        using var photoSized = new MultipartFormDataContent();
        photoSized.Add(new ByteArrayContent(new byte[3 * 1024 * 1024]), "image", "photo.png");
        photoSized.Add(new StringContent("true"), "imageConsent");
        using HttpResponseMessage photoSizedResponse = await client.SendAsync(MealEstimateRequest(photoSized), TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.OK, photoSizedResponse.StatusCode, "Photos above the general 1 MiB limit must reach the estimator.");
        Assert.AreEqual(2, estimator.Calls);

        using var largeJson = new ByteArrayContent(new byte[2 * 1024 * 1024]);
        largeJson.Headers.ContentType = new System.Net.Http.Headers.MediaTypeHeaderValue("application/json");
        using HttpResponseMessage generalLimit = await client.PostAsync("/api/v1/nutrition/days/2026-08-19/entries", largeJson, TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.RequestEntityTooLarge, generalLimit.StatusCode);

        using var oversized = new MultipartFormDataContent();
        oversized.Add(new ByteArrayContent(new byte[(8 * 1024 * 1024) + 1]), "image", "large.png");
        oversized.Add(new StringContent("true"), "imageConsent");
        using HttpResponseMessage sizeFailure = await client.SendAsync(MealEstimateRequest(oversized), TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.RequestEntityTooLarge, sizeFailure.StatusCode);
        Assert.AreEqual(2, estimator.Calls, "Rejected requests and returned drafts must not create persisted estimate state.");
    }

    [TestMethod]
    public async Task LabelScanHttpEndpointRequiresAuthenticationAndOneImage()
    {
        var scanner = new StubLabelScanner();
        await using WebApplication app = await CreateApplicationAsync(scanner: scanner);
        using HttpClient client = app.GetTestClient();
        client.BaseAddress = new Uri("https://localhost");
        using var anonymous = new MultipartFormDataContent();
        anonymous.Add(new ByteArrayContent([1]), "image", "label.jpg");
        Assert.AreEqual(HttpStatusCode.Unauthorized, (await client.SendAsync(LabelScanRequest(anonymous), TestContext.CancellationToken)).StatusCode);

        client.DefaultRequestHeaders.Add("X-Test-User", Guid.NewGuid().ToString());
        using var missingImage = new MultipartFormDataContent { { new StringContent("x"), "text" } };
        using HttpResponseMessage missingFailure = await client.SendAsync(LabelScanRequest(missingImage), TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.BadRequest, missingFailure.StatusCode);
        Assert.AreEqual("invalid_input", (await missingFailure.Content.ReadFromJsonAsync<ProblemDetails>(TestContext.CancellationToken))!.Extensions["code"]?.ToString());

        using var multipleImages = new MultipartFormDataContent();
        multipleImages.Add(new ByteArrayContent([1]), "image", "first.jpg");
        multipleImages.Add(new ByteArrayContent([2]), "otherImage", "second.jpg");
        using HttpResponseMessage multipleFailure = await client.SendAsync(LabelScanRequest(multipleImages), TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.BadRequest, multipleFailure.StatusCode);
        Assert.AreEqual(0, scanner.Calls);

        using var photo = new MultipartFormDataContent();
        photo.Add(new ByteArrayContent(new byte[3 * 1024 * 1024]), "image", "label.jpg");
        using HttpResponseMessage success = await client.SendAsync(LabelScanRequest(photo), TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.OK, success.StatusCode, await success.Content.ReadAsStringAsync(TestContext.CancellationToken));
        Assert.IsTrue(success.Headers.CacheControl?.NoStore);
        NutritionLabelScanResponse body = (await success.Content.ReadFromJsonAsync<NutritionLabelScanResponse>(TestContext.CancellationToken))!;
        Assert.AreEqual("Per100Grams", body.Basis);
        Assert.AreEqual("Confirmed", body.Kilocalories.Status);
        Assert.AreEqual(377m, body.Kilocalories.Per100Grams);
        Assert.IsTrue(body.CanConfirm);
        Assert.AreEqual(1, scanner.Calls);

        scanner.Failure = new MealEstimationException("no_nutrition_label", "none", 422);
        using var noLabel = new MultipartFormDataContent();
        noLabel.Add(new ByteArrayContent([1]), "image", "label.jpg");
        using HttpResponseMessage noLabelFailure = await client.SendAsync(LabelScanRequest(noLabel), TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.UnprocessableEntity, noLabelFailure.StatusCode);
        Assert.AreEqual("no_nutrition_label", (await noLabelFailure.Content.ReadFromJsonAsync<ProblemDetails>(TestContext.CancellationToken))!.Extensions["code"]?.ToString());
    }

    [TestMethod]
    public async Task AiEndpointsTreatMissingAndOlderConsentAsNoneBeforeReadingTheUpload()
    {
        var estimator = new StubMealEstimator();
        var scanner = new StubLabelScanner();
        var consents = new StubAiConsents(null);
        await using WebApplication app = await CreateApplicationAsync(estimator, scanner, consents);
        using HttpClient client = app.GetTestClient();
        client.BaseAddress = new Uri("https://localhost");
        client.DefaultRequestHeaders.Add("X-Test-User", Guid.NewGuid().ToString());

        foreach (int? version in new int?[] { null, AiConsentPolicy.CurrentVersion - 1 })
        {
            consents.Version = version;
            using var text = new MultipartFormDataContent { { new StringContent("oats"), "text" } };
            using HttpResponseMessage estimate = await client.SendAsync(MealEstimateRequest(text), TestContext.CancellationToken);
            Assert.AreEqual(HttpStatusCode.Forbidden, estimate.StatusCode);
            Assert.AreEqual("ai_consent_required", (await estimate.Content.ReadFromJsonAsync<ProblemDetails>(TestContext.CancellationToken))!.Extensions["code"]?.ToString());

            // An oversized or doubled upload would fail later with 400/413; consent is checked first.
            using var doubled = new MultipartFormDataContent();
            doubled.Add(new ByteArrayContent([1]), "image", "first.jpg");
            doubled.Add(new ByteArrayContent([2]), "otherImage", "second.jpg");
            using HttpResponseMessage label = await client.SendAsync(LabelScanRequest(doubled), TestContext.CancellationToken);
            Assert.AreEqual(HttpStatusCode.Forbidden, label.StatusCode);
            Assert.AreEqual("ai_consent_required", (await label.Content.ReadFromJsonAsync<ProblemDetails>(TestContext.CancellationToken))!.Extensions["code"]?.ToString());
        }

        Assert.AreEqual(0, estimator.Calls);
        Assert.AreEqual(0, scanner.Calls);
        Assert.AreEqual(2 * 2, consents.Reads, "Each AI request reads the consent of the session user.");
    }

    private sealed class StubAiConsents(int? version) : IAiConsents
    {
        public int? Version { get; set; } = version;

        public int Reads { get; private set; }

        public Task<AiConsentStatus> GetAsync(CancellationToken cancellationToken = default)
        {
            Reads++;
            return Task.FromResult(new AiConsentStatus(Version, Version is null ? null : DateTime.UtcNow));
        }

        public Task<AiConsentStatus> GrantAsync(int version, CancellationToken cancellationToken = default) =>
            throw new NotSupportedException();

        public Task RevokeAsync(CancellationToken cancellationToken = default) => throw new NotSupportedException();
    }

    /// <summary>Without persistence the session user has agreed to the health-data notice.</summary>
    private sealed class GrantedHealthConsents : IHealthConsents
    {
        public Task<HealthConsentStatus> GetAsync(CancellationToken cancellationToken = default) =>
            Task.FromResult(new HealthConsentStatus(HealthConsentPolicy.CurrentVersion, DateTime.UtcNow, null));

        public Task<HealthConsentStatus> GrantAsync(int version, CancellationToken cancellationToken = default) =>
            throw new NotSupportedException();

        public Task<AccountDeletionRequestResult> RevokeAsync(CancellationToken cancellationToken = default) =>
            throw new NotSupportedException();
    }

    private static HttpRequestMessage LabelScanRequest(HttpContent content) =>
        new(HttpMethod.Post, "/api/v1/nutrition/label-scans") { Content = content };

    private static HttpRequestMessage MealEstimateRequest(HttpContent content) =>
        new(HttpMethod.Post, "/api/v1/nutrition/meal-estimates") { Content = content };

    private static T Value<T>(ActionResult<T> action) => (T)((OkObjectResult)action.Result!).Value!;

    private static T WithHttpContext<T>(T controller) where T : ControllerBase
    {
        controller.ControllerContext = new ControllerContext { HttpContext = new DefaultHttpContext() };
        return controller;
    }

    private static async Task<WebApplication> CreateApplicationAsync(
        IMealEstimator? estimator = null,
        INutritionLabelScanner? scanner = null,
        IAiConsents? consents = null)
    {
        WebApplicationBuilder builder = WebApplication.CreateBuilder();
        builder.Logging.ClearProviders();
        builder.WebHost.UseTestServer();
        builder.AddGainerApi();
        builder.Services.AddDataProtection().UseEphemeralDataProtectionProvider();
        builder.Services.AddAuthentication(options =>
        {
            options.DefaultAuthenticateScheme = "test";
            options.DefaultChallengeScheme = "test";
        }).AddScheme<AuthenticationSchemeOptions, HeaderAuthenticationHandler>("test", _ => { });
        builder.Services.AddSingleton<INutritionQueries, RequestUserNutritionQueries>();
        builder.Services.AddSingleton<ISmartNutritionQueries>(StubSmartNutritionQueries.Empty);
        builder.Services.AddSingleton<IMealEstimator>(estimator ?? new StubMealEstimator());
        builder.Services.AddSingleton<INutritionLabelScanner>(scanner ?? new StubLabelScanner());
        builder.Services.AddSingleton<IAiConsents>(consents ?? new StubAiConsents(AiConsentPolicy.CurrentVersion));
        builder.Services.AddSingleton<IHealthConsents>(new GrantedHealthConsents());
        builder.Services.AddSingleton<IExternalFoodCatalog>(new StubCatalog(new FoodCatalogException("unused", "unused", false)));
        WebApplication app = builder.Build();
        app.MapGainerApi();
        await app.StartAsync();
        return app;
    }

    private static NutritionController Controller(
        INutritionQueries queries,
        ISmartNutritionQueries smart,
        IMealEstimator? estimator = null) => WithHttpContext(new NutritionController(
            queries, smart, estimator ?? new StubMealEstimator(), new StubLabelScanner()));

    private sealed class StubLabelScanner : INutritionLabelScanner
    {
        public int Calls { get; private set; }
        public MealEstimationException? Failure { get; set; }

        public Task<NutritionLabelScanDraft> ScanAsync(MealImageInput image, CancellationToken cancellationToken = default)
        {
            Calls++;
            if (Failure is not null) return Task.FromException<NutritionLabelScanDraft>(Failure);
            return Task.FromResult(NutritionLabelScanDraft.Create(
                new NutritionLabelReadings(
                    NutritionLabelBasis.Per100Grams,
                    null,
                    new NutritionLabelReading(377m, "377 kcal"),
                    NutritionLabelReading.Empty,
                    new NutritionLabelReading(13m, null),
                    new NutritionLabelReading(60m, null),
                    new NutritionLabelReading(7m, null)),
                "test",
                "model",
                "v1",
                DateTime.SpecifyKind(new DateTime(2026, 8, 19), DateTimeKind.Utc)));
        }
    }

    private sealed class StubMealEstimator : IMealEstimator
    {
        public int Calls { get; private set; }

        public Task<MealEstimateDraft> EstimateAsync(MealEstimationInput input, CancellationToken cancellationToken = default)
        {
            Calls++;
            return Task.FromResult(MealEstimateDraft.Create(
                [MealEstimateComponentDraft.Create("Oats", 100m, new MealEstimateNutrients(370m, 13m, 60m, 7m), MealEstimateConfidence.Medium, [])],
                "test", "v1", DateTime.SpecifyKind(new DateTime(2026, 8, 19), DateTimeKind.Utc)));
        }
    }

    private sealed class StubSmartNutritionQueries(
        IReadOnlyList<ReusableMealSnapshot> meals,
        ReusableMealSnapshot? meal,
        NutritionTargetScheduleSnapshot? schedule,
        NutritionTargetVersionDraft? effective) : ISmartNutritionQueries
    {
        public static StubSmartNutritionQueries Empty { get; } = new([], null, null, null);

        public Task<IReadOnlyList<ReusableMealSnapshot>> GetReusableMealsAsync(bool includeArchived, CancellationToken cancellationToken = default) =>
            Task.FromResult(meals);

        public Task<ReusableMealSnapshot?> GetReusableMealAsync(Guid reusableMealId, CancellationToken cancellationToken = default) =>
            Task.FromResult(meal?.ReusableMealId == reusableMealId ? meal : null);

        public Task<NutritionTargetScheduleSnapshot?> GetNutritionTargetScheduleAsync(CancellationToken cancellationToken = default) =>
            Task.FromResult(schedule);

        public Task<NutritionTargetVersionDraft?> GetEffectiveNutritionTargetAsync(DateOnly localDate, CancellationToken cancellationToken = default) =>
            Task.FromResult(effective);
    }

    private sealed class StubCatalog : IExternalFoodCatalog
    {
        private readonly FoodCatalogProduct? product;
        private readonly Exception? exception;
        public StubCatalog(FoodCatalogProduct product) => this.product = product;
        public StubCatalog(Exception exception) => this.exception = exception;
        public string? LastSearch { get; private set; }
        public Task<FoodCatalogProduct> GetByBarcodeAsync(string barcode, CancellationToken cancellationToken = default) =>
            exception is null ? Task.FromResult(product!) : Task.FromException<FoodCatalogProduct>(exception);
        public Task<FoodCatalogSearchResult> SearchAsync(string query, int page, int pageSize, CancellationToken cancellationToken = default)
        {
            LastSearch = query;
            return exception is null
                ? Task.FromResult(new FoodCatalogSearchResult([product!], page, false))
                : Task.FromException<FoodCatalogSearchResult>(exception);
        }
    }

    private sealed class StubNutritionQueries(NutritionDaySnapshot? day, IReadOnlyList<NutritionEntrySnapshot> recent)
        : INutritionQueries
    {
        public Task<NutritionDaySnapshot?> GetDayAsync(DateOnly localDate, CancellationToken cancellationToken = default) => Task.FromResult(day);
        public Task<IReadOnlyList<RecentFoodSnapshot>> GetRecentFoodsAsync(int limit, CancellationToken cancellationToken = default) =>
            Task.FromResult(RecentFoods.Compute(recent.Select(entry => new RecentFoodUse(day?.LocalDate ?? default, entry)), limit));
        public Task<IReadOnlyList<NutritionDaySnapshot>> GetDaysAsync(DateOnly from, DateOnly through, CancellationToken cancellationToken = default) =>
            Task.FromResult<IReadOnlyList<NutritionDaySnapshot>>([]);
        public Task<DateOnly?> GetFirstCaffeineDateAsync(CancellationToken cancellationToken = default) =>
            Task.FromResult<DateOnly?>(null);
    }

    private sealed class RequestUserNutritionQueries(IHttpContextAccessor accessor) : INutritionQueries
    {
        public Task<NutritionDaySnapshot?> GetDayAsync(DateOnly localDate, CancellationToken cancellationToken = default)
        {
            string user = accessor.HttpContext?.User.FindFirstValue(ClaimTypes.NameIdentifier) ?? "missing";
            var entry = new NutritionEntrySnapshot(
                Guid.NewGuid(), MealType.Breakfast, 0, user, null, 100m,
                new NutritionTotals(100m, null, null, null),
                new NutritionPer100Grams(100m, null, null, null), null);
            return Task.FromResult<NutritionDaySnapshot?>(new NutritionDaySnapshot(
                Guid.NewGuid(), localDate, [entry], entry.Totals, DateTime.UtcNow, DateTime.UtcNow, 1));
        }

        public Task<IReadOnlyList<RecentFoodSnapshot>> GetRecentFoodsAsync(int limit, CancellationToken cancellationToken = default) =>
            Task.FromResult<IReadOnlyList<RecentFoodSnapshot>>([]);

        public Task<IReadOnlyList<NutritionDaySnapshot>> GetDaysAsync(DateOnly from, DateOnly through, CancellationToken cancellationToken = default) =>
            Task.FromResult<IReadOnlyList<NutritionDaySnapshot>>([]);
        public Task<DateOnly?> GetFirstCaffeineDateAsync(CancellationToken cancellationToken = default) =>
            Task.FromResult<DateOnly?>(null);
    }

    private sealed class HeaderAuthenticationHandler(
        IOptionsMonitor<AuthenticationSchemeOptions> options,
        ILoggerFactory logger,
        UrlEncoder encoder) : AuthenticationHandler<AuthenticationSchemeOptions>(options, logger, encoder)
    {
        protected override Task<AuthenticateResult> HandleAuthenticateAsync()
        {
            if (!Request.Headers.TryGetValue("X-Test-User", out var values) ||
                !Guid.TryParse(values.SingleOrDefault(), out Guid userId))
            {
                return Task.FromResult(AuthenticateResult.NoResult());
            }
            var identity = new ClaimsIdentity([new Claim(ClaimTypes.NameIdentifier, userId.ToString())], Scheme.Name);
            return Task.FromResult(AuthenticateResult.Success(
                new AuthenticationTicket(new ClaimsPrincipal(identity), Scheme.Name)));
        }
    }

    public TestContext TestContext { get; set; } = null!;
}
