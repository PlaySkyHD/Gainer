using System.Globalization;
using System.Text;
using System.Text.Json;
using Gainer.Contracts.Sync;
using Gainer.Core.BodyTracking;
using Gainer.Core.Insights;
using Gainer.Core.Nutrition;
using Microsoft.AspNetCore.Builder;
using ModelContextProtocol.Client;

namespace Gainer.IntegrationTests;

/// <summary>
/// preview_nutrition_targets and apply_calculated_nutrition_targets blend the observed total expenditure as the app
/// does, store exactly the preview and leave the formula results pure.
/// </summary>
public sealed partial class ConnectorFlowTests
{
    [TestMethod]
    public async Task AssistantBlendsTheObservedExpenditureLikeTheAppForItsOwnerOnly()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        await SeedCalculatorDataAsync(other, BodyGoalKind.Cut, 99m, workouts: 12);
        await SeedExpenditureDaysAsync(other, days: 27, breakfastKcal: 2000m, dinnerKcal: 2000m, weightKg: 99m);
        await SeedProfileAsync(owner, AdultProfile(Today.AddYears(-22)));
        await SeedBodyGoalAsync(owner, BodyGoalKind.Bulk);
        await SeedStrengthSessionsAsync(owner, 8);
        // 26 complete days with 3,000 kcal and a flat weight: the observed value is 3,000 kcal.
        await SeedExpenditureDaysAsync(owner, days: 26, breakfastKcal: 1200m, dinnerKcal: 1800m, weightKg: 80.47m);
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        await RegisterWriterAsync(appClient, SyncProtocol.CurrentVersion);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: true);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);
        Guid ownGoal = await ActiveGoalIdAsync(owner);

        JsonElement derivation;
        using (JsonDocument preview = await JsonAsync(mcp, Preview, Sedentary()))
        {
            derivation = preview.RootElement.GetProperty("derivation").Clone();
            JsonElement observed = preview.RootElement.GetProperty("observedExpenditure");
            Assert.IsTrue(observed.GetProperty("applied").GetBoolean());
            Assert.AreEqual(3000, observed.GetProperty("observedTdeeKcal").GetInt32());
            Assert.AreEqual(26, observed.GetProperty("completeDays").GetInt32());
            Assert.AreEqual(26, observed.GetProperty("weighIns").GetInt32());
            Assert.AreEqual(Iso(Today.AddDays(-1)), observed.GetProperty("windowThrough").GetString());
            Assert.AreEqual(0, observed.GetProperty("reasons").GetArrayLength());
            Assert.AreEqual(
                derivation.GetProperty("observed").GetProperty("observedWeight").GetDouble(),
                observed.GetProperty("observedWeight").GetDouble());
            Assert.Contains("Verlauf 3.000 kcal", preview.RootElement.GetProperty("reason").GetString()!);
        }

        // The same input and the estimate of the app's endpoint give the app's targets.
        EnergyCalculatorInput input = InputOf(derivation.GetProperty("inputs"));
        EnergyDerivation pure = EnergyCalculator.Calculate(input);
        EnergyDerivation expected = EnergyCalculator.Calculate(input, await AppObservedInputAsync(appClient));
        Assert.AreNotEqual(pure.Results.TrainingDayKcal, expected.Results.TrainingDayKcal);
        AssertPureFormula(derivation.GetProperty("formulaResults"), pure.Results);
        JsonElement results = derivation.GetProperty("results");
        Assert.AreEqual("blended", results.GetProperty("tdeeSource").GetString());
        Assert.AreEqual(expected.Results.TdeeKcal, results.GetProperty("tdeeKcal").GetInt32());
        Assert.AreEqual(expected.Results.TrainingDayKcal, results.GetProperty("trainingDayKcal").GetInt32());
        Assert.AreEqual(expected.Results.RestDayKcal, results.GetProperty("restDayKcal").GetInt32());
        Assert.AreEqual(
            Canonical(JsonSerializer.SerializeToElement(expected.Observed, EnergyCalculator.JsonOptions)),
            Canonical(derivation.GetProperty("observed")));

        string token = await ConfirmationTokenAsync(mcp, Apply, Sedentary());
        (await WriteAsync(mcp, Apply, Sedentary(("confirmationToken", token)))).Dispose();

        NutritionTargetVersionDraft stored = AssertSingleCalculatedVersion(await TargetScheduleAsync(owner), ownGoal);
        Assert.AreEqual((decimal)expected.Results.TrainingDayKcal, stored.Kilocalories);
        Assert.AreEqual((decimal?)expected.Results.RestDayKcal, stored.RestDay!.Kilocalories);
        Assert.AreEqual(Canonical(derivation), Canonical(stored.Derivation!.Value));
        AssertPureFormula(stored.Derivation.Value.GetProperty("formulaResults"), pure.Results);
        Assert.Contains("Verlauf 3.000 kcal", stored.Reason!);
        Assert.IsNull(await TargetScheduleAsync(other));
    }

    /// <summary>What the app blends: the current window of the endpoint, as ObservedExpenditures.blendInput.</summary>
    private async Task<EnergyObservedInput> AppObservedInputAsync(HttpClient appClient)
    {
        using HttpResponseMessage response = await appClient.GetAsync(
            "/api/v1/insights/energy-expenditure", TestContext.CancellationToken);
        response.EnsureSuccessStatusCode();
        using JsonDocument api = JsonDocument.Parse(await response.Content.ReadAsStringAsync(TestContext.CancellationToken));
        JsonElement window = api.RootElement;
        Assert.AreEqual(EnergyObservedInput.ObservedAlgorithmVersion, window.GetProperty("algorithmVersion").GetString());
        int completeDays = window.GetProperty("completeDays").GetInt32();
        return new EnergyObservedInput
        {
            WindowFrom = window.GetProperty("windowFrom").GetString()!,
            WindowThrough = window.GetProperty("windowThrough").GetString()!,
            CompleteDays = completeDays,
            WeighIns = window.GetProperty("weighIns").GetInt32(),
            ObservedTdeeKcal = window.GetProperty("observedTdeeKcal").GetInt32(),
            ObservedWeight = IsEmpty(window, "formulaTdeeKcal")
                ? EnergyExpenditure.ObservedWeightFor(completeDays)
                : window.GetProperty("observedWeight").GetDouble(),
        };
    }

    private static void AssertPureFormula(JsonElement formulaResults, EnergyDerivationResults pure)
    {
        Assert.AreEqual("formula", formulaResults.GetProperty("tdeeSource").GetString());
        Assert.AreEqual(pure.TdeeKcal, formulaResults.GetProperty("tdeeKcal").GetInt32());
        Assert.AreEqual(pure.TdeeKcal, formulaResults.GetProperty("formulaTdeeKcal").GetInt32());
        Assert.AreEqual(pure.TrainingDayKcal, formulaResults.GetProperty("trainingDayKcal").GetInt32());
        Assert.AreEqual(pure.RestDayKcal, formulaResults.GetProperty("restDayKcal").GetInt32());
    }

    /// <summary>The calculator input of stored derivation inputs on today, as the server recalculates them.</summary>
    private static EnergyCalculatorInput InputOf(JsonElement inputs)
    {
        EnergyDerivationInputs stored = inputs.Deserialize<EnergyDerivationInputs>(EnergyCalculator.JsonOptions)!;
        return new EnergyCalculatorInput
        {
            Sex = stored.Sex,
            BirthDate = Today.AddYears(-stored.AgeYears),
            OnDate = Today,
            HeightCm = stored.HeightCm,
            WeightKg = stored.WeightKg,
            BodyFatPercent = stored.BodyFatPercent,
            Mode = stored.Mode,
            PalLevel = stored.PalLevel,
            DailyActivityLevel = stored.DailyActivityLevel,
            Sessions = stored.Sessions,
            Goal = stored.Goal,
            Rate = stored.Rate,
            ProteinGPerKg = stored.ProteinGPerKg,
        };
    }

    /// <summary>JSON with sorted properties and numbers by value; the database may reorder keys and number text.</summary>
    private static string Canonical(JsonElement element)
    {
        var builder = new StringBuilder();
        Append(builder, element);
        return builder.ToString();

        static void Append(StringBuilder builder, JsonElement item)
        {
            switch (item.ValueKind)
            {
                case JsonValueKind.Object:
                    builder.Append('{');
                    foreach (JsonProperty property in item.EnumerateObject().OrderBy(p => p.Name, StringComparer.Ordinal))
                    {
                        builder.Append(property.Name).Append(':');
                        Append(builder, property.Value);
                        builder.Append(',');
                    }

                    builder.Append('}');
                    break;
                case JsonValueKind.Array:
                    builder.Append('[');
                    foreach (JsonElement entry in item.EnumerateArray())
                    {
                        Append(builder, entry);
                        builder.Append(',');
                    }

                    builder.Append(']');
                    break;
                case JsonValueKind.Number:
                    builder.Append(item.GetDouble().ToString("R", CultureInfo.InvariantCulture));
                    break;
                default:
                    builder.Append(item.GetRawText());
                    break;
            }
        }
    }
}
