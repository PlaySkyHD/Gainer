using System.Text.Json;
using Gainer.Core.Nutrition;
using Gainer.Core.Security;
using Gainer.Core.Sync;
using Gainer.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Migrations;
using Microsoft.Extensions.DependencyInjection;

namespace Gainer.IntegrationTests;

[TestClass]
public sealed class NutritionEntryTimeMigrationTests
{
    private const string PreviousMigration = "20261205114353_AddHealthConsents";
    private static readonly string[] MealDefaults = ["08:00", "12:00", "19:00", "15:00"];

    public TestContext TestContext { get; set; } = null!;

    [TestMethod]
    public async Task AddNutritionEntryTimeFillsMealDefaultsAndRepublishesSyncedDaysPerUser()
    {
        string connectionString = await PostgreSqlTestFixture.CreateEmptyDatabaseAsync();
        Guid userA = Guid.NewGuid();
        Guid userB = Guid.NewGuid();
        Guid syncedDay = Guid.NewGuid();
        Guid unsyncedDay = Guid.NewGuid();
        Guid otherUserDay = Guid.NewGuid();
        Guid[] entryIds = [Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid()];
        string[] meals = ["Breakfast", "Lunch", "Dinner", "Snacks"];

        await using (AppDbContext previous = PostgreSqlTestFixture.CreateContext(connectionString))
        {
            await ((IInfrastructure<IServiceProvider>)previous).Instance.GetRequiredService<IMigrator>()
                .MigrateAsync(PreviousMigration, TestContext.CancellationToken);
            previous.Users.AddRange(User(userA, "time-a"), User(userB, "time-b"));
            await previous.SaveChangesAsync(TestContext.CancellationToken);
        }

        (Guid, string)[] mealEntries = entryIds.Zip(meals).ToArray();
        await SeedUserAsync(connectionString, userA, revision: 3,
            [(syncedDay, new DateOnly(2026, 12, 1), true, mealEntries), (unsyncedDay, new DateOnly(2026, 12, 2), false, [])]);
        await SeedUserAsync(connectionString, userB, revision: 1,
            [(otherUserDay, new DateOnly(2026, 12, 1), true, [(Guid.NewGuid(), "Dinner")])]);

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString))
        {
            await context.Database.MigrateAsync(TestContext.CancellationToken);
        }

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userA))
        {
            Dictionary<Guid, TimeOnly> times = await context.NutritionEntries
                .ToDictionaryAsync(item => item.Id, item => item.LocalTime, TestContext.CancellationToken);
            Assert.HasCount(4, times);
            Assert.AreEqual(new TimeOnly(8, 0), times[entryIds[0]]);
            Assert.AreEqual(new TimeOnly(12, 0), times[entryIds[1]]);
            Assert.AreEqual(new TimeOnly(19, 0), times[entryIds[2]]);
            Assert.AreEqual(new TimeOnly(15, 0), times[entryIds[3]]);

            SyncChangeFeedPage page = await new SyncChangeFeed(context)
                .GetAsync(3, 200, Gainer.Contracts.Sync.SyncProtocol.CurrentVersion, TestContext.CancellationToken);
            SyncFeedChange change = page.Batches.SelectMany(batch => batch.Changes).Single();
            Assert.AreEqual(syncedDay, change.ResourceId);
            Assert.AreEqual(1, change.Version);
            Assert.AreEqual(4, page.NextCursor);
            string[] localTimes = change.Snapshot!.Value.GetProperty("entries").EnumerateArray()
                .Select(entry => entry.GetProperty("localTime").GetString()!)
                .ToArray();
            Assert.AreSequenceEqual(MealDefaults, localTimes);
            UserSyncState state = await context.UserSyncStates.SingleAsync(TestContext.CancellationToken);
            Assert.AreEqual(4, state.CurrentRevision);
            Assert.AreEqual(1, (await context.NutritionDays.SingleAsync(item => item.Id == syncedDay, TestContext.CancellationToken)).Version);
        }

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userB))
        {
            Assert.AreEqual(new TimeOnly(19, 0), (await context.NutritionEntries.SingleAsync(TestContext.CancellationToken)).LocalTime);
            SyncChangeFeedPage page = await new SyncChangeFeed(context)
                .GetAsync(1, 200, Gainer.Contracts.Sync.SyncProtocol.CurrentVersion, TestContext.CancellationToken);
            SyncFeedChange change = page.Batches.SelectMany(batch => batch.Changes).Single();
            Assert.AreEqual(otherUserDay, change.ResourceId);
            Assert.AreEqual(2, (await context.UserSyncStates.SingleAsync(TestContext.CancellationToken)).CurrentRevision);
        }
    }

    private static AppUser User(Guid id, string name) => new()
    {
        Id = id,
        UserName = $"{name}@example.test",
        NormalizedUserName = $"{name}@EXAMPLE.TEST".ToUpperInvariant(),
        Email = $"{name}@example.test",
        NormalizedEmail = $"{name}@EXAMPLE.TEST".ToUpperInvariant(),
        IsActive = true,
        SecurityStamp = Guid.NewGuid().ToString("N"),
        ConcurrencyStamp = Guid.NewGuid().ToString("N"),
    };

    /// <summary>Days with entries, a sync state at <paramref name="revision"/> and for synced days a feed batch with the day snapshot.</summary>
    private async Task SeedUserAsync(
        string connectionString,
        Guid userId,
        long revision,
        (Guid Id, DateOnly Date, bool Synced, (Guid EntryId, string Meal)[] Entries)[] days)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        Guid clientId = Guid.NewGuid();
        context.SyncClients.Add(new SyncClient
        {
            Id = clientId,
            DisplayName = "Time device",
            ProtocolVersion = 8,
            RegisteredAtUtc = DateTime.UtcNow,
            LastSeenAtUtc = DateTime.UtcNow,
        });
        await context.SaveChangesAsync(TestContext.CancellationToken);
        context.UserSyncStates.Add(new UserSyncState
        {
            CurrentRevision = revision,
            ActiveClientId = clientId,
            UpdatedAtUtc = DateTime.UtcNow,
            Version = 1,
        });
        foreach ((Guid id, DateOnly date, bool synced, (Guid EntryId, string Meal)[] entries) in days)
        {
            context.NutritionDays.Add(new NutritionDay
            {
                Id = id,
                LocalDate = date,
                CreatedAtUtc = DateTime.UtcNow,
                UpdatedAtUtc = DateTime.UtcNow,
                Version = 1,
            });
            if (!synced) continue;
            Guid batchId = Guid.NewGuid();
            context.ChangeBatches.Add(new ChangeBatch { Id = batchId, Revision = revision, CreatedAtUtc = DateTime.UtcNow });
            context.ChangeItems.Add(new ChangeItem
            {
                Id = Guid.NewGuid(),
                BatchId = batchId,
                Position = 0,
                ResourceType = "NutritionDay",
                ResourceId = id,
                ResourceVersion = 1,
                // The day snapshot as the feed stored it before entry times.
                SnapshotJson = JsonSerializer.Serialize(new
                {
                    nutritionDayId = id,
                    localDate = date,
                    entries = entries.Select(item => new { entryId = item.EntryId, meal = item.Meal, position = 0, productName = "Hafer" }),
                    version = 1,
                }),
            });
        }

        await context.SaveChangesAsync(TestContext.CancellationToken);
        foreach ((Guid dayId, _, _, (Guid EntryId, string Meal)[] entries) in days)
        {
            foreach ((Guid entryId, string meal) in entries)
            {
                // Plain SQL: the current model maps LocalTime, which this older schema does not have yet.
                await context.Database.ExecuteSqlInterpolatedAsync(
                    $"""
                    INSERT INTO tracking.nutrition_entries ("Id", "UserId", "NutritionDayId", "Meal", "Position", "ProductName", "AmountGrams", "Kilocalories", "BasisGrams", "KilocaloriesPerBasis", "AmountUnit")
                    VALUES ({entryId}, {userId}, {dayId}, {meal}, {0}, {"Hafer"}, {50m}, {180m}, {100m}, {360m}, {"g"})
                    """,
                    TestContext.CancellationToken);
            }
        }
    }
}
