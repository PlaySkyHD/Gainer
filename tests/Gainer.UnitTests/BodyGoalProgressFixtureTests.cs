using System.Text.Json;
using Gainer.Core.BodyTracking;
using Gainer.Core.Insights;
using static Gainer.UnitTests.ContractFixture;

namespace Gainer.UnitTests;

/// <summary>The progress of the active body goal is the same as in the app (contracts/fixtures/body-goal-progress.json).</summary>
[TestClass]
public sealed class BodyGoalProgressFixtureTests
{
    private const string FileName = "body-goal-progress.json";
    private const string Expected = "expected";
    private static readonly string[] AmountNames =
        ["currentWeightKg", "remainingKg", "offsetFromTargetKg", "trendKgPerWeek", "requiredKgPerWeek"];

    private static readonly DateOnly Today = new(2026, 12, 3);

    public static IEnumerable<object[]> Names => CaseNames(FileName);

    [TestMethod]
    [DynamicData(nameof(Names))]
    public void FixtureCaseMatchesProgress(string caseName)
    {
        JsonElement item = Case(FileName, caseName);

        BodyGoalProgressSnapshot? progress = BodyGoalProgressCalculator.Evaluate(
            Goal(item.GetProperty("goal")),
            item.GetProperty("weights").EnumerateArray()
                .Select(weight => new WeightPoint(Date(weight.GetProperty("date")), weight.GetProperty("weightKg").GetDecimal()))
                .ToArray(),
            Date(item.GetProperty("today")));

        JsonElement expected = item.GetProperty(Expected);
        if (expected.ValueKind == JsonValueKind.Null)
        {
            Assert.IsNull(progress, caseName);
            return;
        }

        Assert.IsNotNull(progress, caseName);
        Assert.AreEqual(expected.GetProperty("status").GetString(), progress.Status.ToString(), caseName);
        Assert.AreEqual(
            expected.GetProperty("currentDate").GetString(),
            progress.CurrentDate is { } day ? Iso(day) : null,
            caseName);
        decimal?[] amounts =
        [
            progress.CurrentWeightKg, progress.RemainingKg, progress.OffsetFromTargetKg, progress.TrendKgPerWeek,
            progress.RequiredKgPerWeek,
        ];
        for (int i = 0; i < AmountNames.Length; i++)
        {
            Assert.AreEqual(
                Hundredths(OptionalDecimal(expected, AmountNames[i])),
                Hundredths(amounts[i]),
                $"{caseName}: {AmountNames[i]}");
        }

        AssertOptionalInt($"{caseName}: achievedPercent", expected.GetProperty("achievedPercent"), progress.AchievedPercent);
        Assert.AreEqual(expected.GetProperty("weighInDays").GetInt32(), progress.WeighInDays, caseName);
    }

    [TestMethod]
    public void FixtureNamesTheVersionAndWindowOfTheCalculator()
    {
        using JsonDocument document = JsonDocument.Parse(File.ReadAllText(Path.Combine(AppContext.BaseDirectory, "Fixtures", FileName)));
        JsonElement root = document.RootElement;

        Assert.AreEqual(BodyGoalProgressCalculator.AlgorithmVersion, root.GetProperty("algorithmVersion").GetString());
        Assert.AreEqual(BodyGoalProgressCalculator.WindowDays, root.GetProperty("windowDays").GetInt32());
        Assert.AreEqual(BodyGoalProgressCalculator.MinWeighInDays, root.GetProperty("minWeighInDays").GetInt32());
    }

    [TestMethod]
    public void ExpectedFieldsAreNamedLikeTheSnapshot()
    {
        string[] snapshotNames = typeof(BodyGoalProgressSnapshot).GetProperties()
            .Select(property => Camel(property.Name))
            .Order(StringComparer.Ordinal)
            .ToArray();

        foreach (object[] name in Names)
        {
            JsonElement expected = Case(FileName, (string)name[0]).GetProperty(Expected);
            if (expected.ValueKind == JsonValueKind.Object)
            {
                Assert.AreSequenceEqual(
                    snapshotNames,
                    expected.EnumerateObject().Select(property => property.Name).Order(StringComparer.Ordinal).ToArray(),
                    (string)name[0]);
            }
        }
    }

    [TestMethod]
    public void WeightsOfZeroDoNotCount()
    {
        WeightPoint[] weights =
        [
            new(Today.AddDays(-14), 83.6m),
            new(Today.AddDays(-7), 83.2m),
            new(Today.AddDays(-1), 82.8m),
            new(Today, 0m),
        ];

        BodyGoalProgressSnapshot? progress = BodyGoalProgressCalculator.Evaluate(Cut(Today.AddDays(-60)), weights, Today);

        Assert.IsNotNull(progress);
        Assert.AreEqual(82.8m, progress.CurrentWeightKg);
        Assert.AreEqual(Today.AddDays(-1), progress.CurrentDate);
        Assert.AreEqual(3, progress.WeighInDays);
    }

    [TestMethod]
    public void GoalStartingAfterTodayHasNoTrendYet()
    {
        WeightPoint[] weights = [new(Today.AddDays(-6), 84.2m), new(Today.AddDays(-3), 84.1m), new(Today, 84m)];

        BodyGoalProgressSnapshot? progress = BodyGoalProgressCalculator.Evaluate(Cut(Today.AddDays(1)), weights, Today);

        Assert.IsNotNull(progress);
        Assert.AreEqual(BodyGoalPace.InsufficientData, progress.Status);
        Assert.AreEqual(84m, progress.CurrentWeightKg);
        Assert.IsNull(progress.TrendKgPerWeek);
        Assert.AreEqual(0, progress.WeighInDays);
    }

    private static BodyGoalSnapshot Cut(DateOnly startDate) =>
        new(Guid.NewGuid(), BodyGoalKind.Cut, 84m, 78m, startDate, null, DateTime.UnixEpoch, null, 1);

    private static BodyGoalSnapshot? Goal(JsonElement goal) => goal.ValueKind == JsonValueKind.Null
        ? null
        : new BodyGoalSnapshot(
            Guid.NewGuid(),
            Enum.Parse<BodyGoalKind>(goal.GetProperty("kind").GetString()!),
            goal.GetProperty("startWeightKg").GetDecimal(),
            goal.GetProperty("targetWeightKg").GetDecimal(),
            Date(goal.GetProperty("startDate")),
            goal.GetProperty("targetDate").ValueKind == JsonValueKind.Null ? null : Date(goal.GetProperty("targetDate")),
            DateTime.UnixEpoch,
            null,
            1);

    /// <summary>Decimal values compare as whole hundredths, as in the app's fixture test.</summary>
    private static long? Hundredths(decimal? kg) =>
        kg is { } value ? (long)decimal.Round(value * 100m, 0, MidpointRounding.AwayFromZero) : null;
}
