using System.Text.Json;
using Gainer.Core.Training;
using static Gainer.UnitTests.ContractFixture;

namespace Gainer.UnitTests;

/// <summary>The active time of a strength workout computes as in the app (contracts/fixtures/strength-active-time.json).</summary>
[TestClass]
public sealed class StrengthActiveTimeTests
{
    private const string FileName = "strength-active-time.json";

    public static IEnumerable<object[]> Names => CaseNames(FileName);

    [TestMethod]
    [DynamicData(nameof(Names))]
    public void FixtureCaseMatchesCalculation(string caseName)
    {
        JsonElement item = Case(FileName, caseName);
        CardioPeriod[] cardio = [.. item.GetProperty("cardio").EnumerateArray().Select(session => new CardioPeriod(
            Utc(session.GetProperty("startedAtUtc")),
            Utc(session.GetProperty("endedAtUtc")),
            [.. session.GetProperty("pauses").EnumerateArray().Select(pause => new CardioPauseValues(
                pause.GetProperty("startOffsetSeconds").GetInt32(), pause.GetProperty("endOffsetSeconds").GetInt32()))]))];

        double seconds = StrengthActiveTime.Seconds(
            Utc(item.GetProperty("startedAtUtc")), Utc(item.GetProperty("endedAtUtc")), cardio);

        Assert.AreEqual(item.GetProperty("expectedSeconds").GetDouble(), seconds);
    }
}
