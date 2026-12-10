using Gainer.Core.Training;

namespace Gainer.UnitTests;

/// <summary>The Apple Health import rule the MCP tool <c>log_cardio_session</c> shares (#834).</summary>
[TestClass]
public sealed class CardioSessionOverlapTests
{
    private static readonly DateTime Start = new(2026, 12, 9, 17, 0, 0, DateTimeKind.Utc);
    private static readonly DateTime End = Start.AddMinutes(30);

    [TestMethod]
    [DataRow(15, 30, true, DisplayName = "Half of the shorter duration counts")]
    [DataRow(16, 30, false, DisplayName = "Just below half is another session")]
    [DataRow(18, 30, false, DisplayName = "40 percent is another session")]
    [DataRow(0, 30, true, DisplayName = "The same period")]
    [DataRow(30, 30, false, DisplayName = "Touching is no overlap")]
    [DataRow(45, 30, false, DisplayName = "No shared time")]
    [DataRow(-120, 300, true, DisplayName = "Fully inside a longer session")]
    public void SessionsShareAtLeastHalfOfTheShorterDuration(int offsetMinutes, int durationMinutes, bool expected)
    {
        DateTime otherStart = Start.AddMinutes(offsetMinutes);
        DateTime otherEnd = otherStart.AddMinutes(durationMinutes);

        Assert.AreEqual(expected, CardioSessionOverlap.IsSameActivity(Start, End, otherStart, otherEnd));
        Assert.AreEqual(expected, CardioSessionOverlap.IsSameActivity(otherStart, otherEnd, Start, End), "The rule is symmetric.");
    }

    [TestMethod]
    public void SharedTimeIsNeverNegative()
    {
        Assert.AreEqual(TimeSpan.FromMinutes(15), CardioSessionOverlap.Shared(Start, End, Start.AddMinutes(15), End.AddHours(1)));
        Assert.AreEqual(TimeSpan.Zero, CardioSessionOverlap.Shared(Start, End, End.AddMinutes(1), End.AddMinutes(2)));
    }
}
