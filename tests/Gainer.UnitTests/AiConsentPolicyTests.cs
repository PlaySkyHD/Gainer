using Gainer.Core.Ai;

namespace Gainer.UnitTests;

[TestClass]
public sealed class AiConsentPolicyTests
{
    [TestMethod]
    public void OnlyConsentToTheCurrentNoticeCounts()
    {
        Assert.AreEqual(1, AiConsentPolicy.CurrentVersion);
        Assert.IsTrue(AiConsentPolicy.IsCurrent(AiConsentPolicy.CurrentVersion));
        Assert.IsFalse(AiConsentPolicy.IsCurrent(null), "No stored consent is no consent.");
        Assert.IsFalse(AiConsentPolicy.IsCurrent(0), "An older notice no longer counts.");
        Assert.IsFalse(AiConsentPolicy.IsCurrent(AiConsentPolicy.CurrentVersion + 1));
    }

    [TestMethod]
    public void StatusIsGrantedOnlyForTheCurrentVersion()
    {
        DateTime grantedAt = DateTime.SpecifyKind(new DateTime(2026, 12, 4), DateTimeKind.Utc);
        Assert.IsFalse(AiConsentStatus.None.IsGranted);
        Assert.IsFalse(new AiConsentStatus(0, grantedAt).IsGranted);
        Assert.IsTrue(new AiConsentStatus(AiConsentPolicy.CurrentVersion, grantedAt).IsGranted);
    }
}
