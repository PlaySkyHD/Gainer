using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text;
using System.Text.Json;
using Gainer.Api.Composition;
using Gainer.Api.Security;
using Gainer.Contracts.Privacy;
using Gainer.Contracts.Security;
using Gainer.Core.Access;
using Gainer.Infrastructure.Integrations;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Routing;
using Microsoft.AspNetCore.TestHost;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;
using Npgsql;

namespace Gainer.IntegrationTests;

/// <summary>
/// Health-data consent per account (issue #644): endpoints, central enforcement with MCP, the route guard and the
/// revocation that locks the account.
/// </summary>
[TestClass]
public sealed class HealthConsentApiTests
{
    private const string TestOrigin = "https://health-consent.gainer.test";
    private const string Password = "Health-consent-password-42!";
    private const string ConsentPath = "/api/v1/account/health-consent";
    private const string DeletionRequestPath = "/api/v1/account/deletion-request";
    private const string DeletionCountPath = "/api/v1/account-operator/accounts/deletion-requests/count";
    private readonly List<string> keyRingPaths = [];
    private string connectionString = string.Empty;
    private TokenResponse? lastTokens;

    /// <summary>Routes that allow anonymous calls; the consent cannot apply without an account.</summary>
    private static readonly string[] AnonymousRoutes =
    [
        "GET /.well-known/oauth-authorization-server",
        "GET /.well-known/oauth-protected-resource",
        "GET /.well-known/oauth-protected-resource/api/v1/mcp",
        "GET /api/v1/integrations/strava/callback",
        "GET /api/v1/oauth/authorize",
        "GET /api/v1/oauth/authorize.js",
        "GET /api/v1/oauth/authorize/deny",
        "GET /api/v1/system/status",
        "GET /s/og.png",
        "GET /s/{token}",
        "POST /api/v1/auth/invitations/accept",
        "POST /api/v1/oauth/authorize/approve",
        "POST /api/v1/oauth/register",
        "POST /api/v1/oauth/token",
    ];

    /// <summary>Routes an account without consent may still use (sign-in, sessions, consent, admin, invitations).</summary>
    private static readonly string[] ExemptRoutes =
    [
        "DELETE /api/v1/account-operator/accounts/{accountId:guid}",
        "DELETE /api/v1/account/health-consent",
        "DELETE /api/v1/auth/connectors/{id:guid}",
        "DELETE /api/v1/auth/passkeys/{id}",
        "GET /api/v1/account-operator/accounts",
        "GET /api/v1/account-operator/accounts/deletion-requests/count",
        "GET /api/v1/account-operator/feedback",
        "GET /api/v1/account-operator/feedback/{id:guid}",
        "GET /api/v1/account/health-consent",
        "GET /api/v1/auth/connectors",
        "GET /api/v1/auth/passkeys",
        "GET /api/v1/auth/session",
        "POST /api/v1/account-operator/feedback/{id:guid}/status",
        "POST /api/v1/account-operator/invitations",
        "POST /api/v1/account/deletion-request",
        "POST /api/v1/auth/login",
        "POST /api/v1/auth/logout",
        "POST /api/v1/auth/logout-all",
        "POST /api/v1/auth/passkeys",
        "POST /api/v1/auth/passkeys/creation-options",
        "POST /api/v1/auth/passkeys/login",
        "POST /api/v1/auth/passkeys/request-options",
        "POST /api/v1/auth/refresh",
        "PUT /api/v1/account-operator/accounts/{accountId:guid}/role",
        "PUT /api/v1/account-operator/accounts/{accountId:guid}/status",
        "PUT /api/v1/account/health-consent",
    ];

    private static readonly string[] AccountListFields =
        ["accountId", "deletionRequestReason", "deletionRequestedAt", "email", "isAccountOperator", "isActive", "status"];

    public TestContext TestContext { get; set; } = null!;

    [TestCleanup]
    public void DeleteKeyRings()
    {
        foreach (string path in keyRingPaths)
            if (Directory.Exists(path)) Directory.Delete(path, recursive: true);
        keyRingPaths.Clear();
    }

    [TestMethod]
    public async Task GrantStoresVersionAndTimeAndRejectsOtherVersions()
    {
        await using WebApplication app = await CreateApplicationAsync();
        (HttpClient client, Guid userId) = await SignInWithoutConsentAsync(app, "grant@example.test");

        HealthConsentResponse initial = await GetAsync(client);
        Assert.IsFalse(initial.Granted);
        Assert.IsNull(initial.Version);
        Assert.IsNull(initial.GrantedAt);
        Assert.IsNull(initial.RevokedAt);
        Assert.AreEqual(HealthConsentPolicy.CurrentVersion, initial.CurrentVersion);

        using HttpResponseMessage mismatch = await client.PutAsJsonAsync(
            ConsentPath, new GrantHealthConsentRequest(HealthConsentPolicy.CurrentVersion + 1), TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.UnprocessableEntity, mismatch.StatusCode);
        Assert.AreEqual("health_consent_version_mismatch", await ProblemCodeAsync(mismatch));
        Assert.IsFalse((await GetAsync(client)).Granted, "A rejected version must not store anything.");

        HealthConsentResponse granted = await GrantAsync(client);
        Assert.IsTrue(granted.Granted);
        Assert.AreEqual(HealthConsentPolicy.CurrentVersion, granted.Version);
        Assert.IsNotNull(granted.GrantedAt);
        Assert.IsTrue((await GrantAsync(client)).Granted, "Granting again is idempotent.");
        HealthConsentResponse stored = await GetAsync(client);
        Assert.IsTrue(stored.Granted);
        Assert.AreEqual(HealthConsentPolicy.CurrentVersion, stored.Version);

        await using AppDbContext view = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        HealthConsent row = await view.HealthConsents.SingleAsync(TestContext.CancellationToken);
        Assert.AreEqual(HealthConsentPolicy.CurrentVersion, row.Version);
        Assert.IsNull(row.RevokedAtUtc);
    }

    [TestMethod]
    public async Task ConsentBelongsToOneAccountOnly()
    {
        await using WebApplication app = await CreateApplicationAsync();
        (HttpClient owner, Guid ownerId) = await SignInWithoutConsentAsync(app, "consent-a@example.test");
        (HttpClient other, Guid otherId) = await SignInWithoutConsentAsync(app, "consent-b@example.test");

        await GrantAsync(owner);

        Assert.IsFalse((await GetAsync(other)).Granted, "B must not see the consent of A.");
        await AssertConsentRequiredAsync(await other.GetAsync("/api/v1/sync/changes", TestContext.CancellationToken));
        await using AppDbContext ownerView = PostgreSqlTestFixture.CreateContext(connectionString, ownerId);
        Assert.AreEqual(1, await ownerView.HealthConsents.CountAsync(TestContext.CancellationToken));
        await using AppDbContext otherView = PostgreSqlTestFixture.CreateContext(connectionString, otherId);
        Assert.AreEqual(0, await otherView.HealthConsents.CountAsync(TestContext.CancellationToken));
    }

    [TestMethod]
    public async Task WithoutConsentDomainEndpointsSyncPushAndMcpAreRefusedAndExemptRoutesWork()
    {
        await using WebApplication app = await CreateApplicationAsync();
        (HttpClient client, Guid userId) = await SignInWithoutConsentAsync(app, "enforced@example.test");
        string connectorToken = await IssueConnectorTokenAsync(app, userId);

        await AssertConsentRequiredAsync(await client.GetAsync("/api/v1/sync/changes", TestContext.CancellationToken));
        await AssertConsentRequiredAsync(await client.GetAsync("/api/v1/account/ai-consent", TestContext.CancellationToken));
        await AssertConsentRequiredAsync(await client.PostAsJsonAsync(
            "/api/v1/feedback", new { category = "bug", text = "Absturz" }, TestContext.CancellationToken));
        using (var push = new StringContent("{}", Encoding.UTF8, "application/json"))
            await AssertConsentRequiredAsync(await client.PutAsync($"/api/v1/sync/mutations/{Guid.NewGuid()}", push, TestContext.CancellationToken));
        await using (AppDbContext view = PostgreSqlTestFixture.CreateContext(connectionString, userId))
        {
            Assert.AreEqual(0, await view.ProcessedMutations.CountAsync(TestContext.CancellationToken), "A refused push must not apply anything.");
            Assert.AreEqual(0, await view.FeedbackEntries.CountAsync(TestContext.CancellationToken), "Refused feedback must not be stored.");
        }

        using (HttpResponseMessage mcpRefused = await SendMcpAsync(app, connectorToken))
        {
            Assert.IsEmpty(mcpRefused.Headers.WwwAuthenticate, "Missing consent must not ask the client for a new authorization.");
            await AssertConsentRequiredAsync(mcpRefused);
        }

        // Exempt routes keep working: consent, session, sessions of connectors and passkeys.
        Assert.AreEqual(HttpStatusCode.OK, (await client.GetAsync(ConsentPath, TestContext.CancellationToken)).StatusCode);
        Assert.AreEqual(HttpStatusCode.OK, (await client.GetAsync("/api/v1/auth/session", TestContext.CancellationToken)).StatusCode);
        Assert.AreEqual(HttpStatusCode.OK, (await client.GetAsync("/api/v1/auth/connectors", TestContext.CancellationToken)).StatusCode);
        Assert.AreEqual(HttpStatusCode.OK, (await client.GetAsync("/api/v1/auth/passkeys", TestContext.CancellationToken)).StatusCode);
        Assert.AreEqual(HttpStatusCode.OK, (await client.GetAsync("/api/v1/system/status", TestContext.CancellationToken)).StatusCode);

        await GrantAsync(client);

        Assert.AreEqual(HttpStatusCode.OK, (await client.GetAsync("/api/v1/sync/changes", TestContext.CancellationToken)).StatusCode);
        using HttpResponseMessage mcp = await SendMcpAsync(app, connectorToken);
        Assert.AreEqual(HttpStatusCode.OK, mcp.StatusCode, await mcp.Content.ReadAsStringAsync(TestContext.CancellationToken));
    }

    [TestMethod]
    public async Task RevocationLocksTheAccountEndsAppAndConnectorSessionsAndShowsInTheAccountList()
    {
        await using WebApplication app = await CreateApplicationAsync();
        using HttpClient adminClient = CreateClient(app);
        TestSession admin = await CreateAdminAsync(app, adminClient, "admin@example.test");
        (HttpClient member, Guid memberId) = await SignInWithoutConsentAsync(app, "member@example.test");
        TokenResponse memberTokens = lastTokens!;
        await GrantAsync(member);
        string connectorToken = await IssueConnectorTokenAsync(app, memberId);
        Assert.AreEqual(HttpStatusCode.OK, (await SendMcpAsync(app, connectorToken)).StatusCode);

        using HttpResponseMessage revoked = await member.DeleteAsync(ConsentPath, TestContext.CancellationToken);

        Assert.AreEqual(HttpStatusCode.NoContent, revoked.StatusCode, await revoked.Content.ReadAsStringAsync(TestContext.CancellationToken));
        Assert.AreEqual(HttpStatusCode.Unauthorized, (await member.GetAsync(ConsentPath, TestContext.CancellationToken)).StatusCode);
        Assert.AreEqual(HttpStatusCode.Unauthorized, (await SendMcpAsync(app, connectorToken)).StatusCode);
        using (HttpResponseMessage refresh = await BearerTestClient.RefreshAsync(member, memberTokens.RefreshToken))
        {
            Assert.AreEqual(HttpStatusCode.Unauthorized, refresh.StatusCode);
            Assert.AreEqual("account_deactivated", await ProblemCodeAsync(refresh));
        }

        await using (AppDbContext view = PostgreSqlTestFixture.CreateContext(connectionString, memberId))
        {
            HealthConsent row = await view.HealthConsents.SingleAsync(TestContext.CancellationToken);
            Assert.IsNotNull(row.RevokedAtUtc);
            Assert.AreEqual(HealthConsentPolicy.CurrentVersion, row.Version, "The granted version stays as evidence.");
            Assert.AreEqual(AccountDeletionRequestReason.ConsentWithdrawn, (await view.AccountDeletionRequests.SingleAsync(TestContext.CancellationToken)).Reason);
            Assert.IsFalse((await view.Users.SingleAsync(user => user.Id == memberId, TestContext.CancellationToken)).IsActive);
        }

        using HttpResponseMessage list = await SendAsync(adminClient, admin, HttpMethod.Get, "/api/v1/account-operator/accounts");
        string json = await list.Content.ReadAsStringAsync(TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.OK, list.StatusCode, json);
        List<AccountSummaryResponse> accounts = JsonSerializer.Deserialize<List<AccountSummaryResponse>>(json, JsonSerializerOptions.Web)!;
        AccountSummaryResponse revokedAccount = accounts[0];
        Assert.AreEqual(memberId, revokedAccount.AccountId, "Marked accounts come first.");
        Assert.AreEqual("deactivated", revokedAccount.Status);
        Assert.AreEqual("consent_withdrawn", revokedAccount.DeletionRequestReason);
        Assert.IsNotNull(revokedAccount.DeletionRequestedAt);
        AccountSummaryResponse adminRow = accounts.Single(account => account.AccountId == admin.AccountId!.Value);
        Assert.IsNull(adminRow.DeletionRequestedAt);
        Assert.IsNull(adminRow.DeletionRequestReason);
        using JsonDocument document = JsonDocument.Parse(json);
        string[] fields = document.RootElement[0].EnumerateObject().Select(property => property.Name).Order(StringComparer.Ordinal).ToArray();
        Assert.AreSequenceEqual(
            AccountListFields,
            fields,
            "The account list carries no fitness data.");
    }

    [TestMethod]
    public async Task TheLastActiveAdminCannotRevoke()
    {
        await using WebApplication app = await CreateApplicationAsync();
        using HttpClient client = CreateClient(app);
        TestSession admin = await CreateAdminAsync(app, client, "only-admin@example.test");

        using HttpResponseMessage refused = await SendAsync(client, admin, HttpMethod.Delete, ConsentPath);

        Assert.AreEqual(HttpStatusCode.Conflict, refused.StatusCode);
        Assert.AreEqual("last_account_operator", await ProblemCodeAsync(refused));
        await using AppDbContext view = PostgreSqlTestFixture.CreateContext(connectionString, admin.AccountId!.Value);
        HealthConsent row = await view.HealthConsents.SingleAsync(TestContext.CancellationToken);
        Assert.IsNull(row.RevokedAtUtc, "Nothing changes for the last admin.");
        Assert.AreEqual(0, await view.AccountDeletionRequests.CountAsync(TestContext.CancellationToken));
        Assert.IsTrue((await view.Users.SingleAsync(user => user.Id == admin.AccountId!.Value, TestContext.CancellationToken)).IsActive);
    }

    [TestMethod]
    public async Task RevokingWithoutAnEarlierConsentIsStoredWithoutVersion()
    {
        await using WebApplication app = await CreateApplicationAsync();
        (HttpClient client, Guid userId) = await SignInWithoutConsentAsync(app, "never@example.test");

        using HttpResponseMessage revoked = await client.DeleteAsync(ConsentPath, TestContext.CancellationToken);

        Assert.AreEqual(HttpStatusCode.NoContent, revoked.StatusCode);
        await using AppDbContext view = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        HealthConsent row = await view.HealthConsents.SingleAsync(TestContext.CancellationToken);
        Assert.IsNull(row.Version);
        Assert.IsNotNull(row.RevokedAtUtc);
    }

    [TestMethod]
    public async Task DeletionRequestLocksMarksIsIdempotentAndIsCountedForAdminsOnly()
    {
        await using WebApplication app = await CreateApplicationAsync();
        using HttpClient adminClient = CreateClient(app);
        TestSession admin = await CreateAdminAsync(app, adminClient, "deletion-admin@example.test");
        (HttpClient member, Guid memberId) = await SignInWithoutConsentAsync(app, "leaver@example.test");
        TokenResponse memberTokens = lastTokens!;
        await GrantAsync(member);
        (HttpClient other, _) = await SignInWithoutConsentAsync(app, "zz-other@example.test");
        await GrantAsync(other);
        string connectorToken = await IssueConnectorTokenAsync(app, memberId);
        Assert.AreEqual(0, await CountAsync(adminClient, admin));
        using (HttpResponseMessage forbidden = await other.GetAsync(DeletionCountPath, TestContext.CancellationToken))
            Assert.AreEqual(HttpStatusCode.Forbidden, forbidden.StatusCode, "Only admins may read the count.");

        using HttpResponseMessage requested = await member.PostAsync(DeletionRequestPath, null, TestContext.CancellationToken);

        Assert.AreEqual(HttpStatusCode.NoContent, requested.StatusCode, await requested.Content.ReadAsStringAsync(TestContext.CancellationToken));
        Assert.AreEqual(HttpStatusCode.Unauthorized, (await SendMcpAsync(app, connectorToken)).StatusCode);
        using (HttpResponseMessage refresh = await BearerTestClient.RefreshAsync(member, memberTokens.RefreshToken))
        {
            Assert.AreEqual(HttpStatusCode.Unauthorized, refresh.StatusCode);
            Assert.AreEqual("account_deactivated", await ProblemCodeAsync(refresh));
        }

        AccountDeletionRequest first = await ReadRequestAsync(memberId);
        Assert.AreEqual(AccountDeletionRequestReason.DeletionRequested, first.Reason);
        await RequestAgainAsync(app, memberId, AccountDeletionRequestReason.ConsentWithdrawn);
        AccountDeletionRequest again = await ReadRequestAsync(memberId);
        Assert.AreEqual(AccountDeletionRequestReason.DeletionRequested, again.Reason, "A repeated request keeps the first reason.");
        Assert.AreEqual(first.RequestedAtUtc, again.RequestedAtUtc, "A repeated request keeps the first time.");

        Assert.AreEqual(1, await CountAsync(adminClient, admin));
        List<AccountSummaryResponse> accounts = await ListAsync(adminClient, admin);
        Assert.AreEqual(memberId, accounts[0].AccountId, "Marked accounts come first.");
        Assert.AreEqual("deletion_requested", accounts[0].DeletionRequestReason);

        using (HttpResponseMessage reactivated = await SendAsync(
                   adminClient, admin, HttpMethod.Put, $"/api/v1/account-operator/accounts/{memberId}/status", new SetAccountStatusRequest(true)))
            Assert.AreEqual(HttpStatusCode.NoContent, reactivated.StatusCode);

        Assert.AreEqual(0, await CountAsync(adminClient, admin), "A reactivation settles the request.");
        Assert.IsNull((await ListAsync(adminClient, admin)).Single(account => account.AccountId == memberId).DeletionRequestReason);
    }

    [TestMethod]
    public async Task AFailedMarkLeavesTheAccountActiveAndTheConsentStanding()
    {
        await using WebApplication app = await CreateApplicationAsync();
        (HttpClient member, Guid memberId) = await SignInWithoutConsentAsync(app, "atomic@example.test");
        await GrantAsync(member);
        await using (var connection = new NpgsqlConnection(connectionString))
        {
            await connection.OpenAsync(TestContext.CancellationToken);
            await using var command = new NpgsqlCommand(
                """
                CREATE FUNCTION identity.test_fail_mark() RETURNS trigger LANGUAGE plpgsql AS $$
                BEGIN RAISE EXCEPTION 'mark fails'; END $$;
                CREATE TRIGGER test_fail_mark BEFORE INSERT ON identity.account_deletion_requests
                    FOR EACH ROW EXECUTE FUNCTION identity.test_fail_mark();
                """,
                connection);
            await command.ExecuteNonQueryAsync(TestContext.CancellationToken);
        }

        using HttpResponseMessage failed = await member.DeleteAsync(ConsentPath, TestContext.CancellationToken);

        Assert.AreEqual(HttpStatusCode.InternalServerError, failed.StatusCode);
        Assert.IsTrue((await GetAsync(member)).Granted, "The session and the consent survive, so the person can retry.");
        await using AppDbContext view = PostgreSqlTestFixture.CreateContext(connectionString, memberId);
        Assert.IsTrue((await view.Users.SingleAsync(user => user.Id == memberId, TestContext.CancellationToken)).IsActive);
        Assert.IsNull((await view.HealthConsents.SingleAsync(TestContext.CancellationToken)).RevokedAtUtc);
    }

    [TestMethod]
    public async Task TheLastActiveAdminCannotRequestDeletion()
    {
        await using WebApplication app = await CreateApplicationAsync();
        using HttpClient client = CreateClient(app);
        TestSession admin = await CreateAdminAsync(app, client, "last-admin@example.test");

        using HttpResponseMessage refused = await SendAsync(client, admin, HttpMethod.Post, DeletionRequestPath);

        Assert.AreEqual(HttpStatusCode.Conflict, refused.StatusCode);
        Assert.AreEqual("last_account_operator", await ProblemCodeAsync(refused));
        await using AppDbContext view = PostgreSqlTestFixture.CreateContext(connectionString, admin.AccountId!.Value);
        Assert.AreEqual(0, await view.AccountDeletionRequests.CountAsync(TestContext.CancellationToken));
        Assert.IsTrue((await view.Users.SingleAsync(user => user.Id == admin.AccountId!.Value, TestContext.CancellationToken)).IsActive);
    }

    private async Task<AccountDeletionRequest> ReadRequestAsync(Guid userId)
    {
        await using AppDbContext view = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        return await view.AccountDeletionRequests.AsNoTracking().SingleAsync(TestContext.CancellationToken);
    }

    /// <summary>A repeated request reaches the service without a session, as the first one revoked them all.</summary>
    private static async Task RequestAgainAsync(WebApplication app, Guid userId, AccountDeletionRequestReason reason)
    {
        await using AsyncServiceScope scope = app.Services.CreateAsyncScope();
        scope.ServiceProvider.GetRequiredService<BackgroundUserScope>().Enter(userId);
        AccountDeletionRequestResult result = await scope.ServiceProvider
            .GetRequiredService<IAccountDeletionRequests>()
            .RequestAsync(reason);
        Assert.AreEqual(AccountDeletionRequestResult.Requested, result);
    }

    private async Task<int> CountAsync(HttpClient client, TestSession admin)
    {
        using HttpResponseMessage response = await SendAsync(client, admin, HttpMethod.Get, DeletionCountPath);
        Assert.AreEqual(HttpStatusCode.OK, response.StatusCode, await response.Content.ReadAsStringAsync(TestContext.CancellationToken));
        return (await response.Content.ReadFromJsonAsync<DeletionRequestCountResponse>(TestContext.CancellationToken))!.Count;
    }

    private async Task<List<AccountSummaryResponse>> ListAsync(HttpClient client, TestSession admin)
    {
        using HttpResponseMessage response = await SendAsync(client, admin, HttpMethod.Get, "/api/v1/account-operator/accounts");
        Assert.AreEqual(HttpStatusCode.OK, response.StatusCode);
        return (await response.Content.ReadFromJsonAsync<List<AccountSummaryResponse>>(TestContext.CancellationToken))!;
    }

    [TestMethod]
    public async Task EveryAnonymousOrExemptRouteIsListed()
    {
        await using WebApplication app = await CreateApplicationAsync();
        List<(string Route, HealthConsentRule Rule)> routes = ClassifyRoutes(app);
        Assert.Contains(
            route => route.Route.Contains("/api/v1/mcp", StringComparison.Ordinal) && route.Rule == HealthConsentRule.Enforced,
            routes,
            "MCP must be enforced.");

        string[] anonymous = routes.Where(route => route.Rule == HealthConsentRule.Anonymous).Select(route => route.Route).Order(StringComparer.Ordinal).ToArray();
        string[] exempt = routes.Where(route => route.Rule == HealthConsentRule.Exempt).Select(route => route.Route).Order(StringComparer.Ordinal).ToArray();

        Assert.AreSequenceEqual(
            AnonymousRoutes.Order(StringComparer.Ordinal).ToArray(),
            anonymous,
            $"Anonymous routes changed; list them here after review: {Environment.NewLine}{string.Join(Environment.NewLine, anonymous)}");
        Assert.AreSequenceEqual(
            ExemptRoutes.Order(StringComparer.Ordinal).ToArray(),
            exempt,
            $"Routes without health consent changed; list them here after review: {Environment.NewLine}{string.Join(Environment.NewLine, exempt)}");
    }

    [TestMethod]
    public void AnUnlistedExemptRouteTurnsTheGuardRed()
    {
        var endpoint = new RouteEndpoint(
            _ => Task.CompletedTask,
            Microsoft.AspNetCore.Routing.Patterns.RoutePatternFactory.Parse("/api/v1/new-thing"),
            0,
            new EndpointMetadataCollection(new AllowWithoutHealthConsentAttribute(), new HttpMethodMetadata(["GET"])),
            "new");

        Assert.AreEqual(HealthConsentRule.Exempt, HealthConsentEndpointRules.Classify(endpoint));
        Assert.DoesNotContain(Describe(endpoint), ExemptRoutes, "A new exempt route is missing from the list, so the guard fails.");
    }

    private static List<(string Route, HealthConsentRule Rule)> ClassifyRoutes(WebApplication app) =>
        ((IEndpointRouteBuilder)app).DataSources
            .SelectMany(source => source.Endpoints)
            .OfType<RouteEndpoint>()
            .Select(endpoint => (Describe(endpoint), HealthConsentEndpointRules.Classify(endpoint)))
            .Distinct()
            .ToList();

    private static string Describe(RouteEndpoint endpoint)
    {
        IReadOnlyList<string> methods = endpoint.Metadata.GetMetadata<HttpMethodMetadata>()?.HttpMethods ?? ["*"];
        return $"{string.Join(",", methods.Order(StringComparer.Ordinal))} /{endpoint.RoutePattern.RawText?.TrimStart('/')}";
    }

    private static async Task AssertConsentRequiredAsync(HttpResponseMessage response)
    {
        using (response)
        {
            Assert.AreEqual(HttpStatusCode.Forbidden, response.StatusCode, await response.Content.ReadAsStringAsync());
            Assert.AreEqual("health_consent_required", await ProblemCodeAsync(response));
        }
    }

    private async Task<HttpResponseMessage> SendMcpAsync(WebApplication app, string accessToken)
    {
        HttpClient client = CreateClient(app);
        using var request = new HttpRequestMessage(HttpMethod.Post, "/api/v1/mcp")
        {
            Content = new StringContent(
                """{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"test","version":"1"}}}""",
                Encoding.UTF8,
                "application/json"),
        };
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", accessToken);
        request.Headers.Accept.ParseAdd("application/json");
        request.Headers.Accept.ParseAdd("text/event-stream");
        return await client.SendAsync(request, TestContext.CancellationToken);
    }

    private async Task<string> IssueConnectorTokenAsync(WebApplication app, Guid userId)
    {
        await using AsyncServiceScope scope = app.Services.CreateAsyncScope();
        UserManager<AppUser> users = scope.ServiceProvider.GetRequiredService<UserManager<AppUser>>();
        IDeviceSessionService sessions = scope.ServiceProvider.GetRequiredService<IDeviceSessionService>();
        AccessTokenIssuer issuer = scope.ServiceProvider.GetRequiredService<AccessTokenIssuer>();
        AppUser user = await users.FindByIdAsync(userId.ToString()) ?? throw new AssertFailedException();
        IssuedDeviceSession session = await sessions.CreateConnectorAsync(
            user.Id, "Claude", "test-client", canWrite: false, TestContext.CancellationToken);
        return await issuer.IssueAsync(user, session.SessionId, session.Kind, session.CanWrite);
    }

    private async Task<HealthConsentResponse> GetAsync(HttpClient client) =>
        (await client.GetFromJsonAsync<HealthConsentResponse>(ConsentPath, TestContext.CancellationToken))!;

    private async Task<HealthConsentResponse> GrantAsync(HttpClient client)
    {
        using HttpResponseMessage response = await client.PutAsJsonAsync(
            ConsentPath, new GrantHealthConsentRequest(HealthConsentPolicy.CurrentVersion), TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.OK, response.StatusCode, await response.Content.ReadAsStringAsync(TestContext.CancellationToken));
        return (await response.Content.ReadFromJsonAsync<HealthConsentResponse>(TestContext.CancellationToken))!;
    }

    private static async Task<string?> ProblemCodeAsync(HttpResponseMessage response)
    {
        using JsonDocument problem = await JsonDocument.ParseAsync(await response.Content.ReadAsStreamAsync());
        return problem.RootElement.GetProperty("code").GetString();
    }

    private static async Task<HttpResponseMessage> SendAsync(
        HttpClient client,
        TestSession session,
        HttpMethod method,
        string path,
        object? body = null)
    {
        using var request = new HttpRequestMessage(method, path);
        if (body is not null) request.Content = JsonContent.Create(body);
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", session.AccessToken);
        return await client.SendAsync(request);
    }

    /// <summary>An account as it was before the update: signed in, but without consent.</summary>
    private async Task<(HttpClient Client, Guid UserId)> SignInWithoutConsentAsync(WebApplication app, string email)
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

        await PostgreSqlTestFixture.RemoveHealthConsentAsync(connectionString, userId);
        HttpClient client = CreateClient(app);
        lastTokens = await client.AuthenticateAsync(email, Password);
        return (client, userId);
    }

    /// <summary>An active admin with consent (from the template trigger).</summary>
    private static async Task<TestSession> CreateAdminAsync(WebApplication app, HttpClient client, string email)
    {
        await using (AsyncServiceScope scope = app.Services.CreateAsyncScope())
        {
            UserManager<AppUser> users = scope.ServiceProvider.GetRequiredService<UserManager<AppUser>>();
            RoleManager<IdentityRole<Guid>> roles = scope.ServiceProvider.GetRequiredService<RoleManager<IdentityRole<Guid>>>();
            if (!await roles.RoleExistsAsync(AccountRoles.Operator))
                Assert.IsTrue((await roles.CreateAsync(new IdentityRole<Guid>(AccountRoles.Operator))).Succeeded);
            var user = new AppUser { Id = Guid.NewGuid(), UserName = email, Email = email, EmailConfirmed = true };
            Assert.IsTrue((await users.CreateAsync(user, Password)).Succeeded);
            Assert.IsTrue((await users.AddToRoleAsync(user, AccountRoles.Operator)).Succeeded);
        }

        return await TestSession.SignInAsync(client, email, Password);
    }

    private static HttpClient CreateClient(WebApplication app)
    {
        HttpClient client = app.GetTestClient();
        client.BaseAddress = new Uri(TestOrigin);
        return client;
    }

    private async Task<WebApplication> CreateApplicationAsync()
    {
        connectionString = await PostgreSqlTestFixture.CreateMigratedDatabaseAsync();
        string keyRingPath = Path.Combine(Path.GetTempPath(), $"gainer-health-consent-api-{Guid.NewGuid():N}");
        keyRingPaths.Add(keyRingPath);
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
}
