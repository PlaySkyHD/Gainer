using System.Text.Json;
using Gainer.Core.Nutrition;
using static Gainer.UnitTests.ContractFixture;

namespace Gainer.UnitTests;

/// <summary>
/// The hint to recalculate a calculated target is the same as in the app (contracts/fixtures/recalculation-hint.json).
/// </summary>
[TestClass]
public sealed class RecalculationHintTests
{
    private const string FileName = "recalculation-hint.json";
    private const string RecordFileName = "energy-derivation-record.json";

    public static IEnumerable<object[]> Names => CaseNames(FileName);

    [TestMethod]
    [DynamicData(nameof(Names))]
    public void FixtureCaseMatchesHint(string caseName)
    {
        JsonElement item = Case(FileName, caseName);

        RecalculationHint? hint = RecalculationHints.Evaluate(State(item));

        JsonElement expected = item.GetProperty("expected");
        if (expected.ValueKind == JsonValueKind.Null)
        {
            Assert.IsNull(hint, caseName);
            return;
        }

        Assert.IsNotNull(hint, caseName);
        Assert.AreEqual(expected.GetProperty("reason").GetString(), Camel(hint.Reason.ToString()), caseName);
        Assert.AreEqual(expected.GetProperty("ageDays").GetInt32(), hint.AgeDays, caseName);
        Assert.AreEqual(OptionalHundredths(expected, "weightChangeKg"), Hundredths(hint.WeightChangeKg), caseName);
        Assert.AreEqual(OptionalInt(expected, "expenditureChangeKcal"), hint.ExpenditureChangeKcal, caseName);
        Assert.AreEqual(
            expected.GetProperty("dailyActivityLevel").GetString(),
            hint.DailyActivityLevel is { } level ? Camel(level.ToString()) : null,
            caseName);
    }

    [TestMethod]
    public void WeightChangesCountFromTwoKilogramsOrTwoAndAHalfPercent()
    {
        Assert.IsFalse(RecalculationHints.WeightChanged(80.47, 78.48));
        Assert.IsTrue(RecalculationHints.WeightChanged(80.47, 78.47));
        Assert.IsFalse(RecalculationHints.WeightChanged(60, 58.51));
        Assert.IsTrue(RecalculationHints.WeightChanged(60, 58.5));
    }

    [TestMethod]
    public void ExpenditureChangesCountFromSeventyFiveKilocaloriesOrThreePercent()
    {
        Assert.IsFalse(RecalculationHints.ExpenditureChanged(3000, 3074));
        Assert.IsTrue(RecalculationHints.ExpenditureChanged(3000, 3075));
        Assert.IsFalse(RecalculationHints.ExpenditureChanged(2000, 2059));
        Assert.IsTrue(RecalculationHints.ExpenditureChanged(2000, 2060));
    }

    private static RecalculationState State(JsonElement item)
    {
        JsonElement target = item.GetProperty("target");
        JsonElement person = item.GetProperty("person");
        return new RecalculationState(
            Date(item.GetProperty("today")),
            new RecalculationTarget(
                Date(target.GetProperty("effectiveFrom")),
                Enum.Parse<NutritionTargetOrigin>(target.GetProperty("origin").GetString()!),
                Derivation(target)),
            item.GetProperty("activeGoal") is { ValueKind: JsonValueKind.Object } goal
                ? goal.Deserialize<EnergyBodyGoalSnapshot>(EnergyCalculator.JsonOptions)
                : null,
            [.. item.GetProperty("weights").EnumerateArray().Select(weight => new RecalculationWeight(
                Date(weight.GetProperty("localDate")), weight.GetProperty("weightKg").GetDouble()))],
            Suggestion(item.GetProperty("suggestion")),
            new RecalculationPerson(
                person.GetProperty("sex").Deserialize<EnergySex?>(EnergyCalculator.JsonOptions),
                person.GetProperty("birthDate") is { ValueKind: JsonValueKind.String } birthDate ? Date(birthDate) : null,
                person.GetProperty("heightCm").GetDouble()));
    }

    private static JsonElement? Derivation(JsonElement target)
    {
        if (target.TryGetProperty("derivationCase", out JsonElement name))
        {
            return Case(RecordFileName, name.GetString()!).GetProperty("expected");
        }

        JsonElement derivation = target.GetProperty("derivation");
        return derivation.ValueKind == JsonValueKind.Null ? null : derivation;
    }

    private static ActivitySuggestion? Suggestion(JsonElement suggestion) =>
        suggestion.ValueKind == JsonValueKind.Null
            ? null
            : new ActivitySuggestion
            {
                DailyActivityLevel = suggestion.GetProperty("dailyActivityLevel")
                    .Deserialize<EnergyDailyActivityLevel?>(EnergyCalculator.JsonOptions),
                AvgSteps = null,
                StepDays = 0,
                Sessions = suggestion.GetProperty("sessions")
                    .Deserialize<EnergySession[]>(EnergyCalculator.JsonOptions)!,
                Notes = [],
            };

    private static long? OptionalHundredths(JsonElement item, string name) =>
        item.GetProperty(name) is { ValueKind: JsonValueKind.Number } value ? Hundredths(value.GetDouble()) : null;

    private static long? Hundredths(double? value) =>
        value is { } given ? (long)Math.Round(given * 100, MidpointRounding.AwayFromZero) : null;
}
