using System.Text.Json;
using Gainer.Core.Mutations;
using Gainer.Core.Profile;
using static Gainer.UnitTests.ContractFixture;

namespace Gainer.UnitTests;

[TestClass]
public sealed class UserProfileDomainTests
{
    private const string IdFixture = "user-profile-id.json";
    private static readonly DateTime UtcNow = new(2026, 11, 30, 9, 0, 0, DateTimeKind.Utc);
    private static readonly Guid ProfileId = Guid.NewGuid();
    private static readonly JsonSerializerOptions WebJson = new(JsonSerializerDefaults.Web);
    private static readonly string[] AllNames =
    [
        "birthDate", "heightCm", "sex", "maxHeartRateBpm", "restingHeartRateBpm", "weightUnit",
        "caffeineHalfLifeHours", "caffeineBedtime", "caffeineToleranceMilligrams",
    ];
    private static readonly string[] CalculatorNames = ["birthDate", "heightCm", "sex"];
    private static readonly string[] BirthDateAndSex = ["birthDate", "sex"];

    public static IEnumerable<object[]> IdCases => CaseNames(IdFixture);

    [TestMethod]
    public void BoundaryValuesAndEmptyFieldsAreAccepted()
    {
        var values = new UserProfileValues(
            UserProfileLimits.MinBirthDate, UserProfileLimits.MinHeightCm, ProfileSex.Male,
            UserProfileLimits.MaxMaxHeartRateBpm, UserProfileLimits.MinRestingHeartRateBpm, ProfileWeightUnit.Kg);
        Assert.AreEqual(values, Save(values).Change.Values);
        Assert.AreEqual(250m, Save(new UserProfileValues(HeightCm: 250m)).Change.Values.HeightCm);
        Assert.AreEqual(180.5m, Save(new UserProfileValues(HeightCm: 180.5m)).Change.Values.HeightCm);
        _ = Save(new UserProfileValues());
        // Today anywhere on earth (UTC+14) is not in the future.
        _ = Save(new UserProfileValues(BirthDate: new DateOnly(2026, 11, 30)));
    }

    [TestMethod]
    [DataRow("heightCm", 99)]
    [DataRow("heightCm", 251)]
    [DataRow("maxHeartRateBpm", 99)]
    [DataRow("maxHeartRateBpm", 251)]
    [DataRow("restingHeartRateBpm", 29)]
    [DataRow("restingHeartRateBpm", 121)]
    public void NumbersOutsideTheLimitsAreRejected(string field, int value)
    {
        UserProfileValues values = field switch
        {
            "heightCm" => new UserProfileValues(HeightCm: value),
            "maxHeartRateBpm" => new UserProfileValues(MaxHeartRateBpm: value),
            _ => new UserProfileValues(RestingHeartRateBpm: value),
        };
        UserProfileValidationException error = Assert.Throws<UserProfileValidationException>(() => Save(values));
        Assert.IsTrue(error.Errors.ContainsKey(field));
    }

    [TestMethod]
    public void BirthDatesInTheFutureOrBefore1900AndHeightsWithTwoDecimalsAreRejected()
    {
        Assert.IsTrue(Errors(new UserProfileValues(BirthDate: new DateOnly(2026, 12, 1))).ContainsKey("birthDate"));
        Assert.IsTrue(Errors(new UserProfileValues(BirthDate: new DateOnly(1899, 12, 31))).ContainsKey("birthDate"));
        Assert.IsTrue(Errors(new UserProfileValues(HeightCm: 180.25m)).ContainsKey("heightCm"));
        Assert.IsTrue(Errors(new UserProfileValues(Sex: (ProfileSex)3)).ContainsKey("sex"));
        Assert.IsTrue(Errors(new UserProfileValues(WeightUnit: (ProfileWeightUnit)0)).ContainsKey("weightUnit"));
    }

    [TestMethod]
    public void CaffeineSettingsAcceptTheirBoundsAndSteps()
    {
        var values = new UserProfileValues(Caffeine: new CaffeineSettingsValues(1.5m, new TimeOnly(0, 30), 0));
        Assert.AreEqual(values, Save(values).Change.Values);
        Assert.AreEqual(10m, Save(new UserProfileValues(Caffeine: new CaffeineSettingsValues(HalfLifeHours: 10m)))
            .Change.Values.Caffeine!.HalfLifeHours);
        Assert.AreEqual(6.5m, Save(new UserProfileValues(Caffeine: new CaffeineSettingsValues(HalfLifeHours: 6.5m)))
            .Change.Values.Caffeine!.HalfLifeHours);
        Assert.AreEqual(200, Save(new UserProfileValues(Caffeine: new CaffeineSettingsValues(ToleranceMilligrams: 200)))
            .Change.Values.Caffeine!.ToleranceMilligrams);
    }

    [TestMethod]
    [DataRow(1.0, null)]
    [DataRow(10.5, null)]
    [DataRow(5.2, null)]
    [DataRow(null, 205)]
    [DataRow(null, 12)]
    [DataRow(null, -5)]
    public void CaffeineSettingsOutsideTheirBoundsOrStepsAreRejected(double? halfLifeHours, int? toleranceMilligrams)
    {
        var values = new UserProfileValues(Caffeine: new CaffeineSettingsValues(
            halfLifeHours is { } hours ? (decimal)hours : null, ToleranceMilligrams: toleranceMilligrams));
        IReadOnlyDictionary<string, string> errors = Errors(values);
        Assert.HasCount(1, errors);
        Assert.IsTrue(errors.ContainsKey(halfLifeHours is null ? "caffeineToleranceMilligrams" : "caffeineHalfLifeHours"));
        Assert.IsTrue(Errors(new UserProfileValues(Caffeine: new CaffeineSettingsValues(Bedtime: new TimeOnly(23, 0, 30))))
            .ContainsKey("caffeineBedtime"));
    }

    [TestMethod]
    public void EmptyCaffeineSettingsTakeTheDefaults()
    {
        Assert.AreEqual(
            new EffectiveCaffeineSettings(5m, new TimeOnly(23, 0), 30), CaffeineSettings.Effective(null));
        Assert.AreEqual(
            new EffectiveCaffeineSettings(6.5m, new TimeOnly(22, 30), 30),
            CaffeineSettings.Effective(new CaffeineSettingsValues(6.5m, new TimeOnly(22, 30))));
        Assert.IsNull(CaffeineSettingsValues.From(null, null, null));
        Assert.AreEqual(new CaffeineSettingsValues(ToleranceMilligrams: 50), CaffeineSettingsValues.From(null, null, 50));
    }

    [TestMethod]
    public void CaffeineSettingsFollowTheFieldRulesAndReachTheSnapshot()
    {
        var profile = new UserProfile { CaffeineHalfLifeHours = 7m, CaffeineToleranceMilligrams = 50 };
        UserProfileFieldRules.ApplyExplicit(
            profile,
            new UserProfileValues(HeightCm: 180m, Caffeine: new CaffeineSettingsValues(Bedtime: new TimeOnly(22, 30))),
            UserProfileFields.HeightCm | UserProfileFields.CaffeineBedtime | UserProfileFields.CaffeineToleranceMilligrams);

        Assert.AreEqual(7m, profile.CaffeineHalfLifeHours, "A field the change does not name stays.");
        Assert.AreEqual(new TimeOnly(22, 30), profile.CaffeineBedtime);
        Assert.IsNull(profile.CaffeineToleranceMilligrams);
        UserProfileValues values = UserProfileSnapshot.From(profile).Values;
        Assert.AreEqual(new CaffeineSettingsValues(7m, new TimeOnly(22, 30)), values.Caffeine);
        Assert.AreEqual(
            UserProfileFields.HeightCm | UserProfileFields.CaffeineHalfLifeHours | UserProfileFields.CaffeineBedtime,
            UserProfileFieldRules.Present(values));
        Assert.AreEqual(new TimeOnly(22, 30), UserProfileFieldRules.Value(values, UserProfileFields.CaffeineBedtime));
    }

    [TestMethod]
    public void SnapshotJsonCarriesTheCaffeineSettingsFlat()
    {
        var values = new UserProfileValues(HeightCm: 180m, Caffeine: new CaffeineSettingsValues(6.5m, new TimeOnly(22, 30), 50));

        JsonElement json = JsonSerializer.SerializeToElement(values, WebJson);

        Assert.AreEqual(6.5m, json.GetProperty("caffeineHalfLifeHours").GetDecimal());
        Assert.AreEqual("22:30", json.GetProperty("caffeineBedtime").GetString());
        Assert.AreEqual(50, json.GetProperty("caffeineToleranceMilligrams").GetInt32());
        Assert.IsFalse(json.TryGetProperty("caffeine", out _));
        JsonElement empty = JsonSerializer.SerializeToElement(new UserProfileValues(), WebJson);
        Assert.AreEqual(JsonValueKind.Null, empty.GetProperty("caffeineBedtime").ValueKind);
    }

    [TestMethod]
    public void MutationDeclaresItsResourceAndRejectsAModeMixOrUnknownFlags()
    {
        SaveUserProfileMutation mutation = SaveUserProfileMutation.Create(
            Metadata(), new UserProfileChange(ProfileId, 4, new UserProfileValues(), UserProfileFields.HeightCm), UtcNow);
        ResourceVersionExpectation expected = mutation.Scope.Resources.Single();
        Assert.AreEqual(ResourceKind.UserProfile, expected.Resource.Kind);
        Assert.AreEqual(ProfileId, expected.Resource.ResourceId);
        Assert.AreEqual(4, expected.BaseVersion);

        _ = Assert.Throws<UserProfileValidationException>(() => SaveUserProfileMutation.Create(
            Metadata(), new UserProfileChange(ProfileId, 0, new UserProfileValues(), UserProfileFields.Sex, FillMissingOnly: true), UtcNow));
        _ = Assert.Throws<UserProfileValidationException>(() => SaveUserProfileMutation.Create(
            Metadata(), new UserProfileChange(ProfileId, 0, new UserProfileValues(), (UserProfileFields)512), UtcNow));
        _ = Assert.Throws<ArgumentException>(() => SaveUserProfileMutation.Create(
            Metadata(), new UserProfileChange(Guid.Empty, 0, new UserProfileValues(), UserProfileFields.None), UtcNow));
        _ = Assert.Throws<ArgumentOutOfRangeException>(() => SaveUserProfileMutation.Create(
            Metadata(), new UserProfileChange(ProfileId, -1, new UserProfileValues(), UserProfileFields.None), UtcNow));
        _ = Assert.Throws<ArgumentNullException>(() => SaveUserProfileMutation.Create(
            null!, new UserProfileChange(ProfileId, 0, new UserProfileValues(), UserProfileFields.None), UtcNow));
    }

    [TestMethod]
    public void ExplicitChangesSetOnlyTheNamedFieldsAlsoToNullAndMarkThem()
    {
        var profile = new UserProfile { HeightCm = 180m, MaxHeartRateBpm = 190 };
        UserProfileFieldRules.ApplyExplicit(
            profile,
            new UserProfileValues(HeightCm: 182m, Sex: ProfileSex.Female),
            UserProfileFields.HeightCm | UserProfileFields.MaxHeartRateBpm);

        Assert.AreEqual(182m, profile.HeightCm);
        Assert.IsNull(profile.MaxHeartRateBpm);
        Assert.IsNull(profile.Sex);
        Assert.AreEqual(UserProfileFields.HeightCm | UserProfileFields.MaxHeartRateBpm, profile.InitializedFields);
    }

    [TestMethod]
    public void FillingMissingValuesKeepsStoredAndClearedFields()
    {
        var profile = new UserProfile
        {
            HeightCm = 180m,
            InitializedFields = UserProfileFields.HeightCm | UserProfileFields.RestingHeartRateBpm,
        };
        UserProfileFieldRules.FillMissing(profile, new UserProfileValues(
            BirthDate: new DateOnly(1990, 1, 1), HeightCm: 170m, RestingHeartRateBpm: 55, WeightUnit: ProfileWeightUnit.Lb));

        Assert.AreEqual(180m, profile.HeightCm);
        Assert.IsNull(profile.RestingHeartRateBpm);
        Assert.AreEqual(new DateOnly(1990, 1, 1), profile.BirthDate);
        Assert.AreEqual(ProfileWeightUnit.Lb, profile.WeightUnit);
        // Empty input values do not mark anything.
        Assert.IsNull(profile.Sex);
        Assert.AreEqual(
            UserProfileFields.HeightCm | UserProfileFields.RestingHeartRateBpm | UserProfileFields.BirthDate |
            UserProfileFields.WeightUnit,
            profile.InitializedFields);
    }

    [TestMethod]
    public void FieldNamesParseExactlyAndListInFieldOrder()
    {
        Assert.AreSequenceEqual(AllNames, UserProfileFieldRules.Names(UserProfileLimits.AllFields).ToArray());
        Assert.IsTrue(UserProfileFieldRules.TryParse("maxHeartRateBpm", out UserProfileFields flag));
        Assert.AreEqual(UserProfileFields.MaxHeartRateBpm, flag);
        Assert.IsFalse(UserProfileFieldRules.TryParse("MaxHeartRateBpm", out _));
        Assert.IsFalse(UserProfileFieldRules.TryParse("8", out _));
        Assert.IsFalse(UserProfileFieldRules.TryParse(null, out _));
    }

    [TestMethod]
    public void MissingRequiredPresentAndDifferingFollowTheValues()
    {
        Assert.AreSequenceEqual(CalculatorNames, UserProfileFieldRules.MissingRequired(new UserProfileValues()).ToArray());
        var values = new UserProfileValues(new DateOnly(1990, 1, 1), 180m, ProfileSex.Male);
        Assert.IsEmpty(UserProfileFieldRules.MissingRequired(values));
        Assert.AreEqual(UserProfileFieldRules.RequiredForCalculator, UserProfileFieldRules.Present(values));
        Assert.AreEqual(
            UserProfileFields.HeightCm | UserProfileFields.WeightUnit,
            UserProfileFieldRules.Differing(values, values with { HeightCm = 180.5m, WeightUnit = ProfileWeightUnit.Kg }));
        Assert.AreEqual(UserProfileFields.None, UserProfileFieldRules.Differing(values, values with { HeightCm = 180.0m }));
        Assert.AreEqual(180m, UserProfileFieldRules.Value(values, UserProfileFields.HeightCm));
    }

    [TestMethod]
    public void AgeCountsCompletedYearsAndALeapDayBirthdayOnTheFirstOfMarch()
    {
        var birth = new DateOnly(1990, 5, 17);
        Assert.AreEqual(35, UserProfileAge.On(birth, new DateOnly(2026, 5, 16)));
        Assert.AreEqual(36, UserProfileAge.On(birth, new DateOnly(2026, 5, 17)));
        Assert.IsNull(UserProfileAge.On(birth, new DateOnly(1990, 5, 16)));
        var leap = new DateOnly(2000, 2, 29);
        Assert.AreEqual(26, UserProfileAge.On(leap, new DateOnly(2027, 2, 28)));
        Assert.AreEqual(27, UserProfileAge.On(leap, new DateOnly(2027, 3, 1)));
    }

    [TestMethod]
    public void SnapshotPointsToTheProfileAndNamesTheMarkers()
    {
        var profile = new UserProfile
        {
            Id = ProfileId,
            Sex = ProfileSex.Female,
            InitializedFields = UserProfileFields.Sex | UserProfileFields.BirthDate,
            Version = 3,
        };
        UserProfileSnapshot snapshot = UserProfileSnapshot.From(profile);

        Assert.AreEqual(ResourceKey.Create(ResourceKind.UserProfile, ProfileId), snapshot.Resource);
        Assert.AreEqual(ProfileSex.Female, snapshot.Values.Sex);
        Assert.AreSequenceEqual(BirthDateAndSex, snapshot.InitializedFields.ToArray());
        Assert.AreEqual(3, snapshot.Version);
    }

    [TestMethod]
    [DynamicData(nameof(IdCases))]
    public void ProfileIdMatchesTheSharedFixture(string caseName)
    {
        System.Text.Json.JsonElement item = Case(IdFixture, caseName);
        Guid userId = Guid.Parse(item.GetProperty("userId").GetString()!);

        Assert.AreEqual(item.GetProperty("expected").GetString(), UserProfileIdentity.For(userId).ToString());
    }

    [TestMethod]
    public void ProfileIdsDifferBetweenAccounts()
    {
        Assert.AreNotEqual(UserProfileIdentity.For(Guid.NewGuid()), UserProfileIdentity.For(Guid.NewGuid()));
    }

    private static SaveUserProfileMutation Save(UserProfileValues values) =>
        SaveUserProfileMutation.Create(
            Metadata(), new UserProfileChange(ProfileId, 0, values, UserProfileFieldRules.Present(values)), UtcNow);

    private static IReadOnlyDictionary<string, string> Errors(UserProfileValues values) =>
        Assert.Throws<UserProfileValidationException>(() => Save(values)).Errors;

    private static MutationMetadata Metadata() => MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1);
}
