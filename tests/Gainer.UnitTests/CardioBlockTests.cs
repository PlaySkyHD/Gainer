using System.Text.Json;
using Gainer.Core.Insights;
using Gainer.Core.Training;
using static Gainer.UnitTests.ContractFixture;

namespace Gainer.UnitTests;

/// <summary>Cardio blocks of plans and workouts: bounds and the shared rule for "done".</summary>
[TestClass]
public sealed class CardioBlockTests
{
    private const string FileName = "cardio-block-completion.v1.json";
    private static readonly TimeZoneInfo Berlin = TimeZoneInfo.FindSystemTimeZoneById("Europe/Berlin");

    public static IEnumerable<object[]> Names => CaseNames(FileName);

    [TestMethod]
    [DynamicData(nameof(Names))]
    public void FixtureCaseMatchesRule(string caseName)
    {
        JsonElement item = Case(FileName, caseName);
        JsonElement workout = item.GetProperty("workout");
        DateOnly workoutDay = Date(workout.GetProperty("localDay"));
        Assert.AreEqual(workoutDay, LocalDays.DateOf(Utc(workout.GetProperty("startedAtUtc")), Berlin), "workout day");
        var sessions = item.GetProperty("sessions").EnumerateArray().Select(session =>
        {
            DateOnly day = Date(session.GetProperty("localDay"));
            Assert.AreEqual(day, LocalDays.DateOf(Utc(session.GetProperty("startedAtUtc")), Berlin), "session day");
            return (session.GetProperty("activityType").GetString()!, day);
        }).ToList();
        JsonElement block = item.GetProperty("block");
        var values = new WorkoutCardioBlockValues(Guid.NewGuid(), CardioBlockPlacements.Before, CardioBlockKinds.Warmup,
            block.GetProperty("activityType").GetString()!, 5, null, block.GetProperty("completed").GetBoolean());

        string? doneBy = CardioBlockCompletion.DoneBy(values, workoutDay, sessions);

        JsonElement expected = item.GetProperty("expected");
        Assert.AreEqual(expected.ValueKind == JsonValueKind.Null ? null : expected.GetString(), doneBy);
    }

    [TestMethod]
    public void PlanKeepsMissingCardioBlocksAsNullAndTrimsIntensity()
    {
        Assert.IsNull(TrainingPlanValidation.Normalize(Plan(null)).CardioBlocks);

        TrainingPlanValues normalized = TrainingPlanValidation.Normalize(Plan(
        [
            Block(minutes: 1, intensity: "  locker, leichtes Anschwitzen  "),
            Block(minutes: 180, intensity: " ") with { Placement = "after", Kind = "cooldown" },
        ]));

        Assert.IsNotNull(normalized.CardioBlocks);
        Assert.AreEqual("locker, leichtes Anschwitzen", normalized.CardioBlocks[0].Intensity);
        Assert.IsNull(normalized.CardioBlocks[1].Intensity);
    }

    [TestMethod]
    public void PlanRejectsCardioBlocksOutsideTheBounds()
    {
        Guid duplicate = Guid.NewGuid();
        TrainingPlanValues plan = Plan(
        [
            Block(minutes: 0) with { CardioBlockId = duplicate },
            Block(minutes: 181) with { CardioBlockId = duplicate, ActivityType = "Swimming" },
            Block(intensity: new string('x', 201)) with { Placement = "middle", Kind = "interval" },
        ]);

        TrainingPlanValidationException exception = Assert.ThrowsExactly<TrainingPlanValidationException>(
            () => TrainingPlanValidation.Normalize(plan));

        Assert.IsTrue(exception.Errors.ContainsKey("CardioBlocks.CardioBlockId"));
        Assert.IsTrue(exception.Errors.ContainsKey("CardioBlocks[0].TargetMinutes"));
        Assert.IsTrue(exception.Errors.ContainsKey("CardioBlocks[1].TargetMinutes"));
        Assert.IsTrue(exception.Errors.ContainsKey("CardioBlocks[1].ActivityType"));
        Assert.IsTrue(exception.Errors.ContainsKey("CardioBlocks[2].Placement"));
        Assert.IsTrue(exception.Errors.ContainsKey("CardioBlocks[2].Kind"));
        Assert.IsTrue(exception.Errors.ContainsKey("CardioBlocks[2].Intensity"));
    }

    [TestMethod]
    public void PlanRejectsMoreThanTenCardioBlocks()
    {
        TrainingPlanValues plan = Plan(Enumerable.Range(0, CardioBlockValidation.MaximumBlocks + 1).Select(_ => Block()).ToArray());

        TrainingPlanValidationException exception = Assert.ThrowsExactly<TrainingPlanValidationException>(
            () => TrainingPlanValidation.Normalize(plan));

        Assert.IsTrue(exception.Errors.ContainsKey("CardioBlocks"));
    }

    [TestMethod]
    public void WorkoutValidatesCardioBlocksAndKeepsTheManualMark()
    {
        DateTime started = new(2026, 12, 9, 17, 0, 0, DateTimeKind.Utc);
        WorkoutValues Workout(IReadOnlyList<WorkoutCardioBlockValues>? blocks) => new(
            Guid.NewGuid(), "Push", null, started, null, "exercise", null, null, [], null, blocks);

        Assert.IsNull(WorkoutValidation.Normalize(Workout(null)).CardioBlocks);
        WorkoutValues normalized = WorkoutValidation.Normalize(Workout(
            [new WorkoutCardioBlockValues(Guid.NewGuid(), "before", "warmup", "Elliptical", 5, " locker ", true)]));
        Assert.IsTrue(normalized.CardioBlocks![0].Completed);
        Assert.AreEqual("locker", normalized.CardioBlocks[0].Intensity);

        WorkoutValidationException exception = Assert.ThrowsExactly<WorkoutValidationException>(() =>
            WorkoutValidation.Normalize(Workout(
                [new WorkoutCardioBlockValues(Guid.NewGuid(), "before", "warmup", "Unknown", 5, null, false)])));
        Assert.IsTrue(exception.Errors.ContainsKey("CardioBlocks[0].ActivityType"));
    }

    [TestMethod]
    public void LabelsAreGerman()
    {
        Assert.AreEqual("vorher", CardioBlockPlacements.Label(CardioBlockPlacements.Before));
        Assert.AreEqual("danach", CardioBlockPlacements.Label(CardioBlockPlacements.After));
        Assert.AreEqual("Aufwärmen", CardioBlockKinds.Label(CardioBlockKinds.Warmup));
        Assert.AreEqual("Cool-down", CardioBlockKinds.Label(CardioBlockKinds.Cooldown));
        Assert.AreEqual("Eigenständig", CardioBlockKinds.Label(CardioBlockKinds.Standalone));
    }

    private static TrainingPlanValues Plan(IReadOnlyList<TrainingPlanCardioBlockValues>? blocks) =>
        new(Guid.NewGuid(), "Push", null, "exercise", [], blocks);

    private static TrainingPlanCardioBlockValues Block(int minutes = 5, string? intensity = null) =>
        new(Guid.NewGuid(), "before", "warmup", "Elliptical", minutes, intensity);
}
