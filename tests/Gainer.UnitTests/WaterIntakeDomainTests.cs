using Gainer.Core.Mutations;
using Gainer.Core.Nutrition;

namespace Gainer.UnitTests;

[TestClass]
public sealed class WaterIntakeDomainTests
{
    private static readonly DateOnly Day = new(2026, 10, 25);

    [TestMethod]
    [DataRow(0)]
    [DataRow(10_000)]
    public void TotalsWithinTheDailyLimitsAreAccepted(int amountMl)
    {
        Assert.AreEqual(amountMl, Set(amountMl).AmountMl);
    }

    [TestMethod]
    [DataRow(-1)]
    [DataRow(10_001)]
    public void TotalsOutsideTheLimitsAreRejected(int amountMl)
    {
        NutritionValidationException error = Assert.Throws<NutritionValidationException>(() => Set(amountMl));

        Assert.IsTrue(error.Errors.ContainsKey(nameof(SetWaterIntakeMutation.AmountMl)));
    }

    private static SetWaterIntakeMutation Set(int amountMl) =>
        SetWaterIntakeMutation.Create(Metadata(), Guid.NewGuid(), Day, 0, amountMl);

    private static MutationMetadata Metadata() => MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1);
}
