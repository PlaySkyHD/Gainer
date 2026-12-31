using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using Gainer.Api.Composition;
using Gainer.Api.Security;
using Gainer.Contracts.Privacy;
using Gainer.Core.Ai;
using Gainer.Infrastructure.Nutrition;
using Gainer.Infrastructure.Persistence;
using Gainer.Infrastructure.Training;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.TestHost;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;

namespace Gainer.IntegrationTests;

/// <summary>AI consent per account (issue #634): endpoints, isolation and enforcement before quota and provider.</summary>
[TestClass]
public sealed class AiConsentApiTests
{
    private const string TestOrigin = "https://consent.gainer.test";
    private const string Password = "Consent-test-password-42!";
    private const string ConsentPath = "/api/v1/account/ai-consent";
    private readonly List<string> keyRingPaths = [];
    private string connectionString = string.Empty;

    public TestContext TestContext { get; set; } = null!;

    [TestCleanup]
    public void DeleteKeyRings()
    {
        foreach (string path in keyRingPaths)
            if (Directory.Exists(path)) Directory.Delete(path, recursive: true);
        keyRingPaths.Clear();
    }

    [TestMethod]
    public async Task GrantIsIdempotentRejectsOtherVersionsAndRevokeIsIdempotent()
    {
        await using WebApplication app = await CreateApplicationAsync(new CountingProvider(), new CountingQuota(), new CountingQuota());
        (HttpClient client, _) = await SignInAsync(app, "consent-owner@example.test");

        AiConsentResponse initial = await GetAsync(client);
        Assert.IsFalse(initial.Granted);
        Assert.IsNull(initial.Version);
        Assert.IsNull(initial.GrantedAt);
        Assert.AreEqual(AiConsentPolicy.CurrentVersion, initial.CurrentVersion);

        using HttpResponseMessage mismatch = await client.PutAsJsonAsync(ConsentPath, new GrantAiConsentRequest(2), TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.UnprocessableEntity, mismatch.StatusCode);
        Assert.AreEqual("ai_consent_version_mismatch", await ProblemCodeAsync(mismatch));
        Assert.IsFalse((await GetAsync(client)).Granted, "A rejected version must not store anything.");

        AiConsentResponse first = await GrantAsync(client);
        AiConsentResponse second = await GrantAsync(client);
        Assert.IsTrue(first.Granted);
        Assert.AreEqual(1, first.Version);
        Assert.IsNotNull(first.GrantedAt);
        Assert.IsTrue(second.Granted);
        AiConsentResponse stored = await GetAsync(client);
        Assert.IsTrue(stored.Granted);
        Assert.AreEqual(1, stored.Version);

        using HttpResponseMessage revoked = await client.DeleteAsync(ConsentPath, TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.NoContent, revoked.StatusCode);
        using HttpResponseMessage revokedAgain = await client.DeleteAsync(ConsentPath, TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.NoContent, revokedAgain.StatusCode);
        Assert.IsFalse((await GetAsync(client)).Granted);

        using HttpClient anonymous = app.GetTestClient();
        anonymous.BaseAddress = new Uri(TestOrigin);
        using HttpResponseMessage unauthenticated = await anonymous.GetAsync(ConsentPath, TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.Unauthorized, unauthenticated.StatusCode);
    }

    [TestMethod]
    public async Task ConsentBelongsToOneAccountOnly()
    {
        await using WebApplication app = await CreateApplicationAsync(new CountingProvider(), new CountingQuota(), new CountingQuota());
        (HttpClient owner, Guid ownerId) = await SignInAsync(app, "consent-a@example.test");
        (HttpClient other, Guid otherId) = await SignInAsync(app, "consent-b@example.test");

        await GrantAsync(owner);
        Assert.IsFalse((await GetAsync(other)).Granted, "B must not see the consent of A.");
        using (HttpResponseMessage response = await other.DeleteAsync(ConsentPath, TestContext.CancellationToken))
            Assert.AreEqual(HttpStatusCode.NoContent, response.StatusCode);
        Assert.IsTrue((await GetAsync(owner)).Granted, "Revoking as B must leave the consent of A.");

        await using AppDbContext ownerView = PostgreSqlTestFixture.CreateContext(connectionString, ownerId);
        Assert.AreEqual(1, await ownerView.AiConsents.CountAsync(TestContext.CancellationToken));
        await using AppDbContext otherView = PostgreSqlTestFixture.CreateContext(connectionString, otherId);
        Assert.AreEqual(0, await otherView.AiConsents.CountAsync(TestContext.CancellationToken));
    }

    [TestMethod]
    public async Task AiEndpointsRequireCurrentConsentBeforeQuotaAndProvider()
    {
        var provider = new CountingProvider();
        var mealQuota = new CountingQuota();
        var muscleQuota = new CountingQuota();
        await using WebApplication app = await CreateApplicationAsync(provider, mealQuota, muscleQuota);
        (HttpClient client, _) = await SignInAsync(app, "consent-ai@example.test");

        await AssertAllAiEndpointsRejectedAsync(client);
        Assert.AreEqual(0, provider.Calls);
        Assert.AreEqual(0, mealQuota.Calls + muscleQuota.Calls, "Without consent no quota may be used.");

        await GrantAsync(client);
        using (HttpResponseMessage estimate = await client.SendAsync(MealEstimate(), TestContext.CancellationToken))
            Assert.AreNotEqual(HttpStatusCode.Forbidden, estimate.StatusCode);
        using (HttpResponseMessage label = await client.SendAsync(LabelScan(), TestContext.CancellationToken))
            Assert.AreNotEqual(HttpStatusCode.Forbidden, label.StatusCode);
        using (HttpResponseMessage muscles = await client.PostAsJsonAsync(
                   "/api/v1/exercises/muscle-suggestions", MuscleRequest(), TestContext.CancellationToken))
            Assert.AreNotEqual(HttpStatusCode.Forbidden, muscles.StatusCode);
        Assert.AreEqual(2, mealQuota.Calls, "Estimate and label scan reach the quota as before.");
        Assert.AreEqual(1, muscleQuota.Calls);
        Assert.IsGreaterThanOrEqualTo(2, provider.Calls, "Text estimate and muscle suggestion reach the provider.");
    }

    private async Task AssertAllAiEndpointsRejectedAsync(HttpClient client)
    {
        using HttpResponseMessage estimate = await client.SendAsync(MealEstimate(), TestContext.CancellationToken);
        await AssertConsentRequiredAsync(estimate);
        using HttpResponseMessage label = await client.SendAsync(LabelScan(), TestContext.CancellationToken);
        await AssertConsentRequiredAsync(label);
        using HttpResponseMessage muscles = await client.PostAsJsonAsync(
            "/api/v1/exercises/muscle-suggestions", MuscleRequest(), TestContext.CancellationToken);
        await AssertConsentRequiredAsync(muscles);
    }

    private static async Task AssertConsentRequiredAsync(HttpResponseMessage response)
    {
        Assert.AreEqual(HttpStatusCode.Forbidden, response.StatusCode, await response.Content.ReadAsStringAsync());
        Assert.AreEqual("ai_consent_required", await ProblemCodeAsync(response));
    }

    private static HttpRequestMessage MealEstimate() => new(HttpMethod.Post, "/api/v1/nutrition/meal-estimates")
    {
        Content = new MultipartFormDataContent { { new StringContent("250 g Skyr"), "text" } },
    };

    private static HttpRequestMessage LabelScan()
    {
        var content = new MultipartFormDataContent
        {
            { new ByteArrayContent([0x89, 0x50, 0x4E, 0x47]), "image", "label.png" }
        };
        return new HttpRequestMessage(HttpMethod.Post, "/api/v1/nutrition/label-scans") { Content = content };
    }

    private static object MuscleRequest() => new { name = "Rudern Maschine", exerciseType = "strength", notes = (string?)null, turns = Array.Empty<object>() };

    private async Task<AiConsentResponse> GetAsync(HttpClient client) =>
        (await client.GetFromJsonAsync<AiConsentResponse>(ConsentPath, TestContext.CancellationToken))!;

    private async Task<AiConsentResponse> GrantAsync(HttpClient client)
    {
        using HttpResponseMessage response = await client.PutAsJsonAsync(
            ConsentPath, new GrantAiConsentRequest(AiConsentPolicy.CurrentVersion), TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.OK, response.StatusCode, await response.Content.ReadAsStringAsync(TestContext.CancellationToken));
        return (await response.Content.ReadFromJsonAsync<AiConsentResponse>(TestContext.CancellationToken))!;
    }

    private static async Task<string?> ProblemCodeAsync(HttpResponseMessage response)
    {
        using JsonDocument problem = await JsonDocument.ParseAsync(await response.Content.ReadAsStreamAsync());
        return problem.RootElement.GetProperty("code").GetString();
    }

    private static async Task<(HttpClient Client, Guid UserId)> SignInAsync(WebApplication app, string email)
    {
        Guid userId = Guid.NewGuid();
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
        return (client, userId);
    }

    private async Task<WebApplication> CreateApplicationAsync(
        CountingProvider provider,
        CountingQuota mealQuota,
        CountingQuota muscleQuota)
    {
        connectionString = await PostgreSqlTestFixture.CreateMigratedDatabaseAsync();
        string keyRingPath = Path.Combine(Path.GetTempPath(), $"gainer-ai-consent-api-{Guid.NewGuid():N}");
        keyRingPaths.Add(keyRingPath);
        var builder = WebApplication.CreateBuilder();
        builder.Logging.ClearProviders();
        builder.WebHost.UseTestServer();
        builder.Configuration["ConnectionStrings:gainer-db"] = connectionString;
        builder.Configuration[GainerIdentityOptions.DataProtectionKeysPathConfigurationKey] = keyRingPath;
        builder.AddGainerApi();
        builder.AddGainerPersistence();
        builder.AddGainerIdentity();
        builder.Services.AddSingleton<IOpenAiResponsesProvider>(provider);
        builder.Services.AddSingleton<IMealEstimationQuota>(mealQuota);
        builder.Services.AddSingleton<IMuscleSuggestionQuota>(muscleQuota);
        WebApplication app = builder.Build();
        app.MapGainerApi();
        await app.StartAsync(TestContext.CancellationToken);
        return app;
    }

    /// <summary>Counts provider calls and fails like an unavailable provider.</summary>
    private sealed class CountingProvider : IOpenAiResponsesProvider
    {
        private int calls;

        public int Calls => Volatile.Read(ref calls);

        public Task<JsonElement> CreateResponseAsync(JsonElement request, int? maxOutputTokens = null, CancellationToken cancellationToken = default)
        {
            Interlocked.Increment(ref calls);
            throw new OpenAiProviderException("provider_unavailable", "Test provider is unavailable.", 503);
        }
    }

    private sealed class CountingQuota : IMealEstimationQuota, IMuscleSuggestionQuota
    {
        private int calls;

        public int Calls => Volatile.Read(ref calls);

        public ValueTask<IAsyncDisposable> AcquireAsync(Guid userId, CancellationToken cancellationToken = default)
        {
            Interlocked.Increment(ref calls);
            return ValueTask.FromResult<IAsyncDisposable>(new Lease());
        }

        private sealed class Lease : IAsyncDisposable
        {
            public ValueTask DisposeAsync() => ValueTask.CompletedTask;
        }
    }
}
