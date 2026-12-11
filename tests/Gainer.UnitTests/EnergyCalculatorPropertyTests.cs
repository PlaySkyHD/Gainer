using CsCheck;
using Gainer.Core.Nutrition;

namespace Gainer.UnitTests;

/// <summary>
/// Invariants of the energy calculator over many valid inputs; the exact numbers are fixed by
/// contracts/fixtures/energy-calculator.json (<see cref="EnergyCalculatorTests"/>).
/// </summary>
[TestClass]
public sealed class EnergyCalculatorPropertyTests
{
    private const long Iterations = 300;
    private static readonly DateOnly OnDate = new(2026, 11, 30);
    private static readonly string[] Kinds = [.. EnergyActivityKinds.Met.Keys];

    private static readonly Gen<EnergySession> Session = Gen.Select(
        Gen.OneOf(Kinds),
        Gen.Int[0, 700],
        Gen.Int[5, 180],
        Gen.Enum<EnergyIntensity>(),
        (kind, hundredthsPerWeek, minutes, intensity) => new EnergySession(kind, hundredthsPerWeek / 100.0, minutes, intensity));

    /// <summary>Inputs within every limit of the calculator: the result is either computed or names a rule.</summary>
    private static readonly Gen<EnergyCalculatorInput> Input = Gen.Select(
        Gen.Select(Gen.Enum<EnergySex>(), Gen.Int[18 * 366, 90 * 365], Gen.Int[1_000, 2_500], Gen.Int[350, 2_500], Gen.Int[2, 70].Nullable(0.5)),
        Gen.Select(Gen.Enum<EnergyMode>(), Gen.Enum<EnergyPalLevel>(), Gen.Enum<EnergyDailyActivityLevel>(), Session.Array[0, 4]),
        Gen.Select(Gen.Enum<EnergyGoal>(), Gen.Int[0, 3], Gen.Int[1, 40], Gen.Int[16, 22]),
        (body, activity, goal) => new EnergyCalculatorInput
        {
            Sex = body.Item1,
            BirthDate = OnDate.AddDays(-body.Item2),
            OnDate = OnDate,
            HeightCm = body.Item3 / 10.0,
            WeightKg = body.Item4 / 10.0,
            BodyFatPercent = body.Item5,
            Mode = activity.Item1,
            PalLevel = activity.Item2,
            DailyActivityLevel = activity.Item3,
            Sessions = activity.Item4,
            Goal = goal.Item1,
            Rate = goal.Item2 < 3 ? (EnergyRate)goal.Item2 : null,
            CustomRatePercent = goal.Item2 < 3 ? null : CustomRate(goal.Item1, goal.Item3),
            ProteinGPerKg = goal.Item4 / 10.0,
        });

    private static readonly Gen<EnergyObservedInput> ObservedInput = Gen.Select(
        Gen.Int[800, 6_000],
        Gen.Int[0, 100],
        (kilocalories, weightPercent) => Observed(kilocalories, weightPercent / 100.0));

    [TestMethod]
    public void MacrosFillEveryDayTargetUpToLessThanFourKilocalories() =>
        Gen.Select(Input, ObservedInput.Null(0.5)).Sample(
            (input, observed) =>
            {
                if (TryCalculate(input, observed) is not { } derivation) return;
                EnergyDerivationResults results = derivation.Results;
                AssertFilled(results, results.TrainingDayKcal, results.TrainingDayCarbsG);
                if (results.RestDayKcal is { } restDay) AssertFilled(results, restDay, results.RestDayCarbsG!.Value);
            },
            iter: Iterations);

    [TestMethod]
    public void ATrainingDayNeverGetsLessThanARestDay() =>
        Gen.Select(Input, ObservedInput.Null(0.5)).Sample(
            (input, observed) =>
            {
                if (TryCalculate(input with { Mode = EnergyMode.Detailed }, observed) is not { } derivation) return;
                EnergyDerivationResults results = derivation.Results;
                Assert.IsGreaterThanOrEqualTo(results.RestDayKcal!.Value, results.TrainingDayKcal);
                Assert.IsGreaterThanOrEqualTo(results.RestDayCarbsG!.Value, results.TrainingDayCarbsG);
            },
            iter: Iterations);

    /// <summary>
    /// An own pace to lose either passes without the 1 %-per-week warning, or the error names the largest pace that
    /// passes the limit, and the next whole percent does not (#709 Rechner).
    /// </summary>
    [TestMethod]
    public void TheRejectedLossPaceNamesThePaceThatPasses() =>
        Gen.Select(Input, Gen.Int[1, 40], ObservedInput.Null(0.5)).Sample(
            (generated, percent, observed) =>
            {
                EnergyCalculatorInput input = generated with { Goal = EnergyGoal.Lose, Rate = null, CustomRatePercent = percent };
                EnergyCalculationException? rejected = RuleError(input, observed);
                if (rejected is null)
                {
                    Assert.DoesNotContain(EnergyWarnings.CutAboveOnePercentPerWeek, EnergyCalculator.Calculate(input, observed).Warnings);
                    return;
                }

                if (rejected.Code != EnergyCalculationErrors.RateAboveLimit) return;
                int allowed = rejected.MaxCustomRatePercent!.Value;
                Assert.IsLessThan(percent, allowed);
                if (allowed > 0)
                {
                    Assert.AreNotEqual(
                        EnergyCalculationErrors.RateAboveLimit,
                        RuleError(input with { CustomRatePercent = allowed }, observed)?.Code);
                }

                Assert.AreEqual(
                    EnergyCalculationErrors.RateAboveLimit,
                    RuleError(input with { CustomRatePercent = allowed + 1 }, observed)?.Code);
            },
            iter: Iterations);

    [TestMethod]
    public void AnObservedValueWithoutWeightChangesNoTarget() =>
        Gen.Select(Input, Gen.Int[800, 6_000]).Sample(
            (input, kilocalories) =>
            {
                EnergyDerivation? formula = TryCalculate(input, null);
                EnergyDerivation? blended = TryCalculate(input, Observed(kilocalories, 0));
                Assert.AreEqual(formula is null, blended is null);
                if (formula is null || blended is null) return;
                Assert.AreEqual(formula.Results with { TdeeSource = blended.Results.TdeeSource }, blended.Results);
                Assert.AreSequenceEqual(formula.Warnings.ToArray(), blended.Warnings.ToArray());
            },
            iter: Iterations);

    /// <summary>Blending shifts the rest-day expenditure; the net energy of the sessions stays, up to rounding.</summary>
    [TestMethod]
    public void BlendingKeepsTheExtraEnergyOfATrainingDay() =>
        Gen.Select(Input, ObservedInput).Sample(
            (input, observed) =>
            {
                if (TryCalculate(input with { Mode = EnergyMode.Detailed }, observed) is not { } derivation) return;
                EnergyDerivationResults blended = derivation.Results;
                EnergyDerivationResults formula = derivation.FormulaResults!;
                int blendedExtra = blended.TrainingDayKcal - blended.RestDayKcal!.Value;
                int formulaExtra = formula.TrainingDayKcal - formula.RestDayKcal!.Value;
                Assert.IsLessThanOrEqualTo(1, Math.Abs(blendedExtra - formulaExtra));
            },
            iter: Iterations);

    private static void AssertFilled(EnergyDerivationResults results, int kilocalories, int carbohydrates)
    {
        Assert.IsGreaterThanOrEqualTo(0, carbohydrates);
        int left = kilocalories - (4 * results.ProteinG) - (9 * results.FatG) - (4 * carbohydrates);
        Assert.IsInRange(0, 3, left);
    }

    /// <summary>The derivation, or null when the input breaks a rule of the calculation (macros, loss limit).</summary>
    private static EnergyDerivation? TryCalculate(EnergyCalculatorInput input, EnergyObservedInput? observed) =>
        RuleError(input, observed) is null ? EnergyCalculator.Calculate(input, observed) : null;

    /// <summary>Only the rules of the calculation may reject a valid input; anything else fails the property.</summary>
    private static EnergyCalculationException? RuleError(EnergyCalculatorInput input, EnergyObservedInput? observed)
    {
        try
        {
            EnergyCalculator.Calculate(input, observed);
            return null;
        }
        catch (EnergyCalculationException error) when (
            error.Code is EnergyCalculationErrors.MacrosExceedEnergy or EnergyCalculationErrors.RateAboveLimit)
        {
            return error;
        }
    }

    private static int? CustomRate(EnergyGoal goal, int percent) => goal switch
    {
        EnergyGoal.Lose => percent,
        EnergyGoal.Gain => Math.Min(percent, 15),
        _ => null,
    };

    private static EnergyObservedInput Observed(double kilocalories, double weight) => new()
    {
        WindowFrom = "2026-11-02",
        WindowThrough = "2026-11-29",
        CompleteDays = 26,
        WeighIns = 24,
        ObservedTdeeKcal = kilocalories,
        ObservedWeight = weight,
    };
}
