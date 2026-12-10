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
    [DataRow(120, 180)]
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
    [DataRow(0, null, "warmupRestSeconds")]
    [DataRow(null, -5, "normalRestSeconds")]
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
    public void TrainingPresetsDefaultToOn()
    {
        var settings = new TrainingRestSettings();
        TrainingRestSettingsSnapshot snapshot = TrainingRestSettingsSnapshot.From(settings);

        Assert.IsTrue(snapshot.SuggestionsAsPreviousValues);
        Assert.IsTrue(snapshot.ShowSuggestionHint);
    }

    [TestMethod]
    public void DefaultsAreTwoAndThreeMinutes()
    {
        Assert.AreEqual(120, TrainingRestSettingsLimits.DefaultWarmupRestSeconds);
        Assert.AreEqual(180, TrainingRestSettingsLimits.DefaultNormalRestSeconds);
        Assert.IsTrue(TrainingRestSettingsLimits.IsValid(TrainingRestSettingsLimits.DefaultWarmupRestSeconds));
        Assert.IsTrue(TrainingRestSettingsLimits.IsValid(TrainingRestSettingsLimits.DefaultNormalRestSeconds));
    }

    [TestMethod]
    public void SnapshotCarriesTheStoredValues()
    {
        DateTime now = new(2026, 12, 5, 9, 0, 0, DateTimeKind.Utc);
        var settings = new TrainingRestSettings
        {
            Id = SettingsId,
            WarmupRestSeconds = 90,
            NormalRestSeconds = 180,
            CreatedAtUtc = now,
            UpdatedAtUtc = now,
            Version = 3,
            ShowSuggestionHint = false,
        };

        TrainingRestSettingsSnapshot snapshot = TrainingRestSettingsSnapshot.From(settings);

        Assert.AreEqual(ResourceKey.Create(ResourceKind.TrainingRestSettings, SettingsId), snapshot.Resource);
        Assert.AreEqual(90, snapshot.WarmupRestSeconds);
        Assert.AreEqual(180, snapshot.NormalRestSeconds);
        Assert.AreEqual(3, snapshot.Version);
        Assert.IsTrue(snapshot.SuggestionsAsPreviousValues);
        Assert.IsFalse(snapshot.ShowSuggestionHint);
    }

    [TestMethod]
    [DynamicData(nameof(IdCases))]
    public void IdMatchesTheSharedFixture(string caseName)
    {
        System.Text.Json.JsonElement item = Case(IdFixture, caseName);
        Guid userId = Guid.Parse(item.GetProperty("userId").GetString()!);

        Assert.AreEqual(item.GetProperty("expected").GetString(), TrainingRestSettingsIdentity.For(userId).ToString());
    }

    [TestMethod]
    public void IdsDifferBetweenAccountsAndFromTheProfileId()
    {
        Guid user = Guid.NewGuid();
        Assert.AreNotEqual(TrainingRestSettingsIdentity.For(user), TrainingRestSettingsIdentity.For(Guid.NewGuid()));
        Assert.AreNotEqual(Gainer.Core.Profile.UserProfileIdentity.For(user), TrainingRestSettingsIdentity.For(user));
    }

    private static SaveTrainingRestSettingsMutation Save(int? warmup, int? normal) =>
        SaveTrainingRestSettingsMutation.Create(
            MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1),
            new TrainingRestSettingsChange(SettingsId, 0, warmup, normal));
}
