using System.Text.Json;
using Gainer.Core.Nutrition;
using Gainer.Core.Mutations;
using Gainer.Core.Security;
using Gainer.Core.Sync;
using Gainer.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace Gainer.IntegrationTests;

[TestClass]
public sealed class NutritionSyncPersistenceTests
{
    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);
    private static readonly string[] CoffeeAndSnackTimes = ["07:30", "15:00"];
    [TestMethod]
    public async Task SaveRetryConflictDeleteAndPullAreIdempotentAndUserScoped()
    {
        (string connectionString, Guid firstUser, Guid secondUser) = await CreateDatabaseAsync();
        Guid firstClient = Guid.NewGuid();
        Guid secondClient = Guid.NewGuid();
        await RegisterAsync(connectionString, firstUser, firstClient);
        await RegisterAsync(connectionString, secondUser, secondClient);
        Guid dayId = Guid.NewGuid();
        Guid saveMutationId = Guid.NewGuid();
        ProcessSyncMutationCommand save = Command(
            saveMutationId,
            firstClient,
            1,
            "saveNutritionDay",
            dayId,
            0,
            new
            {
                nutritionDayId = dayId,
                localDate = new DateOnly(2026, 8, 19),
                baseVersion = 0,
                entries = new[]
                {
                    new
                    {
                        entryId = Guid.NewGuid(),
                        meal = "Breakfast",
                        position = 0,
                        productName = "Oats",
                        brand = (string?)null,
                        amountGrams = 150m,
                        kilocaloriesPer100Grams = 370m,
                        proteinGramsPer100Grams = (decimal?)13m,
                        carbohydrateGramsPer100Grams = (decimal?)60m,
                        fatGramsPer100Grams = (decimal?)7m,
                        source = new NutritionSourceSnapshot("Open Food Facts", "12345678", DateTime.UtcNow, 100m),
                        saltGramsPer100Grams = (decimal?)0.1m,
                    },
                },
            });

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            ProcessedSyncMutationResult applied = await Processor(context, firstUser).ProcessAsync(save, TestContext.CancellationToken);
            Assert.IsFalse(applied.Replayed);
            Assert.AreEqual(1, applied.Revision);
            Assert.AreEqual("NutritionDay", applied.Changes.Single().Resource.Kind.ToString());
        }
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            ProcessedSyncMutationResult replayed = await Processor(context, firstUser).ProcessAsync(save, TestContext.CancellationToken);
            Assert.IsTrue(replayed.Replayed);
            Assert.AreEqual(1, replayed.Revision);
            Assert.AreEqual(1, await context.NutritionDays.CountAsync(TestContext.CancellationToken));
            Assert.AreEqual(1, await context.NutritionEntries.CountAsync(TestContext.CancellationToken));
            Assert.AreEqual(0.15m, (await context.NutritionEntries.SingleAsync(TestContext.CancellationToken)).SaltGrams);
        }

        ProcessSyncMutationCommand staleSave = Command(
            Guid.NewGuid(), firstClient, 2, "saveNutritionDay", dayId, 0,
            new
            {
                nutritionDayId = dayId,
                localDate = new DateOnly(2026, 8, 19),
                baseVersion = 0,
                entries = Array.Empty<object>(),
            });
        await using (AppDbContext stale = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            SyncMutationConflictException conflict = await Assert.ThrowsAsync<SyncMutationConflictException>(() =>
                Processor(stale, firstUser).ProcessAsync(staleSave, TestContext.CancellationToken));
            Assert.AreEqual("stale_base_version", conflict.Code);
        }

        await using (AppDbContext foreign = PostgreSqlTestFixture.CreateContext(connectionString, secondUser))
        {
            ProcessSyncMutationCommand foreignDelete = Command(
                Guid.NewGuid(), secondClient, 1, "deleteNutritionDay", dayId, 1,
                new { nutritionDayId = dayId, baseVersion = 1 });
            SyncMutationConflictException denied = await Assert.ThrowsAsync<SyncMutationConflictException>(() =>
                Processor(foreign, secondUser).ProcessAsync(foreignDelete, TestContext.CancellationToken));
            Assert.AreEqual("resource_not_found", denied.Code);
        }

        Guid deleteMutationId = Guid.NewGuid();
        ProcessSyncMutationCommand delete = Command(
            deleteMutationId, firstClient, 2, "deleteNutritionDay", dayId, 1,
            new { nutritionDayId = dayId, baseVersion = 1 }, saveMutationId);
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            ProcessedSyncMutationResult deleted = await Processor(context, firstUser).ProcessAsync(delete, TestContext.CancellationToken);
            Assert.IsTrue(deleted.Changes.Single().IsTombstone);
            Assert.AreEqual(2, deleted.Changes.Single().Version);
            SyncChangeFeedPage feed = await new SyncChangeFeed(context).GetAsync(0, 10, Gainer.Contracts.Sync.SyncProtocol.CurrentVersion, TestContext.CancellationToken);
            Assert.HasCount(2, feed.Batches);
            Assert.IsTrue(feed.Batches[1].Changes.Single().IsTombstone);
        }

        await using AppDbContext owner = PostgreSqlTestFixture.CreateContext(connectionString, firstUser);
        Assert.AreEqual(0, await owner.NutritionDays.CountAsync(TestContext.CancellationToken));
        await using AppDbContext other = PostgreSqlTestFixture.CreateContext(connectionString, secondUser);
        Assert.AreEqual(0, await other.NutritionDays.CountAsync(TestContext.CancellationToken));
    }

    [TestMethod]
    public async Task SmartNutritionMutationsAreIdempotentConflictAwareAndUserScoped()
    {
        (string connectionString, Guid firstUser, Guid secondUser) = await CreateDatabaseAsync();
        Guid firstClient = Guid.NewGuid();
        Guid secondClient = Guid.NewGuid();
        await RegisterAsync(connectionString, firstUser, firstClient);
        await RegisterAsync(connectionString, secondUser, secondClient);
        Guid mealId = Guid.NewGuid();
        Guid componentId = Guid.NewGuid();
        ProcessSyncMutationCommand save = SmartCommand(
            Guid.NewGuid(), firstClient, 1, "saveReusableMeal", "ReusableMeal", mealId, 0,
            new
            {
                reusableMealId = mealId,
                baseVersion = 0,
                name = "Rice bowl",
                description = (string?)null,
                preparationNotes = (string?)"190 °C\n26 Min.",
                standardPortion = 1m,
                components = new[]
                {
                    new
                    {
                        componentId,
                        position = 0,
                        name = "Rice",
                        brand = (string?)null,
                        amountGrams = 200m,
                        kilocaloriesPer100Grams = 130m,
                        proteinGramsPer100Grams = (decimal?)3m,
                        carbohydrateGramsPer100Grams = (decimal?)28m,
                        fatGramsPer100Grams = (decimal?)0.3m,
                        source = (NutritionSourceSnapshot?)null,
                        saltGramsPer100Grams = (decimal?)0.5m,
                    },
                },
            });

        await using (AppDbContext owner = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            ProcessedSyncMutationResult applied = await Processor(owner, firstUser).ProcessAsync(save, TestContext.CancellationToken);
            Assert.AreEqual(ResourceKind.ReusableMeal, applied.Changes.Single().Resource.Kind);
        }
        await using (AppDbContext owner = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            ProcessedSyncMutationResult replay = await Processor(owner, firstUser).ProcessAsync(save, TestContext.CancellationToken);
            Assert.IsTrue(replay.Replayed);
            Assert.AreEqual(1, await owner.ReusableMeals.CountAsync(TestContext.CancellationToken));
            Assert.AreEqual(1, await owner.ReusableMealComponents.CountAsync(TestContext.CancellationToken));
            Assert.AreEqual(1m, (await owner.ReusableMealComponents.SingleAsync(TestContext.CancellationToken)).SaltGrams);
            Assert.AreEqual("190 °C\n26 Min.", (await owner.ReusableMeals.SingleAsync(TestContext.CancellationToken)).PreparationNotes);
        }
        await using (AppDbContext foreign = PostgreSqlTestFixture.CreateContext(connectionString, secondUser))
        {
            ProcessSyncMutationCommand archive = SmartCommand(
                Guid.NewGuid(), secondClient, 1, "archiveReusableMeal", "ReusableMeal", mealId, 1,
                new { reusableMealId = mealId, baseVersion = 1 });
            SyncMutationConflictException denied = await Assert.ThrowsAsync<SyncMutationConflictException>(() =>
                Processor(foreign, secondUser).ProcessAsync(archive, TestContext.CancellationToken));
            Assert.AreEqual("resource_not_found", denied.Code);
        }
        await using (AppDbContext owner = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            ProcessSyncMutationCommand stale = SmartCommand(
                Guid.NewGuid(), firstClient, 2, "archiveReusableMeal", "ReusableMeal", mealId, 2,
                new { reusableMealId = mealId, baseVersion = 2 });
            SyncMutationConflictException conflict = await Assert.ThrowsAsync<SyncMutationConflictException>(() =>
                Processor(owner, firstUser).ProcessAsync(stale, TestContext.CancellationToken));
            Assert.AreEqual("stale_base_version", conflict.Code);
        }
    }

    [TestMethod]
    public async Task LegacyTargetSchedulePayloadIsNormalizedIdempotentlyAndRemainsUserScoped()
    {
        (string connectionString, Guid firstUser, Guid secondUser) = await CreateDatabaseAsync();
        Guid firstClient = Guid.NewGuid();
        Guid secondClient = Guid.NewGuid();
        await RegisterAsync(connectionString, firstUser, firstClient);
        await RegisterAsync(connectionString, secondUser, secondClient);
        Guid scheduleId = Guid.NewGuid();
        Guid firstTargetId = Guid.NewGuid();
        Guid secondTargetId = Guid.NewGuid();
        ProcessSyncMutationCommand legacy = SmartCommand(
            Guid.NewGuid(), firstClient, 1, "saveNutritionTargetSchedule", "NutritionTargetSchedule", scheduleId, 0,
            new
            {
                nutritionTargetScheduleId = scheduleId,
                baseVersion = 0,
                versions = new[]
                {
                    new { targetVersionId = firstTargetId, effectiveFrom = new DateOnly(2026, 8, 1), kilocalories = 2500m, proteinGrams = 180m, carbohydrateGrams = 260m, fatGrams = 80m, origin = "Manual", algorithmVersion = (string?)null, reason = (string?)null },
                    new { targetVersionId = secondTargetId, effectiveFrom = new DateOnly(2026, 9, 1), kilocalories = 2700m, proteinGrams = 190m, carbohydrateGrams = 300m, fatGrams = 80m, origin = "Manual", algorithmVersion = (string?)null, reason = (string?)null },
                },
            });

        await using (AppDbContext owner = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            ProcessedSyncMutationResult applied = await Processor(owner, firstUser).ProcessAsync(legacy, TestContext.CancellationToken);
            Assert.IsFalse(applied.Replayed);
            NutritionTargetScheduleSnapshot schedule = await new SmartNutritionQueries(owner)
                .GetNutritionTargetScheduleAsync(TestContext.CancellationToken) ?? throw new AssertFailedException();
            Assert.AreEqual(new DateOnly(2026, 8, 31), schedule.Versions[0].EffectiveUntil);
            Assert.AreEqual(NutritionGoalCategory.Custom, schedule.Versions[0].Category);
            Assert.AreEqual(NutritionTargetInputMode.Grams, schedule.Versions[0].InputMode);
        }
        await using (AppDbContext owner = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            Assert.IsTrue((await Processor(owner, firstUser).ProcessAsync(legacy, TestContext.CancellationToken)).Replayed);
            Assert.AreEqual(2, await owner.NutritionTargetVersions.CountAsync(TestContext.CancellationToken));
        }
        await using (AppDbContext foreign = PostgreSqlTestFixture.CreateContext(connectionString, secondUser))
        {
            ProcessSyncMutationCommand denied = SmartCommand(
                Guid.NewGuid(), secondClient, 1, "saveNutritionTargetSchedule", "NutritionTargetSchedule", scheduleId, 1,
                new
                {
                    nutritionTargetScheduleId = scheduleId,
                    baseVersion = 1,
                    versions = new[]
                    {
                        new { targetVersionId = firstTargetId, effectiveFrom = new DateOnly(2026, 8, 1), kilocalories = 2500m, proteinGrams = 180m, carbohydrateGrams = 260m, fatGrams = 80m, origin = "Manual", algorithmVersion = (string?)null, reason = (string?)null },
                    },
                });
            SyncMutationConflictException conflict = await Assert.ThrowsAsync<SyncMutationConflictException>(() =>
                Processor(foreign, secondUser).ProcessAsync(denied, TestContext.CancellationToken));
            Assert.AreEqual("resource_not_found", conflict.Code);
        }
    }

    [TestMethod]
    public async Task OwnSaltIsStoredAsZeroCalorieEntry()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid client = Guid.NewGuid();
        await RegisterAsync(connectionString, user, client);
        Guid dayId = Guid.NewGuid();
        ProcessSyncMutationCommand save = Command(
            Guid.NewGuid(), client, 1, "saveNutritionDay", dayId, 0,
            new
            {
                nutritionDayId = dayId,
                localDate = new DateOnly(2026, 10, 22),
                baseVersion = 0,
                entries = new[]
                {
                    new
                    {
                        entryId = Guid.NewGuid(),
                        meal = "Lunch",
                        position = 0,
                        productName = "Salz",
                        amountGrams = 6m,
                        kilocaloriesPer100Grams = 0m,
                        proteinGramsPer100Grams = 0m,
                        carbohydrateGramsPer100Grams = 0m,
                        fatGramsPer100Grams = 0m,
                        saltGramsPer100Grams = 100m,
                    },
                },
            });

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            _ = await Processor(context, user).ProcessAsync(save, TestContext.CancellationToken);
        }
        await using AppDbContext reader = PostgreSqlTestFixture.CreateContext(connectionString, user);
        NutritionDaySnapshot day = await new NutritionQueries(reader).GetDayAsync(new DateOnly(2026, 10, 22), TestContext.CancellationToken)
            ?? throw new AssertFailedException();
        Assert.AreEqual(0m, day.Totals.Kilocalories);
        Assert.AreEqual(6m, day.Totals.SaltGrams);
    }

    [TestMethod]
    public async Task PiecesAreStoredAndReturnedWithTheEntry()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid client = Guid.NewGuid();
        await RegisterAsync(connectionString, user, client);
        Guid dayId = Guid.NewGuid();
        ProcessSyncMutationCommand save = Command(
            Guid.NewGuid(), client, 1, "saveNutritionDay", dayId, 0,
            new
            {
                nutritionDayId = dayId,
                localDate = new DateOnly(2026, 10, 22),
                baseVersion = 0,
                entries = new[]
                {
                    new
                    {
                        entryId = Guid.NewGuid(),
                        meal = "Breakfast",
                        position = 0,
                        productName = "Ei",
                        amountGrams = 200m,
                        kilocaloriesPer100Grams = 155m,
                        pieceGrams = 50m,
                        pieceCount = 4m,
                    },
                },
            });

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            _ = await Processor(context, user).ProcessAsync(save, TestContext.CancellationToken);
        }
        await using AppDbContext reader = PostgreSqlTestFixture.CreateContext(connectionString, user);
        NutritionDaySnapshot day = await new NutritionQueries(reader).GetDayAsync(new DateOnly(2026, 10, 22), TestContext.CancellationToken)
            ?? throw new AssertFailedException();
        Assert.AreEqual(new NutritionPortion(50m, 4m), day.Entries.Single().Portion);
        Assert.AreEqual(310m, day.Totals.Kilocalories);
    }

    [TestMethod]
    public async Task TargetSaltLimitIsStoredAndOlderPayloadsKeepTheDefault()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid client = Guid.NewGuid();
        await RegisterAsync(connectionString, user, client);
        Guid scheduleId = Guid.NewGuid();
        ProcessSyncMutationCommand save = SmartCommand(
            Guid.NewGuid(), client, 1, "saveNutritionTargetSchedule", "NutritionTargetSchedule", scheduleId, 0,
            new
            {
                nutritionTargetScheduleId = scheduleId,
                baseVersion = 0,
                versions = new object[]
                {
                    new { targetVersionId = Guid.NewGuid(), name = "Alt", category = "Custom", inputMode = "Grams", effectiveFrom = new DateOnly(2026, 8, 1), effectiveUntil = new DateOnly(2026, 8, 31), kilocalories = 2500m, proteinGrams = 180m, carbohydrateGrams = 260m, fatGrams = 80m, origin = "Manual" },
                    new { targetVersionId = Guid.NewGuid(), name = "Neu", category = "Custom", inputMode = "Grams", effectiveFrom = new DateOnly(2026, 9, 1), kilocalories = 2700m, proteinGrams = 190m, carbohydrateGrams = 300m, fatGrams = 80m, origin = "Manual", saltGrams = 5m },
                },
            });

        await using (AppDbContext owner = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            _ = await Processor(owner, user).ProcessAsync(save, TestContext.CancellationToken);
        }
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        NutritionTargetScheduleSnapshot schedule = await new SmartNutritionQueries(context)
            .GetNutritionTargetScheduleAsync(TestContext.CancellationToken) ?? throw new AssertFailedException();
        Assert.IsNull(schedule.Versions[0].SaltGrams);
        Assert.AreEqual(6m, schedule.Versions[0].EffectiveSaltGrams);
        Assert.AreEqual(5m, schedule.Versions[1].SaltGrams);
    }

    [TestMethod]
    public async Task EntriesWithoutTimeKeepTheirStoredTimeOrTakeTheMealDefaultWithoutConflict()
    {
        (string connectionString, Guid user, Guid otherUser) = await CreateDatabaseAsync();
        Guid client = Guid.NewGuid();
        Guid otherClient = Guid.NewGuid();
        await RegisterAsync(connectionString, user, client);
        await RegisterAsync(connectionString, otherUser, otherClient);
        Guid dayId = Guid.NewGuid();
        Guid coffeeId = Guid.NewGuid();
        Guid snackId = Guid.NewGuid();
        var date = new DateOnly(2026, 12, 5);
        object Coffee(string? localTime, Guid? entryId = null) => new
        {
            entryId = entryId ?? coffeeId,
            meal = "Breakfast",
            position = 0,
            productName = "Kaffee",
            amountGrams = 200m,
            kilocaloriesPer100Grams = 2m,
            localTime,
        };
        ProcessSyncMutationCommand newApp = Command(Guid.NewGuid(), client, 1, "saveNutritionDay", dayId, 0,
            new { nutritionDayId = dayId, localDate = date, baseVersion = 0, entries = new[] { Coffee("07:30") } });
        // An app without the time field sends neither the coffee's time nor one for the new snack.
        ProcessSyncMutationCommand olderApp = Command(Guid.NewGuid(), client, 2, "saveNutritionDay", dayId, 1,
            new
            {
                nutritionDayId = dayId,
                localDate = date,
                baseVersion = 1,
                entries = new object[]
                {
                    new { entryId = coffeeId, meal = "Breakfast", position = 0, productName = "Kaffee", amountGrams = 200m, kilocaloriesPer100Grams = 2m },
                    new { entryId = snackId, meal = "Snacks", position = 0, productName = "Apfel", amountGrams = 150m, kilocaloriesPer100Grams = 52m },
                },
            });
        Guid otherDayId = Guid.NewGuid();
        ProcessSyncMutationCommand otherUserDay = Command(Guid.NewGuid(), otherClient, 1, "saveNutritionDay", otherDayId, 0,
            new { nutritionDayId = otherDayId, localDate = date, baseVersion = 0, entries = new[] { Coffee("09:10", Guid.NewGuid()) } });

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            // A conflict would throw; both saves apply.
            _ = await Processor(context, user).ProcessAsync(newApp, TestContext.CancellationToken);
            _ = await Processor(context, user).ProcessAsync(olderApp, TestContext.CancellationToken);
        }

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, otherUser))
        {
            _ = await Processor(context, otherUser).ProcessAsync(otherUserDay, TestContext.CancellationToken);
        }

        await using (AppDbContext reader = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            NutritionDaySnapshot day = await new NutritionQueries(reader).GetDayAsync(date, TestContext.CancellationToken)
                ?? throw new AssertFailedException();
            Assert.AreEqual(2, day.Version);
            Assert.AreEqual(new TimeOnly(7, 30), day.Entries.Single(item => item.EntryId == coffeeId).LocalTime);
            Assert.AreEqual(new TimeOnly(15, 0), day.Entries.Single(item => item.EntryId == snackId).LocalTime);
            string feedSnapshot = await reader.ChangeItems
                .Where(item => item.ResourceId == dayId && item.ResourceVersion == 2)
                .Select(item => item.SnapshotJson!)
                .SingleAsync(TestContext.CancellationToken);
            string[] times = JsonDocument.Parse(feedSnapshot).RootElement.GetProperty("entries").EnumerateArray()
                .Select(item => item.GetProperty("localTime").GetString()!)
                .ToArray();
            Assert.AreSequenceEqual(CoffeeAndSnackTimes, times);
        }

        await using (AppDbContext reader = PostgreSqlTestFixture.CreateContext(connectionString, otherUser))
        {
            NutritionDaySnapshot day = await new NutritionQueries(reader).GetDayAsync(date, TestContext.CancellationToken)
                ?? throw new AssertFailedException();
            Assert.AreEqual(otherDayId, day.NutritionDayId);
            Assert.AreEqual(new TimeOnly(9, 10), day.Entries.Single().LocalTime);
        }
    }

    [TestMethod]
    public async Task FiberIsStoredPerEntryAndTargetWhileOlderPayloadsStayEmpty()
    {
        (string connectionString, Guid user, Guid otherUser) = await CreateDatabaseAsync();
        Guid client = Guid.NewGuid();
        await RegisterAsync(connectionString, user, client);
        Guid dayId = Guid.NewGuid();
        ProcessSyncMutationCommand saveDay = Command(
            Guid.NewGuid(), client, 1, "saveNutritionDay", dayId, 0,
            new
            {
                nutritionDayId = dayId,
                localDate = new DateOnly(2026, 10, 23),
                baseVersion = 0,
                entries = new object[]
                {
                    new
                    {
                        entryId = Guid.NewGuid(),
                        meal = "Breakfast",
                        position = 0,
                        productName = "Haferflocken",
                        amountGrams = 80m,
                        kilocaloriesPer100Grams = 370m,
                        proteinGramsPer100Grams = 13m,
                        carbohydrateGramsPer100Grams = 59m,
                        fatGramsPer100Grams = 7m,
                        fiberGramsPer100Grams = 10m,
                    },
                    new
                    {
                        entryId = Guid.NewGuid(),
                        meal = "Breakfast",
                        position = 1,
                        productName = "Kaffee",
                        amountGrams = 200m,
                        kilocaloriesPer100Grams = 2m,
                        proteinGramsPer100Grams = 0m,
                        carbohydrateGramsPer100Grams = 0m,
                        fatGramsPer100Grams = 0m,
                    },
                },
            });
        Guid scheduleId = Guid.NewGuid();
        ProcessSyncMutationCommand saveTargets = SmartCommand(
            Guid.NewGuid(), client, 2, "saveNutritionTargetSchedule", "NutritionTargetSchedule", scheduleId, 0,
            new
            {
                nutritionTargetScheduleId = scheduleId,
                baseVersion = 0,
                versions = new object[]
                {
                    new { targetVersionId = Guid.NewGuid(), name = "Alt", category = "Custom", inputMode = "Grams", effectiveFrom = new DateOnly(2026, 8, 1), effectiveUntil = new DateOnly(2026, 8, 31), kilocalories = 2500m, proteinGrams = 180m, carbohydrateGrams = 260m, fatGrams = 80m, origin = "Manual" },
                    new { targetVersionId = Guid.NewGuid(), name = "Neu", category = "Custom", inputMode = "Grams", effectiveFrom = new DateOnly(2026, 9, 1), kilocalories = 2700m, proteinGrams = 190m, carbohydrateGrams = 300m, fatGrams = 80m, origin = "Manual", fiberGrams = 25m },
                },
            });

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            _ = await Processor(context, user).ProcessAsync(saveDay, TestContext.CancellationToken);
            _ = await Processor(context, user).ProcessAsync(saveTargets, TestContext.CancellationToken);
        }
        await using (AppDbContext reader = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            NutritionDaySnapshot day = await new NutritionQueries(reader).GetDayAsync(new DateOnly(2026, 10, 23), TestContext.CancellationToken)
                ?? throw new AssertFailedException();
            Assert.AreEqual(8m, day.Totals.FiberGrams);
            Assert.AreEqual(10m, day.Entries[0].Per100Grams.FiberGrams);
            Assert.IsNull(day.Entries[1].Totals.FiberGrams);

            NutritionTargetScheduleSnapshot schedule = await new SmartNutritionQueries(reader)
                .GetNutritionTargetScheduleAsync(TestContext.CancellationToken) ?? throw new AssertFailedException();
            Assert.IsNull(schedule.Versions[0].FiberGrams);
            Assert.AreEqual(30m, schedule.Versions[0].EffectiveFiberGrams);
            Assert.AreEqual(25m, schedule.Versions[1].EffectiveFiberGrams);
        }
        await using (AppDbContext foreign = PostgreSqlTestFixture.CreateContext(connectionString, otherUser))
        {
            Assert.IsNull(await new NutritionQueries(foreign).GetDayAsync(new DateOnly(2026, 10, 23), TestContext.CancellationToken));
        }
    }

    [TestMethod]
    public async Task CaffeineIsStoredPerEntryAndComponentWhileOlderPayloadsStayEmpty()
    {
        (string connectionString, Guid user, Guid otherUser) = await CreateDatabaseAsync();
        Guid client = Guid.NewGuid();
        await RegisterAsync(connectionString, user, client);
        Guid dayId = Guid.NewGuid();
        ProcessSyncMutationCommand saveDay = Command(
            Guid.NewGuid(), client, 1, "saveNutritionDay", dayId, 0,
            new
            {
                nutritionDayId = dayId,
                localDate = new DateOnly(2026, 12, 6),
                baseVersion = 0,
                entries = new object[]
                {
                    new
                    {
                        entryId = Guid.NewGuid(),
                        meal = "Breakfast",
                        position = 0,
                        productName = "Espresso",
                        amountGrams = 60m,
                        kilocaloriesPer100Grams = 2m,
                        proteinGramsPer100Grams = 0m,
                        carbohydrateGramsPer100Grams = 0m,
                        fatGramsPer100Grams = 0m,
                        localTime = "07:30",
                        caffeineMilligramsPer100Grams = 133m,
                    },
                    // An app without caffeine sends no key at all.
                    new
                    {
                        entryId = Guid.NewGuid(),
                        meal = "Breakfast",
                        position = 1,
                        productName = "Brot",
                        amountGrams = 50m,
                        kilocaloriesPer100Grams = 250m,
                        proteinGramsPer100Grams = 8m,
                        carbohydrateGramsPer100Grams = 48m,
                        fatGramsPer100Grams = 2m,
                    },
                },
            });
        Guid mealId = Guid.NewGuid();
        ProcessSyncMutationCommand saveMeal = SmartCommand(
            Guid.NewGuid(), client, 2, "saveReusableMeal", "ReusableMeal", mealId, 0,
            new
            {
                reusableMealId = mealId,
                baseVersion = 0,
                name = "Cola und Kekse",
                standardPortion = 1m,
                components = new object[]
                {
                    new { componentId = Guid.NewGuid(), position = 0, name = "Cola", amountGrams = 330m, kilocaloriesPer100Grams = 42m, caffeineMilligramsPer100Grams = 10m },
                    new { componentId = Guid.NewGuid(), position = 1, name = "Kekse", amountGrams = 30m, kilocaloriesPer100Grams = 480m },
                },
            });

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            _ = await Processor(context, user).ProcessAsync(saveDay, TestContext.CancellationToken);
            _ = await Processor(context, user).ProcessAsync(saveMeal, TestContext.CancellationToken);
        }
        await using (AppDbContext reader = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            NutritionDaySnapshot day = await new NutritionQueries(reader).GetDayAsync(new DateOnly(2026, 12, 6), TestContext.CancellationToken)
                ?? throw new AssertFailedException();
            Assert.AreEqual(79.8m, day.Totals.CaffeineMilligrams);
            Assert.AreEqual(133m, day.Entries[0].Per100Grams.CaffeineMilligrams);
            Assert.IsNull(day.Entries[1].Totals.CaffeineMilligrams);
            Assert.IsNull(day.Entries[1].Per100Grams.CaffeineMilligrams);

            ReusableMealSnapshot meal = await new SmartNutritionQueries(reader).GetReusableMealAsync(mealId, TestContext.CancellationToken)
                ?? throw new AssertFailedException();
            Assert.AreEqual(33m, NutritionCalculator.Sum(meal.Components.Select(item => item.Totals)).CaffeineMilligrams);
            Assert.AreEqual(10m, meal.Components.Single(item => item.Name == "Cola").Per100Grams.CaffeineMilligrams);
            Assert.IsNull(meal.Components.Single(item => item.Name == "Kekse").Totals.CaffeineMilligrams);

            string pulled = await reader.ChangeItems
                .Where(item => item.ResourceType == "NutritionDay")
                .Select(item => item.SnapshotJson!)
                .SingleAsync(TestContext.CancellationToken);
            JsonElement espresso = JsonDocument.Parse(pulled).RootElement.GetProperty("entries")[0];
            Assert.AreEqual(79.8m, espresso.GetProperty("totals").GetProperty("caffeineMilligrams").GetDecimal());
            Assert.AreEqual(133m, espresso.GetProperty("per100Grams").GetProperty("caffeineMilligrams").GetDecimal());
        }
        await using (AppDbContext foreign = PostgreSqlTestFixture.CreateContext(connectionString, otherUser))
        {
            Assert.IsNull(await new NutritionQueries(foreign).GetDayAsync(new DateOnly(2026, 12, 6), TestContext.CancellationToken));
        }
    }

    [TestMethod]
    public async Task CalculatedTargetRoundTripsThroughSyncAndStaysWithItsOwner()
    {
        (string connectionString, Guid user, Guid otherUser) = await CreateDatabaseAsync();
        Guid client = Guid.NewGuid();
        await RegisterAsync(connectionString, user, client);
        Guid scheduleId = Guid.NewGuid();
        Guid goalId = Guid.NewGuid();
        // Keys out of jsonb order: the pull must still return the same object.
        JsonElement derivation = JsonSerializer.Deserialize<JsonElement>(
            """{"results":{"tdeeKcal":2587,"targetKcal":2087.5},"algorithmVersion":"kcal-calc-v1","inputs":{"activity":"Mäßig"}}""");
        ProcessSyncMutationCommand save = SmartCommand(
            Guid.NewGuid(), client, 1, "saveNutritionTargetSchedule", "NutritionTargetSchedule", scheduleId, 0,
            new
            {
                nutritionTargetScheduleId = scheduleId,
                baseVersion = 0,
                versions = new object[]
                {
                    new { targetVersionId = Guid.NewGuid(), name = "Berechnet", category = "Cut", inputMode = "Grams", effectiveFrom = new DateOnly(2026, 9, 1), kilocalories = 2087.5m, proteinGrams = 160m, carbohydrateGrams = 220m, fatGrams = 65m, origin = "Calculated", algorithmVersion = "kcal-calc-v1", reason = "500 kcal unter dem Bedarf für dein Ziel", bodyGoalId = goalId, derivation },
                },
            });

        await using (AppDbContext owner = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            _ = await Processor(owner, user).ProcessAsync(save, TestContext.CancellationToken);
        }
        await using (AppDbContext reader = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            NutritionTargetVersionDraft stored = (await new SmartNutritionQueries(reader)
                .GetNutritionTargetScheduleAsync(TestContext.CancellationToken) ?? throw new AssertFailedException()).Versions.Single();
            Assert.AreEqual(NutritionTargetOrigin.Calculated, stored.Origin);
            Assert.AreEqual("kcal-calc-v1", stored.AlgorithmVersion);
            Assert.AreEqual("500 kcal unter dem Bedarf für dein Ziel", stored.Reason);
            Assert.AreEqual(goalId, stored.BodyGoalId);
            Assert.IsTrue(JsonElement.DeepEquals(derivation, stored.Derivation!.Value));

            string pulled = await reader.ChangeItems
                .Where(item => item.ResourceType == "NutritionTargetSchedule")
                .Select(item => item.SnapshotJson!)
                .SingleAsync(TestContext.CancellationToken);
            JsonElement version = JsonDocument.Parse(pulled).RootElement.GetProperty("versions")[0];
            Assert.AreEqual("Calculated", version.GetProperty("origin").GetString());
            Assert.AreEqual(goalId, version.GetProperty("bodyGoalId").GetGuid());
            Assert.AreEqual(JsonValueKind.Object, version.GetProperty("derivation").ValueKind);
            Assert.IsTrue(JsonElement.DeepEquals(derivation, version.GetProperty("derivation")));
        }
        await using (AppDbContext foreign = PostgreSqlTestFixture.CreateContext(connectionString, otherUser))
        {
            Assert.IsNull(await new SmartNutritionQueries(foreign).GetNutritionTargetScheduleAsync(TestContext.CancellationToken));
            Assert.IsFalse(await foreign.ChangeItems.AnyAsync(TestContext.CancellationToken));
        }
    }

    [TestMethod]
    public async Task TargetMetadataThatBreaksTheOriginRulesIsRejected()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid client = Guid.NewGuid();
        await RegisterAsync(connectionString, user, client);
        JsonElement derivation = JsonSerializer.Deserialize<JsonElement>("""{"algorithmVersion":"kcal-calc-v1","inputs":{},"results":{"tdeeKcal":2587}}""");
        object[] invalidVersions =
        [
            new { origin = "Manual", algorithmVersion = (string?)null, reason = (string?)null, derivation = (JsonElement?)derivation },
            new { origin = "Calculated", algorithmVersion = (string?)"kcal-calc-v1", reason = (string?)"Erhaltung", derivation = (JsonElement?)null },
            new { origin = "Calculated", algorithmVersion = (string?)"kcal-calc-v1", reason = (string?)"Erhaltung", derivation = (JsonElement?)JsonSerializer.Deserialize<JsonElement>("[1]") },
            new { origin = "Calculated", algorithmVersion = (string?)null, reason = (string?)"Erhaltung", derivation = (JsonElement?)derivation },
            // 8193 bytes: one more than the limit.
            new { origin = "Calculated", algorithmVersion = (string?)"kcal-calc-v1", reason = (string?)"Erhaltung", derivation = (JsonElement?)DerivationWithSmallNumber("1e-7", 8176) },
        ];
        long sequence = 0;
        foreach (object invalid in invalidVersions)
        {
            JsonElement metadata = JsonSerializer.SerializeToElement(invalid, JsonOptions);
            Guid scheduleId = Guid.NewGuid();
            ProcessSyncMutationCommand save = SmartCommand(
                Guid.NewGuid(), client, ++sequence, "saveNutritionTargetSchedule", "NutritionTargetSchedule", scheduleId, 0,
                new
                {
                    nutritionTargetScheduleId = scheduleId,
                    baseVersion = 0,
                    versions = new object[]
                    {
                        new { targetVersionId = Guid.NewGuid(), name = "Ziel", category = "Custom", inputMode = "Grams", effectiveFrom = new DateOnly(2026, 9, 1), kilocalories = 2500m, proteinGrams = 180m, carbohydrateGrams = 260m, fatGrams = 80m, origin = metadata.GetProperty("origin").GetString(), algorithmVersion = metadata.GetProperty("algorithmVersion"), reason = metadata.GetProperty("reason"), derivation = metadata.GetProperty("derivation") },
                    },
                });

            await using AppDbContext owner = PostgreSqlTestFixture.CreateContext(connectionString, user);
            SyncMutationValidationException error = await Assert.ThrowsAsync<SyncMutationValidationException>(() =>
                Processor(owner, user).ProcessAsync(save, TestContext.CancellationToken));
            Assert.AreEqual("invalid_payload", error.Code, metadata.GetRawText());
        }
        await using AppDbContext reader = PostgreSqlTestFixture.CreateContext(connectionString, user);
        Assert.IsFalse(await reader.NutritionTargetVersions.AnyAsync(TestContext.CancellationToken));
    }

    /// <summary>
    /// jsonb rewrites 1e-7 as 0.0000001. A derivation at the limit is then larger when it is read, which must
    /// neither break reading nor block later changes of the schedule.
    /// </summary>
    [TestMethod]
    public async Task DerivationThatJsonbMakesLargerStaysReadableAndDoesNotBlockLaterVersions()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        Guid client = Guid.NewGuid();
        await RegisterAsync(connectionString, user, client);
        Guid scheduleId = Guid.NewGuid();
        Guid calculatedId = Guid.NewGuid();
        Guid secondId = Guid.NewGuid();
        JsonElement sent = DerivationWithSmallNumber("1e-7", 8175); // exactly 8192 bytes
        await SaveAsync(1, 0, CalculatedVersion(calculatedId, new DateOnly(2026, 9, 1), null, sent));

        // A fresh context reads what jsonb stored.
        JsonElement pulled;
        await using (AppDbContext reader = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            var queries = new SmartNutritionQueries(reader);
            pulled = (await queries.GetNutritionTargetScheduleAsync(TestContext.CancellationToken)
                ?? throw new AssertFailedException()).Versions.Single().Derivation!.Value;
            Assert.IsNotNull(await queries.GetEffectiveNutritionTargetAsync(new DateOnly(2026, 9, 2), TestContext.CancellationToken));
        }
        Assert.Contains("0.0000001", pulled.GetRawText());

        // The same content in a longer spelling replaces nothing, so the stored text cannot grow past the limit.
        JsonElement padded = DerivationWithSmallNumber("0.0000001" + new string('0', 500), 8175);
        await SaveAsync(2, 1, CalculatedVersion(calculatedId, new DateOnly(2026, 9, 1), null, padded));
        await using (AppDbContext reader = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            string stored = (await reader.NutritionTargetVersions.SingleAsync(TestContext.CancellationToken)).Derivation!;
            Assert.AreEqual(pulled.GetRawText(), stored);
        }

        // The app ends the calculated version and sends its derivation with 1e-7 again.
        await SaveAsync(3, 2,
            CalculatedVersion(calculatedId, new DateOnly(2026, 9, 1), new DateOnly(2026, 9, 30), sent),
            ManualVersion(secondId, new DateOnly(2026, 10, 1), null));
        // Another client sends the older version back exactly as the server returned it.
        await SaveAsync(4, 3,
            CalculatedVersion(calculatedId, new DateOnly(2026, 9, 1), new DateOnly(2026, 9, 30), pulled),
            ManualVersion(secondId, new DateOnly(2026, 10, 1), new DateOnly(2026, 10, 31)),
            ManualVersion(Guid.NewGuid(), new DateOnly(2026, 11, 1), null));

        await using AppDbContext after = PostgreSqlTestFixture.CreateContext(connectionString, user);
        NutritionTargetScheduleSnapshot schedule = await new SmartNutritionQueries(after)
            .GetNutritionTargetScheduleAsync(TestContext.CancellationToken) ?? throw new AssertFailedException();
        Assert.HasCount(3, schedule.Versions);
        Assert.AreEqual(new DateOnly(2026, 9, 30), schedule.Versions[0].EffectiveUntil);
        Assert.IsTrue(JsonElement.DeepEquals(sent, schedule.Versions[0].Derivation!.Value));

        async Task SaveAsync(long sequence, long baseVersion, params object[] versions)
        {
            await using AppDbContext owner = PostgreSqlTestFixture.CreateContext(connectionString, user);
            _ = await Processor(owner, user).ProcessAsync(
                SmartCommand(
                    Guid.NewGuid(), client, sequence, "saveNutritionTargetSchedule", "NutritionTargetSchedule", scheduleId, baseVersion,
                    new { nutritionTargetScheduleId = scheduleId, baseVersion, versions }),
                TestContext.CancellationToken);
        }
    }

    private static JsonElement DerivationWithSmallNumber(string number, int textLength) =>
        JsonSerializer.Deserialize<JsonElement>($$"""{"n":{{number}},"x":"{{new string('a', textLength)}}"}""");

    private static object CalculatedVersion(Guid id, DateOnly from, DateOnly? until, JsonElement derivation) =>
        new { targetVersionId = id, name = "Berechnet", category = "Cut", inputMode = "Grams", effectiveFrom = from, effectiveUntil = until, kilocalories = 2100m, proteinGrams = 160m, carbohydrateGrams = 220m, fatGrams = 65m, origin = "Calculated", algorithmVersion = "kcal-calc-v1", reason = "Erhaltung", derivation };

    private static object ManualVersion(Guid id, DateOnly from, DateOnly? until) =>
        new { targetVersionId = id, name = "Ziel", category = "Custom", inputMode = "Grams", effectiveFrom = from, effectiveUntil = until, kilocalories = 2500m, proteinGrams = 180m, carbohydrateGrams = 260m, fatGrams = 80m, origin = "Manual" };

    private static SyncMutationProcessor Processor(AppDbContext context, Guid userId)
    {
        var user = new UserContext(userId);
        return new SyncMutationProcessor(context, user, new SyncMutationExecutor(context, user, TimeProvider.System), TimeProvider.System);
    }

    private static ProcessSyncMutationCommand Command(
        Guid mutationId,
        Guid clientId,
        long sequence,
        string operation,
        Guid dayId,
        long baseVersion,
        object payload,
        Guid? dependsOn = null) => new(
            mutationId,
            new CanonicalMutationContent(
                2,
                clientId,
                sequence,
                operation,
                [new CanonicalResourceVersion("NutritionDay", dayId, baseVersion)],
                dependsOn,
                JsonSerializer.SerializeToElement(payload, JsonOptions)));

    private static ProcessSyncMutationCommand SmartCommand(
        Guid mutationId,
        Guid clientId,
        long sequence,
        string operation,
        string resourceType,
        Guid resourceId,
        long baseVersion,
        object payload) => new(
            mutationId,
            new CanonicalMutationContent(
                2,
                clientId,
                sequence,
                operation,
                [new CanonicalResourceVersion(resourceType, resourceId, baseVersion)],
                null,
                JsonSerializer.SerializeToElement(payload, JsonOptions)));

    private static async Task RegisterAsync(string connectionString, Guid userId, Guid clientId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        context.SyncClients.Add(new SyncClient
        {
            Id = clientId,
            DisplayName = "Nutrition test",
            ProtocolVersion = 2,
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

    public TestContext TestContext { get; set; } = null!;
}
