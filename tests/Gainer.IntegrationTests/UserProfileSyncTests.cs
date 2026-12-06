using System.Text.Json;
using Gainer.Contracts.Sync;
using Gainer.Core.Profile;
using Gainer.Core.Security;
using Gainer.Core.Sync;
using Gainer.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace Gainer.IntegrationTests;

[TestClass]
public sealed class UserProfileSyncTests
{
    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);
    private static readonly DateTimeOffset ServerNow = new(2026, 11, 30, 9, 0, 0, TimeSpan.Zero);
    private static readonly string[] AllFields =
        ["birthDate", "heightCm", "sex", "maxHeartRateBpm", "restingHeartRateBpm", "weightUnit"];
    private static readonly string[] HeightOnly = ["heightCm"];
    private static readonly string[] HeightSexMaxHeartRate = ["heightCm", "sex", "maxHeartRateBpm"];

    public TestContext TestContext { get; set; } = null!;

    [TestMethod]
    public async Task ProfileIsCreatedChangedAndPartlyClearedWithSnapshotsInTheFeed()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid phone = Guid.NewGuid();
        await RegisterAsync(connectionString, user, phone);
        Guid id = UserProfileIdentity.For(user);

        UserProfileSnapshot created = await Apply(connectionString, user, phone, 1, Save(id, 0, Full(), AllFields));
        Assert.AreEqual(1, created.Version);
        Assert.AreEqual(new DateOnly(1990, 5, 17), created.Values.BirthDate);
        Assert.AreEqual(180.5m, created.Values.HeightCm);
        Assert.AreEqual(ProfileSex.Female, created.Values.Sex);
        Assert.AreEqual(ProfileWeightUnit.Lb, created.Values.WeightUnit);
        Assert.AreSequenceEqual(AllFields, created.InitializedFields.ToArray());

        UserProfileSnapshot changed = await Apply(connectionString, user, phone, 2,
            Save(id, 1, new { heightCm = 181.0m, maxHeartRateBpm = 200, restingHeartRateBpm = (int?)null }, ["heightCm", "restingHeartRateBpm"]));
        Assert.AreEqual(2, changed.Version);
        Assert.AreEqual(181m, changed.Values.HeightCm);
        Assert.IsNull(changed.Values.RestingHeartRateBpm);
        // Not named: stays although the payload carries another value.
        Assert.AreEqual(190, changed.Values.MaxHeartRateBpm);
        Assert.AreEqual(ProfileSex.Female, changed.Values.Sex);

        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        SyncChangeFeedPage feed = await new SyncChangeFeed(context).GetAsync(0, 50, SyncProtocol.CurrentVersion, TestContext.CancellationToken);
        SyncFeedChange[] changes = feed.Batches.SelectMany(batch => batch.Changes).ToArray();
        Assert.HasCount(2, changes);
        Assert.IsTrue(changes.All(change => change.ResourceType == "UserProfile" && change.ResourceId == id));
        JsonElement last = changes[^1].Snapshot ?? throw new AssertFailedException("Snapshot missing.");
        Assert.AreEqual(id, last.GetProperty("userProfileId").GetGuid());
        Assert.AreEqual("Female", last.GetProperty("values").GetProperty("sex").GetString());
        Assert.AreEqual("Lb", last.GetProperty("values").GetProperty("weightUnit").GetString());
        Assert.AreEqual(JsonValueKind.Null, last.GetProperty("values").GetProperty("restingHeartRateBpm").ValueKind);
        Assert.AreEqual(6, last.GetProperty("initializedFields").GetArrayLength());
        Assert.AreEqual(2, last.GetProperty("version").GetInt64());

        // An old app (protocol 7) does not get the profile and must update.
        SyncChangeFeedPage old = await new SyncChangeFeed(context).GetAsync(0, 50, SyncProtocol.TrainingMergeVersion, TestContext.CancellationToken);
        Assert.IsTrue(old.UpgradeRequired);
        Assert.IsEmpty(old.Batches);
    }

    [TestMethod]
    public async Task SecondDeviceContinuesFromThePulledVersionAndAStaleSaveIsAConflict()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid phone = Guid.NewGuid();
        Guid tablet = Guid.NewGuid();
        await RegisterAsync(connectionString, user, phone);
        await RegisterAsync(connectionString, user, tablet, activate: false);
        Guid id = UserProfileIdentity.For(user);
        _ = await Apply(connectionString, user, phone, 1, Save(id, 0, new { heightCm = 170m }, HeightOnly));

        await ActivateAsync(connectionString, user, tablet);
        UserProfileSnapshot fromTablet = await Apply(connectionString, user, tablet, 1,
            Save(id, 1, new { sex = "Male" }, ["sex"]));
        Assert.AreEqual(170m, fromTablet.Values.HeightCm);
        Assert.AreEqual(ProfileSex.Male, fromTablet.Values.Sex);

        await ActivateAsync(connectionString, user, phone);
        await ExpectConflict(connectionString, user, phone, 2, Save(id, 1, new { heightCm = 171m }, HeightOnly), "stale_base_version");
        await ExpectConflict(connectionString, user, phone, 2, Save(id, 5, new { heightCm = 171m }, HeightOnly), "stale_base_version");
    }

    [TestMethod]
    [DataRow("heightCm", 99)]
    [DataRow("heightCm", 251)]
    [DataRow("heightCm", 180.25)]
    [DataRow("maxHeartRateBpm", 99)]
    [DataRow("maxHeartRateBpm", 251)]
    [DataRow("restingHeartRateBpm", 29)]
    [DataRow("restingHeartRateBpm", 121)]
    [DataRow("birthDate", "2026-12-02")]
    [DataRow("birthDate", "1899-12-31")]
    [DataRow("sex", "Other")]
    [DataRow("weightUnit", "Stone")]
    [DataRow("caffeineHalfLifeHours", 1.0)]
    [DataRow("caffeineHalfLifeHours", 10.5)]
    [DataRow("caffeineHalfLifeHours", 5.2)]
    [DataRow("caffeineToleranceMilligrams", 205)]
    [DataRow("caffeineToleranceMilligrams", 12)]
    [DataRow("caffeineBedtime", "25:00")]
    [DataRow("caffeineBedtime", "23:00:30")]
    public async Task ValuesOutsideTheLimitsAreRejected(string field, object value)
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid phone = Guid.NewGuid();
        await RegisterAsync(connectionString, user, phone);
        var values = new Dictionary<string, object?> { [field] = value is double number ? (decimal)number : value };

        await ExpectInvalid(connectionString, user, phone, 1, Save(UserProfileIdentity.For(user), 0, values, [field]));
        await ExpectInvalid(connectionString, user, phone, 1, Fill(UserProfileIdentity.For(user), 0, values));
        await AssertNoProfileAsync(connectionString, user);
    }

    [TestMethod]
    public async Task CaffeineSettingsSyncFlatAndAnOlderAppKeepsThem()
    {
        (string connectionString, Guid user, Guid other) = await CreateDatabaseAsync();
        Guid phone = Guid.NewGuid();
        await RegisterAsync(connectionString, user, phone);
        Guid id = UserProfileIdentity.For(user);

        UserProfileSnapshot saved = await Apply(connectionString, user, phone, 1, Save(id, 0,
            new { heightCm = 180m, caffeineHalfLifeHours = 7m, caffeineBedtime = "22:30" },
            ["heightCm", "caffeineHalfLifeHours", "caffeineBedtime"]));
        Assert.AreEqual(new CaffeineSettingsValues(7m, new TimeOnly(22, 30)), saved.Values.Caffeine);
        Assert.AreEqual(30, CaffeineSettings.Effective(saved.Values.Caffeine).ToleranceMilligrams);

        // An app without caffeine settings neither sends nor names them: the height changes, the settings stay.
        UserProfileSnapshot older = await Apply(connectionString, user, phone, 2,
            Save(id, 1, new { heightCm = 181m }, HeightOnly));
        Assert.AreEqual(181m, older.Values.HeightCm);
        Assert.AreEqual(new CaffeineSettingsValues(7m, new TimeOnly(22, 30)), older.Values.Caffeine);

        UserProfileSnapshot cleared = await Apply(connectionString, user, phone, 3,
            Save(id, 2, new { caffeineToleranceMilligrams = 50 }, ["caffeineBedtime", "caffeineToleranceMilligrams"]));
        Assert.AreEqual(new CaffeineSettingsValues(7m, null, 50), cleared.Values.Caffeine);

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            SyncChangeFeedPage feed = await new SyncChangeFeed(context).GetAsync(0, 50, SyncProtocol.CurrentVersion, TestContext.CancellationToken);
            JsonElement values = (feed.Batches.SelectMany(batch => batch.Changes).ToArray()[1].Snapshot
                ?? throw new AssertFailedException("Snapshot missing.")).GetProperty("values");
            Assert.AreEqual(7m, values.GetProperty("caffeineHalfLifeHours").GetDecimal());
            Assert.AreEqual("22:30", values.GetProperty("caffeineBedtime").GetString());
            Assert.AreEqual(JsonValueKind.Null, values.GetProperty("caffeineToleranceMilligrams").ValueKind);
            Assert.IsFalse(values.TryGetProperty("caffeine", out _));
            UserProfile stored = await context.UserProfiles.SingleAsync(TestContext.CancellationToken);
            Assert.AreEqual(7m, stored.CaffeineHalfLifeHours);
            Assert.IsTrue(stored.InitializedFields.HasFlag(UserProfileFields.CaffeineToleranceMilligrams));
        }
        await using (AppDbContext foreign = PostgreSqlTestFixture.CreateContext(connectionString, other))
        {
            Assert.IsNull(await new UserProfileQueries(foreign).GetAsync(TestContext.CancellationToken));
        }
    }

    [TestMethod]
    public async Task BoundaryValuesAndTodayAsBirthDateAreAccepted()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid phone = Guid.NewGuid();
        await RegisterAsync(connectionString, user, phone);
        UserProfileSnapshot saved = await Apply(connectionString, user, phone, 1, Save(UserProfileIdentity.For(user), 0,
            new { birthDate = "2026-11-30", heightCm = 250m, maxHeartRateBpm = 100, restingHeartRateBpm = 120 },
            ["birthDate", "heightCm", "maxHeartRateBpm", "restingHeartRateBpm"]));
        Assert.AreEqual(250m, saved.Values.HeightCm);
        Assert.AreEqual(new DateOnly(2026, 11, 30), saved.Values.BirthDate);
    }

    [TestMethod]
    public async Task PayloadsWithoutTheirModeOrWithAForeignIdAreRejected()
    {
        (string connectionString, Guid user, Guid other) = await CreateDatabaseAsync();
        Guid phone = Guid.NewGuid();
        await RegisterAsync(connectionString, user, phone);
        Guid id = UserProfileIdentity.For(user);

        // A normal change must name its fields; a missing list never means "all fields".
        await ExpectInvalid(connectionString, user, phone, 1, Command(id, 0, new { userProfileId = id, baseVersion = 0, values = new { heightCm = 180m } }));
        await ExpectInvalid(connectionString, user, phone, 1, Save(id, 0, new { heightCm = 180m }, ["height"]));
        await ExpectInvalid(connectionString, user, phone, 1, Save(id, 0, new { heightCm = 180m }, ["HeightCm"]));
        await ExpectInvalid(connectionString, user, phone, 1, Command(id, 0, new
        {
            userProfileId = id,
            baseVersion = 0,
            values = new { heightCm = 180m },
            explicitFields = HeightOnly,
            fillMissingOnly = true,
        }));
        await ExpectInvalid(connectionString, user, phone, 1, Command(id, 0, new { userProfileId = id, baseVersion = 0, explicitFields = HeightOnly }));
        // Another account's profile id or a random id cannot be created.
        await ExpectInvalid(connectionString, user, phone, 1, Save(UserProfileIdentity.For(other), 0, new { heightCm = 180m }, HeightOnly));
        await ExpectInvalid(connectionString, user, phone, 1, Save(Guid.NewGuid(), 0, new { heightCm = 180m }, HeightOnly));
        await AssertNoProfileAsync(connectionString, user);

        // Markers in the payload are ignored: only the server sets them.
        UserProfileSnapshot saved = await Apply(connectionString, user, phone, 1, Command(id, 0, new
        {
            userProfileId = id,
            baseVersion = 0,
            values = new { heightCm = 180m },
            explicitFields = HeightOnly,
            initializedFields = AllFields,
        }));
        Assert.AreSequenceEqual(HeightOnly, saved.InitializedFields.ToArray());
        // A missing profile with a base version is gone, not created.
        Guid otherPhone = Guid.NewGuid();
        await RegisterAsync(connectionString, other, otherPhone);
        await ExpectConflict(connectionString, other, otherPhone, 1,
            Save(UserProfileIdentity.For(other), 3, new { heightCm = 180m }, HeightOnly), "resource_not_found");
    }

    [TestMethod]
    public async Task EmptyProfileMarksNothingAndAChangeMarksOnlyItsFields()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid phone = Guid.NewGuid();
        await RegisterAsync(connectionString, user, phone);
        Guid id = UserProfileIdentity.For(user);

        UserProfileSnapshot empty = await Apply(connectionString, user, phone, 1, Save(id, 0, new { }, []));
        Assert.IsEmpty(empty.InitializedFields);
        UserProfileSnapshot height = await Apply(connectionString, user, phone, 2, Save(id, 1, new { heightCm = 175m }, HeightOnly));
        Assert.AreSequenceEqual(HeightOnly, height.InitializedFields.ToArray());

        // The untouched empty fields are still open for the migration.
        UserProfileSnapshot filled = await Apply(connectionString, user, phone, 3,
            Fill(id, 2, new { heightCm = 190m, sex = "Male", maxHeartRateBpm = 185 }));
        Assert.AreEqual(175m, filled.Values.HeightCm);
        Assert.AreEqual(ProfileSex.Male, filled.Values.Sex);
        Assert.AreEqual(185, filled.Values.MaxHeartRateBpm);
        Assert.AreSequenceEqual(HeightSexMaxHeartRate, filled.InitializedFields.ToArray());
    }

    [TestMethod]
    public async Task MigrationsOfTwoDevicesKeepTheStoredValuesAndFillOnlyEmptyFields()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid phone = Guid.NewGuid();
        Guid tablet = Guid.NewGuid();
        await RegisterAsync(connectionString, user, phone);
        await RegisterAsync(connectionString, user, tablet, activate: false);
        Guid id = UserProfileIdentity.For(user);

        // Both devices believe no profile exists (base 0); the first one creates it.
        UserProfileSnapshot first = await Apply(connectionString, user, phone, 1,
            Fill(id, 0, new { maxHeartRateBpm = 190, weightUnit = "Kg" }));
        Assert.AreEqual(1, first.Version);
        await ActivateAsync(connectionString, user, tablet);
        UserProfileSnapshot second = await Apply(connectionString, user, tablet, 1,
            Fill(id, 0, new { maxHeartRateBpm = 180, restingHeartRateBpm = 55, weightUnit = "Lb" }));
        Assert.AreEqual(190, second.Values.MaxHeartRateBpm);
        Assert.AreEqual(55, second.Values.RestingHeartRateBpm);
        Assert.AreEqual(ProfileWeightUnit.Kg, second.Values.WeightUnit);

        // Running the migration again changes no value.
        UserProfileSnapshot again = await Apply(connectionString, user, tablet, 2,
            Fill(id, 0, new { maxHeartRateBpm = 170, restingHeartRateBpm = 60, weightUnit = "Lb" }));
        Assert.AreEqual(second.Values, again.Values);
        Assert.AreSequenceEqual(second.InitializedFields.ToArray(), again.InitializedFields.ToArray());
    }

    [TestMethod]
    public async Task MigrationAfterAnEditKeepsTheEditAndNeverRefillsAClearedField()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid phone = Guid.NewGuid();
        await RegisterAsync(connectionString, user, phone);
        Guid id = UserProfileIdentity.For(user);
        _ = await Apply(connectionString, user, phone, 1,
            Save(id, 0, new { heightCm = 181m, restingHeartRateBpm = 58 }, ["heightCm", "restingHeartRateBpm"]));
        UserProfileSnapshot cleared = await Apply(connectionString, user, phone, 2,
            Save(id, 1, new { restingHeartRateBpm = (int?)null }, ["restingHeartRateBpm"]));
        Assert.IsNull(cleared.Values.RestingHeartRateBpm);

        // A device that was offline migrates with its old values and base 0.
        UserProfileSnapshot migrated = await Apply(connectionString, user, phone, 3,
            Fill(id, 0, new { heightCm = 175m, restingHeartRateBpm = 62, maxHeartRateBpm = 188 }));
        Assert.AreEqual(181m, migrated.Values.HeightCm);
        Assert.IsNull(migrated.Values.RestingHeartRateBpm);
        Assert.AreEqual(188, migrated.Values.MaxHeartRateBpm);
        // Created (1), cleared (2), migrated on a stale base without a conflict (3).
        Assert.AreEqual(3, migrated.Version);
    }

    [TestMethod]
    public async Task ReplayedMigrationGetsItsReceiptWithoutApplyingAgain()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid phone = Guid.NewGuid();
        await RegisterAsync(connectionString, user, phone);
        ProcessSyncMutationCommand fill = For(Fill(UserProfileIdentity.For(user), 0, new { heightCm = 177m }), phone, 1);

        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        ProcessedSyncMutationResult first = await Processor(context, user).ProcessAsync(fill, TestContext.CancellationToken);
        ProcessedSyncMutationResult replayed = await Processor(context, user).ProcessAsync(fill, TestContext.CancellationToken);

        Assert.IsFalse(first.Replayed);
        Assert.IsTrue(replayed.Replayed);
        UserProfile stored = await context.UserProfiles.SingleAsync(TestContext.CancellationToken);
        Assert.AreEqual(177m, stored.HeightCm);
        Assert.AreEqual(1, stored.Version);
    }

    [TestMethod]
    public async Task UsersSeeOnlyTheirOwnProfileAndAccountExportAndDeletionIncludeIt()
    {
        (string connectionString, Guid user, Guid other) = await CreateDatabaseAsync();
        Guid phone = Guid.NewGuid();
        Guid otherPhone = Guid.NewGuid();
        await RegisterAsync(connectionString, user, phone);
        await RegisterAsync(connectionString, other, otherPhone);
        Guid id = UserProfileIdentity.For(user);
        _ = await Apply(connectionString, user, phone, 1, Save(id, 0, new { heightCm = 168m }, HeightOnly));
        _ = await Apply(connectionString, other, otherPhone, 1,
            Save(UserProfileIdentity.For(other), 0, new { heightCm = 192m }, HeightOnly));

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            UserProfileSnapshot? own = await new UserProfileQueries(context).GetAsync(TestContext.CancellationToken);
            Assert.AreEqual(168m, own!.Values.HeightCm);
            AccountDataExport export = await new AccountDataExportQuery(context).ExportAsync(TestContext.CancellationToken);
            AccountExportResource profile = export.Resources.Single(item => item.ResourceType == "UserProfile");
            Assert.AreEqual(id, profile.ResourceId);
            Assert.AreEqual(168m, profile.Snapshot.GetProperty("values").GetProperty("heightCm").GetDecimal());
        }

        // The other account cannot change this profile, not even with its id.
        await ExpectConflict(connectionString, other, otherPhone, 2, Save(id, 1, new { heightCm = 150m }, HeightOnly), "resource_not_found");

        await using (AppDbContext admin = PostgreSqlTestFixture.CreateContext(connectionString))
        {
            admin.Users.Remove(await admin.Users.SingleAsync(item => item.Id == user, TestContext.CancellationToken));
            await admin.SaveChangesAsync(TestContext.CancellationToken);
            Assert.AreEqual(0, await admin.UserProfiles.IgnoreQueryFilters().CountAsync(item => item.UserId == user, TestContext.CancellationToken));
            UserProfile remaining = await admin.UserProfiles.IgnoreQueryFilters().SingleAsync(TestContext.CancellationToken);
            Assert.AreEqual(other, remaining.UserId);
            Assert.AreEqual(192m, remaining.HeightCm);
        }
    }

    [TestMethod]
    public async Task HandlerRequiresAnAuthenticatedUser()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        var handler = new UserProfileMutationHandler(context, new AnonymousContext(), new FixedTimeProvider(ServerNow));
        SaveUserProfileMutation mutation = SaveUserProfileMutation.Create(
            Gainer.Core.Mutations.MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1),
            new UserProfileChange(UserProfileIdentity.For(user), 0, new UserProfileValues(HeightCm: 180m), UserProfileFields.HeightCm),
            ServerNow.UtcDateTime);
        _ = await Assert.ThrowsAsync<UnauthorizedAccessException>(() => handler.SaveAsync(mutation, TestContext.CancellationToken));
    }

    private static object Full() => new
    {
        birthDate = "1990-05-17",
        heightCm = 180.5m,
        sex = "Female",
        maxHeartRateBpm = 190,
        restingHeartRateBpm = 52,
        weightUnit = "Lb",
    };

    private static ProcessSyncMutationCommand Save(Guid id, long baseVersion, object values, string[] explicitFields) =>
        Command(id, baseVersion, new { userProfileId = id, baseVersion, values, explicitFields, fillMissingOnly = false });

    private static ProcessSyncMutationCommand Fill(Guid id, long baseVersion, object values) =>
        Command(id, baseVersion, new { userProfileId = id, baseVersion, values, fillMissingOnly = true });

    private static ProcessSyncMutationCommand Command(Guid id, long baseVersion, object payload) => new(
        Guid.NewGuid(),
        new CanonicalMutationContent(
            SyncProtocol.CurrentVersion,
            Guid.Empty,
            0,
            "saveUserProfile",
            [new CanonicalResourceVersion("UserProfile", id, baseVersion)],
            null,
            JsonSerializer.SerializeToElement(payload, JsonOptions)));

    private static ProcessSyncMutationCommand For(ProcessSyncMutationCommand command, Guid client, long sequence) =>
        command with { Content = command.Content with { ClientId = client, ClientSequence = sequence } };

    private static async Task<UserProfileSnapshot> Apply(
        string connectionString, Guid user, Guid client, long sequence, ProcessSyncMutationCommand command)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        ProcessedSyncMutationResult result = await Processor(context, user).ProcessAsync(For(command, client, sequence));
        ExecutedSyncChange change = result.Changes.Single();
        Assert.IsFalse(change.IsTombstone);
        return (UserProfileSnapshot)(change.Snapshot ?? throw new AssertFailedException("Snapshot missing."));
    }

    private static async Task ExpectConflict(
        string connectionString, Guid user, Guid client, long sequence, ProcessSyncMutationCommand command, string code)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        SyncMutationConflictException conflict = await Assert.ThrowsAsync<SyncMutationConflictException>(() =>
            Processor(context, user).ProcessAsync(For(command, client, sequence)));
        Assert.AreEqual(code, conflict.Code);
    }

    private static async Task ExpectInvalid(
        string connectionString, Guid user, Guid client, long sequence, ProcessSyncMutationCommand command)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        SyncMutationValidationException invalid = await Assert.ThrowsAsync<SyncMutationValidationException>(() =>
            Processor(context, user).ProcessAsync(For(command, client, sequence)));
        Assert.AreEqual("invalid_payload", invalid.Code);
    }

    private async Task AssertNoProfileAsync(string connectionString, Guid user)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        Assert.AreEqual(0, await context.UserProfiles.CountAsync(TestContext.CancellationToken));
        Assert.AreEqual(0, await context.ChangeBatches.CountAsync(TestContext.CancellationToken));
    }

    private static SyncMutationProcessor Processor(AppDbContext context, Guid userId)
    {
        var user = new UserContext(userId);
        var time = new FixedTimeProvider(ServerNow);
        return new SyncMutationProcessor(context, user, new SyncMutationExecutor(context, user, time), time);
    }

    private static async Task RegisterAsync(string connectionString, Guid userId, Guid clientId, bool activate = true)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        context.SyncClients.Add(new SyncClient
        {
            Id = clientId,
            DisplayName = "Profile test",
            ProtocolVersion = SyncProtocol.CurrentVersion,
            RegisteredAtUtc = DateTime.UtcNow,
            LastSeenAtUtc = DateTime.UtcNow,
        });
        if (activate)
        {
            context.UserSyncStates.Add(new UserSyncState
            {
                CurrentRevision = 0,
                ActiveClientId = clientId,
                UpdatedAtUtc = DateTime.UtcNow,
                Version = 1,
            });
        }
        await context.SaveChangesAsync();
    }

    /// <summary>Hands the writing role to another registered device of the same account.</summary>
    private static async Task ActivateAsync(string connectionString, Guid userId, Guid clientId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        UserSyncState state = await context.UserSyncStates.SingleAsync();
        state.ActiveClientId = clientId;
        await context.SaveChangesAsync();
    }

    private static async Task<(string ConnectionString, Guid FirstUser, Guid SecondUser)> CreateDatabaseAsync()
    {
        string connectionString = await PostgreSqlTestFixture.CreateMigratedDatabaseAsync();
        Guid first = Guid.NewGuid();
        Guid second = Guid.NewGuid();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString);
        context.Users.AddRange(User(first), User(second));
        await context.SaveChangesAsync();
        return (connectionString, first, second);
    }

    private static AppUser User(Guid id) => new()
    {
        Id = id,
        UserName = $"{id:N}@example.test",
        NormalizedUserName = $"{id:N}@EXAMPLE.TEST",
        Email = $"{id:N}@example.test",
        NormalizedEmail = $"{id:N}@EXAMPLE.TEST",
        IsActive = true,
        SecurityStamp = Guid.NewGuid().ToString("N"),
        ConcurrencyStamp = Guid.NewGuid().ToString("N"),
    };

    private sealed record UserContext(Guid Value) : IUserContext
    {
        Guid? IUserContext.UserId => Value;
    }

    private sealed class AnonymousContext : IUserContext
    {
        public Guid? UserId => null;
    }

    private sealed class FixedTimeProvider(DateTimeOffset utcNow) : TimeProvider
    {
        public override DateTimeOffset GetUtcNow() => utcNow;
    }
}
