using System.Text.Json;
using System.Text.Json.Nodes;
using Gainer.Core.Insights;
using Gainer.Core.Nutrition;
using static Gainer.UnitTests.ContractFixture;

namespace Gainer.UnitTests;

/// <summary>The observed total energy expenditure computes as in contracts/fixtures/observed-tdee.json.</summary>
[TestClass]
public sealed class EnergyExpenditureTests
{
    private const string FileName = "observed-tdee.json";
    private static readonly JsonSerializerOptions Web = new(JsonSerializerDefaults.Web);
    private static readonly DateOnly Through = new(2026, 11, 29);

    public static IEnumerable<object[]> Names => CaseNames(FileName);

    public static IEnumerable<object[]> CompleteDayNames => CompleteDayCases()
        .Select(item => new object[] { item.GetProperty("name").GetString()! });

    [TestMethod]
    [DynamicData(nameof(Names))]
    public void FixtureCaseMatchesCalculation(string caseName)
    {
        JsonElement item = Case(FileName, caseName);
        EnergyExpenditureFigures figures = EnergyExpenditure.Estimate(Input(item)).ToFigures();

        Assert.AreEqual(EnergyExpenditure.AlgorithmVersion, figures.AlgorithmVersion);
        JsonObject actual = JsonSerializer.SerializeToNode(figures, Web)!.AsObject();
        actual.Remove("algorithmVersion");
        AssertJsonMatches(caseName, item.GetProperty("expected"), actual);
    }

    [TestMethod]
    [DynamicData(nameof(CompleteDayNames))]
    public void CompleteDayCaseMatches(string caseName)
    {
        JsonElement item = CompleteDayCases().Single(entry => entry.GetProperty("name").GetString() == caseName);

        Assert.AreEqual(item.GetProperty("complete").GetBoolean(), NutritionCompleteDays.IsComplete(Day(item, Through)));
    }

    [TestMethod]
    public void FixtureNamesTheAlgorithmVersions()
    {
        using JsonDocument document = Fixture();

        Assert.AreEqual(EnergyExpenditure.AlgorithmVersion, document.RootElement.GetProperty("algorithmVersion").GetString());
        Assert.AreEqual(
            NutritionCompleteDays.AlgorithmVersion,
            document.RootElement.GetProperty("completeDayVersion").GetString());
    }

    [TestMethod]
    public void PreviousWeekIsItsOwnWindowWithItsOwnMinimums()
    {
        // 20 complete days and weigh-ins in the last 20 days: enough now; 7 days earlier only 13 complete days remain.
        EnergyIntakeDay[] days = Enumerable.Range(0, 20)
            .Select(back => new EnergyIntakeDay(Through.AddDays(-back), 2500m, 3, NutritionSources.MealDiary, null))
            .ToArray();
        WeightPoint[] weights = Enumerable.Range(0, 20)
            .Select(back => new WeightPoint(Through.AddDays(-back), 80m))
            .ToArray();

        EnergyExpenditureResult result = EnergyExpenditure.Calculate(
            new EnergyExpenditureInput(Through, days, weights, 2400m),
            new EnergyExpenditureInput(Through.AddDays(-7), days, weights, 2300m));

        Assert.AreEqual(2500m, result.Current.ObservedTdeeKcal);
        Assert.AreEqual(new DateOnly(2026, 10, 26), result.PreviousWeek.WindowFrom);
        Assert.AreEqual(13, result.PreviousWeek.CompleteDays);
        Assert.AreEqual(13, result.PreviousWeek.WeighIns);
        Assert.IsNull(result.PreviousWeek.ObservedTdeeKcal);
        Assert.IsNull(result.PreviousWeek.BlendedTdeeKcal);
        Assert.AreEqual(2300m, result.PreviousWeek.FormulaTdeeKcal);
        CollectionAssert.AreEqual(
            new[] { EnergyExpenditureReasons.NotEnoughCompleteDays },
            result.PreviousWeek.Reasons.ToArray());
    }

    [TestMethod]
    public void RoundingHappensOnlyAtOutput()
    {
        // 14 days of 2000 and one of 2001: the average 2000.0667 stays unrounded in the estimate.
        EnergyIntakeDay[] days = Enumerable.Range(0, 15)
            .Select(back => new EnergyIntakeDay(Through.AddDays(-back), back == 0 ? 2001m : 2000m, 2, NutritionSources.MealDiary, null))
            .ToArray();
        WeightPoint[] weights = Enumerable.Range(0, 8).Select(back => new WeightPoint(Through.AddDays(-back), 70m)).ToArray();

        EnergyExpenditureEstimate estimate = EnergyExpenditure.Estimate(new EnergyExpenditureInput(Through, days, weights, null));

        Assert.AreEqual(30001m / 15m, estimate.AvgIntakeKcal);
        Assert.AreEqual(estimate.AvgIntakeKcal, estimate.ObservedTdeeKcal);
        Assert.AreEqual(2000, estimate.ToFigures().ObservedTdeeKcal);
    }

    [TestMethod]
    public void FormulaComesFromTheStoredFormulaValueNotTheBlendedResult()
    {
        JsonElement derivation = Derivation(results => results["tdeeKcal"] = 2573);

        Assert.AreEqual(2587m, EnergyExpenditureFormula.FromDerivation(derivation, Through));
    }

    [TestMethod]
    public void OlderDerivationUsesItsTotalOnlyWhenNothingWasBlended()
    {
        JsonElement older = Derivation(results => results.Remove("formulaTdeeKcal"));
        JsonElement blended = Derivation(results =>
        {
            results.Remove("formulaTdeeKcal");
            results["tdeeKcal"] = 2573;
            results["tdeeSource"] = "blended";
        });
        JsonElement observed = Derivation(results =>
        {
            results.Remove("formulaTdeeKcal");
            results["tdeeKcal"] = 2573;
            results["observedTdeeKcal"] = 2566;
        });
        int recalculated = EnergyCalculator.Calculate(CalculatorInput()).Results.FormulaTdeeKcal;

        Assert.AreEqual(2587m, EnergyExpenditureFormula.FromDerivation(older, Through));
        Assert.AreEqual(recalculated, EnergyExpenditureFormula.FromDerivation(blended, Through));
        Assert.AreEqual(recalculated, EnergyExpenditureFormula.FromDerivation(observed, Through));
        Assert.AreNotEqual(2573m, recalculated);
    }

    [TestMethod]
    public void UnreadableDerivationGivesNoFormula()
    {
        using JsonDocument empty = JsonDocument.Parse("""{"results":{"tdeeSource":"blended"},"inputs":{"sex":"x"}}""");

        Assert.IsNull(EnergyExpenditureFormula.FromDerivation(null, Through));
        Assert.IsNull(EnergyExpenditureFormula.FromDerivation(empty.RootElement.Clone(), Through));
    }

    [TestMethod]
    public void ProfileFormulaNeedsEveryInput()
    {
        ActivitySuggestion suggestion = new()
        {
            DailyActivityLevel = EnergyDailyActivityLevel.Light,
            AvgSteps = 6000,
            StepDays = 20,
            Sessions = [],
            Notes = [],
        };
        int expected = EnergyCalculator.Calculate(new EnergyCalculatorInput
        {
            Sex = EnergySex.Female,
            BirthDate = new DateOnly(1990, 5, 1),
            OnDate = Through,
            HeightCm = 170,
            WeightKg = 65,
            Mode = EnergyMode.Detailed,
            DailyActivityLevel = EnergyDailyActivityLevel.Light,
            Goal = EnergyGoal.Maintain,
        }).Results.TdeeKcal;

        Assert.AreEqual(expected, EnergyExpenditureFormula.FromProfile(
            EnergySex.Female, new DateOnly(1990, 5, 1), 170m, 65m, suggestion, Through));
        Assert.IsNull(EnergyExpenditureFormula.FromProfile(
            EnergySex.Female, new DateOnly(1990, 5, 1), 170m, 65m, suggestion with { DailyActivityLevel = null }, Through));
        Assert.IsNull(EnergyExpenditureFormula.FromProfile(null, new DateOnly(1990, 5, 1), 170m, 65m, suggestion, Through));
        Assert.IsNull(EnergyExpenditureFormula.FromProfile(
            EnergySex.Female, Through.AddYears(-17), 170m, 65m, suggestion, Through));
    }

    private static EnergyCalculatorInput CalculatorInput() => new()
    {
        Sex = EnergySex.Male,
        BirthDate = Through.AddYears(-30),
        OnDate = Through,
        HeightCm = 180,
        WeightKg = 80,
        Mode = EnergyMode.Detailed,
        DailyActivityLevel = EnergyDailyActivityLevel.Active,
        Sessions = [new EnergySession(EnergyActivityKinds.Strength, 3, 60, EnergyIntensity.Moderate)],
        Goal = EnergyGoal.Gain,
        Rate = EnergyRate.Moderate,
    };

    /// <summary>A derivation as the calculator stores it, with <c>formulaTdeeKcal</c> 2587 and changed results.</summary>
    private static JsonElement Derivation(Action<JsonObject> change)
    {
        EnergyDerivation derivation = EnergyCalculator.Calculate(CalculatorInput());
        JsonObject root = JsonSerializer.SerializeToNode(derivation, EnergyCalculator.JsonOptions)!.AsObject();
        JsonObject results = root["results"]!.AsObject();
        results["tdeeKcal"] = 2587;
        results["formulaTdeeKcal"] = 2587;
        change(results);
        return JsonSerializer.SerializeToElement(root);
    }

    private static EnergyExpenditureInput Input(JsonElement item) => new(
        Date(item.GetProperty("through")),
        item.GetProperty("days").EnumerateArray().Select(day => Day(day, Date(day.GetProperty("date")))).ToArray(),
        item.GetProperty("weights").EnumerateArray()
            .Select(weight => new WeightPoint(Date(weight.GetProperty("date")), weight.GetProperty("weightKg").GetDecimal()))
            .ToArray(),
        OptionalDecimal(item, "formulaTdeeKcal"));

    private static EnergyIntakeDay Day(JsonElement item, DateOnly date) => new(
        date,
        item.GetProperty("kcal").GetDecimal(),
        item.GetProperty("meals").GetInt32(),
        item.GetProperty("source").GetString()!,
        OptionalDecimal(item, "targetKcal"));

    private static JsonElement[] CompleteDayCases()
    {
        using JsonDocument document = Fixture();
        return document.RootElement.GetProperty("completeDayCases").Clone().EnumerateArray().ToArray();
    }

    private static JsonDocument Fixture() =>
        JsonDocument.Parse(File.ReadAllText(Path.Combine(AppContext.BaseDirectory, "Fixtures", FileName)));
}
