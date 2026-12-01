using System.Globalization;
using System.Text.Json;
using Gainer.Core.BodyTracking;
using Gainer.Core.Mutations;
using Gainer.Core.Nutrition;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using Microsoft.EntityFrameworkCore;
using ModelContextProtocol.Client;

namespace Gainer.IntegrationTests;

/// <summary>get_nutrition_targets names why the app suggests recalculating, from the own data only.</summary>
public sealed partial class ConnectorFlowTests
{
    [TestMethod]
    public async Task NutritionTargetsNameTheRecalculationHintFromOwnDataOnly()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        foreach (Guid user in new[] { owner, other })
        {
            await SeedProfileAsync(user, AdultProfile(Today.AddYears(-30)));
            await SeedBodyGoalAsync(user, BodyGoalKind.Bulk);
            await SeedCalculatedTargetAsync(user, Today.AddDays(-20));
        }

        // 76 kg against 80.47 kg of the calculation; the other user's weight must not count.
        await SeedCheckInAsync(owner, Today.AddDays(-1), 76m);
        await SeedCheckInAsync(other, Today, 99m);
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: false);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        using JsonDocument targets = await JsonAsync(mcp, "get_nutrition_targets", []);

        JsonElement hint = targets.RootElement.GetProperty("recalculationHint");
        Assert.AreEqual("Weight", hint.GetProperty("reason").GetString());
        Assert.IsTrue(IsEmpty(hint, "dailyActivityLevel"));
        Assert.AreEqual(-447, (int)Math.Round(hint.GetProperty("weightChangeKg").GetDouble() * 100));
        Assert.AreEqual(20, hint.GetProperty("ageDays").GetInt32());
        Assert.AreEqual(
            Today.AddDays(-20).ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
            hint.GetProperty("targetEffectiveFrom").GetString());
    }

    [TestMethod]
    public async Task NutritionTargetsHaveNoRecalculationHintForAManualTarget()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        await SeedProfileAsync(owner, AdultProfile(Today.AddYears(-30)));
        await SeedBodyGoalAsync(owner, BodyGoalKind.Bulk);
        await SeedTargetAsync(owner, Today.AddDays(-40));
        await SeedCheckInAsync(owner, Today, 60m);
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: false);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        using JsonDocument targets = await JsonAsync(mcp, "get_nutrition_targets", []);

        Assert.IsTrue(IsEmpty(targets.RootElement, "recalculationHint"));
    }

    /// <summary>
    /// A calculated target as the app saves it: case 4 of the calculator (80.47 kg, sedentary, strength twice a week)
    /// for the active body goal, from <paramref name="from"/> on.
    /// </summary>
    private async Task SeedCalculatedTargetAsync(Guid userId, DateOnly from)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        BodyGoal goal = await context.BodyGoals.SingleAsync(item => item.EndedAtUtc == null, TestContext.CancellationToken);
        EnergyDerivation derivation = EnergyCalculator.Calculate(new EnergyCalculatorInput
        {
            Sex = EnergySex.Male,
            BirthDate = Today.AddYears(-30),
            OnDate = from,
            HeightCm = 180.9,
            WeightKg = 80.47,
            Mode = EnergyMode.Detailed,
            DailyActivityLevel = EnergyDailyActivityLevel.Sedentary,
            Sessions = [new EnergySession(EnergyActivityKinds.Strength, 2, 75, EnergyIntensity.Moderate)],
            Goal = EnergyGoal.Gain,
            Rate = EnergyRate.Moderate,
        });
        EnergyAdoption adoption = EnergyDerivationRecords.Create(new EnergyDerivationRecordRequest(
            derivation,
            new EnergyBodyGoalSnapshot(
                goal.Id, goal.Kind, goal.StartWeightKg, goal.TargetWeightKg, goal.StartDate, goal.TargetDate),
            new EnergyInputOrigins(
                EnergyValueOrigin.CheckIn, null, EnergyValueOrigin.Manual, null, [EnergyValueOrigin.Suggested])));
        EnergyDayValues training = adoption.Targets.TrainingDay;
        NutritionTargetVersionDraft version = NutritionTargetVersionDraft.Create(
            Guid.NewGuid(),
            from,
            new NutritionMacroTargets(
                (decimal)training.Kilocalories,
                (decimal)training.ProteinG,
                (decimal)training.CarbsG,
                (decimal)training.FatG),
            new NutritionTargetOptions(
                NutritionTargetOrigin.Calculated,
                adoption.Record.AlgorithmVersion,
                adoption.Reason,
                BodyGoalId: goal.Id,
                Derivation: adoption.ToJson()));
        await new NutritionTargetScheduleMutationHandler(context, new CurrentUser(userId), TimeProvider.System).SaveAsync(
            SaveNutritionTargetScheduleMutation.Create(
                MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1),
                Guid.NewGuid(),
                0,
                NutritionTargetScheduleDraft.Create([version])),
            TestContext.CancellationToken);
    }
}
