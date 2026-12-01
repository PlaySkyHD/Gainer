using Gainer.Core.Memory;
using Gainer.Core.Security;
using Gainer.Infrastructure.Memory;
using Gainer.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace Gainer.IntegrationTests;

/// <summary>The user memory through its interface, against Postgres, with two users.</summary>
[TestClass]
public sealed class UserMemoryTests
{
    public TestContext TestContext { get; set; } = null!;

    [TestMethod]
    public async Task SaveNormalizesTextKeepsOneEntryPerTextAndReplacesOnlyTheShownVersion()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        var time = new ManualTimeProvider();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        IUserMemory memory = new UserMemoryStore(context, new TestUserContext(user), time);
        CancellationToken token = TestContext.CancellationToken;

        UserMemorySaveResult created = await memory.SaveAsync(
            UserMemoryCategory.Equipment, "  Kurzhanteln\n bis   24 kg ", cancellationToken: token);
        Assert.AreEqual(UserMemorySaveOutcome.Created, created.Outcome);
        Assert.AreEqual("Kurzhanteln bis 24 kg", created.Item.Text);
        Assert.AreEqual(1, created.Item.Version);

        UserMemorySaveResult again = await memory.SaveAsync(
            UserMemoryCategory.Other, "KURZHANTELN BIS 24 KG", cancellationToken: token);
        Assert.AreEqual(UserMemorySaveOutcome.Unchanged, again.Outcome);
        Assert.AreEqual(created.Item.Id, again.Item.Id);
        Assert.AreEqual(UserMemoryCategory.Equipment, again.Item.Category);

        time.Advance(TimeSpan.FromMinutes(1));
        UserMemorySaveResult replaced = await memory.SaveAsync(
            UserMemoryCategory.Equipment, "Kurzhanteln bis 32 kg", created.Item.Id, created.Item.Version, token);
        Assert.AreEqual(UserMemorySaveOutcome.Updated, replaced.Outcome);
        Assert.AreEqual(2, replaced.Item.Version);
        Assert.AreEqual(created.Item.CreatedAtUtc, replaced.Item.CreatedAtUtc);
        Assert.IsGreaterThan(created.Item.UpdatedAtUtc, replaced.Item.UpdatedAtUtc);

        UserMemoryException stale = await Assert.ThrowsAsync<UserMemoryException>(() => memory.SaveAsync(
            UserMemoryCategory.Equipment, "Kurzhanteln bis 40 kg", created.Item.Id, created.Item.Version, token));
        Assert.AreEqual(UserMemoryException.Conflict, stale.Code);

        UserMemorySaveResult other = await memory.SaveAsync(UserMemoryCategory.Sport, "Fußball dienstags", cancellationToken: token);
        UserMemoryException duplicate = await Assert.ThrowsAsync<UserMemoryException>(() => memory.SaveAsync(
            UserMemoryCategory.Sport, "kurzhanteln bis 32 kg", other.Item.Id, other.Item.Version, token));
        Assert.AreEqual(UserMemoryException.Duplicate, duplicate.Code);

        UserMemoryException invalid = await Assert.ThrowsAsync<UserMemoryException>(() =>
            memory.SaveAsync(UserMemoryCategory.Other, new string('x', UserMemoryRules.MaxTextLength + 1), cancellationToken: token));
        Assert.AreEqual(UserMemoryException.Invalid, invalid.Code);
        await Assert.ThrowsAsync<UserMemoryException>(() => memory.SaveAsync(UserMemoryCategory.Other, " \n ", cancellationToken: token));

        IReadOnlyList<UserMemoryItem> sport = await memory.ListAsync(UserMemoryCategory.Sport, token);
        Assert.AreEqual(other.Item.Id, sport.Single().Id);

        UserMemoryException staleDelete = await Assert.ThrowsAsync<UserMemoryException>(() =>
            memory.DeleteAsync(other.Item.Id, other.Item.Version + 1, token));
        Assert.AreEqual(UserMemoryException.Conflict, staleDelete.Code);
        await memory.DeleteAsync(other.Item.Id, other.Item.Version, token);
        UserMemoryException gone = await Assert.ThrowsAsync<UserMemoryException>(() =>
            memory.DeleteAsync(other.Item.Id, other.Item.Version, token));
        Assert.AreEqual(UserMemoryException.NotFound, gone.Code);
        Assert.HasCount(1, await memory.ListAsync(cancellationToken: token));
    }

    [TestMethod]
    public async Task OtherUsersEntriesAreInvisibleAndCannotBeChanged()
    {
        (string connectionString, Guid owner, Guid other) = await CreateDatabaseAsync();
        CancellationToken token = TestContext.CancellationToken;
        UserMemoryItem foreign;
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, other))
        {
            foreign = (await new UserMemoryStore(context, new TestUserContext(other), TimeProvider.System)
                .SaveAsync(UserMemoryCategory.Health, "Fremde Schulter", cancellationToken: token)).Item;
        }

        await using AppDbContext own = PostgreSqlTestFixture.CreateContext(connectionString, owner);
        IUserMemory memory = new UserMemoryStore(own, new TestUserContext(owner), TimeProvider.System);
        await memory.SaveAsync(UserMemoryCategory.Health, "Fremde Schulter", cancellationToken: token);

        IReadOnlyList<UserMemoryItem> listed = await memory.ListAsync(cancellationToken: token);
        Assert.HasCount(1, listed);
        Assert.AreNotEqual(foreign.Id, listed[0].Id);
        UserMemoryException replace = await Assert.ThrowsAsync<UserMemoryException>(() => memory.SaveAsync(
            UserMemoryCategory.Health, "Gekapert", foreign.Id, foreign.Version, token));
        Assert.AreEqual(UserMemoryException.NotFound, replace.Code);
        UserMemoryException delete = await Assert.ThrowsAsync<UserMemoryException>(() =>
            memory.DeleteAsync(foreign.Id, foreign.Version, token));
        Assert.AreEqual(UserMemoryException.NotFound, delete.Code);

        await using AppDbContext check = PostgreSqlTestFixture.CreateContext(connectionString, other);
        Assert.AreEqual("Fremde Schulter", (await check.UserMemoryEntries.SingleAsync(token)).Text);
        Assert.ThrowsExactly<UserIsolationViolationException>(() =>
            new UserMemoryStore(own, new TestUserContext(null), TimeProvider.System)
                .ListAsync(cancellationToken: token).GetAwaiter().GetResult());
    }

    [TestMethod]
    public async Task ChangingFactsBecomeDueForReviewAfterTwelveWeeksStableFactsNever()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        var time = new ManualTimeProvider();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        IUserMemory memory = new UserMemoryStore(context, new TestUserContext(user), time);
        CancellationToken token = TestContext.CancellationToken;
        UserMemorySaveResult days = await memory.SaveAsync(UserMemoryCategory.Availability, "3 Tage à 60 Minuten", cancellationToken: token);
        await memory.SaveAsync(UserMemoryCategory.Nutrition, "Vegetarisch", cancellationToken: token);

        time.Advance(UserMemoryRules.ReviewAfter - TimeSpan.FromMinutes(1));
        Assert.IsFalse((await memory.ListAsync(cancellationToken: token)).Any(item => item.ReviewDue));

        time.Advance(TimeSpan.FromMinutes(1));
        IReadOnlyList<UserMemoryItem> due = await memory.ListAsync(cancellationToken: token);
        Assert.IsTrue(due.Single(item => item.Category == UserMemoryCategory.Availability).ReviewDue);
        Assert.IsFalse(due.Single(item => item.Category == UserMemoryCategory.Nutrition).ReviewDue);

        // The user confirms the fact still holds: the same text again starts the interval anew.
        UserMemorySaveResult confirmed = await memory.SaveAsync(
            UserMemoryCategory.Availability, "3 Tage à 60 Minuten", days.Item.Id, days.Item.Version, token);
        Assert.AreEqual(UserMemorySaveOutcome.Updated, confirmed.Outcome);
        Assert.IsFalse(confirmed.Item.ReviewDue);
        Assert.AreEqual(days.Item.Version + 1, confirmed.Item.Version);

        // Without a due review, the same text again changes nothing.
        UserMemorySaveResult again = await memory.SaveAsync(
            UserMemoryCategory.Availability, "3 Tage à 60 Minuten", days.Item.Id, confirmed.Item.Version, token);
        Assert.AreEqual(UserMemorySaveOutcome.Unchanged, again.Outcome);
        Assert.AreEqual(confirmed.Item.Version, again.Item.Version);

        // A changed fact also starts the interval anew.
        time.Advance(UserMemoryRules.ReviewAfter);
        UserMemorySaveResult renewed = await memory.SaveAsync(
            UserMemoryCategory.Availability, "4 Tage à 60 Minuten", days.Item.Id, again.Item.Version, token);
        Assert.IsFalse(renewed.Item.ReviewDue);
    }

    [TestMethod]
    public async Task TheLimitPerUserHoldsAndAnExistingTextStillAnswers()
    {
        (string connectionString, Guid user, Guid other) = await CreateDatabaseAsync();
        CancellationToken token = TestContext.CancellationToken;
        await using (AppDbContext seed = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            DateTime now = DateTime.UtcNow;
            seed.UserMemoryEntries.AddRange(Enumerable.Range(0, UserMemoryRules.MaxEntriesPerUser).Select(index =>
                new UserMemoryEntry
                {
                    Id = Guid.NewGuid(),
                    Category = UserMemoryCategory.Other,
                    Text = $"Fakt {index}",
                    CreatedAtUtc = now,
                    UpdatedAtUtc = now,
                    Version = 1,
                }));
            await seed.SaveChangesAsync(token);
        }

        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        IUserMemory memory = new UserMemoryStore(context, new TestUserContext(user), TimeProvider.System);
        UserMemoryException full = await Assert.ThrowsAsync<UserMemoryException>(() =>
            memory.SaveAsync(UserMemoryCategory.Other, "Noch ein Fakt", cancellationToken: token));
        Assert.AreEqual(UserMemoryException.LimitReached, full.Code);
        Assert.AreEqual(
            UserMemorySaveOutcome.Unchanged,
            (await memory.SaveAsync(UserMemoryCategory.Other, "fakt 7", cancellationToken: token)).Outcome);

        // The limit counts per user.
        await using AppDbContext otherContext = PostgreSqlTestFixture.CreateContext(connectionString, other);
        Assert.AreEqual(UserMemorySaveOutcome.Created, (await new UserMemoryStore(
                otherContext, new TestUserContext(other), TimeProvider.System)
            .SaveAsync(UserMemoryCategory.Other, "Noch ein Fakt", cancellationToken: token)).Outcome);
    }

    [TestMethod]
    public async Task DeletingTheAccountDeletesItsMemoryOnly()
    {
        (string connectionString, Guid user, Guid other) = await CreateDatabaseAsync();
        CancellationToken token = TestContext.CancellationToken;
        foreach (Guid id in new[] { user, other })
        {
            await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, id);
            await new UserMemoryStore(context, new TestUserContext(id), TimeProvider.System)
                .SaveAsync(UserMemoryCategory.Goal, "Halbmarathon unter 2 Stunden", cancellationToken: token);
        }

        await using (AppDbContext admin = PostgreSqlTestFixture.CreateContext(connectionString))
        {
            admin.Users.Remove(await admin.Users.SingleAsync(item => item.Id == user, token));
            await admin.SaveChangesAsync(token);
        }

        await using AppDbContext deleted = PostgreSqlTestFixture.CreateContext(connectionString, user);
        Assert.AreEqual(0, await deleted.UserMemoryEntries.IgnoreQueryFilters().CountAsync(item => item.UserId == user, token));
        await using AppDbContext kept = PostgreSqlTestFixture.CreateContext(connectionString, other);
        Assert.AreEqual(1, await kept.UserMemoryEntries.CountAsync(token));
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
        EmailConfirmed = true,
        IsActive = true,
        SecurityStamp = Guid.NewGuid().ToString("N"),
        ConcurrencyStamp = Guid.NewGuid().ToString("N"),
    };

    private sealed record TestUserContext(Guid? UserId) : IUserContext;

    private sealed class ManualTimeProvider : TimeProvider
    {
        private DateTimeOffset now = new(2026, 11, 30, 12, 0, 0, TimeSpan.Zero);

        public override DateTimeOffset GetUtcNow() => now;

        public void Advance(TimeSpan by) => now += by;
    }
}
