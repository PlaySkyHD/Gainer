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
        CardioBlockSession[] sessions = [.. item.GetProperty("sessions").EnumerateArray().Select(session =>
        {
            DateTime startedAtUtc = Utc(session.GetProperty("startedAtUtc"));
            DateOnly day = Date(session.GetProperty("localDay"));
            Assert.AreEqual(day, LocalDays.DateOf(startedAtUtc, Berlin), "session day");
            return new CardioBlockSession(session.GetProperty("sessionId").GetGuid(),
                session.GetProperty("activityType").GetString()!, startedAtUtc, day, OptionalGuid(session, "cardioBlockId"));
        })];
        WorkoutCardioBlockValues[] blocks = [.. item.GetProperty("blocks").EnumerateArray().Select(block =>
            new WorkoutCardioBlockValues(block.GetProperty("cardioBlockId").GetGuid(), CardioBlockPlacements.Before,
                CardioBlockKinds.Warmup, block.GetProperty("activityType").GetString()!, 5, null,
                block.GetProperty("completed").GetBoolean(), null, OptionalGuid(block, "planCardioBlockId")))];

        IReadOnlyDictionary<Guid, Guid> completed = CardioBlockCompletion.SessionsByBlock(blocks, workoutDay, sessions);

        JsonElement[] expected = [.. item.GetProperty("expected").EnumerateArray()];
        Assert.HasCount(blocks.Length, expected);
        for (int index = 0; index < blocks.Length; index++)
        {
            Assert.AreEqual(expected[index].GetProperty("doneBy").GetString(), CardioBlockCompletion.DoneBy(blocks[index], completed), $"block {index}");
            Guid? sessionId = completed.TryGetValue(blocks[index].CardioBlockId, out Guid found) ? found : null;
            Assert.AreEqual(OptionalGuid(expected[index], "sessionId"), sessionId, $"session of block {index}");
        }
    }

    private static Guid? OptionalGuid(JsonElement item, string name)
    {
        JsonElement value = item.GetProperty(name);
        return value.ValueKind == JsonValueKind.Null ? null : value.GetGuid();
    }

    public static IEnumerable<object?[]> InvalidTargets =>
    [
        [new CardioBlockTarget("fast")],
        [new CardioBlockTarget("none") { Zone = 2 }],
        [CardioBlockTarget.ForZone(0)],
        [CardioBlockTarget.ForZone(6)],
        [CardioBlockTarget.ForZone(2) with { LowBpm = 100, HighBpm = 120 }],
        [CardioBlockTarget.ForBpm(39, 120)],
        [CardioBlockTarget.ForBpm(120, 120)],
        [CardioBlockTarget.ForBpm(120, 231)],
        [new CardioBlockTarget("bpm") { LowBpm = 100 }],
        [CardioBlockTarget.ForTemplate("builtin-unknown")],
        [CardioBlockTarget.ForTemplate(Guid.Empty.ToString())],
        // The app knows own templates only in the hyphenated form.
        [CardioBlockTarget.ForTemplate(Guid.NewGuid().ToString("N"))],
        [CardioBlockTarget.ForTemplate(Guid.NewGuid().ToString("B"))],
        [CardioBlockTarget.ForTemplate(Guid.NewGuid().ToString()) with { Zone = 2 }],
    ];

    [TestMethod]
    [DynamicData(nameof(InvalidTargets))]
    public void PlanRejectsATargetOutsideTheBounds(CardioBlockTarget target)
    {
        TrainingPlanValidationException exception = Assert.ThrowsExactly<TrainingPlanValidationException>(
            () => TrainingPlanValidation.Normalize(Plan([Block() with { Target = target }])));

        Assert.IsTrue(exception.Errors.ContainsKey("CardioBlocks[0].Target"));
    }

    [TestMethod]
    public void PlanAcceptsTargetsOnTheBounds()
    {
        CardioBlockTarget[] targets =
        [
            CardioBlockTarget.None,
            CardioBlockTarget.ForZone(1),
            CardioBlockTarget.ForZone(5),
            CardioBlockTarget.ForBpm(40, 230),
            CardioBlockTarget.ForTemplate("builtin-4x4"),
            CardioBlockTarget.ForTemplate(Guid.NewGuid().ToString()),
        ];

        TrainingPlanValues normalized = TrainingPlanValidation.Normalize(
            Plan([.. targets.Select(target => Block() with { Target = target })]));

        Assert.AreSequenceEqual(targets, normalized.CardioBlocks!.Select(block => block.Target!).ToArray());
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

    private static TrainingPlanValues Plan(IReadOnlyList<TrainingPlanCardioBlockValues>? blocks) =>
        new(Guid.NewGuid(), "Push", null, "exercise", [], blocks);

    private static TrainingPlanCardioBlockValues Block(int minutes = 5, string? intensity = null) =>
        new(Guid.NewGuid(), "before", "warmup", "Elliptical", minutes, intensity);
}
