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
    private const string ImportedMessage =
        "This session was imported from Apple Health; its recording device sends it to Strava itself.";
    private static readonly DateTime StravaSessionStart = DateTime.UtcNow.Date.AddDays(-2).AddHours(6).AddMinutes(30);

    [TestMethod]
    public async Task AssistantSendsOwnCardioSessionToStravaOnlyAfterConfirmation()
    {
        var strava = new StravaApiFake { Upload = _ => new StravaUploadState(77, null, null, null) };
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

            // The first call only previews; the confirmed call queues one export.
            Dictionary<string, object?> send = new() { ["sessionId"] = own };
            string question = await ConfirmationQuestionAsync(mcp, SendToStravaTool, send);
            DateTime local = TimeZoneInfo.ConvertTimeFromUtc(StravaSessionStart, LocalDays.Default);
            Assert.AreEqual(
                $"Rad-Ergometer vom {local.ToString("dd.MM.yyyy", CultureInfo.InvariantCulture)} um " +
                $"{local.ToString("HH:mm", CultureInfo.InvariantCulture)} (30 min) an Strava senden? Strava ist ein Drittanbieter.",
                question);
            Assert.AreEqual(0, await CountStravaExportsAsync(owner));
            string token = await ConfirmationTokenAsync(mcp, SendToStravaTool, send);
            Dictionary<string, object?> confirmed = new(send) { ["confirmationToken"] = token };
            using (JsonDocument done = await WriteAsync(mcp, SendToStravaTool, confirmed))
            {
                Assert.AreEqual("An Strava übergeben, wird gesendet.", done.RootElement.GetProperty("summary").GetString());
                Assert.AreEqual("Pending", done.RootElement.GetProperty("result").GetProperty("status").GetString());
            }

            // On its way, like the app: no new question, and the confirmed call again adds no second export.
            await AssertStravaUnchangedAsync(mcp, confirmed, "Wird schon an Strava gesendet.", "Pending");
            Assert.AreEqual(1, await CountStravaExportsAsync(owner), "A second confirmed call adds no second export.");
            Assert.AreEqual((StravaExportStatus.Pending, 0), await StravaExportStateAsync(owner));
            Assert.AreEqual("Pending", (await StravaStateAsync(mcp, own))?.GetProperty("status").GetString());

            // Strava still processes the upload, then reports the activity.
            await RunStravaExportAsync(app, owner);
            Assert.HasCount(1, strava.Uploads);
            Assert.AreEqual("Processing", (await StravaStateAsync(mcp, own))?.GetProperty("status").GetString());
            await AssertStravaUnchangedAsync(mcp, send, "Wird schon an Strava gesendet.", "Processing");
            strava.Poll = id => new StravaUploadState(id, 9001, null, null);
            await RunStravaExportAsync(app, owner, dueNow: true);
            JsonElement? completed = await StravaStateAsync(mcp, own);
            Assert.AreEqual("Completed", completed?.GetProperty("status").GetString());
            Assert.AreEqual(9001, completed?.GetProperty("activityId").GetInt64());

            // Already on Strava: nothing to confirm and nothing sent again.
            using (JsonDocument unchanged = await AssertStravaUnchangedAsync(
                mcp, send, "Schon an Strava gesendet (Aktivität 9001).", "Completed"))
            {
                Assert.AreEqual(9001, unchanged.RootElement.GetProperty("result").GetProperty("activityId").GetInt64());
            }

            await AssertStravaRefusedAsync(mcp, imported, ImportedMessage);
            await AssertStravaRefusedAsync(mcp, foreign, "The cardio session was not found.");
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

        Guid imported = await SeedStravaCardioAsync(owner, CardioSessionSources.HealthKit);
        const string notConnected = "Strava is not connected; the user connects it in the Gainer app.";

        // The connection comes before the session: unknown and imported sessions get the same answer without it.
        await using McpClient mcp = await ConnectStravaWriterAsync(app, "owner@example.test", allowWrite: true);
        await AssertStravaRefusedAsync(mcp, session, notConnected);
        await AssertStravaRefusedAsync(mcp, imported, notConnected);
        await AssertStravaRefusedAsync(mcp, Guid.NewGuid(), notConnected);
        Assert.IsNull(await StravaStateAsync(mcp, session));

        // The connection comes before the export's state: a failed export stays as it is until the user reconnects.
        await ConnectStravaAsync(app, owner, needsReconnect: true);
        await SeedFailedStravaExportAsync(owner, session);
        await AssertStravaRefusedAsync(mcp, session, "Strava has to be connected again; the user reconnects it in the Gainer app.");
        Assert.AreEqual((StravaExportStatus.Failed, 3), await StravaExportStateAsync(owner));
        Assert.AreEqual(1, await CountStravaExportsAsync(owner));
        Assert.IsEmpty(strava.Uploads);
    }

    [TestMethod]
    public async Task SendingToStravaNeedsStravaOnTheServer()
    {
        var strava = new StravaApiFake();
        await using WebApplication app = await CreateApplicationAsync(
            services => UseStravaFake(services, strava, configured: false));
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid session = await SeedStravaCardioAsync(owner, source: null);
        const string notAvailable =
            "Strava is not available on this server right now; the user can check it in the Gainer app.";

        // Without Strava on the server the user cannot connect it, so the tool does not ask for that.
        await using McpClient mcp = await ConnectStravaWriterAsync(app, "owner@example.test", allowWrite: true);
        await AssertStravaRefusedAsync(mcp, session, notAvailable);
        await ConnectStravaAsync(app, owner);
        await AssertStravaRefusedAsync(mcp, session, notAvailable);
        Assert.IsNull(await StravaStateAsync(mcp, session));
        Assert.AreEqual(0, await CountStravaExportsAsync(owner));
    }

    [TestMethod]
    public async Task AFailedStravaExportIsSentAgainOnlyAfterConfirmation()
    {
        var strava = new StravaApiFake();
        await using WebApplication app = await CreateApplicationAsync(services => UseStravaFake(services, strava));
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        await ConnectStravaAsync(app, owner);
        Guid session = await SeedStravaCardioAsync(owner, source: null);
        await SeedFailedStravaExportAsync(owner, session);

        await using McpClient mcp = await ConnectStravaWriterAsync(app, "owner@example.test", allowWrite: true);
        JsonElement failed = (await StravaStateAsync(mcp, session))!.Value;
        Assert.AreEqual("Failed", failed.GetProperty("status").GetString());
        Assert.AreEqual("strava_upload_error", failed.GetProperty("errorCode").GetString(), "The reason, as the app shows it.");
        Dictionary<string, object?> send = new() { ["sessionId"] = session };
        string token = await ConfirmationTokenAsync(mcp, SendToStravaTool, send);
        Assert.AreEqual((StravaExportStatus.Failed, 3), await StravaExportStateAsync(owner), "The preview changes nothing.");

        using JsonDocument done = await WriteAsync(mcp, SendToStravaTool, new(send) { ["confirmationToken"] = token });
        Assert.AreEqual("Pending", done.RootElement.GetProperty("result").GetProperty("status").GetString());
        Assert.AreEqual((StravaExportStatus.Pending, 0), await StravaExportStateAsync(owner));
        Assert.AreEqual(1, await CountStravaExportsAsync(owner));

        // Strava may already have a logged session whose creation it did not confirm: the question says to look first.
        Guid logged = await SeedStravaCardioAsync(owner, CardioSessionSources.Manual);
        await SeedFailedStravaExportAsync(owner, logged, StravaExportNames.UnconfirmedCode);
        string question = await ConfirmationQuestionAsync(mcp, SendToStravaTool, new() { ["sessionId"] = logged });
        Assert.EndsWith(
            "Strava ist ein Drittanbieter. Strava hat das letzte Anlegen nicht bestätigt: Prüfe zuerst in Strava, ob die Aktivität schon da ist.",
            question);
    }

    /// <summary>Strava is configured (or not), its API is the fake, and the test runs the export instead of the worker.</summary>
    private static void UseStravaFake(IServiceCollection services, StravaApiFake strava, bool configured = true)
    {
        if (configured)
        {
            services.Configure<StravaOptions>(options =>
            {
                options.ClientId = "123";
                options.ClientSecret = "secret";
            });
        }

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

    /// <summary>A failed export as the worker leaves it, by default one whose file Strava refused.</summary>
    private async Task SeedFailedStravaExportAsync(Guid userId, Guid sessionId, string errorCode = "strava_upload_error")
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        DateTime now = DateTime.UtcNow;
        context.StravaExports.Add(new StravaExport
        {
            Id = Guid.NewGuid(),
            Kind = StravaExportKind.Cardio,
            ResourceId = sessionId,
            AthleteId = StravaAthlete,
            Status = StravaExportStatus.Failed,
            Attempts = 3,
            NextAttemptAtUtc = now.AddHours(-1),
            LastErrorCode = errorCode,
            CreatedAtUtc = now.AddHours(-2),
            UpdatedAtUtc = now.AddHours(-1),
        });
        await context.SaveChangesAsync(TestContext.CancellationToken);
    }

    /// <summary>One pass of the export for the user, as the worker would run it; <paramref name="dueNow"/> skips the wait for the next check.</summary>
    private async Task RunStravaExportAsync(WebApplication app, Guid userId, bool dueNow = false)
    {
        if (dueNow)
        {
            await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
            StravaExport export = await context.StravaExports.SingleAsync(TestContext.CancellationToken);
            export.NextAttemptAtUtc = DateTime.UtcNow.AddSeconds(-1);
            await context.SaveChangesAsync(TestContext.CancellationToken);
        }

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

    /// <summary>The call is a tool error with exactly this own message, never the Strava service's text.</summary>
    private async Task AssertStravaRefusedAsync(McpClient mcp, Guid sessionId, string message)
    {
        CallToolResult result = await CallAsync(mcp, SendToStravaTool, new() { ["sessionId"] = sessionId });
        Assert.IsTrue(result.IsError, Text(result));
        Assert.AreEqual($"An error occurred invoking '{SendToStravaTool}': {message}", Text(result));
    }

    /// <summary>The call ends as Unchanged with the export's state, without a question or token.</summary>
    private async Task<JsonDocument> AssertStravaUnchangedAsync(
        McpClient mcp, Dictionary<string, object?> arguments, string summary, string status)
    {
        JsonDocument result = await JsonAsync(mcp, SendToStravaTool, arguments);
        Assert.AreEqual("Unchanged", result.RootElement.GetProperty("status").GetString());
        Assert.AreEqual(summary, result.RootElement.GetProperty("summary").GetString());
        Assert.AreEqual(JsonValueKind.Null, result.RootElement.GetProperty("confirmationToken").ValueKind);
        Assert.AreEqual(status, result.RootElement.GetProperty("result").GetProperty("status").GetString());
        return result;
    }

    private async Task<(StravaExportStatus Status, int Attempts)> StravaExportStateAsync(Guid userId)
    {
        StravaExport export = await SingleStravaExportAsync(userId);
        return (export.Status, export.Attempts);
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

        public Func<long, StravaUploadState> Poll { get; set; } = id => new StravaUploadState(id, null, null, null);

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
            Task.FromResult(Poll(uploadId));

        public Task SetSportTypeAsync(string accessToken, long activityId, string sportType, CancellationToken cancellationToken = default) =>
            Task.CompletedTask;

        /// <summary>Manual activities created without a file (sessions logged afterwards).</summary>
        public List<StravaManualActivity> Created { get; } = [];

        public Task<long> CreateActivityAsync(
            string accessToken, StravaManualActivity activity, CancellationToken cancellationToken = default)
        {
            Created.Add(activity);
            return Task.FromResult(9100L + Created.Count);
        }
    }
}
