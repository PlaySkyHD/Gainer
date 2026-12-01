using Gainer.Core.BodyTracking;
using Gainer.Core.Mutations;

namespace Gainer.UnitTests;

[TestClass]
public sealed class DailyActivityDomainTests
{
    private static readonly DateOnly Day = new(2026, 11, 30);

    [TestMethod]
    [DataRow(0, 0)]
    [DataRow(8_432, 512)]
    [DataRow(200_000, 20_000)]
    public void TotalsWithinTheLimitsAreAccepted(int steps, int activeEnergyKcal)
    {
        SetDailyActivityMutation mutation = Set(steps, activeEnergyKcal);

        Assert.AreEqual(steps, mutation.Steps);
        Assert.AreEqual(activeEnergyKcal, mutation.ActiveEnergyKcal);
    }

    [TestMethod]
    public void MissingMetricsStayNull()
    {
        SetDailyActivityMutation empty = Set(null, null);
        SetDailyActivityMutation stepsOnly = Set(4_000, null);

        Assert.IsNull(empty.Steps);
        Assert.IsNull(empty.ActiveEnergyKcal);
        Assert.AreEqual(4_000, stepsOnly.Steps);
        Assert.IsNull(stepsOnly.ActiveEnergyKcal);
    }

    [TestMethod]
    [DataRow(-1)]
    [DataRow(200_001)]
    [DataRow(int.MaxValue)]
    public void StepsOutsideTheLimitsAreRejected(int steps)
    {
        DailyActivityValidationException error = Assert.Throws<DailyActivityValidationException>(() => Set(steps, 100));

        Assert.IsTrue(error.Errors.ContainsKey(nameof(SetDailyActivityMutation.Steps)));
        Assert.IsFalse(error.Errors.ContainsKey(nameof(SetDailyActivityMutation.ActiveEnergyKcal)));
    }

    [TestMethod]
    [DataRow(-1)]
    [DataRow(20_001)]
    [DataRow(int.MinValue)]
    public void ActiveEnergyOutsideTheLimitsIsRejected(int activeEnergyKcal)
    {
        DailyActivityValidationException error =
            Assert.Throws<DailyActivityValidationException>(() => Set(null, activeEnergyKcal));

        Assert.IsTrue(error.Errors.ContainsKey(nameof(SetDailyActivityMutation.ActiveEnergyKcal)));
        Assert.IsFalse(error.Errors.ContainsKey(nameof(SetDailyActivityMutation.Steps)));
    }

    [TestMethod]
    public void MutationDeclaresItsResourceAndRejectsInvalidArguments()
    {
        Guid id = Guid.NewGuid();
        SetDailyActivityMutation mutation = SetDailyActivityMutation.Create(Metadata(), id, Day, 3, 9_000, 400);

        ResourceVersionExpectation expected = mutation.Scope.Resources.Single();
        Assert.AreEqual(ResourceKind.DailyActivityDay, expected.Resource.Kind);
        Assert.AreEqual(id, expected.Resource.ResourceId);
        Assert.AreEqual(3, expected.BaseVersion);
        Assert.AreEqual(Day, mutation.LocalDate);
        Assert.AreEqual(id, mutation.DailyActivityDayId);
        Assert.AreEqual(3, mutation.BaseVersion);
        _ = Assert.Throws<ArgumentException>(() =>
            SetDailyActivityMutation.Create(Metadata(), Guid.Empty, Day, 0, 200, null));
        _ = Assert.Throws<ArgumentOutOfRangeException>(() =>
            SetDailyActivityMutation.Create(Metadata(), id, Day, -1, 200, null));
        _ = Assert.Throws<ArgumentNullException>(() =>
            SetDailyActivityMutation.Create(null!, id, Day, 0, 200, null));
    }

    [TestMethod]
    public void SnapshotPointsToTheDailyActivityResource()
    {
        Guid id = Guid.NewGuid();
        var snapshot = new DailyActivityDaySnapshot(id, Day, 500, null, DateTime.UnixEpoch, DateTime.UnixEpoch, 2);

        Assert.AreEqual(ResourceKey.Create(ResourceKind.DailyActivityDay, id), snapshot.Resource);
    }

    private static SetDailyActivityMutation Set(int? steps, int? activeEnergyKcal) =>
        SetDailyActivityMutation.Create(Metadata(), Guid.NewGuid(), Day, 0, steps, activeEnergyKcal);

    private static MutationMetadata Metadata() => MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1);
}
