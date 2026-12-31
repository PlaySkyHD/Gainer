using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using Gainer.Api.Composition;
using Gainer.Api.Security;
using Gainer.Contracts.Privacy;
using Gainer.Contracts.Training;
using Gainer.Core.Ai;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.TestHost;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;

namespace Gainer.IntegrationTests;

/// <summary>Endpoint of the screenshot import (issue #1338): consent, limits, isolation and silent logs.</summary>
[TestClass]
public sealed class TrainingScreenshotImportApiTests
{
    private const string TestOrigin = "https://import.gainer.test";
    private const string Password = "Import-test-password-42!";
    private const string ImportPath = "/api/v1/training/screenshot-imports";
    private const string SecretPlan = "Geheimplan-4711";
    private readonly List<string> keyRingPaths = [];
    private readonly CollectingLoggerProvider logs = new();
    private string connectionString = string.Empty;

    public TestContext TestContext { get; set; } = null!;

    [TestCleanup]
    public void CleanUp()
    {
        logs.Dispose();
        foreach (string path in keyRingPaths)
            if (Directory.Exists(path)) Directory.Delete(path, recursive: true);
        keyRingPaths.Clear();
    }

    [TestMethod]
    public async Task ImportRequiresSignInAndConsentBeforeTheProvider()
    {
        var provider = new PlanProvider();
        await using WebApplication app = await CreateApplicationAsync(provider);
        using HttpClient anonymous = app.GetTestClient();
        anonymous.BaseAddress = new Uri(TestOrigin);
        using HttpResponseMessage unauthenticated = await SendAsync(anonymous, 1);
        Assert.AreEqual(HttpStatusCode.Unauthorized, unauthenticated.StatusCode);

        HttpClient client = await SignInAsync(app, "import-consent@example.test", grant: false);
        using HttpResponseMessage rejected = await SendAsync(client, 1);

        Assert.AreEqual(HttpStatusCode.Forbidden, rejected.StatusCode);
        Assert.AreEqual("ai_consent_required", await ProblemCodeAsync(rejected));
        Assert.AreEqual(0, provider.Calls);
    }

    [TestMethod]
    public async Task ImportReturnsADraftStoresNothingAndKeepsContentOutOfTheLogs()
    {
        await using WebApplication app = await CreateApplicationAsync(new PlanProvider());
        HttpClient client = await SignInAsync(app, "import-owner@example.test");

        using HttpResponseMessage response = await SendAsync(client, 10);

        string body = await response.Content.ReadAsStringAsync(TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.OK, response.StatusCode, body);
        Assert.IsTrue(response.Headers.CacheControl?.NoStore);
        TrainingScreenshotImportResponse draft = (await response.Content.ReadFromJsonAsync<TrainingScreenshotImportResponse>(TestContext.CancellationToken))!;
        Assert.AreEqual(SecretPlan, draft.Plans.Single().Name);
        Assert.HasCount(9, draft.UnassignedImages);
        Assert.AreEqual(2, draft.RemainingToday);

        await using AppDbContext database = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        Assert.AreEqual(0, await database.TrainingPlans.CountAsync(TestContext.CancellationToken));
        Assert.AreEqual(0, await database.Workouts.CountAsync(TestContext.CancellationToken));
        string logged = string.Join('\n', logs.Messages);
        Assert.IsNotEmpty(logged);
        Assert.DoesNotContain(SecretPlan, logged);
        Assert.DoesNotContain("base64", logged);
    }

    [TestMethod]
    public async Task ImageCountIsLimitedAndTheFourthImportOnlyBlocksThisAccount()
    {
        var provider = new PlanProvider();
        await using WebApplication app = await CreateApplicationAsync(provider);
        HttpClient owner = await SignInAsync(app, "import-a@example.test");
        HttpClient other = await SignInAsync(app, "import-b@example.test");

        using (HttpResponseMessage none = await SendAsync(owner, 0))
        {
            Assert.AreEqual(HttpStatusCode.BadRequest, none.StatusCode);
            Assert.AreEqual("invalid_input", await ProblemCodeAsync(none));
        }
        using (HttpResponseMessage eleven = await SendAsync(owner, 11))
        {
            Assert.AreEqual(HttpStatusCode.BadRequest, eleven.StatusCode);
            Assert.AreEqual("too_many_images", await ProblemCodeAsync(eleven));
        }
        for (int run = 0; run < 3; run++)
        {
            using HttpResponseMessage allowed = await SendAsync(owner, 1);
            Assert.AreEqual(HttpStatusCode.OK, allowed.StatusCode);
        }
        using (HttpResponseMessage fourth = await SendAsync(owner, 1))
        {
            Assert.AreEqual(HttpStatusCode.TooManyRequests, fourth.StatusCode);
            Assert.AreEqual("daily_budget_exhausted", await ProblemCodeAsync(fourth));
        }
        Assert.AreEqual(3, provider.Calls);

        using HttpResponseMessage othersFirst = await SendAsync(other, 1);
        TrainingScreenshotImportResponse draft = (await othersFirst.Content.ReadFromJsonAsync<TrainingScreenshotImportResponse>(TestContext.CancellationToken))!;
        Assert.AreEqual(2, draft.RemainingToday);

        // Meal estimates have their own quota and stay usable.
        using var meal = new MultipartFormDataContent { { new StringContent("250 g Skyr"), "text" } };
        using HttpResponseMessage estimate = await owner.PostAsync("/api/v1/nutrition/meal-estimates", meal, TestContext.CancellationToken);
        Assert.AreNotEqual(HttpStatusCode.TooManyRequests, estimate.StatusCode);
        Assert.AreEqual(5, provider.Calls);
    }

    private Guid userId;

    private async Task<HttpResponseMessage> SendAsync(HttpClient client, int images)
    {
        using var content = new MultipartFormDataContent();
        for (int index = 0; index < images; index++)
        {
            var image = new ByteArrayContent(TrainingScreenshotImportTests.ScreenshotBytes());
            image.Headers.ContentType = new MediaTypeHeaderValue("image/png");
            content.Add(image, "images", $"bild-{index + 1}.png");
        }
        if (images == 0) content.Add(new StringContent("ohne Bild"), "note");
        return await client.PostAsync(ImportPath, content, TestContext.CancellationToken);
    }

    private static async Task<string?> ProblemCodeAsync(HttpResponseMessage response)
    {
        using JsonDocument problem = await JsonDocument.ParseAsync(await response.Content.ReadAsStreamAsync());
        return problem.RootElement.GetProperty("code").GetString();
    }

    private async Task<HttpClient> SignInAsync(WebApplication app, string email, bool grant = true)
    {
        userId = Guid.NewGuid();
        await using (AsyncServiceScope scope = app.Services.CreateAsyncScope())
        {
            UserManager<AppUser> users = scope.ServiceProvider.GetRequiredService<UserManager<AppUser>>();
            IdentityResult result = await users.CreateAsync(new AppUser
            {
                Id = userId,
                UserName = email,
                Email = email,
                EmailConfirmed = true,
                IsActive = true,
            }, Password);
            Assert.IsTrue(result.Succeeded, string.Join(", ", result.Errors.Select(error => error.Code)));
        }

        HttpClient client = app.GetTestClient();
        client.BaseAddress = new Uri(TestOrigin);
        await client.AuthenticateAsync(email, Password);
        if (grant)
        {
            using HttpResponseMessage granted = await client.PutAsJsonAsync(
                "/api/v1/account/ai-consent", new GrantAiConsentRequest(AiConsentPolicy.CurrentVersion), TestContext.CancellationToken);
            Assert.AreEqual(HttpStatusCode.OK, granted.StatusCode);
        }
        return client;
    }

    private async Task<WebApplication> CreateApplicationAsync(PlanProvider provider)
    {
        connectionString = await PostgreSqlTestFixture.CreateMigratedDatabaseAsync();
        string keyRingPath = Path.Combine(Path.GetTempPath(), $"gainer-import-api-{Guid.NewGuid():N}");
        keyRingPaths.Add(keyRingPath);
        var builder = WebApplication.CreateBuilder();
        builder.Logging.ClearProviders();
        builder.Logging.AddProvider(logs);
        builder.Logging.SetMinimumLevel(LogLevel.Debug);
        builder.WebHost.UseTestServer();
        builder.Configuration["ConnectionStrings:gainer-db"] = connectionString;
        builder.Configuration[GainerIdentityOptions.DataProtectionKeysPathConfigurationKey] = keyRingPath;
        builder.AddGainerApi();
        builder.AddGainerPersistence();
        builder.AddGainerIdentity();
        builder.Services.AddSingleton<IOpenAiResponsesProvider>(provider);
        WebApplication app = builder.Build();
        app.MapGainerApi();
        await app.StartAsync(TestContext.CancellationToken);
        return app;
    }

    /// <summary>Always finds one plan in the first image.</summary>
    private sealed class PlanProvider : IOpenAiResponsesProvider
    {
        private int calls;

        public int Calls => Volatile.Read(ref calls);

        public Task<JsonElement> CreateResponseAsync(JsonElement request, int? maxOutputTokens = null, CancellationToken cancellationToken = default)
        {
            Interlocked.Increment(ref calls);
            return Task.FromResult(TrainingScreenshotImportTests.Reply(
                [TrainingScreenshotImportTests.Image(1, "plan", SecretPlan)],
                [TrainingScreenshotImportTests.Plan(SecretPlan)]));
        }
    }

    private sealed class CollectingLoggerProvider : ILoggerProvider
    {
        private readonly System.Collections.Concurrent.ConcurrentQueue<string> messages = new();

        public IEnumerable<string> Messages => messages;

        public ILogger CreateLogger(string categoryName) => new Collector(messages);

        public void Dispose()
        {
            // Nothing to release; the messages end with the test.
        }

        private sealed class Collector(System.Collections.Concurrent.ConcurrentQueue<string> messages) : ILogger
        {
            public IDisposable? BeginScope<TState>(TState state) where TState : notnull => null;

            public bool IsEnabled(LogLevel logLevel) => true;

            public void Log<TState>(LogLevel logLevel, EventId eventId, TState state, Exception? exception, Func<TState, Exception?, string> formatter) =>
                messages.Enqueue($"{formatter(state, exception)} {exception}");
        }
    }
}
