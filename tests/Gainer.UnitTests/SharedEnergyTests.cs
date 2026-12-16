using Gainer.Core.Sharing;
using Gainer.Core.Training;

namespace Gainer.UnitTests;

/// <summary>Without body weight a share page keeps only measured or entered energy (#930, #943).</summary>
[TestClass]
public sealed class SharedEnergyTests
{
    [TestMethod]
    public void KnownMethodsHideOnlyEstimatesWithoutBodyWeight()
    {
        foreach (string method in UnitEnergyMethods.Known)
        {
            bool estimate = UnitEnergyMethods.IsEstimate(method);
            Assert.AreEqual(estimate, SharedEnergy.IsHidden(300m, method, withBodyWeight: false), method);
            Assert.AreEqual(estimate, SharedEnergy.Visible(300m, method, withBodyWeight: false) is null, method);
            Assert.AreEqual(new SharedEnergy(300m, method), SharedEnergy.Visible(300m, method, withBodyWeight: true));
        }
    }

    [TestMethod]
    public void UnknownMethodCountsAsEstimate()
    {
        Assert.IsTrue(SharedEnergy.IsHidden(300m, "future", withBodyWeight: false));
        Assert.IsNull(SharedEnergy.Visible(300m, "future", withBodyWeight: false));
        Assert.AreEqual(new SharedEnergy(300m, "future"), SharedEnergy.Visible(300m, "future", withBodyWeight: true));
    }

    [TestMethod]
    public void NoEnergyIsNeitherHiddenNorShown()
    {
        Assert.IsFalse(SharedEnergy.IsHidden(null, null, withBodyWeight: false));
        Assert.IsNull(SharedEnergy.Visible(null, null, withBodyWeight: true));
    }
}
