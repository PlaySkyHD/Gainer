using Gainer.Core.Mutations;
using Gainer.Core.Training;
using static Gainer.UnitTests.ContractFixture;

namespace Gainer.UnitTests;

[TestClass]
public sealed class TrainingRestSettingsTests
{
    private const string IdFixture = "training-rest-settings-id.json";
    private static readonly Guid SettingsId = Guid.NewGuid();

    public static IEnumerable<object[]> IdCases => CaseNames(IdFixture);

    [TestMethod]
    [DataRow(5, 1800)]
    [DataRow(1800, 5)]
    public void BoundaryValuesAreAccepted(int warmup, int normal)
    {
        SaveTrainingRestSettingsMutation mutation = Save(warmup, normal);

        Assert.AreEqual(warmup, mutation.Change.WarmupRestSeconds);
        Assert.AreEqual(normal, mutation.Change.NormalRestSeconds);
        Assert.AreEqual(ResourceKind.TrainingRestSettings, mutation.Scope.Resources.Single().Resource.Kind);
    }

    [TestMethod]
    public void OneValueIsEnoughAndTheOtherStaysUnnamed()
    {
        Assert.IsNull(Save(90, null).Change.NormalRestSeconds);
        Assert.IsNull(Save(null, 240).Change.WarmupRestSeconds);
    }

    [TestMethod]
    [DataRow(4, null, "warmupRestSeconds")]
    [DataRow(1801, null, "warmupRestSeconds")]
    [DataRow(null, 4, "normalRestSeconds")]
    [DataRow(null, 1801, "normalRestSeconds")]
    public void ValuesOutsideTheLimitsAreRejected(int? warmup, int? normal, string field)
    {
        IReadOnlyDictionary<string, string> errors =
            Assert.Throws<TrainingRestSettingsValidationException>(() => Save(warmup, normal)).Errors;

        Assert.AreSequenceEqual(new[] { field }, errors.Keys.ToArray());
    }

    [TestMethod]
    public void AChangeMustNameAtLeastOneValue()
    {
        IReadOnlyDictionary<string, string> errors =
            Assert.Throws<TrainingRestSettingsValidationException>(() => Save(null, null)).Errors;

        Assert.IsTrue(errors.ContainsKey("values"));
    }

    [TestMethod]
    public void ASwitchAloneIsAChange()
    {
        var change = new TrainingRestSettingsChange(SettingsId, 0, null, null, SuggestionsAsPreviousValues: false);

        SaveTrainingRestSettingsMutation mutation = SaveTrainingRestSettingsMutation.Create(
            MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1), change);

        Assert.IsFalse(mutation.Change.SuggestionsAsPreviousValues);
        Assert.IsNull(mutation.Change.ShowSuggestionHint);
        Assert.IsNull(mutation.Change.WarmupRestSeconds);
    }

    [TestMethod]
    [DynamicData(nameof(IdCases))]
    public void IdMatchesTheSharedFixture(string caseName)
    {
        System.Text.Json.JsonElement item = Case(IdFixture, caseName);
        Guid userId = Guid.Parse(item.GetProperty("userId").GetString()!);

        Assert.AreEqual(item.GetProperty("expected").GetString(), TrainingRestSettingsIdentity.For(userId).ToString());
    }

    private static SaveTrainingRestSettingsMutation Save(int? warmup, int? normal) =>
        SaveTrainingRestSettingsMutation.Create(
            MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1),
            new TrainingRestSettingsChange(SettingsId, 0, warmup, normal));
}
