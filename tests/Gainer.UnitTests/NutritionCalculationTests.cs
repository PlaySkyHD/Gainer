using CsCheck;
using Gainer.Core.Nutrition;

namespace Gainer.UnitTests;

[TestClass]
public sealed class NutritionCalculationTests
{
    private static readonly string[] ExpectedEntryErrorFields = ["EntryId", "Meal", "Position", "ProductName"];

    [TestMethod]
    public void CalculateScalesPerHundredGramValuesAndRoundsAwayFromZero()
    {
        NutritionTotals result = NutritionCalculator.Calculate(
            amountGrams: 33.33m,
            new NutritionPer100Grams(250.55m, 20.25m, 10.15m, 3.05m));

        Assert.AreEqual(83.51m, result.Kilocalories);
        Assert.AreEqual(6.75m, result.ProteinGrams);
        Assert.AreEqual(3.38m, result.CarbohydrateGrams);
        Assert.AreEqual(1.02m, result.FatGrams);
    }

    /// <summary>
    /// A day total does not depend on the order of the entries, and an entry without a value of an optional nutrient
    /// (salt, fiber, caffeine, a macro) leaves that total as it is: missing stays missing, it never counts as 0.
    /// </summary>
    [TestMethod]
    public void DayTotalsIgnoreOrderAndEntriesWithoutAValue() =>
        Gen.Select(Totals.Array[0, 6], Gen.Int).Sample(
            (entries, order) =>
            {
                NutritionTotals day = NutritionCalculator.Sum(entries);
                NutritionTotals[] shuffled = [.. entries.OrderBy(_ => new Random(order).Next())];
                NutritionTotals withoutValues = NutritionCalculator.Sum([.. entries, new NutritionTotals(0m, null, null, null)]);

                Assert.AreEqual(day, NutritionCalculator.Sum(shuffled));
                Assert.AreEqual(day, withoutValues);
                Assert.AreEqual(entries.All(entry => entry.SaltGrams is null), day.SaltGrams is null);
                Assert.AreEqual(entries.All(entry => entry.FiberGrams is null), day.FiberGrams is null);
                Assert.AreEqual(entries.All(entry => entry.CaffeineMilligrams is null), day.CaffeineMilligrams is null);
            },
            iter: 200);

    /// <summary>Splitting a portion into two entries changes no total by more than one rounding step (0.01).</summary>
    [TestMethod]
    public void SplittingAPortionChangesTotalsByAtMostOneHundredth() =>
        Gen.Select(Per100Grams, Gen.Int[1, 100_000], Gen.Int[1, 100_000]).Sample(
            (values, firstHundredths, secondHundredths) =>
            {
                decimal first = firstHundredths / 100m;
                decimal second = secondHundredths / 100m;
                NutritionTotals whole = NutritionCalculator.Calculate(first + second, values);
                NutritionTotals split = NutritionCalculator.Sum(
                    [NutritionCalculator.Calculate(first, values), NutritionCalculator.Calculate(second, values)]);

                AssertClose(whole.Kilocalories, split.Kilocalories);
                AssertClose(whole.ProteinGrams, split.ProteinGrams);
                AssertClose(whole.CarbohydrateGrams, split.CarbohydrateGrams);
                AssertClose(whole.FatGrams, split.FatGrams);
                AssertClose(whole.SaltGrams, split.SaltGrams);
                AssertClose(whole.FiberGrams, split.FiberGrams);
                AssertClose(whole.CaffeineMilligrams, split.CaffeineMilligrams);
            },
            iter: 200);

    [TestMethod]
    public void OptionalNutrientsAcceptTheirLimitAndRejectValuesBeyondIt()
    {
        NutritionTotals atLimits = NutritionCalculator.Calculate(
            100m, new NutritionPer100Grams(0m, null, null, null, SaltGrams: 100m, FiberGrams: 100m, CaffeineMilligrams: 100_000m));
        Assert.AreEqual(100_000m, atLimits.CaffeineMilligrams);
        AssertRejected(new NutritionPer100Grams(100m, null, null, null, SaltGrams: 100.01m), "SaltGramsPer100Grams");
        AssertRejected(new NutritionPer100Grams(100m, null, null, null, FiberGrams: 100.01m), "FiberGramsPer100Grams");
        AssertRejected(new NutritionPer100Grams(100m, null, null, null, FiberGrams: -0.01m), "FiberGramsPer100Grams");
        AssertRejected(new NutritionPer100Grams(100m, null, null, null, CaffeineMilligrams: 100_000.01m), "CaffeineMilligramsPer100Grams");
        AssertRejected(new NutritionPer100Grams(100m, null, null, null, CaffeineMilligrams: -0.01m), "CaffeineMilligramsPer100Grams");

        NutritionValidationException entryError = Assert.Throws<NutritionValidationException>(() =>
            NutritionEntryInput.Create(
                Guid.NewGuid(), MealType.Snacks, 0, "Kaffee", 100m,
                new NutritionPer100Grams(2m, null, null, null, CaffeineMilligrams: 100_000.01m), new NutritionItemDetails()));
        Assert.IsTrue(entryError.Errors.ContainsKey("CaffeineMilligramsPer100Grams"));
    }

    [TestMethod]
    public void CopyingEntryValuesCarriesCaffeine()
    {
        var source = new NutritionEntry { CaffeineMilligrams = 79.8m, CaffeineMilligramsPerBasis = 133m };
        var copy = new NutritionDayTemplateEntry();

        copy.CopyValuesFrom(source);

        Assert.AreEqual(79.8m, copy.CaffeineMilligrams);
        Assert.AreEqual(133m, copy.CaffeineMilligramsPerBasis);
    }

    [TestMethod]
    public void EstimatedComponentsCarryFiberAndRejectInvalidFiber()
    {
        MealEstimateComponentDraft soup = MealEstimateComponentDraft.Create(
            "Linsensuppe", 400m, new MealEstimateNutrients(360m, 22m, 48m, 6m, FiberGrams: 12m), MealEstimateConfidence.Medium, []);
        Assert.AreEqual(12m, soup.FiberGrams);

        NutritionValidationException error = Assert.Throws<NutritionValidationException>(() =>
            MealEstimateComponentDraft.Create(
                "Linsensuppe", 400m, new MealEstimateNutrients(360m, FiberGrams: -1m), MealEstimateConfidence.Medium, []));
        Assert.IsTrue(error.Errors.ContainsKey("FiberGrams"));
    }

    [TestMethod]
    public void ZeroCalorieFoodsLikeSaltAreAllowed()
    {
        NutritionTotals salt = NutritionCalculator.Calculate(3m, new NutritionPer100Grams(0m, 0m, 0m, 0m, 100m));
        Assert.AreEqual(0m, salt.Kilocalories);
        Assert.AreEqual(3m, salt.SaltGrams);
    }

    [TestMethod]
    public void EstimatedComponentsAllowZeroCalorieSaltAndRejectInvalidSalt()
    {
        MealEstimateComponentDraft salt = MealEstimateComponentDraft.Create(
            "Salz", 6m, new MealEstimateNutrients(0m, 0m, 0m, 0m, SaltGrams: 6m), MealEstimateConfidence.High, []);
        Assert.AreEqual(0m, salt.Kilocalories);
        Assert.AreEqual(6m, salt.SaltGrams);

        foreach (decimal invalid in new[] { -1m, 101m })
        {
            NutritionValidationException error = Assert.Throws<NutritionValidationException>(() =>
                MealEstimateComponentDraft.Create(
                    "Pizza", 350m, new MealEstimateNutrients(890m, SaltGrams: invalid), MealEstimateConfidence.Medium, []));
            Assert.IsTrue(error.Errors.ContainsKey("SaltGrams"));
        }
    }

    [TestMethod]
    public void PiecesMustMatchTheAmountAndNeedAPieceWeight()
    {
        NutritionEntryInput eggs = NutritionEntryInput.Create(
            Guid.NewGuid(), MealType.Breakfast, 0, "Ei", 200m, new NutritionPer100Grams(155m, 13m, 1m, 11m),
            new NutritionItemDetails(Portion: new NutritionPortion(50m, 4m)));
        Assert.AreEqual(4m, eggs.Portion!.PieceCount);
        Assert.AreEqual(200m, eggs.Portion.AmountGrams);

        NutritionEntryInput remembered = NutritionEntryInput.Create(
            Guid.NewGuid(), MealType.Breakfast, 0, "Ei", 130m, new NutritionPer100Grams(155m, 13m, 1m, 11m),
            new NutritionItemDetails(Portion: new NutritionPortion(50m, null)));
        Assert.IsNull(remembered.Portion!.PieceCount, "A piece weight alone is kept for later.");

        NutritionValidationException mismatch = Assert.Throws<NutritionValidationException>(() =>
            NutritionEntryInput.Create(
                Guid.NewGuid(), MealType.Breakfast, 0, "Ei", 180m, new NutritionPer100Grams(155m, null, null, null),
                new NutritionItemDetails(Portion: new NutritionPortion(50m, 4m))));
        Assert.IsTrue(mismatch.Errors.ContainsKey("AmountGrams"));
        Assert.Throws<NutritionValidationException>(() => NutritionPortion.From(null, 2m));
        Assert.IsNull(NutritionPortion.From(null, null));
    }

    [TestMethod]
    public void EstimatedPiecesAreKeptOnlyWhenConsistent()
    {
        MealEstimateComponentDraft eggs = MealEstimateComponentDraft.Create(
            "Ei", 220m, new MealEstimateNutrients(341m, 28m, 2m, 24m), MealEstimateConfidence.Medium, [],
            pieces: new MealEstimatePieces(4m, 55m));
        Assert.AreEqual(4m, eggs.PieceCount);
        Assert.AreEqual(55m, eggs.PieceGrams);

        MealEstimateComponentDraft mismatch = MealEstimateComponentDraft.Create(
            "Ei", 200m, new MealEstimateNutrients(310m, 26m, 2m, 22m), MealEstimateConfidence.Medium, [],
            pieces: new MealEstimatePieces(4m, 55m));
        Assert.IsNull(mismatch.PieceCount);
        Assert.IsNull(mismatch.PieceGrams);
    }

    [TestMethod]
    public void CalculateKeepsMissingMacrosMissing()
    {
        NutritionTotals result = NutritionCalculator.Calculate(
            150m,
            new NutritionPer100Grams(250m, 20m, null, null));

        Assert.AreEqual(375m, result.Kilocalories);
        Assert.AreEqual(30m, result.ProteinGrams);
        Assert.IsNull(result.CarbohydrateGrams);
        Assert.IsNull(result.FatGrams);
    }

    [TestMethod]
    [DataRow("amount", "0", "100")]
    [DataRow("amount", "-1", "100")]
    [DataRow("energy", "100", "-1")]
    [DataRow("protein", "100", "100")]
    public void CalculateRejectsInvalidValues(string invalidField, string amountText, string energyText)
    {
        decimal? protein = invalidField == "protein" ? -1m : 10m;

        NutritionValidationException exception = Assert.Throws<NutritionValidationException>(() =>
            NutritionCalculator.Calculate(
                decimal.Parse(amountText, System.Globalization.CultureInfo.InvariantCulture),
                new NutritionPer100Grams(
                    decimal.Parse(energyText, System.Globalization.CultureInfo.InvariantCulture),
                    protein,
                    10m,
                    10m)));

        Assert.IsTrue(exception.Errors.ContainsKey(invalidField switch
        {
            "amount" => "AmountGrams",
            "energy" => "KilocaloriesPer100Grams",
            _ => "ProteinGramsPer100Grams",
        }));
    }

    [TestMethod]
    public void EntryInputValidatesIdentityTextMealAndPosition()
    {
        NutritionValidationException exception = Assert.Throws<NutritionValidationException>(() =>
            NutritionEntryInput.Create(
                Guid.Empty,
                (MealType)999,
                -1,
                " ",
                100m,
                new NutritionPer100Grams(100m, null, null, null)));

        Assert.AreSequenceEqual(
            ExpectedEntryErrorFields,
            exception.Errors.Keys.ToArray(), SequenceOrder.InAnyOrder);
    }

    private static readonly Gen<decimal> Hundredths = Gen.Int[0, 1_000_000].Select(value => value / 100m);

    private static readonly Gen<decimal?> OptionalHundredths = Gen.Int[0, 10_000].Select(value => value / 100m).Nullable(0.3);

    private static readonly Gen<NutritionTotals> Totals = Gen.Select(
        Hundredths, OptionalHundredths, OptionalHundredths, OptionalHundredths, OptionalHundredths, OptionalHundredths, OptionalHundredths,
        (kilocalories, protein, carbohydrates, fat, salt, fiber, caffeine) =>
            new NutritionTotals(kilocalories, protein, carbohydrates, fat, salt, fiber, caffeine));

    private static readonly Gen<NutritionPer100Grams> Per100Grams = Gen.Select(
        Gen.Int[0, 90_000].Select(value => value / 100m),
        OptionalHundredths,
        OptionalHundredths,
        OptionalHundredths,
        OptionalHundredths,
        OptionalHundredths,
        Gen.Int[0, 10_000_000].Select(value => value / 100m).Nullable(0.3),
        (kilocalories, protein, carbohydrates, fat, salt, fiber, caffeine) =>
            new NutritionPer100Grams(kilocalories, protein, carbohydrates, fat, salt, fiber, caffeine));

    private static void AssertClose(decimal? expected, decimal? actual)
    {
        Assert.AreEqual(expected is null, actual is null);
        if (expected is { } value) Assert.IsLessThanOrEqualTo(0.01m, Math.Abs(value - actual!.Value));
    }

    private static void AssertRejected(NutritionPer100Grams values, string field)
    {
        NutritionValidationException error = Assert.Throws<NutritionValidationException>(() => NutritionCalculator.Calculate(100m, values));
        Assert.IsTrue(error.Errors.ContainsKey(field));
    }
}
