using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using Gainer.Api.Composition;
using Gainer.Api.Security;
using Gainer.Contracts.Security;
using Gainer.Core.Access;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.TestHost;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;

namespace Gainer.IntegrationTests;

/// <summary>Several admins, the last-admin rule and the immediate effect of role changes, with real accounts.</summary>
[TestClass]
public sealed partial class AccountAdministrationApiTests
{
    private const string TestOrigin = "https://admins.gainer.test";
    private const string OwnerEmail = "owner@example.test";
    private const string Password = "Admin-password-42!";
    private const string AccountsPath = "/api/v1/account-operator/accounts";
    private static readonly string[] ExpectedListFields = ["accountId", "email", "isActive", "isAccountOperator", "status", "deletionRequestedAt", "deletionRequestReason"];
    private static readonly HttpStatusCode[] OneSuccessOneConflict = [HttpStatusCode.NoContent, HttpStatusCode.Conflict];
    private readonly List<string> keyRingPaths = [];

    public TestContext TestContext { get; set; } = null!;

    [TestCleanup]
    public void DeleteKeyRings()
    {
        foreach (string path in keyRingPaths.Where(Directory.Exists))
        {
            Directory.Delete(path, recursive: true);
        }
    }

    [TestMethod]
    public async Task AdminPromotesAnotherAccountAndRevokedRightsEndOnTheNextRequest()
    {
        await using WebApplication app = await CreateApplicationAsync();
        using HttpClient client = CreateClient(app);
        TestSession owner = await CreateOwnerAsync(app, client);
        (Guid memberId, TestSession member) = await InviteAndAcceptAsync(client, owner, "member@example.test");

        using (HttpResponseMessage before = await SendAsync(client, member, HttpMethod.Get, AccountsPath))
        {
            Assert.AreEqual(HttpStatusCode.Forbidden, before.StatusCode);
        }

        await AssertStatusAsync(HttpStatusCode.NoContent, SetRoleAsync(client, owner, memberId, isAccountOperator: true));
        // Same access token as before the promotion: the role is read from the database.
        IReadOnlyList<AccountSummaryResponse> accounts = await ListAsync(client, member);
        AccountSummaryResponse promoted = accounts.Single(account => account.AccountId == memberId);
        Assert.IsTrue(promoted.IsAccountOperator);
        Assert.AreEqual("active", promoted.Status);
        Assert.IsTrue(await SessionIsOperatorAsync(client, member));

        // Promoting again changes nothing.
        await AssertStatusAsync(HttpStatusCode.NoContent, SetRoleAsync(client, owner, memberId, isAccountOperator: true));

        await AssertStatusAsync(HttpStatusCode.NoContent, SetRoleAsync(client, owner, memberId, isAccountOperator: false));
        using (HttpResponseMessage after = await SendAsync(client, member, HttpMethod.Get, AccountsPath))
        {
            Assert.AreEqual(HttpStatusCode.Forbidden, after.StatusCode);
        }

        Assert.IsFalse(await SessionIsOperatorAsync(client, member));
        await using AsyncServiceScope scope = app.Services.CreateAsyncScope();
        UserManager<AppUser> users = scope.ServiceProvider.GetRequiredService<UserManager<AppUser>>();
        AppUser promotedOnce = await users.FindByIdAsync(memberId.ToString()) ?? throw new AssertFailedException();
        Assert.IsFalse(await users.IsInRoleAsync(promotedOnce, AccountRoles.Owner));
    }

    [TestMethod]
    public async Task ListShowsRoleAndStatusAndOnlyActiveAccountsChangeTheirRole()
    {
        await using WebApplication app = await CreateApplicationAsync();
        using HttpClient client = CreateClient(app);
        TestSession owner = await CreateOwnerAsync(app, client);
        (Guid activeId, _) = await InviteAndAcceptAsync(client, owner, "active@example.test");
        (Guid deactivatedId, _) = await InviteAndAcceptAsync(client, owner, "deactivated@example.test");
        await IssueInvitationAsync(client, owner, "pending@example.test");
        await AssertStatusAsync(
            HttpStatusCode.NoContent,
            SendAsync(client, owner, HttpMethod.Put, $"{AccountsPath}/{deactivatedId}/status", new SetAccountStatusRequest(false)));

        IReadOnlyList<AccountSummaryResponse> accounts = await ListAsync(client, owner);
        AccountSummaryResponse pending = accounts.Single(account => account.Email == "pending@example.test");
        Assert.AreEqual("pending", pending.Status);
        Assert.IsFalse(pending.IsAccountOperator);
        Assert.AreEqual("deactivated", accounts.Single(account => account.AccountId == deactivatedId).Status);
        Assert.AreEqual("active", accounts.Single(account => account.AccountId == activeId).Status);
        AccountSummaryResponse ownerRow = accounts.Single(account => account.Email == OwnerEmail);
        Assert.IsTrue(ownerRow.IsAccountOperator);
        Assert.AreEqual("active", ownerRow.Status);
        using (HttpResponseMessage raw = await SendAsync(client, owner, HttpMethod.Get, AccountsPath))
        {
            string json = await raw.Content.ReadAsStringAsync(TestContext.CancellationToken);
            using JsonDocument document = JsonDocument.Parse(json);
            string[] fields = [.. document.RootElement[0].EnumerateObject().Select(property => property.Name)];
            Assert.AreSequenceEqual(ExpectedListFields, fields);
        }

        await AssertProblemAsync("account_not_active", SetRoleAsync(client, owner, pending.AccountId, true));
        await AssertProblemAsync("account_not_active", SetRoleAsync(client, owner, deactivatedId, true));
        await AssertStatusAsync(HttpStatusCode.NotFound, SetRoleAsync(client, owner, Guid.NewGuid(), true));
    }

    [TestMethod]
    public async Task AtLeastOneActiveAdminRemains()
    {
        await using WebApplication app = await CreateApplicationAsync();
        using HttpClient client = CreateClient(app);
        TestSession owner = await CreateOwnerAsync(app, client);
        Guid ownerId = owner.AccountId!.Value;

        await AssertProblemAsync("last_account_operator", SetRoleAsync(client, owner, ownerId, false));

        (Guid secondId, TestSession second) = await InviteAndAcceptAsync(client, owner, "second@example.test");
        await AssertStatusAsync(HttpStatusCode.NoContent, SetRoleAsync(client, owner, secondId, true));
        await AssertStatusAsync(
            HttpStatusCode.NoContent,
            SendAsync(client, owner, HttpMethod.Put, $"{AccountsPath}/{secondId}/status", new SetAccountStatusRequest(false)));
        // A deactivated admin does not count.
        await AssertProblemAsync("last_account_operator", SetRoleAsync(client, owner, ownerId, false));

        await AssertStatusAsync(
            HttpStatusCode.NoContent,
            SendAsync(client, owner, HttpMethod.Put, $"{AccountsPath}/{secondId}/status", new SetAccountStatusRequest(true)));
        second = await TestSession.SignInAsync(client, "second@example.test", Password);
        await AssertStatusAsync(HttpStatusCode.NoContent, SetRoleAsync(client, owner, ownerId, false));
        using (HttpResponseMessage formerAdmin = await SendAsync(client, owner, HttpMethod.Get, AccountsPath))
        {
            Assert.AreEqual(HttpStatusCode.Forbidden, formerAdmin.StatusCode);
        }

        await ListAsync(client, second);
        await AssertProblemAsync("last_account_operator", SetRoleAsync(client, second, secondId, false));
        await AssertProblemAsync(
            "operator_self_deactivation",
            SendAsync(client, second, HttpMethod.Put, $"{AccountsPath}/{secondId}/status", new SetAccountStatusRequest(false)));

        // The service refuses to deactivate the last active admin even without the controller's self check.
        await using AsyncServiceScope scope = app.Services.CreateAsyncScope();
        IAccountStatusService status = scope.ServiceProvider.GetRequiredService<IAccountStatusService>();
        Assert.AreEqual(
            AccountChangeResult.LastAccountOperator,
            await status.SetActiveAsync(secondId, isActive: false, TestContext.CancellationToken));
    }

    [TestMethod]
    public async Task ConcurrentMutualDemotionLeavesExactlyOneAdmin()
    {
        var rendezvous = new RoleRemovalRendezvous();
        await using WebApplication app = await CreateApplicationAsync(rendezvous);
        using HttpClient client = CreateClient(app);
        TestSession first = await CreateOwnerAsync(app, client);
        (Guid secondId, TestSession second) = await InviteAndAcceptAsync(client, first, "second@example.test");
        await AssertStatusAsync(HttpStatusCode.NoContent, SetRoleAsync(client, first, secondId, true));

        // Each request waits before saving until the other one saved too. Without the lock both count the other
        // one as remaining admin, wait here together and both succeed.
        rendezvous.Arm();
        HttpResponseMessage[] responses = await Task.WhenAll(
            SetRoleAsync(client, first, secondId, false),
            SetRoleAsync(client, second, first.AccountId!.Value, false));
        try
        {
            HttpStatusCode[] statuses = [.. responses.Select(response => response.StatusCode).Order()];
            Assert.AreSequenceEqual(OneSuccessOneConflict, statuses);
            HttpResponseMessage refused = responses.Single(response => response.StatusCode == HttpStatusCode.Conflict);
            using JsonDocument problem = JsonDocument.Parse(
                await refused.Content.ReadAsStringAsync(TestContext.CancellationToken));
            Assert.AreEqual("last_account_operator", problem.RootElement.GetProperty("code").GetString());
        }
        finally
        {
            foreach (HttpResponseMessage response in responses)
            {
                response.Dispose();
            }
        }

        await using AsyncServiceScope scope = app.Services.CreateAsyncScope();
        IAccountDirectoryService directory = scope.ServiceProvider.GetRequiredService<IAccountDirectoryService>();
        IReadOnlyList<AccountIdentitySummary> accounts = await directory.ListAsync(TestContext.CancellationToken);
        Assert.ContainsSingle(account => account.IsAccountOperator, accounts);
    }

    [TestMethod]
    public async Task ConnectorTokenOfAnAdminCannotReachTheAccountManagement()
    {
        await using WebApplication app = await CreateApplicationAsync();
        using HttpClient client = CreateClient(app);
        TestSession owner = await CreateOwnerAsync(app, client);

        string connectorToken;
        await using (AsyncServiceScope scope = app.Services.CreateAsyncScope())
        {
            UserManager<AppUser> users = scope.ServiceProvider.GetRequiredService<UserManager<AppUser>>();
            IDeviceSessionService sessions = scope.ServiceProvider.GetRequiredService<IDeviceSessionService>();
            AccessTokenIssuer issuer = scope.ServiceProvider.GetRequiredService<AccessTokenIssuer>();
            AppUser user = await users.FindByIdAsync(owner.AccountId!.Value.ToString()) ?? throw new AssertFailedException();
            IssuedDeviceSession session = await sessions.CreateConnectorAsync(
                user.Id, "Claude", "test-client", canWrite: true, TestContext.CancellationToken);
            connectorToken = await issuer.IssueAsync(user, session.SessionId, session.Kind, session.CanWrite);
        }

        var connector = new TestSession { AccessToken = connectorToken };
        using HttpResponseMessage response = await SendAsync(client, connector, HttpMethod.Get, AccountsPath);
        Assert.AreEqual(HttpStatusCode.Unauthorized, response.StatusCode);
    }

    [TestMethod]
    public async Task OnlyDeactivatedForeignAccountsAreDeletedByAnAdmin()
    {
        await using WebApplication app = await CreateApplicationAsync();
        using HttpClient client = CreateClient(app);
        TestSession owner = await CreateOwnerAsync(app, client);
        (Guid activeId, TestSession member) = await InviteAndAcceptAsync(client, owner, "active@example.test");
        (Guid deactivatedId, _) = await InviteAndAcceptAsync(client, owner, "deactivated@example.test");
        await IssueInvitationAsync(client, owner, "pending@example.test");
        Guid pendingId = (await ListAsync(client, owner)).Single(account => account.Email == "pending@example.test").AccountId;
        await AssertStatusAsync(HttpStatusCode.NoContent, SetActiveAsync(client, owner, deactivatedId, isActive: false));

        // A member without the admin role is refused before anything happens.
        await AssertStatusAsync(HttpStatusCode.Forbidden, DeleteAccountAsync(client, member, deactivatedId));
        await AssertProblemAsync("operator_self_deletion", DeleteAccountAsync(client, owner, owner.AccountId!.Value));
        await AssertProblemAsync("account_not_deactivated", DeleteAccountAsync(client, owner, activeId));
        await AssertProblemAsync("account_not_deactivated", DeleteAccountAsync(client, owner, pendingId));
        await AssertStatusAsync(HttpStatusCode.NotFound, DeleteAccountAsync(client, owner, Guid.NewGuid()));

        using (HttpResponseMessage deleted = await DeleteAccountAsync(client, owner, deactivatedId))
        {
            Assert.AreEqual(HttpStatusCode.NoContent, deleted.StatusCode);
            Assert.IsEmpty(await deleted.Content.ReadAsByteArrayAsync(TestContext.CancellationToken));
        }

        IReadOnlyList<AccountSummaryResponse> accounts = await ListAsync(client, owner);
        Assert.DoesNotContain(deactivatedId, accounts.Select(account => account.AccountId));
        Assert.HasCount(3, accounts);
        await AssertStatusAsync(HttpStatusCode.NotFound, DeleteAccountAsync(client, owner, deactivatedId));
    }

    [TestMethod]
    public async Task RefreshTellsTheDeviceThatItsAccountIsLockedAndLaterDeleted()
    {
        await using WebApplication app = await CreateApplicationAsync();
        using HttpClient client = CreateClient(app);
        TestSession owner = await CreateOwnerAsync(app, client);
        (Guid lockedId, TokenResponse locked) = await InviteAndAcceptWithTokensAsync(client, owner, "locked@example.test");
        (Guid reactivatedId, TokenResponse reactivated) =
            await InviteAndAcceptWithTokensAsync(client, owner, "reactivated@example.test");

        await AssertStatusAsync(HttpStatusCode.NoContent, SetActiveAsync(client, owner, lockedId, isActive: false));
        await AssertRefreshRejectedAsync(client, locked.RefreshToken, "account_deactivated");
        // Asking again does not change the answer: the device retries on every start.
        await AssertRefreshRejectedAsync(client, locked.RefreshToken, "account_deactivated");

        await AssertStatusAsync(HttpStatusCode.NoContent, DeleteAccountAsync(client, owner, lockedId));
        await AssertRefreshRejectedAsync(client, locked.RefreshToken, "account_deleted");

        // After a reactivation the old session stays revoked and carries no signal.
        await AssertStatusAsync(HttpStatusCode.NoContent, SetActiveAsync(client, owner, reactivatedId, isActive: false));
        await AssertStatusAsync(HttpStatusCode.NoContent, SetActiveAsync(client, owner, reactivatedId, isActive: true));
        await AssertRefreshRejectedAsync(client, reactivated.RefreshToken, "invalid_refresh_token");
        await AssertRefreshRejectedAsync(client, "unknown-refresh-token", "invalid_refresh_token");
    }

    private async Task<WebApplication> CreateApplicationAsync(RoleRemovalRendezvous? rendezvous = null)
    {
        string connectionString = await PostgreSqlTestFixture.CreateMigratedDatabaseAsync();
        string keyRingPath = Path.Combine(Path.GetTempPath(), $"gainer-admins-{Guid.NewGuid():N}");
        keyRingPaths.Add(keyRingPath);
        var builder = WebApplication.CreateBuilder();
        builder.Logging.ClearProviders();
        builder.WebHost.UseTestServer();
        builder.Configuration["ConnectionStrings:gainer-db"] = connectionString;
        builder.Configuration[GainerIdentityOptions.DataProtectionKeysPathConfigurationKey] = keyRingPath;
        builder.AddGainerApi();
        builder.AddGainerPersistence();
        builder.AddGainerIdentity();
        if (rendezvous is not null)
        {
            builder.Services.ConfigureDbContext<AppDbContext>(options => options.AddInterceptors(rendezvous));
        }

        WebApplication app = builder.Build();
        app.MapGainerApi();
        await app.StartAsync(TestContext.CancellationToken);
        return app;
    }

    private static HttpClient CreateClient(WebApplication app)
    {
        HttpClient client = app.GetTestClient();
        client.BaseAddress = new Uri(TestOrigin);
        return client;
    }

    /// <summary>Creates the provisioned operator with both roles, as the server command does, and signs it in.</summary>
    private static async Task<TestSession> CreateOwnerAsync(WebApplication app, HttpClient client)
    {
        await using (AsyncServiceScope scope = app.Services.CreateAsyncScope())
        {
            UserManager<AppUser> users = scope.ServiceProvider.GetRequiredService<UserManager<AppUser>>();
            RoleManager<IdentityRole<Guid>> roles = scope.ServiceProvider
                .GetRequiredService<RoleManager<IdentityRole<Guid>>>();
            Assert.IsTrue((await roles.CreateAsync(new IdentityRole<Guid>(AccountRoles.Operator))).Succeeded);
            var user = new AppUser
            {
                Id = Guid.NewGuid(),
                UserName = OwnerEmail,
                Email = OwnerEmail,
                EmailConfirmed = true,
            };
            Assert.IsTrue((await users.CreateAsync(user, Password)).Succeeded);
            Assert.IsTrue((await users.AddToRolesAsync(user, [AccountRoles.Owner, AccountRoles.Operator])).Succeeded);
        }

        return await TestSession.SignInAsync(client, OwnerEmail, Password);
    }

    private static async Task<InvitationResponse> IssueInvitationAsync(HttpClient client, TestSession admin, string email)
    {
        using HttpResponseMessage response = await SendAsync(
            client,
            admin,
            HttpMethod.Post,
            "/api/v1/account-operator/invitations",
            new CreateInvitationRequest(email));
        Assert.AreEqual(HttpStatusCode.Created, response.StatusCode, await response.Content.ReadAsStringAsync());
        return await response.Content.ReadFromJsonAsync<InvitationResponse>()
            ?? throw new InvalidOperationException("The invitation response was empty.");
    }

    /// <summary>Invites an account and accepts it with a session, as the app does.</summary>
    private static async Task<(Guid AccountId, TestSession Session)> InviteAndAcceptAsync(
        HttpClient client,
        TestSession admin,
        string email)
    {
        InvitationResponse invitation = await IssueInvitationAsync(client, admin, email);
        const string prefix = "/accept-invitation#token=";
        Assert.StartsWith(prefix, invitation.ActivationPath);
        string token = Uri.UnescapeDataString(invitation.ActivationPath[prefix.Length..]);
        using HttpResponseMessage accepted = await client.PostAsJsonAsync(
            "/api/v1/auth/invitations/accept",
            new AcceptInvitationRequest(token, Password, StartSession: true, DeviceName: "Test iPhone"));
        Assert.AreEqual(HttpStatusCode.OK, accepted.StatusCode, await accepted.Content.ReadAsStringAsync());
        TokenResponse tokens = await accepted.Content.ReadFromJsonAsync<TokenResponse>()
            ?? throw new InvalidOperationException("The acceptance response was empty.");
        Guid accountId = await BearerTestClient.ResolveAccountIdAsync(client, tokens.AccessToken);
        return (accountId, new TestSession { AccessToken = tokens.AccessToken });
    }

    private static Task<HttpResponseMessage> SetRoleAsync(
        HttpClient client,
        TestSession admin,
        Guid accountId,
        bool isAccountOperator) =>
        SendAsync(client, admin, HttpMethod.Put, $"{AccountsPath}/{accountId}/role", new SetAccountRoleRequest(isAccountOperator));

    private static Task<HttpResponseMessage> SetActiveAsync(
        HttpClient client,
        TestSession admin,
        Guid accountId,
        bool isActive) =>
        SendAsync(client, admin, HttpMethod.Put, $"{AccountsPath}/{accountId}/status", new SetAccountStatusRequest(isActive));

    private static Task<HttpResponseMessage> DeleteAccountAsync(HttpClient client, TestSession admin, Guid accountId) =>
        SendAsync(client, admin, HttpMethod.Delete, $"{AccountsPath}/{accountId}");

    /// <summary>Like <see cref="InviteAndAcceptAsync"/>, but returns the device's tokens to refresh them later.</summary>
    private static async Task<(Guid AccountId, TokenResponse Tokens)> InviteAndAcceptWithTokensAsync(
        HttpClient client,
        TestSession admin,
        string email)
    {
        InvitationResponse invitation = await IssueInvitationAsync(client, admin, email);
        string token = Uri.UnescapeDataString(invitation.ActivationPath["/accept-invitation#token=".Length..]);
        using HttpResponseMessage accepted = await client.PostAsJsonAsync(
            "/api/v1/auth/invitations/accept",
            new AcceptInvitationRequest(token, Password, StartSession: true, DeviceName: "Test iPhone"));
        Assert.AreEqual(HttpStatusCode.OK, accepted.StatusCode, await accepted.Content.ReadAsStringAsync());
        TokenResponse tokens = await accepted.Content.ReadFromJsonAsync<TokenResponse>()
            ?? throw new InvalidOperationException("The acceptance response was empty.");
        return (await BearerTestClient.ResolveAccountIdAsync(client, tokens.AccessToken), tokens);
    }

    private static async Task AssertRefreshRejectedAsync(HttpClient client, string refreshToken, string code)
    {
        using HttpResponseMessage response = await client.PostAsJsonAsync(
            "/api/v1/auth/refresh",
            new RefreshTokenRequest(refreshToken));
        string json = await response.Content.ReadAsStringAsync();
        Assert.AreEqual(HttpStatusCode.Unauthorized, response.StatusCode, json);
        using JsonDocument problem = JsonDocument.Parse(json);
        Assert.AreEqual(code, problem.RootElement.GetProperty("code").GetString());
    }

    private static async Task<IReadOnlyList<AccountSummaryResponse>> ListAsync(HttpClient client, TestSession admin)
    {
        using HttpResponseMessage response = await SendAsync(client, admin, HttpMethod.Get, AccountsPath);
        Assert.AreEqual(HttpStatusCode.OK, response.StatusCode, await response.Content.ReadAsStringAsync());
        return await response.Content.ReadFromJsonAsync<List<AccountSummaryResponse>>()
            ?? throw new InvalidOperationException("The account list was empty.");
    }

    private static async Task<bool> SessionIsOperatorAsync(HttpClient client, TestSession session)
    {
        using HttpResponseMessage response = await SendAsync(client, session, HttpMethod.Get, "/api/v1/auth/session");
        Assert.AreEqual(HttpStatusCode.OK, response.StatusCode);
        SessionResponse body = await response.Content.ReadFromJsonAsync<SessionResponse>()
            ?? throw new InvalidOperationException("The session response was empty.");
        return body.IsAccountOperator;
    }

    private static async Task<HttpResponseMessage> SendAsync(
        HttpClient client,
        TestSession session,
        HttpMethod method,
        string path,
        object? body = null)
    {
        using var request = new HttpRequestMessage(method, path);
        if (body is not null)
        {
            request.Content = JsonContent.Create(body, body.GetType());
        }

        session.Apply(request);
        return await client.SendAsync(request);
    }

    private static async Task AssertStatusAsync(HttpStatusCode expected, Task<HttpResponseMessage> pending)
    {
        using HttpResponseMessage response = await pending;
        Assert.AreEqual(expected, response.StatusCode, await response.Content.ReadAsStringAsync());
    }

    private static async Task AssertProblemAsync(string code, Task<HttpResponseMessage> pending)
    {
        using HttpResponseMessage response = await pending;
        string json = await response.Content.ReadAsStringAsync();
        Assert.AreEqual(HttpStatusCode.Conflict, response.StatusCode, json);
        using JsonDocument problem = JsonDocument.Parse(json);
        Assert.AreEqual(code, problem.RootElement.GetProperty("code").GetString());
    }

    /// <summary>
    /// Holds each save that removes an admin role until a second one arrives, for at most two seconds. This forces two
    /// concurrent demotions to interleave between their count and their write unless the service serializes them.
    /// </summary>
    private sealed class RoleRemovalRendezvous : SaveChangesInterceptor
    {
        private readonly TaskCompletionSource bothArrived = new(TaskCreationOptions.RunContinuationsAsynchronously);
        private int armed;
        private int arrivals;

        public void Arm() => Volatile.Write(ref armed, 1);

        public override async ValueTask<InterceptionResult<int>> SavingChangesAsync(
            DbContextEventData eventData,
            InterceptionResult<int> result,
            CancellationToken cancellationToken = default)
        {
            bool removesRole = eventData.Context?.ChangeTracker.Entries<IdentityUserRole<Guid>>()
                .Any(entry => entry.State == EntityState.Deleted) == true;
            if (Volatile.Read(ref armed) == 1 && removesRole)
            {
                if (Interlocked.Increment(ref arrivals) >= 2)
                {
                    bothArrived.TrySetResult();
                }

                await Task.WhenAny(bothArrived.Task, Task.Delay(TimeSpan.FromSeconds(2), cancellationToken));
            }

            return result;
        }
    }
}
