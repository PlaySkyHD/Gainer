using System.Globalization;
using System.Text.Json;
using Gainer.Core.Training;
using static Gainer.UnitTests.ContractFixture;

namespace Gainer.UnitTests;

/// <summary>Streak, goal history and joined breaks compute as in the app (contracts/fixtures/week-streak.json).</summary>
[TestClass]
public sealed class WeekStreakFixtureTests
{
    private const string FileName = "week-streak.json";

    public static IEnumerable<object[]> Names => CaseNames(FileName);

    [TestMethod]
    [DynamicData(nameof(Names))]
    public void FixtureCaseMatches(string caseName)
    {
        JsonElement item = Case(FileName, caseName);
        switch (item.GetProperty("kind").GetString())
        {
            case "streak":
                AssertStreak(item);
                break;
            case "goalChange":
                Assert.AreEqual(
                    Text(Goals(item.GetProperty("expected"))),
                    Text(WeekStreak.AfterGoalChange(
                        Goals(item.GetProperty("history")),
                        OptionalInt(item, "previous"),
                        OptionalInt(item, "next"),
                        Date(item.GetProperty("today")))));
                break;
            default:
                Assert.AreEqual(
                    string.Join(';', Breaks(item.GetProperty("expected"))),
                    string.Join(';', TrainingBreaks.Join(Breaks(item.GetProperty("breaks")))));
                break;
        }
    }

    [TestMethod]
    public void TheOldestGoalLeavesAFullHistory()
    {
        var today = new DateOnly(2026, 10, 21);
        DateOnly monday = WeekStreak.MondayOf(today);
        TrainingScheduleGoalPeriodValues[] full =
        [
            .. Enumerable.Range(0, WeekStreak.MaximumGoalHistory)
                .Select(index => new TrainingScheduleGoalPeriodValues(monday.AddDays(-7 * (WeekStreak.MaximumGoalHistory + 1 - index)), 1 + index % 2)),
        ];

        IReadOnlyList<TrainingScheduleGoalPeriodValues> changed = WeekStreak.AfterGoalChange(full, 3, 4, today);

        Assert.HasCount(WeekStreak.MaximumGoalHistory, changed);
        Assert.AreEqual(full[1], changed[0]);
        Assert.AreEqual(new TrainingScheduleGoalPeriodValues(monday.AddDays(-7), 3), changed[^1]);
    }

    private static void AssertStreak(JsonElement item)
    {
        var input = new WeekStreakInput(
            OptionalInt(item, "weeklyGoal"),
            Goals(item.GetProperty("goalHistory")),
            Breaks(item.GetProperty("breaks")),
            item.GetProperty("trainingDays").EnumerateArray().Select(Date).ToHashSet(),
            Date(item.GetProperty("today")));
        foreach (JsonElement expected in item.GetProperty("expected").EnumerateArray())
        {
            string week = expected.GetProperty("week").GetString()!;
            Assert.AreEqual(
                new WeekStreakResult(
                    expected.GetProperty("weeks").GetInt32(), OptionalInt(expected, "goal"), expected.GetProperty("paused").GetBoolean()),
                WeekStreak.Through(input, Date(expected.GetProperty("week"))),
                week);
        }
    }

    private static TrainingScheduleGoalPeriodValues[] Goals(JsonElement json) => json.EnumerateArray()
        .Select(item => new TrainingScheduleGoalPeriodValues(Date(item.GetProperty("throughWeek")), OptionalInt(item, "goal")))
        .ToArray();

    private static TrainingScheduleBreakValues[] Breaks(JsonElement json) => json.EnumerateArray()
        .Select(item => new TrainingScheduleBreakValues(Date(item.GetProperty("from")), Date(item.GetProperty("through"))))
        .ToArray();

    private static string Text(IEnumerable<TrainingScheduleGoalPeriodValues> history) =>
        string.Join(';', history.Select(item => string.Create(CultureInfo.InvariantCulture, $"{item.ThroughWeek:yyyy-MM-dd}={item.Goal}")));
}
