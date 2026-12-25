using System.Text.Json;
using Gainer.Core.Mutations;
using Gainer.Core.Training;

namespace Gainer.UnitTests;

[TestClass]
public sealed class TrainingScheduleValidationTests
{
    private static readonly Guid Push = Guid.Parse("00000000-0000-0000-0000-000000000001");
    private static readonly Guid Pull = Guid.Parse("00000000-0000-0000-0000-000000000002");
    private static readonly DateOnly Anchor = new(2026, 10, 20);
    private static readonly JsonSerializerOptions WebJson = new(JsonSerializerDefaults.Web);

    [TestMethod]
    public void ValidCycleAndWeeklySchedulesPass()
    {
        TrainingScheduleValues cycle = Cycle(
            [new(Push), new(Pull), new(null)],
            shifts: [new(new DateOnly(2026, 10, 23), 1)],
            exceptions: [new(new DateOnly(2026, 10, 22), Pull, new DateOnly(2026, 10, 23))]);
        TrainingScheduleValues weekly = Weekly([new(Push), new(null), new(Pull), new(null), new(Push), new(null), new(null)]);

        TrainingScheduleValues normalized = TrainingScheduleValidation.Normalize(cycle);
        Assert.AreSequenceEqual(cycle.Slots.ToArray(), normalized.Slots.ToArray());
        Assert.AreSequenceEqual(cycle.Exceptions.ToArray(), normalized.Exceptions.ToArray());
        Assert.HasCount(7, TrainingScheduleValidation.Normalize(weekly).Slots);
    }

    [TestMethod]
    public void CycleNeedsOneToTwentyEightSlotsAndAnAnchor()
    {
        AssertInvalid(Cycle([]), nameof(TrainingScheduleValues.Slots));
        AssertInvalid(Cycle(Enumerable.Repeat(new TrainingScheduleSlotValues(Push), 29).ToArray()), nameof(TrainingScheduleValues.Slots));
        AssertInvalid(Cycle([new(Push)]) with { AnchorDate = null }, nameof(TrainingScheduleValues.AnchorDate));

        _ = TrainingScheduleValidation.Normalize(Cycle([new(Push)]));
        _ = TrainingScheduleValidation.Normalize(Cycle(Enumerable.Repeat(new TrainingScheduleSlotValues(Push), 28).ToArray()));
    }

    [TestMethod]
    public void WeeklyNeedsSevenSlotsNoAnchorAndNoShifts()
    {
        TrainingScheduleSlotValues[] week = [new(Push), new(null), new(null), new(null), new(null), new(null), new(null)];

        AssertInvalid(Weekly(week[..6]), nameof(TrainingScheduleValues.Slots));
        AssertInvalid(Weekly([.. week, new(null)]), nameof(TrainingScheduleValues.Slots));
        AssertInvalid(Weekly(week) with { AnchorDate = Anchor }, nameof(TrainingScheduleValues.AnchorDate));
        AssertInvalid(Weekly(week) with { Shifts = [new(Anchor, 1)] }, nameof(TrainingScheduleValues.Shifts));
    }

    [TestMethod]
    public void BreaksMustBeAscendingWithADayBetweenThem()
    {
        TrainingScheduleBreakValues first = new(Anchor, Anchor.AddDays(2));

        AssertInvalid(Cycle([new(Push)]) with { Breaks = [new(Anchor, Anchor.AddDays(-1))] }, nameof(TrainingScheduleValues.Breaks));
        AssertInvalid(Cycle([new(Push)]) with { Breaks = [first, new(Anchor.AddDays(3), Anchor.AddDays(3))] }, nameof(TrainingScheduleValues.Breaks));
        AssertInvalid(Cycle([new(Push)]) with { Breaks = Many(TrainingBreaks.MaximumBreaks + 1) }, nameof(TrainingScheduleValues.Breaks));

        _ = TrainingScheduleValidation.Normalize(Cycle([new(Push)]) with { Breaks = [first, new(Anchor.AddDays(4), Anchor.AddDays(4))] });
        Assert.HasCount(
            TrainingBreaks.MaximumBreaks,
            TrainingScheduleValidation.Normalize(Cycle([new(Push)]) with { Breaks = Many(TrainingBreaks.MaximumBreaks) }).Breaks);

        static TrainingScheduleBreakValues[] Many(int count) =>
            [.. Enumerable.Range(0, count).Select(index => new TrainingScheduleBreakValues(Anchor.AddDays(2 * index), Anchor.AddDays(2 * index)))];
    }

    [TestMethod]
    public void EarlierGoalsNeedAscendingMondaysAndOneToSevenDays()
    {
        DateOnly monday = WeekStreak.MondayOf(Anchor);

        AssertInvalid(Cycle([new(Push)]) with { GoalHistory = [new(monday.AddDays(1), 3)] }, nameof(TrainingScheduleValues.GoalHistory));
        AssertInvalid(Cycle([new(Push)]) with { GoalHistory = [new(monday, 0)] }, nameof(TrainingScheduleValues.GoalHistory));
        AssertInvalid(Cycle([new(Push)]) with { GoalHistory = [new(monday, 8)] }, nameof(TrainingScheduleValues.GoalHistory));
        AssertInvalid(Cycle([new(Push)]) with { GoalHistory = [new(monday, 3), new(monday, 4)] }, nameof(TrainingScheduleValues.GoalHistory));

        _ = TrainingScheduleValidation.Normalize(
            Cycle([new(Push)]) with { GoalHistory = [new(monday, 1), new(monday.AddDays(7), null), new(monday.AddDays(14), 7)] });
    }

    [TestMethod]
    public void AtLeastOneSlotMustBeAPlan()
    {
        AssertInvalid(Cycle([new(null), new(null)]), nameof(TrainingScheduleValues.Slots));
        AssertInvalid(Weekly(Enumerable.Repeat(new TrainingScheduleSlotValues(null), 7).ToArray()), nameof(TrainingScheduleValues.Slots));
        AssertInvalid(Cycle([new(Guid.Empty)]), nameof(TrainingScheduleValues.Slots));
    }

    [TestMethod]
    public void ModeMustBeKnown()
    {
        AssertInvalid(Cycle([new(Push)]) with { Mode = "Cycle" }, nameof(TrainingScheduleValues.Mode));
        AssertInvalid(Cycle([new(Push)]) with { Mode = "" }, nameof(TrainingScheduleValues.Mode));
    }

    [TestMethod]
    public void ShiftDaysMustBeBetweenOneAndThirtyOne()
    {
        AssertInvalid(Cycle([new(Push)], shifts: [new(Anchor, 0)]), nameof(TrainingScheduleValues.Shifts));
        AssertInvalid(Cycle([new(Push)], shifts: [new(Anchor, 32)]), nameof(TrainingScheduleValues.Shifts));
        _ = TrainingScheduleValidation.Normalize(Cycle([new(Push)], shifts: [new(Anchor, 1), new(Anchor.AddDays(5), 31)]));
    }

    [TestMethod]
    public void ExceptionsAreUniquePerDayAndPlan()
    {
        DateOnly day = Anchor.AddDays(2);
        AssertInvalid(
            Cycle([new(Push), new(Pull)], exceptions: [new(day, Push, null), new(day, Push, day.AddDays(1))]),
            nameof(TrainingScheduleValues.Exceptions));
        AssertInvalid(Cycle([new(Push)], exceptions: [new(day, Guid.Empty, null)]), nameof(TrainingScheduleValues.Exceptions));

        _ = TrainingScheduleValidation.Normalize(
            Cycle([new(Push), new(Pull)], exceptions: [new(day, Push, null), new(day, Pull, null), new(day.AddDays(1), Push, null)]));
    }

    [TestMethod]
    public void ShiftsAndExceptionsTogetherAreLimitedToOneThousand()
    {
        TrainingScheduleShiftValues[] shifts = Enumerable.Range(0, 500).Select(index => new TrainingScheduleShiftValues(Anchor.AddDays(index), 1)).ToArray();
        TrainingScheduleExceptionValues[] exceptions = Enumerable.Range(0, 500)
            .Select(index => new TrainingScheduleExceptionValues(Anchor.AddDays(index), Push, null)).ToArray();

        _ = TrainingScheduleValidation.Normalize(Cycle([new(Push)], shifts, exceptions));
        AssertInvalid(
            Cycle([new(Push)], shifts, [.. exceptions, new(Anchor.AddDays(-1), Push, null)]),
            nameof(TrainingScheduleValues.Exceptions));
    }

    [TestMethod]
    public void MissingListsAreValidationErrors()
    {
        AssertInvalid(Cycle([new(Push)]) with { Slots = null! }, nameof(TrainingScheduleValues.Slots));
        AssertInvalid(Cycle([new(Push)]) with { Shifts = null! }, nameof(TrainingScheduleValues.Shifts));
        AssertInvalid(Cycle([new(Push)]) with { Exceptions = null! }, nameof(TrainingScheduleValues.Exceptions));
    }

    [TestMethod]
    public void ShiftsStartOnDistinctDays()
    {
        AssertInvalid(Cycle([new(Push)], shifts: [new(Anchor, 1), new(Anchor, 2)]), nameof(TrainingScheduleValues.Shifts));
        _ = TrainingScheduleValidation.Normalize(Cycle([new(Push)], shifts: [new(Anchor, 1), new(Anchor.AddDays(1), 2)]));
    }

    [TestMethod]
    public void MovedWorkoutsLandOnAnotherDayWithinThirtyOneDays()
    {
        DateOnly day = Anchor.AddDays(10);
        AssertInvalid(Cycle([new(Push)], exceptions: [new(day, Push, day)]), nameof(TrainingScheduleValues.Exceptions));
        AssertInvalid(Cycle([new(Push)], exceptions: [new(day, Push, day.AddDays(32))]), nameof(TrainingScheduleValues.Exceptions));
        AssertInvalid(Cycle([new(Push)], exceptions: [new(day, Push, day.AddDays(-32))]), nameof(TrainingScheduleValues.Exceptions));

        _ = TrainingScheduleValidation.Normalize(Cycle([new(Push)], exceptions:
        [
            new(day, Push, day.AddDays(1)),
            new(day.AddDays(1), Push, day.AddDays(32)),
            new(day.AddDays(2), Push, day.AddDays(-29)),
            new(day.AddDays(3), Push, null),
        ]));
    }

    [TestMethod]
    public void TrainingScheduleUsesANewResourceKindAndNeverReusesTheRotationValue()
    {
        Assert.AreEqual(12, (int)ResourceKind.TrainingSchedule);
        Assert.IsFalse(Enum.IsDefined(typeof(ResourceKind), 5));
    }

    [TestMethod]
    public void MutationsDeclareTheScheduleResource()
    {
        Guid id = Guid.NewGuid();
        MutationMetadata metadata = MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1);
        SaveTrainingScheduleMutation save = SaveTrainingScheduleMutation.Create(metadata, 0, Cycle([new(Push)]) with { ScheduleId = id });
        DeleteTrainingScheduleMutation delete = DeleteTrainingScheduleMutation.Create(metadata, id, 3);

        Assert.AreEqual(ResourceKey.Create(ResourceKind.TrainingSchedule, id), save.Scope.Resources[0].Resource);
        Assert.AreEqual(3, delete.Scope.Resources[0].BaseVersion);
        Assert.ThrowsExactly<ArgumentOutOfRangeException>(() => DeleteTrainingScheduleMutation.Create(metadata, id, 0));
    }

    [TestMethod]
    public void SnapshotSerializesToTheWireContract()
    {
        Guid id = Guid.Parse("11111111-1111-1111-1111-111111111111");
        var snapshot = new TrainingScheduleSnapshot(
            id,
            TrainingScheduleModes.Cycle,
            Anchor,
            new DateOnly(2026, 10, 21),
            [new(Push), new(null)],
            [new(new DateOnly(2026, 10, 23), 1)],
            [new(new DateOnly(2026, 10, 22), Push, new DateOnly(2026, 10, 23))],
            null,
            null,
            null,
            new DateTime(2026, 10, 21, 8, 0, 0, DateTimeKind.Utc),
            2);

        using JsonDocument json = JsonSerializer.SerializeToDocument(snapshot, WebJson);
        JsonElement root = json.RootElement;

        Assert.AreEqual(id.ToString(), root.GetProperty("scheduleId").GetString());
        Assert.AreEqual("cycle", root.GetProperty("mode").GetString());
        Assert.AreEqual("2026-10-20", root.GetProperty("anchorDate").GetString());
        Assert.AreEqual("2026-10-21", root.GetProperty("validFrom").GetString());
        Assert.AreEqual(Push.ToString(), root.GetProperty("slots")[0].GetProperty("planId").GetString());
        Assert.AreEqual(JsonValueKind.Null, root.GetProperty("slots")[1].GetProperty("planId").ValueKind);
        Assert.AreEqual("2026-10-23", root.GetProperty("shifts")[0].GetProperty("fromDate").GetString());
        Assert.AreEqual(1, root.GetProperty("shifts")[0].GetProperty("days").GetInt32());
        JsonElement exception = root.GetProperty("exceptions")[0];
        Assert.AreEqual("2026-10-22", exception.GetProperty("date").GetString());
        Assert.AreEqual(Push.ToString(), exception.GetProperty("planId").GetString());
        Assert.AreEqual("2026-10-23", exception.GetProperty("movedToDate").GetString());
        Assert.AreEqual(2, root.GetProperty("version").GetInt64());
        Assert.IsTrue(root.TryGetProperty("updatedAtUtc", out _));
        Assert.IsFalse(root.TryGetProperty("baseVersion", out _));
        Assert.AreEqual(JsonValueKind.Null, root.GetProperty("nextPlanId").ValueKind);
        Assert.AreEqual(JsonValueKind.Null, root.GetProperty("nextSetAtUtc").ValueKind);
        Assert.AreEqual(JsonValueKind.Null, root.GetProperty("weeklyGoal").ValueKind);
    }

    [TestMethod]
    public void SequenceSnapshotSerializesNextPlanAndWeeklyGoal()
    {
        var snapshot = new TrainingScheduleSnapshot(
            Guid.NewGuid(), TrainingScheduleModes.Sequence, null, Anchor, [new(Push), new(Pull)], [], [],
            Pull, new DateTime(2026, 10, 21, 8, 0, 0, DateTimeKind.Utc), 3,
            new DateTime(2026, 10, 21, 8, 0, 0, DateTimeKind.Utc), 4);

        using JsonDocument json = JsonSerializer.SerializeToDocument(snapshot, WebJson);
        JsonElement root = json.RootElement;

        Assert.AreEqual("sequence", root.GetProperty("mode").GetString());
        Assert.AreEqual(Pull.ToString(), root.GetProperty("nextPlanId").GetString());
        Assert.AreEqual(new DateTime(2026, 10, 21, 8, 0, 0, DateTimeKind.Utc), root.GetProperty("nextSetAtUtc").GetDateTime());
        Assert.AreEqual(3, root.GetProperty("weeklyGoal").GetInt32());
    }

    [TestMethod]
    public void ValidSequencePassesAndKeepsItsNextPlanInUtc()
    {
        var setAt = new DateTime(2026, 10, 21, 8, 0, 0, DateTimeKind.Unspecified);
        TrainingScheduleValues normalized = TrainingScheduleValidation.Normalize(
            Sequence([new(Push), new(Pull)]) with { NextPlanId = Pull, NextSetAtUtc = setAt, WeeklyGoal = 7 });

        Assert.AreEqual(Pull, normalized.NextPlanId);
        Assert.AreEqual(DateTimeKind.Utc, normalized.NextSetAtUtc!.Value.Kind);
        Assert.AreEqual(7, normalized.WeeklyGoal);
        Assert.AreEqual(TrainingScheduleMode.Sequence, TrainingScheduleModes.Parse(TrainingScheduleModes.Sequence));
        Assert.AreEqual("sequence", TrainingScheduleModes.ToWireValue(TrainingScheduleMode.Sequence));
        _ = TrainingScheduleValidation.Normalize(Sequence([new(Push)]) with { WeeklyGoal = 1 });
        _ = TrainingScheduleValidation.Normalize(Sequence(Enumerable.Range(1, 28).Select(index => new TrainingScheduleSlotValues(Plan(index))).ToArray()));
    }

    [TestMethod]
    public void SequenceNeedsOneToTwentyEightDistinctPlansWithoutDates()
    {
        DateTime now = new(2026, 10, 21, 8, 0, 0, DateTimeKind.Utc);
        AssertInvalid(Sequence([]), nameof(TrainingScheduleValues.Slots));
        AssertInvalid(
            Sequence(Enumerable.Range(1, 29).Select(index => new TrainingScheduleSlotValues(Plan(index))).ToArray()),
            nameof(TrainingScheduleValues.Slots));
        AssertInvalid(Sequence([new(Push), new(null)]), nameof(TrainingScheduleValues.Slots));
        AssertInvalid(Sequence([new(Push), new(Push)]), nameof(TrainingScheduleValues.Slots));
        AssertInvalid(Sequence([new(Guid.Empty)]), nameof(TrainingScheduleValues.Slots));
        AssertInvalid(Sequence([new(Push)]) with { AnchorDate = Anchor }, nameof(TrainingScheduleValues.AnchorDate));
        AssertInvalid(Sequence([new(Push)]) with { Shifts = [new(Anchor, 1)] }, nameof(TrainingScheduleValues.Shifts));
        AssertInvalid(Sequence([new(Push)]) with { Exceptions = [new(Anchor, Push, null)] }, nameof(TrainingScheduleValues.Exceptions));
        AssertInvalid(Sequence([new(Push)]) with { NextPlanId = Pull, NextSetAtUtc = now }, nameof(TrainingScheduleValues.NextPlanId));
        AssertInvalid(Sequence([new(Push)]) with { NextPlanId = Push }, nameof(TrainingScheduleValues.NextPlanId));
        AssertInvalid(Sequence([new(Push)]) with { NextSetAtUtc = now }, nameof(TrainingScheduleValues.NextPlanId));
        AssertInvalid(Sequence([new(Push)]) with { WeeklyGoal = 0 }, nameof(TrainingScheduleValues.WeeklyGoal));
        AssertInvalid(Sequence([new(Push)]) with { WeeklyGoal = 8 }, nameof(TrainingScheduleValues.WeeklyGoal));
    }

    [TestMethod]
    public void OnlyASequenceHasANextPlanOrAWeeklyGoal()
    {
        DateTime now = new(2026, 10, 21, 8, 0, 0, DateTimeKind.Utc);
        AssertInvalid(Cycle([new(Push)]) with { NextPlanId = Push, NextSetAtUtc = now }, nameof(TrainingScheduleValues.NextPlanId));
        AssertInvalid(Cycle([new(Push)]) with { WeeklyGoal = 3 }, nameof(TrainingScheduleValues.WeeklyGoal));
        TrainingScheduleSlotValues[] week = [new(Push), new(null), new(null), new(null), new(null), new(null), new(null)];
        AssertInvalid(Weekly(week) with { NextSetAtUtc = now }, nameof(TrainingScheduleValues.NextPlanId));
        AssertInvalid(Weekly(week) with { WeeklyGoal = 3 }, nameof(TrainingScheduleValues.WeeklyGoal));
    }

    private static TrainingScheduleValues Cycle(
        TrainingScheduleSlotValues[] slots,
        TrainingScheduleShiftValues[]? shifts = null,
        TrainingScheduleExceptionValues[]? exceptions = null) =>
        new(Guid.NewGuid(), TrainingScheduleModes.Cycle, Anchor, Anchor, slots, shifts ?? [], exceptions ?? [], null, null, null);

    private static TrainingScheduleValues Weekly(TrainingScheduleSlotValues[] slots) =>
        new(Guid.NewGuid(), TrainingScheduleModes.Weekly, null, Anchor, slots, [], [], null, null, null);

    private static TrainingScheduleValues Sequence(TrainingScheduleSlotValues[] slots) =>
        new(Guid.NewGuid(), TrainingScheduleModes.Sequence, null, Anchor, slots, [], [], null, null, null);

    private static Guid Plan(int index) => Guid.Parse($"00000000-0000-0000-0000-{index:D12}");

    private static void AssertInvalid(TrainingScheduleValues schedule, string key)
    {
        TrainingScheduleValidationException exception = Assert.ThrowsExactly<TrainingScheduleValidationException>(
            () => TrainingScheduleValidation.Normalize(schedule));
        Assert.IsTrue(exception.Errors.ContainsKey(key), $"Expected error for {key}, got {string.Join(", ", exception.Errors.Keys)}.");
    }
}
