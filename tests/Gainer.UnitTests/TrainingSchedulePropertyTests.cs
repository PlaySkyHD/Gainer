using CsCheck;
using Gainer.Core.Training;

namespace Gainer.UnitTests;

/// <summary>
/// Invariants of the cycle over random rhythms; the planned days of concrete rhythms are fixed by
/// contracts/fixtures/training-schedule.json (<see cref="TrainingScheduleFixtureTests"/>).
/// </summary>
[TestClass]
public sealed class TrainingSchedulePropertyTests
{
    private const long Iterations = 200;
    private static readonly DateOnly Anchor = new(2026, 10, 1);

    /// <summary>Cycle length, a day offset from the anchor, a shift start offset and its length in days.</summary>
    private static readonly Gen<(int Slots, int Day, int ShiftStart, int ShiftDays)> Rhythm = Gen.Select(
        Gen.Int[TrainingScheduleValidation.MinimumCycleSlots, TrainingScheduleValidation.MaximumCycleSlots],
        Gen.Int[0, 400],
        Gen.Int[0, 200],
        Gen.Int[TrainingScheduleValidation.MinimumShiftDays, TrainingScheduleValidation.MaximumShiftDays]);

    [TestMethod]
    public void EveryDayOfACycleWithoutShiftsPlansTheNextSlot() =>
        Rhythm.Sample(
            rhythm =>
            {
                TrainingScheduleProjection cycle = Cycle(rhythm.Slots, []);
                DateOnly day = Anchor.AddDays(rhythm.Day);

                Assert.AreEqual((cycle.CycleSlotIndexOn(day)!.Value + 1) % rhythm.Slots, cycle.CycleSlotIndexOn(day.AddDays(1)));
                Assert.AreEqual(cycle.CycleSlotIndexOn(day), cycle.EffectiveCycleIndex(day));
            },
            iter: Iterations);

    /// <summary>
    /// A shift pauses its days and moves everything after them by its length; days before it stay as they were.
    /// </summary>
    [TestMethod]
    public void AShiftPausesItsDaysAndMovesTheCycleBehindThem() =>
        Rhythm.Sample(
            rhythm =>
            {
                DateOnly from = Anchor.AddDays(rhythm.ShiftStart);
                TrainingScheduleProjection plain = Cycle(rhythm.Slots, []);
                TrainingScheduleProjection shifted = Cycle(rhythm.Slots, [new ScheduleShiftInput(from, rhythm.ShiftDays)]);
                DateOnly day = Anchor.AddDays(rhythm.Day);

                int? expected = day < from ? plain.CycleSlotIndexOn(day)
                    : day < from.AddDays(rhythm.ShiftDays) ? null
                    : plain.CycleSlotIndexOn(day.AddDays(-rhythm.ShiftDays));
                Assert.AreEqual(expected, shifted.CycleSlotIndexOn(day));
            },
            iter: Iterations);

    private static TrainingScheduleProjection Cycle(int slots, ScheduleShiftInput[] shifts)
    {
        Guid?[] planIds = [.. Enumerable.Range(0, slots).Select(_ => (Guid?)Guid.NewGuid())];
        return new TrainingScheduleProjection(
            new ScheduleProjectionInput(TrainingScheduleMode.Cycle, Anchor, Anchor, planIds, shifts, []),
            planIds.Select(planId => new SchedulePlanInput(planId!.Value, "Plan", IsArchived: false)),
            [],
            Anchor,
            TimeZoneInfo.Utc);
    }
}
