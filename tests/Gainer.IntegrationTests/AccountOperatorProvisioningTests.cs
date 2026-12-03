using System.Security.Claims;
using System.Text.Json;
using Gainer.Api.Composition;
using Gainer.Api.Security;
using Gainer.Core.Access;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.TestHost;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;

namespace Gainer.IntegrationTests;

[TestClass]
public sealed class AccountOperatorProvisioningTests
{
    private readonly List<string> temporaryPaths = [];

    [TestCleanup]
    public void DeleteTemporaryFiles()
    {
        foreach (string path in temporaryPaths)
        {
            if (File.Exists(path))
            {
                File.Delete(path);
            }
            else if (Directory.Exists(path))
            {
                Directory.Delete(path, recursive: true);
            }
        }
    }

    [TestMethod]
    public async Task AccountOperatorPolicyChecksTheRoleInTheDatabaseNotTheToken()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid adminId;
        Guid memberId;
        await using (AsyncServiceScope scope = app.Services.CreateAsyncScope())
        {
            UserManager<AppUser> users = scope.ServiceProvider.GetRequiredService<UserManager<AppUser>>();
            RoleManager<IdentityRole<Guid>> roles = scope.ServiceProvider
                .GetRequiredService<RoleManager<IdentityRole<Guid>>>();
            Assert.IsTrue((await roles.CreateAsync(new IdentityRole<Guid>(AccountRoles.Operator))).Succeeded);
            adminId = await CreateAccountAsync(users, "admin@example.test");
            memberId = await CreateAccountAsync(users, "member@example.test");
            AppUser admin = await users.FindByIdAsync(adminId.ToString()) ?? throw new AssertFailedException();
            Assert.IsTrue((await users.AddToRoleAsync(admin, AccountRoles.Operator)).Succeeded);
        }

        await using AsyncServiceScope authorizationScope = app.Services.CreateAsyncScope();
        IAuthorizationService authorization = authorizationScope.ServiceProvider
            .GetRequiredService<IAuthorizationService>();
        Assert.IsTrue(await IsAuthorizedAsync(authorization, CreatePrincipal(adminId, role: null)));
        // A role claim alone, as an older access token still carries it, is not enough.
        Assert.IsFalse(await IsAuthorizedAsync(
            authorization,
            CreatePrincipal(memberId, AccountOperatorAuthorization.RoleName)));
        Assert.IsFalse(await IsAuthorizedAsync(authorization, CreatePrincipal(memberId, role: null)));
    }

    [TestMethod]
    public async Task ExternalSecretProvisionsExactlyOneOperatorAccount()
    {
        string email = $"operator-{Guid.NewGuid():N}@example.test";
        const string password = "External-only-password-42!";
        string secretPath = Path.Combine(Path.GetTempPath(), $"gainer-operator-{Guid.NewGuid():N}.json");
        temporaryPaths.Add(secretPath);
        await File.WriteAllTextAsync(secretPath, JsonSerializer.Serialize(new { email, password }), TestContext.CancellationToken);

        await using WebApplication app = await CreateApplicationAsync(secretPath);
        await using AsyncServiceScope scope = app.Services.CreateAsyncScope();
        IInitialAccountOperatorProvisioner provisioner = scope.ServiceProvider
            .GetRequiredService<IInitialAccountOperatorProvisioner>();

        InitialAccountOperatorProvisioningResult first = await provisioner.ProvisionAsync(TestContext.CancellationToken);
        InitialAccountOperatorProvisioningResult second = await provisioner.ProvisionAsync(TestContext.CancellationToken);

        Assert.AreEqual(InitialAccountOperatorProvisioningResult.Created, first);
        Assert.AreEqual(InitialAccountOperatorProvisioningResult.AlreadyProvisioned, second);
        UserManager<AppUser> users = scope.ServiceProvider.GetRequiredService<UserManager<AppUser>>();
        AppUser? account = await users.FindByEmailAsync(email);
        Assert.IsNotNull(account);
        Assert.IsTrue(await users.IsInRoleAsync(account, AccountRoles.Owner));
        Assert.IsTrue(await users.IsInRoleAsync(account, AccountRoles.Operator));
        Assert.IsTrue(await users.CheckPasswordAsync(account, password));
        Assert.AreEqual(1, await users.Users.CountAsync(TestContext.CancellationToken));
    }

    [TestMethod]
    public async Task MissingExternalSecretDoesNotCreateDefaultCredentials()
    {
        await using WebApplication app = await CreateApplicationAsync();
        await using AsyncServiceScope scope = app.Services.CreateAsyncScope();
        IInitialAccountOperatorProvisioner provisioner = scope.ServiceProvider
            .GetRequiredService<IInitialAccountOperatorProvisioner>();

        await Assert.ThrowsAsync<InvalidOperationException>(() => provisioner.ProvisionAsync(TestContext.CancellationToken));

        UserManager<AppUser> users = scope.ServiceProvider.GetRequiredService<UserManager<AppUser>>();
        Assert.AreEqual(0, await users.Users.CountAsync(TestContext.CancellationToken));
    }

    private async Task<WebApplication> CreateApplicationAsync(string? secretPath = null)
    {
        string connectionString = await PostgreSqlTestFixture.CreateMigratedDatabaseAsync();

        string keyRingPath = Path.Combine(Path.GetTempPath(), $"gainer-operator-keys-{Guid.NewGuid():N}");
        temporaryPaths.Add(keyRingPath);
        var builder = WebApplication.CreateBuilder();
        builder.Logging.ClearProviders();
        builder.WebHost.UseTestServer();
        builder.Configuration["ConnectionStrings:gainer-db"] = connectionString;
        builder.Configuration[GainerIdentityOptions.DataProtectionKeysPathConfigurationKey] = keyRingPath;
        if (secretPath is not null)
        {
            builder.Configuration[InitialAccountOperatorProvisioning.SecretPathConfigurationKey] = secretPath;
        }

        builder.AddGainerApi();
        builder.AddGainerPersistence();
        builder.AddGainerIdentity();
        var app = builder.Build();
        app.MapGainerApi();
        await app.StartAsync(TestContext.CancellationToken);
        return app;
    }

    private static async Task<bool> IsAuthorizedAsync(IAuthorizationService authorization, ClaimsPrincipal principal)
    {
        AuthorizationResult result = await authorization.AuthorizeAsync(
            principal,
            resource: null,
            AccountOperatorAuthorization.PolicyName);
        return result.Succeeded;
    }

    private static async Task<Guid> CreateAccountAsync(UserManager<AppUser> users, string email)
    {
        var user = new AppUser { Id = Guid.NewGuid(), UserName = email, Email = email, EmailConfirmed = true };
        Assert.IsTrue((await users.CreateAsync(user)).Succeeded);
        return user.Id;
    }

    private static ClaimsPrincipal CreatePrincipal(Guid accountId, string? role)
    {
        List<Claim> claims = [new(ClaimTypes.NameIdentifier, accountId.ToString())];
        if (role is not null)
        {
            claims.Add(new Claim(ClaimTypes.Role, role));
        }

        return new ClaimsPrincipal(new ClaimsIdentity(claims, "test"));
    }

    public TestContext TestContext { get; set; } = null!;
}
