using System.Text.Json;
using Gainer.Core.Nutrition;
using static Gainer.UnitTests.ContractFixture;

namespace Gainer.UnitTests;

/// <summary>
/// Switching the activity adjustment continues a calculated target phase, the same as in the app
/// (contracts/fixtures/calculated-since.json).
/// </summary>
[TestClass]
public sealed class CalculatedSinceFixtureTests
{
    private const string FileName = "calculated-since.json";

    public static IEnumerable<object[]> Names => CaseNames(FileName);

    [TestMethod]
    [DynamicData(nameof(Names))]
    public void FixtureCaseMatchesCalculatedSince(string caseName)
    {
        JsonElement item = Case(FileName, caseName);
        var schedule = new NutritionTargetScheduleSnapshot(
            Guid.NewGuid(),
            [.. item.GetProperty("versions").EnumerateArray().Select(Version)],
            DateTime.UnixEpoch,
            DateTime.UnixEpoch,
            1);

        DateOnly? since = schedule.GetEffective(Date(item.GetProperty("today")))
            is { Origin: NutritionTargetOrigin.Calculated } target
            ? RecalculationHints.CalculatedSince(schedule, target)
            : null;

        JsonElement expected = item.GetProperty("expected");
        Assert.AreEqual(expected.ValueKind == JsonValueKind.Null ? null : Date(expected), since, caseName);
    }

    private static NutritionTargetVersionDraft Version(JsonElement version)
    {
        JsonElement until = version.GetProperty("effectiveUntil");
        JsonElement derivation = version.GetProperty("derivation");
        return NutritionTargetVersionDraft.Create(
            Guid.NewGuid(), Date(version.GetProperty("effectiveFrom")), new NutritionMacroTargets(2000m, 150m, 200m, 60m))
            with
        {
            EffectiveUntil = until.ValueKind == JsonValueKind.Null ? null : Date(until),
            Origin = version.GetProperty("origin").GetString() == "calculated"
                ? NutritionTargetOrigin.Calculated
                : NutritionTargetOrigin.Manual,
            Derivation = derivation.ValueKind == JsonValueKind.Null ? null : derivation.Clone(),
            ActivityAdjustment = version.GetProperty("activityAdjustment").GetBoolean(),
        };
    }
}
