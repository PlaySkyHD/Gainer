using CsCheck;
using Gainer.Core.Training;

namespace Gainer.UnitTests;

/// <summary>The Apple Health import rule the MCP tool <c>log_cardio_session</c> shares (#834).</summary>
[TestClass]
public sealed class CardioSessionOverlapTests
{
    private const long Iterations = 500;
    private static readonly DateTime Start = new(2026, 12, 9, 17, 0, 0, DateTimeKind.Utc);
    private static readonly DateTime End = Start.AddMinutes(30);

    /// <summary>A session with a positive duration within a few hours, to the second.</summary>
    private static readonly Gen<(DateTime Start, DateTime End)> Session = Gen.Select(
        Gen.Int[-6 * 3600, 6 * 3600],
        Gen.Int[1, 4 * 3600],
        (startSeconds, durationSeconds) => (Start.AddSeconds(startSeconds), Start.AddSeconds(startSeconds + durationSeconds)));

    [TestMethod]
    [DataRow(15, 30, true, DisplayName = "Half of the shorter duration counts")]
    [DataRow(16, 30, false, DisplayName = "Just below half is another session")]
    [DataRow(30, 30, false, DisplayName = "Touching is no overlap")]
    public void SessionsShareAtLeastHalfOfTheShorterDuration(int offsetMinutes, int durationMinutes, bool expected)
    {
        DateTime otherStart = Start.AddMinutes(offsetMinutes);

        Assert.AreEqual(expected, CardioSessionOverlap.IsSameActivity(Start, End, otherStart, otherStart.AddMinutes(durationMinutes)));
    }

    [TestMethod]
    public void TheRuleIsSymmetricAndTheSharedTimeLiesWithinTheShorterSession() =>
        Gen.Select(Session, Session).Sample(
            (a, b) =>
            {
                TimeSpan shared = CardioSessionOverlap.Shared(a.Start, a.End, b.Start, b.End);
                TimeSpan shorter = TimeSpan.FromTicks(Math.Min((a.End - a.Start).Ticks, (b.End - b.Start).Ticks));

                Assert.AreEqual(shared, CardioSessionOverlap.Shared(b.Start, b.End, a.Start, a.End));
                Assert.AreEqual(
                    CardioSessionOverlap.IsSameActivity(a.Start, a.End, b.Start, b.End),
                    CardioSessionOverlap.IsSameActivity(b.Start, b.End, a.Start, a.End));
                Assert.IsInRange(TimeSpan.Zero, shorter, shared);
            },
            iter: Iterations);

    [TestMethod]
    public void ASessionInsideAnotherIsTheSameActivityAndSeparateSessionsAreNot() =>
        Gen.Select(Session, Gen.Int[0, 3600], Gen.Int[0, 3600]).Sample(
            (inner, before, after) =>
            {
                DateTime outerStart = inner.Start.AddSeconds(-before);
                DateTime outerEnd = inner.End.AddSeconds(after);

                Assert.IsTrue(CardioSessionOverlap.IsSameActivity(inner.Start, inner.End, outerStart, outerEnd));
                Assert.IsFalse(CardioSessionOverlap.IsSameActivity(
                    inner.Start, inner.End, inner.End.AddSeconds(before), inner.End.AddSeconds(before + after + 1)));
            },
            iter: Iterations);

    [TestMethod]
    public void MovingBothSessionsByTheSameTimeKeepsTheDecision() =>
        Gen.Select(Session, Session, Gen.Int[-100_000, 100_000]).Sample(
            (a, b, shiftMinutes) =>
            {
                TimeSpan shift = TimeSpan.FromMinutes(shiftMinutes);

                Assert.AreEqual(
                    CardioSessionOverlap.IsSameActivity(a.Start, a.End, b.Start, b.End),
                    CardioSessionOverlap.IsSameActivity(a.Start + shift, a.End + shift, b.Start + shift, b.End + shift));
            },
            iter: Iterations);
}
