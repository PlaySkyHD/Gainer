using System.Text.Json;
using System.Text.Json.Nodes;
using Gainer.Core.Insights;
using static Gainer.UnitTests.ContractFixture;

namespace Gainer.UnitTests;

/// <summary>Recovery values are compared as in the app (contracts/fixtures/recovery-baseline.json).</summary>
[TestClass]
public sealed class RecoveryBaselineFixtureTests
{
    private const string FileName = "recovery-baseline.json";

    public static IEnumerable<object[]> Names => CaseNames(FileName);

    [TestMethod]
    [DynamicData(nameof(Names))]
    public void FixtureCaseMatchesComparison(string caseName)
    {
        JsonElement fixtureCase = Case(FileName, caseName);

        RecoveryAssessment assessment = Assess(fixtureCase);

        AssertJsonMatches("expected", fixtureCase.GetProperty("expected"), new JsonObject
        {
            ["sleep"] = ToJson(assessment.Sleep),
            ["restingHeartRate"] = ToJson(assessment.RestingHeartRate),
            ["hrvSdnn"] = ToJson(assessment.HrvSdnn),
            ["sleepFromCheckIn"] = assessment.SleepFromCheckIn,
            ["heartRateAndHrvWorse"] = assessment.HeartRateAndHrvWorse,
        });
    }

    /// <summary>Assesses <c>today</c> from <c>checkIns</c> and the optional <c>recoveryDays</c> of a fixture case.</summary>
    internal static RecoveryAssessment Assess(JsonElement fixtureCase)
    {
        Dictionary<DateOnly, int> entered = fixtureCase.GetProperty("checkIns").EnumerateArray()
            .Where(item => OptionalInt(item, "sleepMinutes") is not null)
            .ToDictionary(item => Date(item.GetProperty("localDate")), item => OptionalInt(item, "sleepMinutes")!.Value);
        RecoveryDayValues[] fromAppleHealth = fixtureCase.TryGetProperty("recoveryDays", out JsonElement days)
            ? days.EnumerateArray()
                .Select(item => new RecoveryDayValues(
                    Date(item.GetProperty("localDate")),
                    OptionalInt(item, "sleepMinutes"),
                    OptionalInt(item, "restingHeartRateBpm"),
                    OptionalInt(item, "hrvSdnnMs")))
                .ToArray()
            : [];
        return RecoveryBaseline.Assess(
            RecoveryBaseline.Days(entered, fromAppleHealth), Date(fixtureCase.GetProperty("today")));
    }

    private static JsonObject ToJson(RecoveryComparison comparison) => new()
    {
        ["value"] = comparison.Value,
        ["average"] = comparison.Average,
        ["difference"] = comparison.Difference,
        ["observedDays"] = comparison.ObservedDays,
        ["status"] = JsonNamingPolicy.CamelCase.ConvertName(comparison.Status.ToString()),
    };
}
