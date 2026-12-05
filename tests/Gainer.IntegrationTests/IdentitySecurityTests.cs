using System.Security.Claims;
using System.Text.Json;
using Gainer.Api.Composition;
using Gainer.Api.Security;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Authentication.BearerToken;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.TestHost;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;

namespace Gainer.IntegrationTests;

[TestClass]
public sealed class IdentitySecurityTests
{
    [TestMethod]
    public async Task AccessTokensAreShortLivedAndSurviveApplicationRestart()
    {
        string keyRingPath = Path.Combine(Path.GetTempPath(), $"gainer-identity-{Guid.NewGuid():N}");

        try
        {
            string userId = Guid.NewGuid().ToString();
            string accessToken;
            await using (WebApplication firstApp = await CreateApplicationAsync(keyRingPath))
            {
                BearerTokenOptions options = BearerOptions(firstApp);
                Assert.AreEqual(GainerIdentityOptions.AccessTokenLifetime, options.BearerTokenExpiration);
                Assert.AreEqual(TimeSpan.FromMinutes(15), options.BearerTokenExpiration);
                var identity = new ClaimsIdentity(
                    [new Claim(ClaimTypes.NameIdentifier, userId)],
                    GainerIdentityOptions.AuthenticationScheme);
                accessToken = options.BearerTokenProtector.Protect(new AuthenticationTicket(
                    new ClaimsPrincipal(identity),
                    GainerIdentityOptions.AuthenticationScheme));
            }

            await using WebApplication restartedApp = await CreateApplicationAsync(keyRingPath);
            AuthenticationTicket? restored = BearerOptions(restartedApp).BearerTokenProtector.Unprotect(accessToken);

            Assert.IsNotNull(restored);
            Assert.AreEqual(userId, restored.Principal.FindFirstValue(ClaimTypes.NameIdentifier));
            Assert.IsNotEmpty(Directory.EnumerateFiles(keyRingPath, "*.xml"));
        }
        finally
        {
            if (Directory.Exists(keyRingPath))
            {
                Directory.Delete(keyRingPath, recursive: true);
            }
        }
    }

    /// <summary>
    /// The app shows the password rules before an invitation is accepted. Both sides check the shared contract
    /// contracts/fixtures/invitation-password-policy.json: a JSON object whose fields requiredLength,
    /// requiredUniqueChars (numbers) and requireDigit, requireLowercase, requireUppercase, requireNonAlphanumeric
    /// (booleans) are all required. A policy change must update the fixture, this server and the app together.
    /// </summary>
    [TestMethod]
    public async Task EffectivePasswordPolicyMatchesTheSharedInvitationContract()
    {
        string keyRingPath = Path.Combine(Path.GetTempPath(), $"gainer-identity-{Guid.NewGuid():N}");
        try
        {
            await using WebApplication app = await CreateApplicationAsync(keyRingPath);
            PasswordOptions password = app.Services.GetRequiredService<IOptions<IdentityOptions>>().Value.Password;
            using JsonDocument fixture = JsonDocument.Parse(await File.ReadAllTextAsync(
                Path.Combine(AppContext.BaseDirectory, "Fixtures", "invitation-password-policy.json"),
                TestContext.CancellationToken));
            JsonElement policy = fixture.RootElement;

            Assert.AreEqual(RequiredInt(policy, "requiredLength"), password.RequiredLength);
            Assert.AreEqual(RequiredInt(policy, "requiredUniqueChars"), password.RequiredUniqueChars);
            Assert.AreEqual(RequiredBool(policy, "requireDigit"), password.RequireDigit);
            Assert.AreEqual(RequiredBool(policy, "requireLowercase"), password.RequireLowercase);
            Assert.AreEqual(RequiredBool(policy, "requireUppercase"), password.RequireUppercase);
            Assert.AreEqual(RequiredBool(policy, "requireNonAlphanumeric"), password.RequireNonAlphanumeric);
        }
        finally
        {
            if (Directory.Exists(keyRingPath))
            {
                Directory.Delete(keyRingPath, recursive: true);
            }
        }
    }

    public TestContext TestContext { get; set; } = null!;

    // No silent default: a missing or mistyped field fails the contract.
    private static int RequiredInt(JsonElement policy, string name) =>
        policy.TryGetProperty(name, out JsonElement value) && value.ValueKind == JsonValueKind.Number
            ? value.GetInt32()
            : throw new AssertFailedException($"The password policy fixture lacks the number '{name}'.");

    private static bool RequiredBool(JsonElement policy, string name) =>
        policy.TryGetProperty(name, out JsonElement value)
            && value.ValueKind is JsonValueKind.True or JsonValueKind.False
            ? value.GetBoolean()
            : throw new AssertFailedException($"The password policy fixture lacks the boolean '{name}'.");

    private static BearerTokenOptions BearerOptions(WebApplication app) =>
        app.Services
            .GetRequiredService<IOptionsMonitor<BearerTokenOptions>>()
            .Get(GainerIdentityOptions.AuthenticationScheme);

    private static async Task<WebApplication> CreateApplicationAsync(string keyRingPath)
    {
        var builder = WebApplication.CreateBuilder();
        builder.Logging.ClearProviders();
        builder.WebHost.UseTestServer();
        builder.Configuration[GainerIdentityOptions.DataProtectionKeysPathConfigurationKey] = keyRingPath;
        builder.Configuration["ConnectionStrings:gainer-db"] =
            "Host=127.0.0.1;Port=1;Database=unused;Username=unused;Password=unused";
        builder.AddGainerApi();
        builder.AddGainerPersistence();
        builder.AddGainerIdentity();

        var app = builder.Build();
        app.MapGainerApi();
        await app.StartAsync();

        return app;
    }
}
