using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;
using Gainer.Core.BodyTracking;
using Gainer.Core.Nutrition;
using static Gainer.UnitTests.ContractFixture;

namespace Gainer.UnitTests;

/// <summary>
/// The stored derivation of a calculated target is the same as in the app
/// (contracts/fixtures/energy-derivation-record.json).
/// </summary>
[TestClass]
public sealed class EnergyDerivationRecordTests
{
    private const string FileName = "energy-derivation-record.json";

    private static readonly BodyGoalKind[] GoalKinds = [BodyGoalKind.Bulk, BodyGoalKind.Maintain, BodyGoalKind.Cut];
    private static readonly EnergyGoal[] CalculatorGoals = [EnergyGoal.Gain, EnergyGoal.Maintain, EnergyGoal.Lose];
    private static readonly string[] ProteinField = ["trainingDay.proteinG"];
    private static readonly string[] RestKcalField = ["restDay.kcal"];

    public static IEnumerable<object[]> Names => CaseNames(FileName);

    // The pure kcal changes follow the macro rules of the calculator: P = round(2·80.47) = 161 stays and
    // F = round(max(0.8·kg, 0.25·rest-day target/9)) applies to both days.
    // genau-aufbau-nur-kcal, 3300/2800: F = round(max(64.4, 77.8)) = 78,
    //   carbs floor((3300−644−702)/4) = 488 and floor((2800−644−702)/4) = 363.
    // genau-aufbau-nur-trainingstag-kcal, 3300/2730: F = round(75.8) = 76, carbs 493 and 350.
    // schnell-halten-nur-kcal, 80 kg, 3200: F = round(88.9) = 89, carbs floor((3200−640−801)/4) = 439.
    // kcal-unter-protein-und-fett, 80 kg, 1219: F = max(64, 33.9) = 64, carbs floor((1219−640−576)/4) = 0.
    [TestMethod]
    [DynamicData(nameof(Names))]
    public void FixtureCaseMatchesRecord(string caseName)
    {
        JsonElement item = Case(FileName, caseName);
        EnergyDerivationRecordRequest request = ToRequest(item);

        if (item.TryGetProperty("expectedError", out JsonElement error))
        {
            EnergyCalculationException exception =
                Assert.ThrowsExactly<EnergyCalculationException>(() => EnergyDerivationRecords.Create(request));
            Assert.AreEqual(error.GetProperty("code").GetString(), exception.Code);
            Assert.AreSequenceEqual(
                error.GetProperty("fields").EnumerateArray().Select(field => field.GetString()!).ToArray(),
                exception.Fields.ToArray());
            return;
        }

        EnergyAdoption adoption = EnergyDerivationRecords.Create(request);
        JsonElement expected = item.GetProperty("expected");
        JsonNode actual = JsonNode.Parse(adoption.ToJson().GetRawText())!;
        AssertJsonMatches(caseName, expected, actual);
        EnergyCalculatorTests.AssertSameFieldOrder(caseName, expected, actual);
        Assert.AreEqual(item.GetProperty("reasonText").GetString(), adoption.Reason);
        Assert.IsLessThanOrEqualTo(NutritionLimits.MaxTargetReasonLength, adoption.Reason.Length);
        // The adopted values are the ones the stored results name.
        Assert.AreEqual(
            adoption.Targets.TrainingDay.Kilocalories,
            expected.GetProperty("results").GetProperty("trainingDayKcal").GetDouble());
    }

    [TestMethod]
    public void EveryBodyGoalKindHasItsCalculatorGoal() =>
        Assert.AreSequenceEqual(CalculatorGoals, GoalKinds.Select(EnergyDerivationRecords.GoalFor).ToArray());

    [TestMethod]
    public void LargestRecordStaysFarBelowTheLimitOfATargetVersion()
    {
        EnergyAdoption adoption = Largest(new EnergyTargetAdjustment(
            new EnergyDayAdjustment(3333.33, 222.22, FatG: 99.99),
            new EnergyDayAdjustment(2999.99, 211.11, 288.88, 88.88)));

        JsonElement derivation = adoption.ToJson();

        Assert.IsTrue(adoption.Record.AdjustedByUser);
        Assert.IsLessThan(NutritionLimits.MaxTargetDerivationBytes / 2, Encoding.UTF8.GetByteCount(derivation.GetRawText()));
        // The write rule of a target version accepts it with the reason.
        NutritionTargetVersionDraft draft = NutritionTargetVersionDraft.Create(
            Guid.NewGuid(),
            new DateOnly(2026, 11, 30),
            new NutritionMacroTargets(3333.33m, 222.22m, 250m, 99.99m),
            new NutritionTargetOptions(
                NutritionTargetOrigin.Calculated,
                adoption.Record.AlgorithmVersion,
                adoption.Reason,
                BodyGoalId: adoption.Record.BodyGoal.Id,
                Derivation: derivation));
        Assert.IsNotNull(draft.Derivation);
    }

    /// <summary>
    /// The app builds the adjustments after the observed course alone; the server stores them unchanged with a target
    /// version, so each expected derivation must fit its size limit.
    /// </summary>
    [TestMethod]
    public void EveryObservedAdjustmentCaseFitsTheLimitOfATargetVersion()
    {
        using JsonDocument fixture = JsonDocument.Parse(
            File.ReadAllText(Path.Combine(AppContext.BaseDirectory, "Fixtures", FileName)));
        JsonElement[] cases = fixture.RootElement.GetProperty("observedAdjustmentCases").EnumerateArray().ToArray();

        Assert.IsNotEmpty(cases);
        foreach (JsonElement item in cases)
        {
            JsonElement derivation = item.GetProperty("expected");
            Assert.IsLessThanOrEqualTo(
                NutritionLimits.MaxTargetDerivationBytes,
                Encoding.UTF8.GetByteCount(JsonSerializer.Serialize(derivation)),
                item.GetProperty("name").GetString());
            // The write rule of a target version (compact JSON size as the app counts it) accepts it.
            NutritionTargetVersionDraft draft = NutritionTargetVersionDraft.Create(
                Guid.NewGuid(),
                new DateOnly(2026, 12, 14),
                new NutritionMacroTargets(3000m, 160m, 350m, 80m),
                new NutritionTargetOptions(
                    NutritionTargetOrigin.Calculated,
                    EnergyCalculator.AlgorithmVersion,
                    "Verlauf",
                    BodyGoalId: Guid.NewGuid(),
                    Derivation: derivation));
            Assert.IsNotNull(draft.Derivation);
        }
    }

    [TestMethod]
    [DataRow(double.NaN)]
    [DataRow(double.PositiveInfinity)]
    public void NonFiniteChangedValuesAreInvalid(double value)
    {
        EnergyCalculationException exception = Assert.ThrowsExactly<EnergyCalculationException>(
            () => Largest(new EnergyTargetAdjustment(new EnergyDayAdjustment(ProteinG: value))));

        Assert.AreEqual(EnergyCalculationErrors.InvalidInput, exception.Code);
        Assert.AreSequenceEqual(ProteinField, exception.Fields.ToArray());
    }

    [TestMethod]
    [DataRow(double.NaN)]
    [DataRow(double.PositiveInfinity)]
    [DataRow(double.NegativeInfinity)]
    public void NonFiniteRestDayKcalNameOnlyTheKcal(double value)
    {
        EnergyCalculationException exception = Assert.ThrowsExactly<EnergyCalculationException>(
            () => Largest(new EnergyTargetAdjustment(RestDay: new EnergyDayAdjustment(value))));

        Assert.AreEqual(EnergyCalculationErrors.InvalidInput, exception.Code);
        Assert.AreSequenceEqual(RestKcalField, exception.Fields.ToArray());
    }

    /// <summary>16 sessions, body fat, a fast cut and optional changes of both days.</summary>
    private static EnergyAdoption Largest(EnergyTargetAdjustment adjustment)
    {
        EnergyDerivation derivation = EnergyCalculator.Calculate(new EnergyCalculatorInput
        {
            Sex = EnergySex.Female,
            BirthDate = new DateOnly(1990, 5, 17),
            OnDate = new DateOnly(2026, 11, 30),
            HeightCm = 172.5,
            WeightKg = 98.76,
            BodyFatPercent = 28.35,
            Mode = EnergyMode.Detailed,
            DailyActivityLevel = EnergyDailyActivityLevel.VeryActive,
            Sessions = [.. Enumerable.Repeat(
                new EnergySession(EnergyActivityKinds.IndoorCycling, 0.25, 180, EnergyIntensity.Moderate), 16)],
            Goal = EnergyGoal.Lose,
            Rate = EnergyRate.Fast,
            ProteinGPerKg = 2.2,
        });
        return EnergyDerivationRecords.Create(new EnergyDerivationRecordRequest(
            derivation,
            new EnergyBodyGoalSnapshot(
                Guid.NewGuid(), BodyGoalKind.Cut, 101.25m, 88.75m, new DateOnly(2026, 11, 1), new DateOnly(2027, 6, 30)),
            new EnergyInputOrigins(
                EnergyValueOrigin.CheckIn,
                EnergyValueOrigin.Suggested,
                EnergyValueOrigin.Suggested,
                null,
                [.. Enumerable.Repeat(EnergyValueOrigin.Suggested, 16)]),
            adjustment));
    }

    private static EnergyDerivationRecordRequest ToRequest(JsonElement item)
    {
        JsonElement origins = item.GetProperty("inputOrigins");
        return new EnergyDerivationRecordRequest(
            EnergyCalculator.Calculate(
                EnergyCalculatorTests.ToInput(item.GetProperty("energyInput")), EnergyCalculatorTests.ToObserved(item)),
            item.GetProperty("bodyGoal").Deserialize<EnergyBodyGoalSnapshot>(EnergyCalculator.JsonOptions)!,
            new EnergyInputOrigins(
                Origin(origins, "weightKg")!.Value,
                Origin(origins, "bodyFatPercent"),
                Origin(origins, "dailyActivityLevel"),
                Origin(origins, "palLevel"),
                origins.GetProperty("sessions").Deserialize<EnergyValueOrigin[]>(EnergyCalculator.JsonOptions)!),
            item.TryGetProperty("adjustment", out JsonElement adjustment)
                ? new EnergyTargetAdjustment(Day(adjustment, "trainingDay"), Day(adjustment, "restDay"))
                : null,
            item.TryGetProperty("limit", out JsonElement limit)
                ? new EnergyRecalculationLimit(limit.GetProperty("previousKcal").GetDouble())
                : null);
    }

    private static EnergyValueOrigin? Origin(JsonElement origins, string name) =>
        origins.TryGetProperty(name, out JsonElement value)
            ? value.Deserialize<EnergyValueOrigin>(EnergyCalculator.JsonOptions)
            : null;

    private static EnergyDayAdjustment? Day(JsonElement adjustment, string name) =>
        adjustment.TryGetProperty(name, out JsonElement day)
            ? new EnergyDayAdjustment(Number(day, "kcal"), Number(day, "proteinG"), Number(day, "carbsG"), Number(day, "fatG"))
            : null;

    private static double? Number(JsonElement item, string name) =>
        item.TryGetProperty(name, out JsonElement value) ? value.GetDouble() : null;
}
