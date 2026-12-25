using CsCheck;
using Gainer.Core.Training;

namespace Gainer.UnitTests;

/// <summary>Invariants of joined breaks; concrete cases are fixed by contracts/fixtures/week-streak.json.</summary>
[TestClass]
public sealed class TrainingBreaksPropertyTests
{
    private static readonly DateOnly First = new(2026, 1, 1);

    [TestMethod]
    public void JoiningKeepsTheDaysAndLeavesAFreeDayBetweenBreaks() =>
        Gen.Select(Gen.Int[0, 80], Gen.Int[0, 12]).Array[0, 8].Sample(
            entered =>
            {
                TrainingScheduleBreakValues[] breaks =
                [
                    .. entered.Select(item => new TrainingScheduleBreakValues(First.AddDays(item.Item1), First.AddDays(item.Item1 + item.Item2))),
                ];

                IReadOnlyList<TrainingScheduleBreakValues> joined = TrainingBreaks.Join(breaks);

                foreach (DateOnly day in Enumerable.Range(0, 100).Select(First.AddDays))
                {
                    Assert.AreEqual(TrainingBreaks.On(breaks, day) is not null, TrainingBreaks.On(joined, day) is not null);
                }

                foreach ((TrainingScheduleBreakValues earlier, TrainingScheduleBreakValues later) in joined.Zip(joined.Skip(1)))
                {
                    Assert.IsGreaterThan(earlier.Through.AddDays(1), later.From);
                }
            },
            iter: 200);
}
