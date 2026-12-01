using System.Globalization;
using Gainer.Core.Nutrition;

namespace Gainer.UnitTests;

/// <summary>Where a new target version may go, with a fixed clock around the UTC and local midnights.</summary>
[TestClass]
public sealed class NutritionTargetPlacementTests
{
    [TestMethod]
    // Midday: the local day is the UTC day; a version dated tomorrow has begun for the server.
    [DataRow("2026-12-01T12:00:00Z", "2026-12-01", "2026-12-02", true)]
    [DataRow("2026-12-01T12:00:00Z", "2026-12-01", "2026-12-03", false)]
    // 00:30 in Berlin on 2 December, still 1 December in UTC: tomorrow in Berlin can still be removed.
    [DataRow("2026-12-01T23:30:00Z", "2026-12-02", "2026-12-03", false)]
    // The version of the local day itself is replaced under its ID, never removed.
    [DataRow("2026-12-01T23:30:00Z", "2026-12-02", "2026-12-02", false)]
    public void ALaterBegunVersionBlocksTheNewOne(string utcNow, string from, string planned, bool blocked)
    {
        DateTime now = DateTimeOffset.Parse(utcNow, CultureInfo.InvariantCulture).UtcDateTime;

        DateOnly? blocking = NutritionTargetPlacement.BlockingStart([Version(Day(planned))], Day(from), now);

        Assert.AreEqual(blocked ? Day(planned) : null, blocking);
    }

    [TestMethod]
    public void TheVersionOfTheSameDayKeepsItsIdAndTheRunningOneEndsTheDayBefore()
    {
        NutritionTargetVersionDraft ended = Version(new DateOnly(2026, 10, 1)) with
        {
            EffectiveUntil = new DateOnly(2026, 10, 31),
        };
        NutritionTargetVersionDraft running = Version(new DateOnly(2026, 11, 1));
        NutritionTargetVersionDraft planned = Version(new DateOnly(2026, 12, 20));
        NutritionTargetVersionDraft added = Version(new DateOnly(2026, 12, 1));

        IReadOnlyList<NutritionTargetVersionDraft> placed =
            NutritionTargetPlacement.Place([ended, running, planned], added);

        Assert.HasCount(3, placed);
        Assert.AreEqual(ended, placed[0]);
        Assert.AreEqual(new DateOnly(2026, 11, 30), placed[1].EffectiveUntil);
        Assert.AreEqual(added.TargetVersionId, placed[2].TargetVersionId);

        NutritionTargetVersionDraft again = Version(new DateOnly(2026, 12, 1));
        Assert.AreEqual(added.TargetVersionId, NutritionTargetPlacement.Place(placed, again)[^1].TargetVersionId);
    }

    private static DateOnly Day(string day) => DateOnly.ParseExact(day, "yyyy-MM-dd", CultureInfo.InvariantCulture);

    private static NutritionTargetVersionDraft Version(DateOnly from) =>
        NutritionTargetVersionDraft.Create(Guid.NewGuid(), from, new NutritionMacroTargets(2400m, 160m, 260m, 80m));
}
