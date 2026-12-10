using System.Globalization;
using System.Text.Json;
using Gainer.Core.Insights;
using Gainer.Core.Integrations;
using Gainer.Core.Training;
using Gainer.Infrastructure.Integrations;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using ModelContextProtocol.Client;
using ModelContextProtocol.Protocol;

namespace Gainer.IntegrationTests;

/// <summary>Sending one cardio session to Strava and reading its Strava state through the connector.</summary>
public sealed partial class ConnectorFlowTests
{
    private const string SendToStravaTool = "send_cardio_session_to_strava";
    private const long StravaAthlete = 4711;
    private static readonly DateTime StravaSessionStart = DateTime.UtcNow.Date.AddDays(-2).AddHours(6).AddMinutes(30);

    [TestMethod]
    public async Task AssistantSendsOwnCardioSessionToStravaOnlyAfterConfirmation()
    {
        var strava = new StravaApiFake { Upload = _ => new StravaUploadState(77, 9001, null, null) };
        await using WebApplication app = await CreateApplicationAsync(services => UseStravaFake(services, strava));
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        await ConnectStravaAsync(app, owner);
        Guid own = await SeedStravaCardioAsync(owner, source: null);
        Guid imported = await SeedStravaCardioAsync(owner, CardioSessionSources.HealthKit);
        Guid foreign = await SeedStravaCardioAsync(other, source: null);

        await using (McpClient mcp = await ConnectStravaWriterAsync(app, "owner@example.test", allowWrite: true))
        {
            Assert.Contains(SendToStravaTool, (await mcp.ListToolsAsync(cancellationToken: TestContext.CancellationToken))
                .Select(tool => tool.Name));
            Assert.IsNull(await StravaStateAsync(mcp, own), "Connected, but nothing was sent yet.");

            // The first call only previews; the export is queued once, also when confirmed twice.
            Dictionary<string, object?> send = new() { ["sessionId"] = own };
            string question = await ConfirmationQuestionAsync(mcp, SendToStravaTool, send);
            DateTime local = TimeZoneInfo.ConvertTimeFromUtc(StravaSessionStart, LocalDays.Default);
            Assert.AreEqual(
                $"Rad-Ergometer vom {local.ToString("dd.MM.yyyy", CultureInfo.InvariantCulture)} um " +
                $"{local.ToString("HH:mm", CultureInfo.InvariantCulture)} (30 min) an Strava senden? Strava ist ein Drittanbieter.",
                question);
            Assert.AreEqual(0, await CountStravaExportsAsync(owner));
            await ConfirmAndWriteAsync(mcp, SendToStravaTool, send);
            Assert.AreEqual(StravaExportStatus.Pending, (await SingleStravaExportAsync(owner)).Status);
            await ConfirmAndWriteAsync(mcp, SendToStravaTool, send);
            Assert.AreEqual(1, await CountStravaExportsAsync(owner), "A second confirmed call adds no second export.");

            using (JsonDocument pending = await JsonAsync(mcp, "get_cardio_session", new() { ["sessionId"] = own }))
            {
                JsonElement state = pending.RootElement.GetProperty("strava");
                Assert.AreEqual("Pending", state.GetProperty("status").GetString());
                Assert.AreEqual(JsonValueKind.Null, state.GetProperty("activityId").ValueKind);
            }

            await RunStravaExportAsync(app, owner);
            Assert.HasCount(1, strava.Uploads);
            using (JsonDocument completed = await JsonAsync(mcp, "get_cardio_session", new() { ["sessionId"] = own }))
            {
                JsonElement state = completed.RootElement.GetProperty("strava");
                Assert.AreEqual("Completed", state.GetProperty("status").GetString());
                Assert.AreEqual(9001, state.GetProperty("activityId").GetInt64());
            }

            // Already on Strava: nothing to confirm and nothing sent again.
            using (JsonDocument unchanged = await JsonAsync(mcp, SendToStravaTool, send))
            {
                Assert.AreEqual("Unchanged", unchanged.RootElement.GetProperty("status").GetString());
                Assert.AreEqual(JsonValueKind.Null, unchanged.RootElement.GetProperty("confirmationToken").ValueKind);
                Assert.AreEqual(9001, unchanged.RootElement.GetProperty("result").GetProperty("activityId").GetInt64());
            }

            await AssertStravaRefusedAsync(mcp, imported, "Apple Health");
            await AssertStravaRefusedAsync(mcp, foreign, "not found");
            Assert.AreEqual(1, await CountStravaExportsAsync(owner));
            Assert.AreEqual(0, await CountStravaExportsAsync(other));
        }

        // The other user only reads: no send tool, no Strava state of the owner's session, none of its own.
        await using (McpClient reader = await ConnectStravaWriterAsync(app, "other@example.test", allowWrite: false))
        {
            Assert.DoesNotContain(SendToStravaTool, (await reader.ListToolsAsync(cancellationToken: TestContext.CancellationToken))
                .Select(tool => tool.Name));
            CallToolResult refused = await CallAsync(reader, SendToStravaTool, new() { ["sessionId"] = foreign });
            Assert.IsTrue(refused.IsError);
            Assert.Contains("may only read", Text(refused));
            Assert.IsNull(await StravaStateAsync(reader, foreign), "Strava is not connected for the other user.");
            CallToolResult ownersSession = await CallAsync(reader, "get_cardio_session", new() { ["sessionId"] = own });
            Assert.IsTrue(ownersSession.IsError);
            Assert.DoesNotContain("9001", Text(ownersSession));
        }

        Assert.HasCount(1, strava.Uploads);
    }

    [TestMethod]
    public async Task SendingToStravaNeedsAWorkingConnection()
    {
        var strava = new StravaApiFake();
        await using WebApplication app = await CreateApplicationAsync(services => UseStravaFake(services, strava));
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid session = await SeedStravaCardioAsync(owner, source: null);

        await using McpClient mcp = await ConnectStravaWriterAsync(app, "owner@example.test", allowWrite: true);
        await AssertStravaRefusedAsync(mcp, session, "Strava is not connected; the user connects it in the Gainer app.");
        Assert.IsNull(await StravaStateAsync(mcp, session));

        await ConnectStravaAsync(app, owner, needsReconnect: true);
        await AssertStravaRefusedAsync(mcp, session, "connected again");
        Assert.AreEqual(0, await CountStravaExportsAsync(owner));
        Assert.IsEmpty(strava.Uploads);
    }

    /// <summary>Strava is configured, its API is the fake, and the test runs the export itself instead of the worker.</summary>
    private static void UseStravaFake(IServiceCollection services, StravaApiFake strava)
    {
        services.Configure<StravaOptions>(options =>
        {
            options.ClientId = "123";
            options.ClientSecret = "secret";
        });
        services.AddSingleton<IStravaApiClient>(strava);
        ServiceDescriptor worker = services.Single(descriptor =>
            descriptor.ServiceType == typeof(IHostedService) && descriptor.ImplementationType == typeof(StravaExportWorker));
        services.Remove(worker);
    }

    private async Task<McpClient> ConnectStravaWriterAsync(WebApplication app, string email, bool allowWrite)
    {
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync(email, Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite);
        return await ConnectMcpAsync(app, tokens.AccessToken);
    }

    private async Task ConnectStravaAsync(WebApplication app, Guid userId, bool needsReconnect = false)
    {
        await using AsyncServiceScope scope = app.Services.CreateAsyncScope();
        StravaTokenVault vault = scope.ServiceProvider.GetRequiredService<StravaTokenVault>();
        DateTime now = DateTime.UtcNow;
        var connection = new StravaConnection
        {
            AthleteId = StravaAthlete,
            AthleteName = "Test",
            Scope = "read,activity:write",
            NeedsReconnect = needsReconnect,
            ConnectedAtUtc = now.AddDays(-10),
            UpdatedAtUtc = now.AddDays(-10),
        };
        vault.Store(connection, new StravaTokens("access", "refresh", now.AddDays(30), StravaAthlete, null));
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        context.StravaConnections.Add(connection);
        await context.SaveChangesAsync(TestContext.CancellationToken);
    }

    /// <summary>A finished 30-minute session two days ago, recorded in Gainer or imported from Apple Health.</summary>
    private async Task<Guid> SeedStravaCardioAsync(Guid userId, string? source)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        var session = new CardioSession
        {
            Id = Guid.NewGuid(),
            ActivityType = CardioActivityTypes.IndoorCycling,
            StartedAtUtc = StravaSessionStart,
            EndedAtUtc = StravaSessionStart.AddMinutes(30),
            SampleIntervalSeconds = 5,
            HeartRateBpm = [120, 130],
            Source = source,
            SourceName = source is null ? null : "Apple Watch",
            CreatedAtUtc = StravaSessionStart.AddMinutes(30),
            UpdatedAtUtc = StravaSessionStart.AddMinutes(30),
            Version = 1,
        };
        context.CardioSessions.Add(session);
        await context.SaveChangesAsync(TestContext.CancellationToken);
        return session.Id;
    }

    /// <summary>One pass of the export for the user, as the worker would run it.</summary>
    private async Task RunStravaExportAsync(WebApplication app, Guid userId)
    {
        await using AsyncServiceScope scope = app.Services.CreateAsyncScope();
        scope.ServiceProvider.GetRequiredService<BackgroundUserScope>().Enter(userId);
        await scope.ServiceProvider.GetRequiredService<StravaExportProcessor>().RunAsync(TestContext.CancellationToken);
    }

    /// <summary>The <c>strava</c> field of <c>get_cardio_session</c>, or null when it is null.</summary>
    private async Task<JsonElement?> StravaStateAsync(McpClient mcp, Guid sessionId)
    {
        using JsonDocument session = await JsonAsync(mcp, "get_cardio_session", new() { ["sessionId"] = sessionId });
        JsonElement state = session.RootElement.GetProperty("strava");
        return state.ValueKind == JsonValueKind.Null ? null : state.Clone();
    }

    private async Task AssertStravaRefusedAsync(McpClient mcp, Guid sessionId, string reason)
    {
        CallToolResult result = await CallAsync(mcp, SendToStravaTool, new() { ["sessionId"] = sessionId });
        Assert.IsTrue(result.IsError, Text(result));
        Assert.Contains(reason, Text(result));
        Assert.DoesNotContain("confirmationToken", Text(result));
    }

    private async Task<int> CountStravaExportsAsync(Guid userId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        return await context.StravaExports.CountAsync(TestContext.CancellationToken);
    }

    private async Task<StravaExport> SingleStravaExportAsync(Guid userId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        return await context.StravaExports.AsNoTracking().SingleAsync(TestContext.CancellationToken);
    }

    /// <summary>Strava without network: uploads are recorded, everything else is unexpected.</summary>
    private sealed class StravaApiFake : IStravaApiClient
    {
        public Func<StravaUpload, StravaUploadState> Upload { get; init; } =
            _ => throw new InvalidOperationException("Unexpected upload.");

        public List<string> Uploads { get; } = [];

        public Task<StravaTokens> ExchangeCodeAsync(string code, CancellationToken cancellationToken = default) =>
            throw new InvalidOperationException("Unexpected exchange.");

        public Task<StravaTokens> RefreshAsync(string refreshToken, CancellationToken cancellationToken = default) =>
            throw new InvalidOperationException("Unexpected refresh.");

        public Task DeauthorizeAsync(string accessToken, CancellationToken cancellationToken = default) =>
            Task.CompletedTask;

        public Task<StravaUploadState> UploadAsync(string accessToken, StravaUpload upload, CancellationToken cancellationToken = default)
        {
            Uploads.Add(upload.ExternalId);
            return Task.FromResult(Upload(upload));
        }

        public Task<StravaUploadState> GetUploadAsync(string accessToken, long uploadId, CancellationToken cancellationToken = default) =>
            Task.FromResult(new StravaUploadState(uploadId, null, null, null));

        public Task SetSportTypeAsync(string accessToken, long activityId, string sportType, CancellationToken cancellationToken = default) =>
            Task.CompletedTask;
    }
}
