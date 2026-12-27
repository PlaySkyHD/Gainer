using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using Gainer.Api.Composition;
using Gainer.Api.Security;
using Gainer.Contracts.Sync;
using Gainer.Core.Profile;
using Gainer.Core.Training;
using Gainer.Core.Usage;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.TestHost;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;

namespace Gainer.IntegrationTests;

[TestClass]
public sealed class SyncClientApiTests
{
    private const string TestOrigin = "https://sync.gainer.test";
    private const string Email = "sync-client@example.test";
    private const string Password = "Sync-client-password-42!";
    private static readonly string[] ExpectedUsage =
        ["sync setWaterIntake conflict 1", "sync setWaterIntake ok 1", "sync unknown invalid 1"];
    private static readonly string[] HeightOnly = ["heightCm"];
    private static readonly JsonSerializerOptions WebJson = new(JsonSerializerDefaults.Web);
    private string? keyRingPath;

    [TestCleanup]
    public void DeleteKeyRing()
    {
        if (keyRingPath is not null && Directory.Exists(keyRingPath))
            Directory.Delete(keyRingPath, recursive: true);
    }

    [TestMethod]
    public async Task AuthenticatedClientRegistrationBindsAndValidatesThroughHttp()
    {
        await using WebApplication app = await CreateApplicationAsync();
        await CreateUserAsync(app);
        using HttpClient client = app.GetTestClient();
        client.BaseAddress = new Uri(TestOrigin);
        await client.AuthenticateAsync(Email, Password);

        Guid clientId = Guid.NewGuid();
        using HttpResponseMessage registration = await client.PutAsJsonAsync(
            $"/api/v1/sync/clients/{clientId}",
            new RegisterSyncClientRequest(clientId, "Integration iPhone", SyncProtocol.CurrentVersion, false), cancellationToken: TestContext.CancellationToken);

        Assert.AreEqual(HttpStatusCode.OK, registration.StatusCode, await registration.Content.ReadAsStringAsync(TestContext.CancellationToken));
        SyncClientResponse? response = await registration.Content.ReadFromJsonAsync<SyncClientResponse>(TestContext.CancellationToken);
        Assert.IsNotNull(response);
        Assert.AreEqual(clientId, response.ClientId);
        Assert.AreEqual("Integration iPhone", response.DisplayName);
        Assert.IsTrue(response.IsActiveWriter);
    }

    [TestMethod]
    public async Task MutationsAreCountedOnceAndWithoutTextFromTheClient()
    {
        await using WebApplication app = await CreateApplicationAsync();
        await CreateUserAsync(app);
        using HttpClient client = app.GetTestClient();
        client.BaseAddress = new Uri(TestOrigin);
        await client.AuthenticateAsync(Email, Password);
        Guid clientId = Guid.NewGuid();
        using HttpResponseMessage registration = await client.PutAsJsonAsync(
            $"/api/v1/sync/clients/{clientId}",
            new RegisterSyncClientRequest(clientId, "iPhone", SyncProtocol.CurrentVersion, false), cancellationToken: TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.OK, registration.StatusCode);
        Guid dayId = Guid.NewGuid();
        PushMutationRequest Water(int sequence, string operation) => new(
            SyncProtocol.CurrentVersion,
            clientId,
            sequence,
            operation,
            [new ResourceVersionRequest("WaterIntakeDay", dayId, 0)],
            null,
            JsonSerializer.SerializeToElement(
                new { waterIntakeDayId = dayId, localDate = "2026-10-25", baseVersion = 0, amountMl = 750 }));
        async Task PushAsync(Guid mutationId, PushMutationRequest request, HttpStatusCode expected)
        {
            using HttpResponseMessage response = await client.PutAsJsonAsync(
                $"/api/v1/sync/mutations/{mutationId}", request, cancellationToken: TestContext.CancellationToken);
            Assert.AreEqual(expected, response.StatusCode, await response.Content.ReadAsStringAsync(TestContext.CancellationToken));
        }

        Guid stored = Guid.NewGuid();
        await PushAsync(stored, Water(1, "setWaterIntake"), HttpStatusCode.OK);
        await PushAsync(stored, Water(1, "setWaterIntake"), HttpStatusCode.OK);
        await PushAsync(Guid.NewGuid(), Water(2, "setWaterIntake"), HttpStatusCode.Conflict);
        await PushAsync(Guid.NewGuid(), Water(3, "privat"), HttpStatusCode.UnprocessableEntity);

        Assert.AreSequenceEqual(
            ExpectedUsage,
            app.Services.GetRequiredService<UsageCounters>().Take()
                .Select(item => $"{item.Area} {item.Name} {item.Outcome} {item.Count}").ToArray());
    }

    [TestMethod]
    public async Task OlderAppsAreAskedToUpdateOnceWaterIsInTheFeed()
    {
        await using WebApplication app = await CreateApplicationAsync();
        await CreateUserAsync(app);
        using HttpClient client = app.GetTestClient();
        client.BaseAddress = new Uri(TestOrigin);
        await client.AuthenticateAsync(Email, Password);
        Guid clientId = Guid.NewGuid();
        using (HttpResponseMessage registration = await client.PutAsJsonAsync(
            $"/api/v1/sync/clients/{clientId}",
            new RegisterSyncClientRequest(clientId, "Neues iPhone", SyncProtocol.CurrentVersion, false), cancellationToken: TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.OK, registration.StatusCode, await registration.Content.ReadAsStringAsync(TestContext.CancellationToken));
        }

        // An app before protocol 4 pulls without a version and expects version 3.
        using (HttpResponseMessage legacy = await client.GetAsync("/api/v1/sync/changes?after=0&limit=200", TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.OK, legacy.StatusCode);
            PullChangesResponse empty = (await legacy.Content.ReadFromJsonAsync<PullChangesResponse>(TestContext.CancellationToken))!;
            Assert.AreEqual(SyncProtocol.UnversionedPullVersion, empty.ProtocolVersion);
        }

        Guid dayId = Guid.NewGuid();
        using (HttpResponseMessage push = await client.PutAsJsonAsync(
            $"/api/v1/sync/mutations/{Guid.NewGuid()}",
            new PushMutationRequest(
                SyncProtocol.CurrentVersion,
                clientId,
                1,
                "setWaterIntake",
                [new ResourceVersionRequest("WaterIntakeDay", dayId, 0)],
                null,
                JsonSerializer.SerializeToElement(new
                {
                    waterIntakeDayId = dayId,
                    localDate = "2026-10-25",
                    baseVersion = 0,
                    amountMl = 750,
                })), cancellationToken: TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.OK, push.StatusCode, await push.Content.ReadAsStringAsync(TestContext.CancellationToken));
        }

        using (HttpResponseMessage legacy = await client.GetAsync("/api/v1/sync/changes?after=0&limit=200", TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.Conflict, legacy.StatusCode);
            Assert.AreEqual("upgrade_required", await ProblemCodeAsync(legacy));
        }
        using (HttpResponseMessage current = await client.GetAsync(
            $"/api/v1/sync/changes?after=0&limit=200&protocolVersion={SyncProtocol.CurrentVersion}", TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.OK, current.StatusCode);
            PullChangesResponse page = (await current.Content.ReadFromJsonAsync<PullChangesResponse>(TestContext.CancellationToken))!;
            Assert.AreEqual(SyncProtocol.CurrentVersion, page.ProtocolVersion);
            SyncChangeResponse water = page.Batches.Single().Changes.Single();
            Assert.AreEqual("WaterIntakeDay", water.ResourceType);
            Assert.AreEqual(dayId, water.ResourceId);
        }
        using (HttpResponseMessage tooNew = await client.GetAsync(
            $"/api/v1/sync/changes?after=0&limit=200&protocolVersion={SyncProtocol.CurrentVersion + 1}", TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.BadRequest, tooNew.StatusCode);
        }
        using (HttpResponseMessage tooOld = await client.GetAsync("/api/v1/sync/changes?after=0&limit=200&protocolVersion=1", TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.Conflict, tooOld.StatusCode);
            Assert.AreEqual("upgrade_required", await ProblemCodeAsync(tooOld));
        }

        // The old app learns it at registration, where it shows "Aktualisiere die App".
        Guid oldDevice = Guid.NewGuid();
        using HttpResponseMessage oldRegistration = await client.PutAsJsonAsync(
            $"/api/v1/sync/clients/{oldDevice}",
            new RegisterSyncClientRequest(oldDevice, "Altes iPhone", SyncProtocol.UnversionedPullVersion, false), cancellationToken: TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.Conflict, oldRegistration.StatusCode);
        Assert.AreEqual("upgrade_required", await ProblemCodeAsync(oldRegistration));
    }

    [TestMethod]
    public async Task ProtocolSevenAppsAreAskedToUpdateOnceTheProfileIsInTheFeed()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid userId = await CreateUserAsync(app);
        using HttpClient client = app.GetTestClient();
        client.BaseAddress = new Uri(TestOrigin);
        await client.AuthenticateAsync(Email, Password);
        Guid clientId = Guid.NewGuid();
        using (HttpResponseMessage registration = await client.PutAsJsonAsync(
            $"/api/v1/sync/clients/{clientId}",
            new RegisterSyncClientRequest(clientId, "Neues iPhone", SyncProtocol.CurrentVersion, false), cancellationToken: TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.OK, registration.StatusCode, await registration.Content.ReadAsStringAsync(TestContext.CancellationToken));
        }

        // Without a profile in the feed a protocol-7 app still pulls.
        using (HttpResponseMessage before = await client.GetAsync(
            $"/api/v1/sync/changes?after=0&limit=200&protocolVersion={SyncProtocol.TrainingMergeVersion}", TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.OK, before.StatusCode);
        }

        Guid profileId = UserProfileIdentity.For(userId);
        using (HttpResponseMessage push = await client.PutAsJsonAsync(
            $"/api/v1/sync/mutations/{Guid.NewGuid()}",
            new PushMutationRequest(
                SyncProtocol.CurrentVersion,
                clientId,
                1,
                "saveUserProfile",
                [new ResourceVersionRequest("UserProfile", profileId, 0)],
                null,
                JsonSerializer.SerializeToElement(new
                {
                    userProfileId = profileId,
                    baseVersion = 0,
                    values = new { heightCm = 178.5m },
                    explicitFields = HeightOnly,
                })), cancellationToken: TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.OK, push.StatusCode, await push.Content.ReadAsStringAsync(TestContext.CancellationToken));
        }

        using (HttpResponseMessage old = await client.GetAsync(
            $"/api/v1/sync/changes?after=0&limit=200&protocolVersion={SyncProtocol.TrainingMergeVersion}", TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.Conflict, old.StatusCode);
            Assert.AreEqual("upgrade_required", await ProblemCodeAsync(old));
        }
        using (HttpResponseMessage current = await client.GetAsync(
            $"/api/v1/sync/changes?after=0&limit=200&protocolVersion={SyncProtocol.CurrentVersion}", TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.OK, current.StatusCode);
            PullChangesResponse page = (await current.Content.ReadFromJsonAsync<PullChangesResponse>(TestContext.CancellationToken))!;
            SyncChangeResponse profile = page.Batches.Single().Changes.Single();
            Assert.AreEqual("UserProfile", profile.ResourceType);
            Assert.AreEqual(profileId, profile.ResourceId);
        }

        // A protocol-7 app of this account learns it at registration, and cannot push the profile either.
        Guid oldDevice = Guid.NewGuid();
        using HttpResponseMessage oldRegistration = await client.PutAsJsonAsync(
            $"/api/v1/sync/clients/{oldDevice}",
            new RegisterSyncClientRequest(oldDevice, "Altes iPhone", SyncProtocol.TrainingMergeVersion, false), cancellationToken: TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.Conflict, oldRegistration.StatusCode);
        Assert.AreEqual("upgrade_required", await ProblemCodeAsync(oldRegistration));
    }

    [TestMethod]
    public async Task ProtocolEightAppsAreAskedToUpdateOnceACardioSessionIsInTheFeed()
    {
        await using WebApplication app = await CreateApplicationAsync();
        _ = await CreateUserAsync(app);
        using HttpClient client = app.GetTestClient();
        client.BaseAddress = new Uri(TestOrigin);
        await client.AuthenticateAsync(Email, Password);
        Guid clientId = Guid.NewGuid();
        using (HttpResponseMessage registration = await client.PutAsJsonAsync(
            $"/api/v1/sync/clients/{clientId}",
            new RegisterSyncClientRequest(clientId, "Neues iPhone", SyncProtocol.CurrentVersion, false), cancellationToken: TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.OK, registration.StatusCode, await registration.Content.ReadAsStringAsync(TestContext.CancellationToken));
        }

        Guid sessionId = Guid.NewGuid();
        DateTime start = new(2026, 10, 18, 8, 0, 0, DateTimeKind.Utc);
        var session = new CardioSessionValues(
            sessionId, CardioActivityTypes.Running, start, start.AddMinutes(30), new CardioTargetZone(120, 140), 5,
            [120, 125], [], null, 5.2m, null, null, null);
        PushMutationRequest Save(int protocol, long sequence) => new(
            protocol,
            clientId,
            sequence,
            "saveCardioSession",
            [new ResourceVersionRequest("CardioSession", sessionId, 0)],
            null,
            JsonSerializer.SerializeToElement(new { baseVersion = 0, session }, WebJson));

        // A protocol-8 app cannot write a cardio session.
        using (HttpResponseMessage oldPush = await client.PutAsJsonAsync(
            $"/api/v1/sync/mutations/{Guid.NewGuid()}", Save(SyncProtocol.UserProfileVersion, 1), cancellationToken: TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.Conflict, oldPush.StatusCode, await oldPush.Content.ReadAsStringAsync(TestContext.CancellationToken));
            Assert.AreEqual("upgrade_required", await ProblemCodeAsync(oldPush));
        }
        using (HttpResponseMessage push = await client.PutAsJsonAsync(
            $"/api/v1/sync/mutations/{Guid.NewGuid()}", Save(SyncProtocol.CurrentVersion, 1), cancellationToken: TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.OK, push.StatusCode, await push.Content.ReadAsStringAsync(TestContext.CancellationToken));
        }

        using (HttpResponseMessage old = await client.GetAsync(
            $"/api/v1/sync/changes?after=0&limit=200&protocolVersion={SyncProtocol.UserProfileVersion}", TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.Conflict, old.StatusCode);
            Assert.AreEqual("upgrade_required", await ProblemCodeAsync(old));
        }
        // Cardio sessions carry the source manual since protocol 17 (#834), outdoor GPS fields since protocol 18 (#823)
        // and the treadmill since protocol 20 (#937); an older app updates first.
        using (HttpResponseMessage beforeOutdoor = await client.GetAsync(
            $"/api/v1/sync/changes?after=0&limit=200&protocolVersion={SyncProtocol.OutdoorCardioVersion - 1}", TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.Conflict, beforeOutdoor.StatusCode);
            Assert.AreEqual("upgrade_required", await ProblemCodeAsync(beforeOutdoor));
        }
        using (HttpResponseMessage current = await client.GetAsync(
            $"/api/v1/sync/changes?after=0&limit=200&protocolVersion={SyncProtocol.TreadmillVersion}", TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.OK, current.StatusCode);
            PullChangesResponse page = (await current.Content.ReadFromJsonAsync<PullChangesResponse>(TestContext.CancellationToken))!;
            SyncChangeResponse change = page.Batches.Single().Changes.Single();
            Assert.AreEqual("CardioSession", change.ResourceType);
            Assert.AreEqual("Running", change.Snapshot!.Value.GetProperty("activityType").GetString());
        }

        Guid oldDevice = Guid.NewGuid();
        using HttpResponseMessage oldRegistration = await client.PutAsJsonAsync(
            $"/api/v1/sync/clients/{oldDevice}",
            new RegisterSyncClientRequest(oldDevice, "Altes iPhone", SyncProtocol.UserProfileVersion, false), cancellationToken: TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.Conflict, oldRegistration.StatusCode);
        Assert.AreEqual("upgrade_required", await ProblemCodeAsync(oldRegistration));
    }

    [TestMethod]
    public async Task AppsBeforeTheTreadmillMustUpdateAndCurrentAppsKeepTheIncline()
    {
        await using WebApplication app = await CreateApplicationAsync();
        _ = await CreateUserAsync(app);
        using HttpClient client = app.GetTestClient();
        client.BaseAddress = new Uri(TestOrigin);
        await client.AuthenticateAsync(Email, Password);
        Guid clientId = Guid.NewGuid();
        using (HttpResponseMessage registration = await client.PutAsJsonAsync(
            $"/api/v1/sync/clients/{clientId}",
            new RegisterSyncClientRequest(clientId, "Neues iPhone", SyncProtocol.CurrentVersion, false), cancellationToken: TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.OK, registration.StatusCode, await registration.Content.ReadAsStringAsync(TestContext.CancellationToken));
        }

        Guid sessionId = Guid.NewGuid();
        DateTime start = new(2026, 12, 1, 7, 0, 0, DateTimeKind.Utc);
        var session = new CardioSessionValues(
            sessionId, CardioActivityTypes.Treadmill, start, start.AddMinutes(30), null, 5, [], [], null, 5m, null, null,
            null, InclinePercent: 2m);
        PushMutationRequest Save(int protocol, long sequence, long baseVersion, CardioSessionValues values) => new(
            protocol,
            clientId,
            sequence,
            "saveCardioSession",
            [new ResourceVersionRequest("CardioSession", sessionId, baseVersion)],
            null,
            JsonSerializer.SerializeToElement(new { baseVersion, session = values }, WebJson));
        async Task<JsonElement> PullAsync()
        {
            using HttpResponseMessage response = await client.GetAsync(
                $"/api/v1/sync/changes?after=0&limit=200&protocolVersion={SyncProtocol.TreadmillVersion}", TestContext.CancellationToken);
            Assert.AreEqual(HttpStatusCode.OK, response.StatusCode);
            PullChangesResponse page = (await response.Content.ReadFromJsonAsync<PullChangesResponse>(TestContext.CancellationToken))!;
            return page.Batches.SelectMany(batch => batch.Changes).Last().Snapshot!.Value;
        }

        // An app before the treadmill neither writes it nor pulls or registers once the account has cardio sessions.
        using (HttpResponseMessage oldPush = await client.PutAsJsonAsync(
            $"/api/v1/sync/mutations/{Guid.NewGuid()}", Save(SyncProtocol.TreadmillVersion - 1, 1, 0, session), cancellationToken: TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.Conflict, oldPush.StatusCode, await oldPush.Content.ReadAsStringAsync(TestContext.CancellationToken));
            Assert.AreEqual("upgrade_required", await ProblemCodeAsync(oldPush));
        }
        using (HttpResponseMessage push = await client.PutAsJsonAsync(
            $"/api/v1/sync/mutations/{Guid.NewGuid()}", Save(SyncProtocol.TreadmillVersion, 1, 0, session), cancellationToken: TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.OK, push.StatusCode, await push.Content.ReadAsStringAsync(TestContext.CancellationToken));
        }
        using (HttpResponseMessage oldPull = await client.GetAsync(
            $"/api/v1/sync/changes?after=0&limit=200&protocolVersion={SyncProtocol.TreadmillVersion - 1}", TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.Conflict, oldPull.StatusCode);
            Assert.AreEqual("upgrade_required", await ProblemCodeAsync(oldPull));
        }
        Guid oldDevice = Guid.NewGuid();
        using (HttpResponseMessage oldRegistration = await client.PutAsJsonAsync(
            $"/api/v1/sync/clients/{oldDevice}",
            new RegisterSyncClientRequest(oldDevice, "Altes iPhone", SyncProtocol.TreadmillVersion - 1, false), cancellationToken: TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.Conflict, oldRegistration.StatusCode);
            Assert.AreEqual("upgrade_required", await ProblemCodeAsync(oldRegistration));
        }

        JsonElement pulled = await PullAsync();
        Assert.AreEqual("Treadmill", pulled.GetProperty("activityType").GetString());
        Assert.AreEqual(2.0m, pulled.GetProperty("inclinePercent").GetDecimal());

        // Saving the pulled session unchanged keeps the incline.
        using (HttpResponseMessage again = await client.PutAsJsonAsync(
            $"/api/v1/sync/mutations/{Guid.NewGuid()}",
            Save(SyncProtocol.TreadmillVersion, 2, 1, session with { Notes = "Steigung" }),
            cancellationToken: TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.OK, again.StatusCode, await again.Content.ReadAsStringAsync(TestContext.CancellationToken));
        }
        JsonElement saved = await PullAsync();
        Assert.AreEqual("Steigung", saved.GetProperty("notes").GetString());
        Assert.AreEqual(2.0m, saved.GetProperty("inclinePercent").GetDecimal());
    }

    [TestMethod]
    public async Task ProtocolElevenAppsAreAskedToUpdateOnceTheRestSettingsAreInTheFeed()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid userId = await CreateUserAsync(app);
        using HttpClient client = app.GetTestClient();
        client.BaseAddress = new Uri(TestOrigin);
        await client.AuthenticateAsync(Email, Password);
        Guid clientId = Guid.NewGuid();
        using (HttpResponseMessage registration = await client.PutAsJsonAsync(
            $"/api/v1/sync/clients/{clientId}",
            new RegisterSyncClientRequest(clientId, "Neues iPhone", SyncProtocol.CurrentVersion, false), cancellationToken: TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.OK, registration.StatusCode, await registration.Content.ReadAsStringAsync(TestContext.CancellationToken));
        }

        Guid settingsId = TrainingRestSettingsIdentity.For(userId);
        PushMutationRequest Save(int protocol, long sequence) => new(
            protocol,
            clientId,
            sequence,
            "saveTrainingRestSettings",
            [new ResourceVersionRequest("TrainingRestSettings", settingsId, 0)],
            null,
            JsonSerializer.SerializeToElement(new { trainingRestSettingsId = settingsId, baseVersion = 0, warmupRestSeconds = 90 }, WebJson));

        // A protocol-11 app cannot write the settings, and still pulls while none exist.
        using (HttpResponseMessage oldPush = await client.PutAsJsonAsync(
            $"/api/v1/sync/mutations/{Guid.NewGuid()}", Save(SyncProtocol.SequenceScheduleVersion, 1), cancellationToken: TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.Conflict, oldPush.StatusCode, await oldPush.Content.ReadAsStringAsync(TestContext.CancellationToken));
            Assert.AreEqual("upgrade_required", await ProblemCodeAsync(oldPush));
        }
        using (HttpResponseMessage before = await client.GetAsync(
            $"/api/v1/sync/changes?after=0&limit=200&protocolVersion={SyncProtocol.SequenceScheduleVersion}", TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.OK, before.StatusCode);
        }
        using (HttpResponseMessage push = await client.PutAsJsonAsync(
            $"/api/v1/sync/mutations/{Guid.NewGuid()}", Save(SyncProtocol.CurrentVersion, 1), cancellationToken: TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.OK, push.StatusCode, await push.Content.ReadAsStringAsync(TestContext.CancellationToken));
        }

        using (HttpResponseMessage old = await client.GetAsync(
            $"/api/v1/sync/changes?after=0&limit=200&protocolVersion={SyncProtocol.SequenceScheduleVersion}", TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.Conflict, old.StatusCode);
            Assert.AreEqual("upgrade_required", await ProblemCodeAsync(old));
        }
        using (HttpResponseMessage current = await client.GetAsync(
            $"/api/v1/sync/changes?after=0&limit=200&protocolVersion={SyncProtocol.TrainingRestSettingsVersion}", TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.OK, current.StatusCode);
            PullChangesResponse page = (await current.Content.ReadFromJsonAsync<PullChangesResponse>(TestContext.CancellationToken))!;
            SyncChangeResponse change = page.Batches.Single().Changes.Single();
            Assert.AreEqual("TrainingRestSettings", change.ResourceType);
            Assert.AreEqual(settingsId, change.ResourceId);
            Assert.AreEqual(90, change.Snapshot!.Value.GetProperty("warmupRestSeconds").GetInt32());
            Assert.AreEqual(180, change.Snapshot!.Value.GetProperty("normalRestSeconds").GetInt32());
        }

        Guid oldDevice = Guid.NewGuid();
        using HttpResponseMessage oldRegistration = await client.PutAsJsonAsync(
            $"/api/v1/sync/clients/{oldDevice}",
            new RegisterSyncClientRequest(oldDevice, "Altes iPhone", SyncProtocol.SequenceScheduleVersion, false), cancellationToken: TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.Conflict, oldRegistration.StatusCode);
        Assert.AreEqual("upgrade_required", await ProblemCodeAsync(oldRegistration));
    }

    private static async Task<string?> ProblemCodeAsync(HttpResponseMessage response)
    {
        using JsonDocument problem = JsonDocument.Parse(await response.Content.ReadAsStringAsync());
        return problem.RootElement.TryGetProperty("code", out JsonElement code) ? code.GetString() : null;
    }

    private async Task<WebApplication> CreateApplicationAsync()
    {
        string connectionString = await PostgreSqlTestFixture.CreateMigratedDatabaseAsync();

        keyRingPath = Path.Combine(Path.GetTempPath(), $"gainer-sync-api-{Guid.NewGuid():N}");
        var builder = WebApplication.CreateBuilder();
        builder.Logging.ClearProviders();
        builder.WebHost.UseTestServer();
        builder.Configuration["ConnectionStrings:gainer-db"] = connectionString;
        builder.Configuration[GainerIdentityOptions.DataProtectionKeysPathConfigurationKey] = keyRingPath;
        builder.AddGainerApi();
        builder.AddGainerPersistence();
        builder.AddGainerIdentity();

        WebApplication app = builder.Build();
        app.MapGainerApi();
        await app.StartAsync(TestContext.CancellationToken);
        return app;
    }

    private static async Task<Guid> CreateUserAsync(WebApplication app)
    {
        await using AsyncServiceScope scope = app.Services.CreateAsyncScope();
        UserManager<AppUser> users = scope.ServiceProvider.GetRequiredService<UserManager<AppUser>>();
        var id = Guid.NewGuid();
        IdentityResult result = await users.CreateAsync(new AppUser
        {
            Id = id,
            UserName = Email,
            Email = Email,
            EmailConfirmed = true,
            IsActive = true,
        }, Password);
        Assert.IsTrue(result.Succeeded, string.Join(", ", result.Errors.Select(error => error.Code)));
        return id;
    }

    public TestContext TestContext { get; set; } = null!;
}
