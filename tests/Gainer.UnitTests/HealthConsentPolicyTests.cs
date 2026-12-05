using Gainer.Core.Access;

namespace Gainer.UnitTests;

[TestClass]
public sealed class HealthConsentPolicyTests
{
    private static readonly DateTime At = DateTime.SpecifyKind(new DateTime(2026, 12, 5), DateTimeKind.Utc);

    [TestMethod]
    public void OnlyConsentToTheCurrentNoticeWithoutRevocationCounts()
    {
        Assert.AreEqual(1, HealthConsentPolicy.CurrentVersion);
        Assert.IsTrue(HealthConsentPolicy.IsCurrent(HealthConsentPolicy.CurrentVersion, null));
        Assert.IsFalse(HealthConsentPolicy.IsCurrent(null, null), "No stored consent is no consent.");
        Assert.IsFalse(HealthConsentPolicy.IsCurrent(HealthConsentPolicy.CurrentVersion, At), "A revocation ends it.");
        Assert.IsFalse(HealthConsentPolicy.IsCurrent(HealthConsentPolicy.CurrentVersion + 1, null));
    }

    [TestMethod]
    public void RaisingTheCurrentVersionInvalidatesOlderConsent()
    {
        int raised = HealthConsentPolicy.CurrentVersion + 1;
        Assert.IsFalse(HealthConsentPolicy.IsCurrent(HealthConsentPolicy.CurrentVersion, null, raised));
        Assert.IsTrue(HealthConsentPolicy.IsCurrent(raised, null, raised));
    }

    [TestMethod]
    public void StatusIsGrantedOnlyForTheCurrentVersionWithoutRevocation()
    {
        Assert.IsFalse(HealthConsentStatus.None.IsGranted);
        Assert.IsTrue(new HealthConsentStatus(HealthConsentPolicy.CurrentVersion, At, null).IsGranted);
        Assert.IsFalse(new HealthConsentStatus(HealthConsentPolicy.CurrentVersion, At, At).IsGranted);
    }
}
