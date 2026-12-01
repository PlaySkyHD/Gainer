using System.Text.Json;
using Gainer.Contracts.Sync;
using Gainer.Core.BodyTracking;
using Gainer.Core.Mutations;
using Gainer.Core.Security;
using Gainer.Core.Sync;
using Gainer.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace Gainer.IntegrationTests;

[TestClass]
public sealed class BodyTrackingPersistenceTests
{
    private static readonly string[] ExpectedInvalidGoalFields = ["Kind", "StartWeightKg", "TargetWeightKg", "TargetDate"];

    [TestMethod]
    public async Task PartialUniqueIndexAllowsOnlyOneActiveGoalPerUser()
    {
        (string connectionString, Guid firstUser, Guid secondUser) = await CreateDatabaseAsync();
        await using (AppDbContext first = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            AddOwned(first, Goal(Guid.NewGuid(), startDate: new DateOnly(2026, 8, 1)), firstUser);
            await first.SaveChangesAsync(TestContext.CancellationToken);
        }
        await using (AppDbContext second = PostgreSqlTestFixture.CreateContext(connectionString, secondUser))
        {
            AddOwned(second, Goal(Guid.NewGuid(), startDate: new DateOnly(2026, 8, 1)), secondUser);
            await second.SaveChangesAsync(TestContext.CancellationToken);
        }
        await using (AppDbContext duplicate = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            AddOwned(duplicate, Goal(Guid.NewGuid(), startDate: new DateOnly(2026, 8, 2)), firstUser);
            await Assert.ThrowsAsync<DbUpdateException>(() => duplicate.SaveChangesAsync(TestContext.CancellationToken));
        }
        await using (AppDbContext history = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            BodyGoal active = await history.BodyGoals.SingleAsync(TestContext.CancellationToken);
            active.EndedAtUtc = new DateTime(2026, 8, 18, 12, 0, 0, DateTimeKind.Utc);
            await history.SaveChangesAsync(TestContext.CancellationToken);
            AddOwned(history, Goal(Guid.NewGuid(), startDate: new DateOnly(2026, 8, 19)), firstUser);
            await history.SaveChangesAsync(TestContext.CancellationToken);
            Assert.AreEqual(2, await history.BodyGoals.CountAsync(TestContext.CancellationToken));
            Assert.AreEqual(1, await history.BodyGoals.CountAsync(goal => goal.EndedAtUtc == null, TestContext.CancellationToken));
        }
    }

    [TestMethod]
    public async Task CheckInDateIsUniqueWithinAUserButIndependentAcrossUsers()
    {
        (string connectionString, Guid firstUser, Guid secondUser) = await CreateDatabaseAsync();
        DateOnly date = new(2026, 8, 18);
        await using (AppDbContext first = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            AddOwned(first, CheckIn(Guid.NewGuid(), date), firstUser);
            await first.SaveChangesAsync(TestContext.CancellationToken);
        }
        await using (AppDbContext second = PostgreSqlTestFixture.CreateContext(connectionString, secondUser))
        {
            AddOwned(second, CheckIn(Guid.NewGuid(), date), secondUser);
            await second.SaveChangesAsync(TestContext.CancellationToken);
        }
        await using (AppDbContext duplicate = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            AddOwned(duplicate, CheckIn(Guid.NewGuid(), date), firstUser);
            await Assert.ThrowsAsync<DbUpdateException>(() => duplicate.SaveChangesAsync(TestContext.CancellationToken));
        }
        await using (AppDbContext firstRead = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        await using (AppDbContext secondRead = PostgreSqlTestFixture.CreateContext(connectionString, secondUser))
        {
            Assert.AreEqual(1, await firstRead.DailyCheckIns.CountAsync(TestContext.CancellationToken));
            Assert.AreEqual(1, await secondRead.DailyCheckIns.CountAsync(TestContext.CancellationToken));
        }
    }

    [TestMethod]
    public async Task DatabaseChecksRejectInvalidCanonicalValuesAndGoalDates()
    {
        (string connectionString, Guid firstUser, _) = await CreateDatabaseAsync();
        await using (AppDbContext invalidGoal = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            AddOwned(invalidGoal, Goal(
                Guid.NewGuid(),
                startDate: new DateOnly(2026, 8, 18),
                targetDate: new DateOnly(2026, 8, 17)), firstUser);
            await Assert.ThrowsAsync<DbUpdateException>(() => invalidGoal.SaveChangesAsync(TestContext.CancellationToken));
        }
        await using (AppDbContext invalidCheckIn = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            DailyCheckIn checkIn = CheckIn(
                Guid.NewGuid(),
                new DateOnly(2026, 8, 18),
                weightKg: -1,
                sleepMinutes: 1_441);
            AddOwned(invalidCheckIn, checkIn, firstUser);
            await Assert.ThrowsAsync<DbUpdateException>(() => invalidCheckIn.SaveChangesAsync(TestContext.CancellationToken));
        }
    }

    [TestMethod]
    public async Task ActivatingAReplacementPreservesTheOriginalGoalHistory()
    {
        (string connectionString, Guid firstUser, _) = await CreateDatabaseAsync();
        var time = new FixedTimeProvider(new DateTimeOffset(2026, 8, 18, 12, 0, 0, TimeSpan.Zero));
        Guid firstGoalId = Guid.NewGuid();
        await using (AppDbContext firstContext = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            var handler = new BodyGoalMutationHandler(firstContext, new TestUserContext(firstUser), time);
            await handler.ActivateAsync(Mutation(firstGoalId, BodyGoalKind.Bulk, 80, 85), TestContext.CancellationToken);
        }

        time.UtcNow = new DateTimeOffset(2026, 9, 1, 12, 0, 0, TimeSpan.Zero);
        Guid replacementId = Guid.NewGuid();
        await using (AppDbContext replacementContext = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            var handler = new BodyGoalMutationHandler(replacementContext, new TestUserContext(firstUser), time);
            BodyGoalSnapshot replacement = await handler.ActivateAsync(Mutation(
                replacementId,
                BodyGoalKind.Maintain,
                84,
                84,
                new ActiveBodyGoalExpectation(firstGoalId, 1)), TestContext.CancellationToken);
            Assert.AreEqual(1, replacement.Version);
        }

        await using AppDbContext read = PostgreSqlTestFixture.CreateContext(connectionString, firstUser);
        BodyGoal original = await read.BodyGoals.SingleAsync(goal => goal.Id == firstGoalId, TestContext.CancellationToken);
        BodyGoal active = await read.BodyGoals.SingleAsync(goal => goal.Id == replacementId, TestContext.CancellationToken);
        Assert.AreEqual(80, original.StartWeightKg);
        Assert.AreEqual(85, original.TargetWeightKg);
        Assert.AreEqual(2, original.Version);
        Assert.IsNotNull(original.EndedAtUtc);
        Assert.IsNull(active.EndedAtUtc);
    }

    [TestMethod]
    public async Task InvalidGoalIsRejectedBeforeAnyPersistenceChange()
    {
        (string connectionString, Guid firstUser, _) = await CreateDatabaseAsync();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, firstUser);
        var handler = new BodyGoalMutationHandler(
            context,
            new TestUserContext(firstUser),
            new FixedTimeProvider(DateTimeOffset.UtcNow));
        ActivateBodyGoalMutation invalid = ActivateBodyGoalMutation.Create(
            Metadata(),
            Guid.NewGuid(),
            new BodyGoalPlan(
                (BodyGoalKind)999,
                StartWeightKg: 0,
                TargetWeightKg: -1,
                StartDate: new DateOnly(2026, 8, 18),
                TargetDate: new DateOnly(2026, 8, 17)));

        BodyGoalValidationException exception = await Assert.ThrowsAsync<BodyGoalValidationException>(
            () => handler.ActivateAsync(invalid, TestContext.CancellationToken));
        Assert.AreSequenceEqual(
            ExpectedInvalidGoalFields, exception.Errors.Keys.ToArray(), SequenceOrder.InAnyOrder);
        Assert.AreEqual(0, await context.BodyGoals.CountAsync(TestContext.CancellationToken));
    }

    [TestMethod]
    public async Task ConcurrentInitialActivationAllowsExactlyOneWinnerWithoutCrossUserBlocking()
    {
        (string connectionString, Guid firstUser, Guid secondUser) = await CreateDatabaseAsync();
        var time = new FixedTimeProvider(new DateTimeOffset(2026, 8, 18, 12, 0, 0, TimeSpan.Zero));
        async Task<bool> TryActivateAsync(Guid userId, Guid goalId)
        {
            await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
            var handler = new BodyGoalMutationHandler(context, new TestUserContext(userId), time);
            try
            {
                await handler.ActivateAsync(Mutation(goalId, BodyGoalKind.Cut, 85, 80), TestContext.CancellationToken);
                return true;
            }
            catch (BodyGoalConflictException)
            {
                return false;
            }
        }

        bool[] firstUserResults = await Task.WhenAll(
            TryActivateAsync(firstUser, Guid.NewGuid()),
            TryActivateAsync(firstUser, Guid.NewGuid()));
        Assert.ContainsSingle(result => result, firstUserResults);
        Assert.IsTrue(await TryActivateAsync(secondUser, Guid.NewGuid()));

        await using AppDbContext firstRead = PostgreSqlTestFixture.CreateContext(connectionString, firstUser);
        await using AppDbContext secondRead = PostgreSqlTestFixture.CreateContext(connectionString, secondUser);
        Assert.AreEqual(1, await firstRead.BodyGoals.CountAsync(goal => goal.EndedAtUtc == null, TestContext.CancellationToken));
        Assert.AreEqual(1, await secondRead.BodyGoals.CountAsync(goal => goal.EndedAtUtc == null, TestContext.CancellationToken));
    }

    [TestMethod]
    public async Task CheckInStoresRestingValuesAndValidatesTheirRanges()
    {
        (string connectionString, Guid firstUser, _) = await CreateDatabaseAsync();
        var time = new FixedTimeProvider(new DateTimeOffset(2026, 8, 18, 8, 0, 0, TimeSpan.Zero));
        Guid checkInId = Guid.NewGuid();
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            var handler = new DailyCheckInMutationHandler(context, new TestUserContext(firstUser), time);
            DailyCheckInSnapshot created = await handler.CreateAsync(CreateCheckInMutation(
                checkInId, new DailyCheckInValues(82.5m, RestingHeartRateBpm: 25, RestingHrvMs: 300)), TestContext.CancellationToken);
            Assert.AreEqual(25, created.Values.RestingHeartRateBpm);
            Assert.AreEqual(300, created.Values.RestingHrvMs);
        }
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            DailyCheckIn stored = await context.DailyCheckIns.AsNoTracking().SingleAsync(TestContext.CancellationToken);
            Assert.AreEqual(25, stored.RestingHeartRateBpm);
            Assert.AreEqual(300, stored.RestingHrvMs);
        }
        foreach ((int? hr, int? hrv) in new (int?, int?)[] { (24, null), (151, null), (null, 0), (null, 301) })
        {
            await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, firstUser);
            var handler = new DailyCheckInMutationHandler(context, new TestUserContext(firstUser), time);
            DailyCheckInValidationException exception = await Assert.ThrowsAsync<DailyCheckInValidationException>(
                () => handler.CorrectAsync(CorrectCheckInMutation(
                    checkInId, 1, new DailyCheckInValues(82.5m, RestingHeartRateBpm: hr, RestingHrvMs: hrv)), TestContext.CancellationToken));
            Assert.HasCount(1, exception.Errors);
        }
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            var handler = new DailyCheckInMutationHandler(context, new TestUserContext(firstUser), time);
            DailyCheckInSnapshot cleared = await handler.CorrectAsync(CorrectCheckInMutation(
                checkInId, 1, new DailyCheckInValues(82.5m)), TestContext.CancellationToken);
            Assert.IsNull(cleared.Values.RestingHeartRateBpm);
        }
    }

    [TestMethod]
    public async Task CheckInStoresBodyCompositionAndValidatesItsRanges()
    {
        (string connectionString, Guid firstUser, Guid secondUser) = await CreateDatabaseAsync();
        var time = new FixedTimeProvider(new DateTimeOffset(2026, 8, 18, 8, 0, 0, TimeSpan.Zero));
        Guid checkInId = Guid.NewGuid();
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            var handler = new DailyCheckInMutationHandler(context, new TestUserContext(firstUser), time);
            DailyCheckInSnapshot created = await handler.CreateAsync(CreateCheckInMutation(
                checkInId, new DailyCheckInValues(82.5m, BodyFatPercent: 75m, LeanBodyMassKg: 1_000m)), TestContext.CancellationToken);
            Assert.AreEqual(75m, created.Values.BodyFatPercent);
            Assert.AreEqual(1_000m, created.Values.LeanBodyMassKg);
            DailyCheckInSnapshot corrected = await handler.CorrectAsync(CorrectCheckInMutation(
                checkInId, 1, new DailyCheckInValues(82.5m, BodyFatPercent: 23.45m, LeanBodyMassKg: 63.21m)), TestContext.CancellationToken);
            Assert.AreEqual(23.45m, corrected.Values.BodyFatPercent);
            Assert.AreEqual(63.21m, corrected.Values.LeanBodyMassKg);
        }
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            // Stored with two decimals exactly as sent, so a pulled value compares equal to the app's value.
            DailyCheckIn stored = await context.DailyCheckIns.AsNoTracking().SingleAsync(TestContext.CancellationToken);
            Assert.AreEqual(23.45m, stored.BodyFatPercent);
            Assert.AreEqual(63.21m, stored.LeanBodyMassKg);
        }
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, secondUser))
        {
            Assert.AreEqual(0, await context.DailyCheckIns.CountAsync(TestContext.CancellationToken));
        }
        foreach ((decimal? bodyFat, decimal? lean) in new (decimal?, decimal?)[] { (0m, null), (-1m, null), (75.01m, null), (null, 0m), (null, 1_000.01m) })
        {
            await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, firstUser);
            var handler = new DailyCheckInMutationHandler(context, new TestUserContext(firstUser), time);
            DailyCheckInValidationException exception = await Assert.ThrowsAsync<DailyCheckInValidationException>(
                () => handler.CorrectAsync(CorrectCheckInMutation(
                    checkInId, 2, new DailyCheckInValues(82.5m, BodyFatPercent: bodyFat, LeanBodyMassKg: lean)), TestContext.CancellationToken));
            Assert.HasCount(1, exception.Errors);
            Assert.IsTrue(exception.Errors.ContainsKey(bodyFat is null ? "LeanBodyMassKg" : "BodyFatPercent"));
        }
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            // An app version without these fields omits them; the stored scale values stay.
            var handler = new DailyCheckInMutationHandler(context, new TestUserContext(firstUser), time);
            DailyCheckInSnapshot kept = await handler.CorrectAsync(CorrectCheckInMutation(
                checkInId, 2, new DailyCheckInValues(81.9m)), TestContext.CancellationToken);
            Assert.AreEqual(81.9m, kept.Values.WeightKg);
            Assert.AreEqual(23.45m, kept.Values.BodyFatPercent);
            Assert.AreEqual(63.21m, kept.Values.LeanBodyMassKg);
        }
        await using (AppDbContext invalid = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            DailyCheckIn checkIn = CheckIn(Guid.NewGuid(), new DateOnly(2026, 8, 19));
            checkIn.BodyFatPercent = 80m;
            AddOwned(invalid, checkIn, firstUser);
            await Assert.ThrowsAsync<DbUpdateException>(() => invalid.SaveChangesAsync(TestContext.CancellationToken));
        }
        await using (AppDbContext invalid = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            DailyCheckIn checkIn = CheckIn(Guid.NewGuid(), new DateOnly(2026, 8, 19));
            checkIn.LeanBodyMassKg = 0m;
            AddOwned(invalid, checkIn, firstUser);
            await Assert.ThrowsAsync<DbUpdateException>(() => invalid.SaveChangesAsync(TestContext.CancellationToken));
        }
    }

    [TestMethod]
    public async Task SyncedBodyCompositionReachesThePulledSnapshotUnderItsJsonNames()
    {
        (string connectionString, Guid firstUser, Guid secondUser) = await CreateDatabaseAsync();
        Guid client = Guid.NewGuid();
        await RegisterSyncClientAsync(connectionString, firstUser, client);
        Guid checkInId = Guid.NewGuid();

        // The payloads as the app sends them: optional values only when present.
        await ProcessSyncAsync(connectionString, firstUser, client, 1, "createDailyCheckIn", checkInId, 0, $$$"""
            {"checkInId":"{{{checkInId}}}","localDate":"2026-08-18","values":{"weightKg":82.5,"bodyFatPercent":23.4,"leanBodyMassKg":63.2}}
            """);
        await ProcessSyncAsync(connectionString, firstUser, client, 2, "correctDailyCheckIn", checkInId, 1, $$$"""
            {"checkInId":"{{{checkInId}}}","baseVersion":1,"values":{"weightKg":82.4,"bodyFatPercent":23.15}}
            """);

        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, firstUser);
        SyncChangeFeedPage feed = await new SyncChangeFeed(context).GetAsync(0, 50, SyncProtocol.CurrentVersion, TestContext.CancellationToken);
        JsonElement[] snapshots = feed.Batches.SelectMany(batch => batch.Changes)
            .Select(change => change.Snapshot ?? throw new AssertFailedException("Snapshot missing."))
            .ToArray();
        Assert.HasCount(2, snapshots);
        JsonElement created = snapshots[0].GetProperty("values");
        Assert.AreEqual(23.4m, created.GetProperty("bodyFatPercent").GetDecimal());
        Assert.AreEqual(63.2m, created.GetProperty("leanBodyMassKg").GetDecimal());
        JsonElement corrected = snapshots[1].GetProperty("values");
        Assert.AreEqual(23.15m, corrected.GetProperty("bodyFatPercent").GetDecimal());
        // Omitted in the correction: the stored scale value stays and is pulled again.
        Assert.AreEqual(63.2m, corrected.GetProperty("leanBodyMassKg").GetDecimal());

        await using AppDbContext other = PostgreSqlTestFixture.CreateContext(connectionString, secondUser);
        SyncChangeFeedPage otherFeed = await new SyncChangeFeed(other).GetAsync(0, 50, SyncProtocol.CurrentVersion, TestContext.CancellationToken);
        Assert.IsEmpty(otherFeed.Batches);
    }

    [TestMethod]
    public async Task CheckInCreationAndCorrectionAreValidatedAndAtomic()
    {
        (string connectionString, Guid firstUser, _) = await CreateDatabaseAsync();
        var time = new FixedTimeProvider(new DateTimeOffset(2026, 8, 18, 8, 0, 0, TimeSpan.Zero));
        Guid checkInId = Guid.NewGuid();
        await using (AppDbContext createContext = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            var handler = new DailyCheckInMutationHandler(createContext, new TestUserContext(firstUser), time);
            DailyCheckInSnapshot created = await handler.CreateAsync(CreateCheckInMutation(
                checkInId,
                new DailyCheckInValues(82.5m, 2_500, 180, 300, 70, 8_000, 480)), TestContext.CancellationToken);
            Assert.AreEqual(1, created.Version);
            Assert.AreEqual(created.CreatedAtUtc, created.UpdatedAtUtc);
        }

        await using (AppDbContext invalidContext = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            var handler = new DailyCheckInMutationHandler(invalidContext, new TestUserContext(firstUser), time);
            var invalid = new DailyCheckInValues(0, -1, -1, -1, -1, -1, 1_441);
            DailyCheckInValidationException exception = await Assert.ThrowsAsync<DailyCheckInValidationException>(
                () => handler.CorrectAsync(CorrectCheckInMutation(checkInId, 1, invalid), TestContext.CancellationToken));
            Assert.HasCount(7, exception.Errors);
        }

        time.UtcNow = new DateTimeOffset(2026, 8, 18, 9, 0, 0, TimeSpan.Zero);
        await using (AppDbContext correctionContext = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            var handler = new DailyCheckInMutationHandler(correctionContext, new TestUserContext(firstUser), time);
            DailyCheckInSnapshot corrected = await handler.CorrectAsync(CorrectCheckInMutation(
                checkInId,
                1,
                new DailyCheckInValues(82.2m, null, 185, null, 65, 9_000, 510)), TestContext.CancellationToken);
            Assert.AreEqual(2, corrected.Version);
            Assert.AreEqual(new DateTime(2026, 8, 18, 8, 0, 0, DateTimeKind.Utc), corrected.CreatedAtUtc);
            Assert.AreEqual(new DateTime(2026, 8, 18, 9, 0, 0, DateTimeKind.Utc), corrected.UpdatedAtUtc);
            Assert.AreEqual(82.2m, corrected.Values.WeightKg);
            Assert.IsNull(corrected.Values.CaloriesKcal);
        }
    }

    [TestMethod]
    public async Task DuplicateIdsAndConcurrentSameDayCreatesDoNotOverwriteExistingData()
    {
        (string connectionString, Guid firstUser, _) = await CreateDatabaseAsync();
        var time = new FixedTimeProvider(new DateTimeOffset(2026, 8, 18, 8, 0, 0, TimeSpan.Zero));
        Guid stableId = Guid.NewGuid();
        await using (AppDbContext initialContext = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            var handler = new DailyCheckInMutationHandler(initialContext, new TestUserContext(firstUser), time);
            await handler.CreateAsync(CreateCheckInMutation(stableId, new DailyCheckInValues(82.5m)), TestContext.CancellationToken);
        }
        await using (AppDbContext duplicateIdContext = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            var handler = new DailyCheckInMutationHandler(duplicateIdContext, new TestUserContext(firstUser), time);
            await Assert.ThrowsAsync<DailyCheckInConflictException>(() => handler.CreateAsync(
                CreateCheckInMutation(stableId, new DailyCheckInValues(99), new DateOnly(2026, 8, 19)), TestContext.CancellationToken));
        }

        DateOnly concurrentDate = new(2026, 8, 20);
        async Task<bool> TryCreateAsync(Guid id)
        {
            await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, firstUser);
            var handler = new DailyCheckInMutationHandler(context, new TestUserContext(firstUser), time);
            try
            {
                await handler.CreateAsync(CreateCheckInMutation(id, new DailyCheckInValues(83), concurrentDate), TestContext.CancellationToken);
                return true;
            }
            catch (DbUpdateException)
            {
                // Another id on a stored date is no stale version; the sync processor reports it as invalid_payload.
                return false;
            }
        }
        bool[] results = await Task.WhenAll(TryCreateAsync(Guid.NewGuid()), TryCreateAsync(Guid.NewGuid()));
        Assert.ContainsSingle(result => result, results);

        await using AppDbContext read = PostgreSqlTestFixture.CreateContext(connectionString, firstUser);
        Assert.AreEqual(82.5m, (await read.DailyCheckIns.SingleAsync(item => item.Id == stableId, TestContext.CancellationToken)).WeightKg);
        Assert.AreEqual(1, await read.DailyCheckIns.CountAsync(item => item.LocalDate == concurrentDate, TestContext.CancellationToken));
    }

    [TestMethod]
    public async Task ForeignCheckInCorrectionIsIndistinguishableFromMissingAndLeavesOwnerDataUntouched()
    {
        (string connectionString, Guid firstUser, Guid secondUser) = await CreateDatabaseAsync();
        var time = new FixedTimeProvider(new DateTimeOffset(2026, 8, 18, 8, 0, 0, TimeSpan.Zero));
        Guid checkInId = Guid.NewGuid();
        await using (AppDbContext ownerContext = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            var handler = new DailyCheckInMutationHandler(ownerContext, new TestUserContext(firstUser), time);
            await handler.CreateAsync(CreateCheckInMutation(checkInId, new DailyCheckInValues(82.5m)), TestContext.CancellationToken);
        }
        await using (AppDbContext foreignContext = PostgreSqlTestFixture.CreateContext(connectionString, secondUser))
        {
            var handler = new DailyCheckInMutationHandler(foreignContext, new TestUserContext(secondUser), time);
            await Assert.ThrowsAsync<DailyCheckInNotFoundException>(() => handler.CorrectAsync(
                CorrectCheckInMutation(checkInId, 1, new DailyCheckInValues(99)), TestContext.CancellationToken));
            await Assert.ThrowsAsync<DailyCheckInNotFoundException>(() => handler.CorrectAsync(
                CorrectCheckInMutation(Guid.NewGuid(), 1, new DailyCheckInValues(99)), TestContext.CancellationToken));
        }
        await using AppDbContext read = PostgreSqlTestFixture.CreateContext(connectionString, firstUser);
        DailyCheckIn stored = await read.DailyCheckIns.SingleAsync(TestContext.CancellationToken);
        Assert.AreEqual(82.5m, stored.WeightKg);
        Assert.AreEqual(1, stored.Version);
    }

    [TestMethod]
    public async Task ProjectionsAreChronologicalUserScopedAndEveryAcceptedMutationCapturesAFullSnapshot()
    {
        (string connectionString, Guid firstUser, Guid secondUser) = await CreateDatabaseAsync();
        var time = new FixedTimeProvider(new DateTimeOffset(2026, 8, 18, 8, 0, 0, TimeSpan.Zero));
        Guid firstGoalId = Guid.NewGuid();
        var firstGoalChanges = new ChangeCollector();
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            var handler = new BodyGoalMutationHandler(
                context,
                new TestUserContext(firstUser),
                time,
                firstGoalChanges);
            await handler.ActivateAsync(Mutation(firstGoalId, BodyGoalKind.Bulk, 80, 85), TestContext.CancellationToken);
        }
        Assert.HasCount(1, firstGoalChanges.Changes);
        BodyGoalSnapshot firstGoalSnapshot = (BodyGoalSnapshot)((UpsertedResourceChange)firstGoalChanges.Changes[0]).Snapshot;
        Assert.AreEqual(85, firstGoalSnapshot.TargetWeightKg);

        var replacementChanges = new ChangeCollector();
        Guid activeGoalId = Guid.NewGuid();
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            var handler = new BodyGoalMutationHandler(
                context,
                new TestUserContext(firstUser),
                time,
                replacementChanges);
            await handler.ActivateAsync(Mutation(
                activeGoalId,
                BodyGoalKind.Maintain,
                84,
                84,
                new ActiveBodyGoalExpectation(firstGoalId, 1)), TestContext.CancellationToken);
        }
        Assert.HasCount(2, replacementChanges.Changes);
        Assert.IsNotNull(replacementChanges.Changes
            .OfType<UpsertedResourceChange>()
            .Select(change => (BodyGoalSnapshot)change.Snapshot)
            .Single(snapshot => snapshot.GoalId == firstGoalId)
            .EndedAtUtc);

        Guid laterCheckInId = Guid.NewGuid();
        var createChanges = new ChangeCollector();
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            var handler = new DailyCheckInMutationHandler(
                context,
                new TestUserContext(firstUser),
                time,
                createChanges);
            await handler.CreateAsync(CreateCheckInMutation(
                laterCheckInId,
                new DailyCheckInValues(82.5m, 2_500, 180),
                new DateOnly(2026, 8, 18)), TestContext.CancellationToken);
        }
        DailyCheckInSnapshot createdSnapshot = (DailyCheckInSnapshot)((UpsertedResourceChange)createChanges.Changes.Single()).Snapshot;
        Assert.AreEqual(2_500, createdSnapshot.Values.CaloriesKcal);

        var correctionChanges = new ChangeCollector();
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            var handler = new DailyCheckInMutationHandler(
                context,
                new TestUserContext(firstUser),
                time,
                correctionChanges);
            await handler.CorrectAsync(CorrectCheckInMutation(
                laterCheckInId,
                1,
                new DailyCheckInValues(82.2m, null, 185)), TestContext.CancellationToken);
        }
        DailyCheckInSnapshot correctedSnapshot = (DailyCheckInSnapshot)((UpsertedResourceChange)correctionChanges.Changes.Single()).Snapshot;
        Assert.AreEqual(2, correctedSnapshot.Version);
        Assert.IsNull(correctedSnapshot.Values.CaloriesKcal);

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            var handler = new DailyCheckInMutationHandler(context, new TestUserContext(firstUser), time);
            await handler.CreateAsync(CreateCheckInMutation(
                Guid.NewGuid(),
                new DailyCheckInValues(83),
                new DateOnly(2026, 8, 17)), TestContext.CancellationToken);
        }
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, secondUser))
        {
            var goalHandler = new BodyGoalMutationHandler(context, new TestUserContext(secondUser), time);
            await goalHandler.ActivateAsync(Mutation(Guid.NewGuid(), BodyGoalKind.Cut, 90, 85), TestContext.CancellationToken);
            var checkInHandler = new DailyCheckInMutationHandler(context, new TestUserContext(secondUser), time);
            await checkInHandler.CreateAsync(CreateCheckInMutation(
                Guid.NewGuid(),
                new DailyCheckInValues(99),
                new DateOnly(2026, 8, 16)), TestContext.CancellationToken);
        }

        await using AppDbContext queryContext = PostgreSqlTestFixture.CreateContext(connectionString, firstUser);
        var queries = new BodyTrackingQueries(queryContext);
        Assert.AreEqual(activeGoalId, (await queries.GetActiveGoalAsync(TestContext.CancellationToken))?.GoalId);
        Assert.AreEqual(firstGoalId, (await queries.GetGoalHistoryAsync(TestContext.CancellationToken)).Single().GoalId);
        IReadOnlyList<DailyCheckInSnapshot> checkIns = await queries.GetCheckInsAsync(0, 100, TestContext.CancellationToken);
        Assert.AreSequenceEqual(
            new[] { new DateOnly(2026, 8, 17), new DateOnly(2026, 8, 18) }, checkIns.Select(item => item.LocalDate).ToArray());
        Assert.DoesNotContain(item => item.Values.WeightKg == 99, checkIns);
    }

    private static async Task<(string ConnectionString, Guid FirstUser, Guid SecondUser)> CreateDatabaseAsync()
    {
        string connectionString = await PostgreSqlTestFixture.CreateMigratedDatabaseAsync();
        Guid firstUser = Guid.NewGuid();
        Guid secondUser = Guid.NewGuid();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString);
        context.Users.AddRange(User(firstUser, "first-body@example.test"), User(secondUser, "second-body@example.test"));
        await context.SaveChangesAsync();
        return (connectionString, firstUser, secondUser);
    }

    private static AppUser User(Guid id, string email) => new()
    {
        Id = id,
        UserName = email,
        NormalizedUserName = email.ToUpperInvariant(),
        Email = email,
        NormalizedEmail = email.ToUpperInvariant(),
        EmailConfirmed = true,
        IsActive = true,
        SecurityStamp = Guid.NewGuid().ToString("N"),
        ConcurrencyStamp = Guid.NewGuid().ToString("N"),
    };

    private static BodyGoal Goal(Guid id, DateOnly startDate, DateOnly? targetDate = null) => new()
    {
        Id = id,
        Kind = BodyGoalKind.Bulk,
        StartWeightKg = 80,
        TargetWeightKg = 85,
        StartDate = startDate,
        TargetDate = targetDate,
        CreatedAtUtc = new DateTime(2026, 8, 18, 12, 0, 0, DateTimeKind.Utc),
        Version = 1,
    };

    private static DailyCheckIn CheckIn(
        Guid id,
        DateOnly localDate,
        decimal weightKg = 82.5m,
        int? sleepMinutes = 480) => new()
        {
            Id = id,
            LocalDate = localDate,
            WeightKg = weightKg,
            CaloriesKcal = 2_500,
            ProteinGrams = 180,
            CarbohydrateGrams = 300,
            FatGrams = 70,
            Steps = 8_000,
            SleepMinutes = sleepMinutes,
            CreatedAtUtc = new DateTime(2026, 8, 18, 12, 0, 0, DateTimeKind.Utc),
            UpdatedAtUtc = new DateTime(2026, 8, 18, 12, 0, 0, DateTimeKind.Utc),
            Version = 1,
        };

    private static void AddOwned<TEntity>(AppDbContext context, TEntity entity, Guid userId)
        where TEntity : UserOwnedEntity
    {
        context.Add(entity);
        context.Entry(entity).Property(item => item.UserId).CurrentValue = userId;
    }

    private static ActivateBodyGoalMutation Mutation(
        Guid goalId,
        BodyGoalKind kind,
        decimal startWeightKg,
        decimal targetWeightKg,
        ActiveBodyGoalExpectation? expectation = null) => ActivateBodyGoalMutation.Create(
            Metadata(),
            goalId,
            new BodyGoalPlan(kind, startWeightKg, targetWeightKg, new DateOnly(2026, 8, 18), new DateOnly(2026, 12, 31)),
            expectation);

    private static MutationMetadata Metadata() => MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1);

    private static CreateDailyCheckInMutation CreateCheckInMutation(
        Guid checkInId,
        DailyCheckInValues values,
        DateOnly? localDate = null) => CreateDailyCheckInMutation.Create(
            Metadata(),
            checkInId,
            localDate ?? new DateOnly(2026, 8, 18),
            values);

    private static CorrectDailyCheckInMutation CorrectCheckInMutation(
        Guid checkInId,
        long baseVersion,
        DailyCheckInValues values) => CorrectDailyCheckInMutation.Create(
            Metadata(),
            checkInId,
            baseVersion,
            values);

    private static async Task RegisterSyncClientAsync(string connectionString, Guid userId, Guid clientId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        context.SyncClients.Add(new SyncClient
        {
            Id = clientId,
            DisplayName = "Body test",
            ProtocolVersion = SyncProtocol.CurrentVersion,
            RegisteredAtUtc = DateTime.UtcNow,
            LastSeenAtUtc = DateTime.UtcNow,
        });
        context.UserSyncStates.Add(new UserSyncState
        {
            CurrentRevision = 0,
            ActiveClientId = clientId,
            UpdatedAtUtc = DateTime.UtcNow,
            Version = 1,
        });
        await context.SaveChangesAsync();
    }

    private async Task ProcessSyncAsync(
        string connectionString, Guid userId, Guid clientId, long sequence, string operation, Guid checkInId,
        long baseVersion, string payload)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        var user = new TestUserContext(userId);
        var time = new FixedTimeProvider(new DateTimeOffset(2026, 8, 18, 8, 0, 0, TimeSpan.Zero));
        var processor = new SyncMutationProcessor(context, user, new SyncMutationExecutor(context, user, time), time);
        using JsonDocument document = JsonDocument.Parse(payload);
        await processor.ProcessAsync(new ProcessSyncMutationCommand(
            Guid.NewGuid(),
            new CanonicalMutationContent(
                SyncProtocol.CurrentVersion,
                clientId,
                sequence,
                operation,
                [new CanonicalResourceVersion("DailyCheckIn", checkInId, baseVersion)],
                null,
                document.RootElement.Clone())), TestContext.CancellationToken);
    }

    private sealed record TestUserContext(Guid? UserId) : IUserContext;

    private sealed class FixedTimeProvider(DateTimeOffset utcNow) : TimeProvider
    {
        public DateTimeOffset UtcNow { get; set; } = utcNow;

        public override DateTimeOffset GetUtcNow() => UtcNow;
    }

    public TestContext TestContext { get; set; } = null!;
}
