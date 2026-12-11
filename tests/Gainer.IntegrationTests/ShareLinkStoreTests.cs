using Gainer.Core.Security;
using Gainer.Core.Sharing;
using Gainer.Infrastructure.Persistence;
using Gainer.Infrastructure.Sharing;
using Microsoft.EntityFrameworkCore;

namespace Gainer.IntegrationTests;

/// <summary>Storage of share links against Postgres with two users: hash only, limit, expiry, lookup and cleanup.</summary>
[TestClass]
public sealed class ShareLinkStoreTests
{
    public TestContext TestContext { get; set; } = null!;

    [TestMethod]
    public async Task StoreKeepsOnlyTheHashAndEveryAccountSeesAndEndsOnlyItsOwnLinks()
    {
        (string connectionString, Guid user, Guid other) = await CreateDatabaseAsync();
        CancellationToken token = TestContext.CancellationToken;
        var time = new ManualTimeProvider();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        var store = new ShareLinkStore(context, new TestUserContext(user), time);

        CreatedShareLink first = await store.CreateAsync(Draft("Push A", 30), token);
        time.Advance(TimeSpan.FromMinutes(1));
        CreatedShareLink second = await store.CreateAsync(Draft("Tag", null), token);

        Assert.IsTrue(ShareLinkRules.IsWellFormedToken(first.Token));
        Assert.AreEqual(time.GetUtcNow().UtcDateTime.AddMinutes(-1).AddDays(30), first.ExpiresAtUtc);
        ShareLink stored = await context.ShareLinks.AsNoTracking().SingleAsync(link => link.Id == first.Id, token);
        Assert.AreSequenceEqual(ShareLinkRules.HashToken(first.Token), stored.TokenHash);
        string row = await context.Database
            .SqlQuery<string>($"SELECT row_to_json(l)::text AS \"Value\" FROM tracking.share_links l WHERE \"Id\" = {first.Id}")
            .SingleAsync(token);
        Assert.DoesNotContain(first.Token, row);

        IReadOnlyList<ShareLinkSummary> listed = await store.ListAsync(token);
        Assert.AreSequenceEqual(new[] { second.Id, first.Id }, listed.Select(link => link.Id).ToArray());
        Assert.AreEqual("Push A", listed[1].Title);

        await using AppDbContext otherContext = PostgreSqlTestFixture.CreateContext(connectionString, other);
        var otherStore = new ShareLinkStore(otherContext, new TestUserContext(other), time);
        Assert.IsEmpty(await otherStore.ListAsync(token));
        Assert.IsNull(await otherStore.FindAsync(first.Id, token));
        Assert.IsFalse(await otherStore.RevokeAsync(first.Id, token));

        var lookup = new SharedPageLookup(otherContext, time);
        SharedPage? page = await lookup.FindAsync(first.Token, token);
        Assert.IsNotNull(page);
        using (System.Text.Json.JsonDocument snapshot = System.Text.Json.JsonDocument.Parse(page.Snapshot))
        {
            Assert.AreEqual("Push A", snapshot.RootElement.GetProperty("title").GetString());
        }

        Assert.IsNull(await lookup.FindAsync(ShareLinkRules.NewToken(), token));
        Assert.IsNull(await lookup.FindAsync("kurz", token));
        Assert.IsNull(await lookup.FindAsync(null, token));

        Assert.IsTrue(await store.RevokeAsync(first.Id, token));
        Assert.IsNull(await lookup.FindAsync(first.Token, token));
        Assert.IsFalse(await store.RevokeAsync(first.Id, token));
        Assert.IsNotNull(await lookup.FindAsync(second.Token, token));
    }

    [TestMethod]
    public async Task FiftyActiveLinksAreTheLimitAndExpiredLinksDoNotCount()
    {
        (string connectionString, Guid user, Guid other) = await CreateDatabaseAsync();
        CancellationToken token = TestContext.CancellationToken;
        var time = new ManualTimeProvider();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        var store = new ShareLinkStore(context, new TestUserContext(user), time);
        await store.CreateAsync(Draft("Kurz", 7), token);
        for (int index = 1; index < ShareLinkRules.MaxActiveLinks; index++)
        {
            await store.CreateAsync(Draft($"Link {index}", 30), token);
        }

        ShareLinkException refused = await Assert.ThrowsAsync<ShareLinkException>(() => store.CreateAsync(Draft("Zu viel", 30), token));
        Assert.AreEqual(ShareLinkException.LimitReached, refused.Code);

        // The other account has its own limit.
        await using (AppDbContext otherContext = PostgreSqlTestFixture.CreateContext(connectionString, other))
        {
            await new ShareLinkStore(otherContext, new TestUserContext(other), time).CreateAsync(Draft("Fremd", 7), token);
        }

        time.Advance(TimeSpan.FromDays(7));
        await store.CreateAsync(Draft("Wieder möglich", 30), token);
        Assert.HasCount(ShareLinkRules.MaxActiveLinks, await store.ListAsync(token));
    }

    [TestMethod]
    public async Task ExpiredLinksAndLinksOfInactiveAccountsAreGoneAndCleanupDeletesOnlyExpiredOnes()
    {
        (string connectionString, Guid user, Guid other) = await CreateDatabaseAsync();
        CancellationToken token = TestContext.CancellationToken;
        var time = new ManualTimeProvider();
        CreatedShareLink expiring;
        CreatedShareLink lasting;
        CreatedShareLink foreign;
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            var store = new ShareLinkStore(context, new TestUserContext(user), time);
            expiring = await store.CreateAsync(Draft("Sieben Tage", 7), token);
            lasting = await store.CreateAsync(Draft("Bis beendet", null), token);
        }

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, other))
        {
            foreign = await new ShareLinkStore(context, new TestUserContext(other), time).CreateAsync(Draft("Fremd", 7), token);
        }

        await using AppDbContext anonymous = PostgreSqlTestFixture.CreateContext(connectionString, Guid.NewGuid());
        var lookup = new SharedPageLookup(anonymous, time);
        time.Advance(TimeSpan.FromDays(7).Subtract(TimeSpan.FromSeconds(1)));
        Assert.IsNotNull(await lookup.FindAsync(expiring.Token, token));
        time.Advance(TimeSpan.FromSeconds(1));
        Assert.IsNull(await lookup.FindAsync(expiring.Token, token));
        Assert.IsNotNull(await lookup.FindAsync(lasting.Token, token));

        await anonymous.Users.Where(item => item.Id == user)
            .ExecuteUpdateAsync(update => update.SetProperty(item => item.IsActive, false), token);
        Assert.IsNull(await lookup.FindAsync(lasting.Token, token));

        Assert.AreEqual(2, await new ShareLinkRetention(anonymous, time).RemoveExpiredAsync(token));
        Guid[] left = await anonymous.ShareLinks.IgnoreQueryFilters().Select(link => link.Id).ToArrayAsync(token);
        Assert.AreSequenceEqual(new[] { lasting.Id }, left);
        Assert.AreNotEqual(foreign.Id, left[0]);
    }

    [TestMethod]
    public async Task DatabaseKeepsWeeksOnMondaysMonthsOnFirstDaysAndPeriodsWithoutNotesOrHeartRate()
    {
        (string connectionString, Guid user, _) = await CreateDatabaseAsync();
        CancellationToken token = TestContext.CancellationToken;
        ShareLinkInclude meals = new(false, true, true);
        ShareLinkInclude notes = new(true, false, false);
        ShareLinkInclude heartRate = new(false, false, false, HeartRate: true);
        (ShareLinkTarget Target, ShareLinkInclude Include)[] refused =
        [
            (new ShareLinkTarget(ShareLinkKind.Week, null, new DateOnly(2026, 12, 1)), meals),
            (new ShareLinkTarget(ShareLinkKind.Month, null, new DateOnly(2026, 11, 2)), meals),
            (new ShareLinkTarget(ShareLinkKind.Week, null, new DateOnly(2026, 11, 30)), notes),
            (new ShareLinkTarget(ShareLinkKind.Month, null, new DateOnly(2026, 11, 1)), notes),
            (new ShareLinkTarget(ShareLinkKind.Month, Guid.NewGuid(), new DateOnly(2026, 11, 1)), meals),
            (new ShareLinkTarget(ShareLinkKind.Week, null, new DateOnly(2026, 11, 30)), heartRate),
            (new ShareLinkTarget(ShareLinkKind.Month, null, new DateOnly(2026, 11, 1)), heartRate),
        ];
        foreach ((ShareLinkTarget target, ShareLinkInclude include) in refused)
        {
            await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
            var store = new ShareLinkStore(context, new TestUserContext(user), new ManualTimeProvider());
            await Assert.ThrowsAsync<DbUpdateException>(
                () => store.CreateAsync(new ShareLinkDraft(new ValidShareLinkRequest(target, include, 7, null), "Zeitraum", "{}"), token),
                target.ToString());
        }

        await using AppDbContext valid = PostgreSqlTestFixture.CreateContext(connectionString, user);
        var validStore = new ShareLinkStore(valid, new TestUserContext(user), new ManualTimeProvider());
        await validStore.CreateAsync(new ShareLinkDraft(new ValidShareLinkRequest(
            new ShareLinkTarget(ShareLinkKind.Week, null, new DateOnly(2026, 11, 30)), meals, 7, null), "KW 49", "{}"), token);
        await validStore.CreateAsync(new ShareLinkDraft(new ValidShareLinkRequest(
            new ShareLinkTarget(ShareLinkKind.Month, null, new DateOnly(2026, 11, 1)), meals, 7, null), "November", "{}"), token);
        CreatedShareLink day = await validStore.CreateAsync(new ShareLinkDraft(new ValidShareLinkRequest(
            new ShareLinkTarget(ShareLinkKind.Day, null, new DateOnly(2026, 11, 29)), heartRate, 7, null), "Tag", "{}"), token);
        Assert.AreEqual(3, await valid.ShareLinks.CountAsync(token));
        Assert.AreEqual(heartRate, (await validStore.FindAsync(day.Id, token))!.Include);
        Assert.IsTrue((await validStore.ListAsync(token)).Single(link => link.Id == day.Id).Include.HeartRate);
    }

    private static ShareLinkDraft Draft(string title, int? expiresInDays) => new(
        new ValidShareLinkRequest(
            new ShareLinkTarget(ShareLinkKind.Day, null, new DateOnly(2026, 11, 29)),
            new ShareLinkInclude(false, false, true),
            expiresInDays,
            null),
        title,
        $"{{\"title\":\"{title}\"}}");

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
