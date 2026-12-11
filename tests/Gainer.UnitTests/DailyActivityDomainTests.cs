using Gainer.Core.BodyTracking;
using Gainer.Core.Mutations;

namespace Gainer.UnitTests;

[TestClass]
public sealed class DailyActivityDomainTests
{
    private static readonly DateOnly Day = new(2026, 11, 30);

    [TestMethod]
    [DataRow(0, 0)]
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
    public void StepsOutsideTheLimitsAreRejected(int steps)
    {
        DailyActivityValidationException error = Assert.Throws<DailyActivityValidationException>(() => Set(steps, 100));

        Assert.IsTrue(error.Errors.ContainsKey(nameof(SetDailyActivityMutation.Steps)));
        Assert.IsFalse(error.Errors.ContainsKey(nameof(SetDailyActivityMutation.ActiveEnergyKcal)));
    }

    [TestMethod]
    [DataRow(-1)]
    [DataRow(20_001)]
    public void ActiveEnergyOutsideTheLimitsIsRejected(int activeEnergyKcal)
    {
        DailyActivityValidationException error =
            Assert.Throws<DailyActivityValidationException>(() => Set(null, activeEnergyKcal));

        Assert.IsTrue(error.Errors.ContainsKey(nameof(SetDailyActivityMutation.ActiveEnergyKcal)));
        Assert.IsFalse(error.Errors.ContainsKey(nameof(SetDailyActivityMutation.Steps)));
    }

    private static SetDailyActivityMutation Set(int? steps, int? activeEnergyKcal) =>
        SetDailyActivityMutation.Create(Metadata(), Guid.NewGuid(), Day, 0, steps, activeEnergyKcal);

    private static MutationMetadata Metadata() => MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1);
}
