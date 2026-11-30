using System.Text.Json;
using Gainer.Contracts.Sync;
using Gainer.Core.Mutations;
using Gainer.Core.Profile;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using Microsoft.EntityFrameworkCore;
using ModelContextProtocol.Client;
using ModelContextProtocol.Protocol;

namespace Gainer.IntegrationTests;

/// <summary>get_profile and set_profile: own profile only, confirmation only when a stored value changes.</summary>
public sealed partial class ConnectorFlowTests
{
    private static readonly string[] AllCalculatorFields = ["birthDate", "heightCm", "sex"];
    private static readonly string[] MissingBirthDate = ["birthDate"];

    [TestMethod]
    public async Task AssistantReadsAndSetsTheProfileOnlyForItsOwner()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        await SeedProfileAsync(other, new UserProfileValues(HeightCm: 199m, Sex: ProfileSex.Female, MaxHeartRateBpm: 201));
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        Guid phone = await RegisterWriterAsync(appClient, SyncProtocol.TrainingMergeVersion);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: true);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        // Nothing entered yet: the other user's profile stays invisible.
        using (JsonDocument empty = await JsonAsync(mcp, "get_profile", []))
        {
            Assert.IsFalse(empty.RootElement.GetProperty("saved").GetBoolean());
            Assert.IsTrue(IsEmpty(empty.RootElement, "heightCm"));
            Assert.AreSequenceEqual(AllCalculatorFields, Strings(empty.RootElement.GetProperty("missingForCalculator")));
        }

        // A protocol-7 app does not know the profile; the write waits for the update.
        CallToolResult oldApp = await CallAsync(mcp, "set_profile", new() { ["heightCm"] = 182.5m });
        Assert.IsTrue(oldApp.IsError);
        Assert.Contains("update the app", Text(oldApp));
        await RegisterWriterAsync(appClient, SyncProtocol.CurrentVersion, phone);

        // Filling empty fields needs no confirmation.
        using (JsonDocument saved = await WriteAsync(mcp, "set_profile", new() { ["heightCm"] = 182.5m, ["sex"] = "Male" }))
        {
            JsonElement result = saved.RootElement.GetProperty("result");
            Assert.AreEqual(182.5m, result.GetProperty("heightCm").GetDecimal());
            Assert.AreEqual("Male", result.GetProperty("sex").GetString());
            Assert.AreSequenceEqual(MissingBirthDate, Strings(result.GetProperty("missingForCalculator")));
        }

        using (JsonDocument unchanged = await JsonAsync(mcp, "set_profile", new() { ["heightCm"] = 182.5m }))
        {
            Assert.AreEqual("Unchanged", unchanged.RootElement.GetProperty("status").GetString());
        }

        // Changing a stored value and clearing one need the user's confirmation.
        await ConfirmAndWriteAsync(mcp, "set_profile", new() { ["heightCm"] = 183m, ["birthDate"] = "1990-05-17" });
        await ConfirmAndWriteAsync(mcp, "set_profile", new() { ["clear"] = new[] { "sex" } });
        CallToolResult invalid = await CallAsync(mcp, "set_profile", new() { ["restingHeartRateBpm"] = 29 });
        Assert.IsTrue(invalid.IsError);
        Assert.Contains("restingHeartRateBpm", Text(invalid));
        CallToolResult unknown = await CallAsync(mcp, "set_profile", new() { ["clear"] = new[] { "weight" } });
        Assert.IsTrue(unknown.IsError);

        using (JsonDocument profile = await JsonAsync(mcp, "get_profile", []))
        {
            JsonElement root = profile.RootElement;
            Assert.IsTrue(root.GetProperty("saved").GetBoolean());
            Assert.AreEqual("1990-05-17", root.GetProperty("birthDate").GetString());
            Assert.IsGreaterThanOrEqualTo(36, root.GetProperty("ageYears").GetInt32());
            Assert.AreEqual(183m, root.GetProperty("heightCm").GetDecimal());
            Assert.IsTrue(IsEmpty(root, "sex"));
            Assert.IsTrue(IsEmpty(root, "maxHeartRateBpm"));
        }

        await using (AppDbContext ownerContext = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            UserProfile stored = await ownerContext.UserProfiles.SingleAsync(TestContext.CancellationToken);
            Assert.AreEqual(UserProfileIdentity.For(owner), stored.Id);
            Assert.AreEqual(
                UserProfileFields.BirthDate | UserProfileFields.HeightCm | UserProfileFields.Sex,
                stored.InitializedFields);
        }

        await using AppDbContext otherContext = PostgreSqlTestFixture.CreateContext(connectionString, other);
        UserProfile foreign = await otherContext.UserProfiles.SingleAsync(TestContext.CancellationToken);
        Assert.AreEqual(199m, foreign.HeightCm);
        Assert.AreEqual(ProfileSex.Female, foreign.Sex);
        Assert.AreEqual(1L, foreign.Version);
    }

    private async Task SeedProfileAsync(Guid userId, UserProfileValues values)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        await new UserProfileMutationHandler(context, new CurrentUser(userId), TimeProvider.System).SaveAsync(
            SaveUserProfileMutation.Create(
                MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1),
                new UserProfileChange(UserProfileIdentity.For(userId), 0, values, UserProfileFieldRules.Present(values)),
                DateTime.UtcNow),
            TestContext.CancellationToken);
    }

    /// <summary>The tool output leaves empty values out or writes them as null.</summary>
    private static bool IsEmpty(JsonElement item, string name) =>
        !item.TryGetProperty(name, out JsonElement value) || value.ValueKind == JsonValueKind.Null;

    private static string[] Strings(JsonElement array) =>
        array.EnumerateArray().Select(item => item.GetString()!).ToArray();
}
