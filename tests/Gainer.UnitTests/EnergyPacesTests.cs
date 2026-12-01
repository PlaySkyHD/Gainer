using Gainer.Core.Nutrition;

namespace Gainer.UnitTests;

/// <summary>Pace and goal projection of a calculation, as preview_nutrition_targets returns them.</summary>
[TestClass]
public sealed class EnergyPacesTests
{
    /// <summary>The coaching case: 22 years, 181 cm, 81.5 kg, sedentary, no sport, total expenditure 2486 kcal.</summary>
    private static EnergyCalculatorInput Cut(EnergyRate? rate = null, int? customRatePercent = null) => new()
    {
        Sex = EnergySex.Male,
        BirthDate = new DateOnly(2004, 3, 10),
        OnDate = new DateOnly(2026, 11, 30),
        HeightCm = 181,
        WeightKg = 81.5,
        Mode = EnergyMode.Detailed,
        DailyActivityLevel = EnergyDailyActivityLevel.Sedentary,
        Goal = EnergyGoal.Lose,
        Rate = rate,
        CustomRatePercent = customRatePercent,
    };

    [TestMethod]
    public void PaceNamesKilocaloriesKilogramsAndPercentOfBodyWeight()
    {
        EnergyPace pace = EnergyPaces.Pace(EnergyCalculator.Calculate(Cut(customRatePercent: 25)));

        Assert.AreEqual(new EnergyPace(-25, -621, -0.565, -0.69), pace);
    }

    [TestMethod]
    public void ProjectionIsARangeFromTheUncertaintyOfTheExpenditure()
    {
        // 5.5 kg to lose; 621 ± 248.6 kcal a day give 0.791 to 0.339 kg a week.
        EnergyGoalProjection? projection = EnergyPaces.Project(EnergyCalculator.Calculate(Cut(customRatePercent: 25)), 76);

        Assert.AreEqual(new EnergyGoalProjection(76, -5.5, false, 7, 17), projection);
    }

    [TestMethod]
    public void ASlowPaceLeavesTheUpperEndOpen()
    {
        // −249 kcal a day: with 10 % more expenditure about 0.45 kg a week, with 10 % less almost nothing.
        EnergyGoalProjection? projection = EnergyPaces.Project(EnergyCalculator.Calculate(Cut(EnergyRate.Slow)), 76);

        Assert.AreEqual(13, projection!.MinWeeks);
        Assert.IsNull(projection.MaxWeeks);
    }

    [TestMethod]
    public void AReachedTargetNeedsNoWeeks()
    {
        EnergyGoalProjection? projection = EnergyPaces.Project(EnergyCalculator.Calculate(Cut(EnergyRate.Moderate)), 82);

        Assert.AreEqual(new EnergyGoalProjection(82, 0.5, true, 0, 0), projection);
    }

    [TestMethod]
    public void GainingCountsFiveThousandFiveHundredKilocaloriesPerKilogram()
    {
        EnergyDerivation derivation = EnergyCalculator.Calculate(new EnergyCalculatorInput
        {
            Sex = EnergySex.Male,
            BirthDate = new DateOnly(1996, 1, 15),
            OnDate = new DateOnly(2026, 11, 30),
            HeightCm = 180,
            WeightKg = 80,
            Mode = EnergyMode.Quick,
            PalLevel = EnergyPalLevel.Moderate,
            Goal = EnergyGoal.Gain,
            CustomRatePercent = 12,
        });

        Assert.AreEqual(new EnergyPace(12, 331, 0.421, 0.53), EnergyPaces.Pace(derivation));
        Assert.AreEqual(new EnergyGoalProjection(85, 5, false, 7, 72), EnergyPaces.Project(derivation, 85));
    }

    [TestMethod]
    public void MaintainingHasNoProjection()
    {
        EnergyDerivation derivation = EnergyCalculator.Calculate(Cut() with { Goal = EnergyGoal.Maintain });

        Assert.IsNull(EnergyPaces.Project(derivation, 76));
        Assert.AreEqual(0, EnergyPaces.Pace(derivation).KgPerWeek);
    }
}
