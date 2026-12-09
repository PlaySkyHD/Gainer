using Gainer.Core.Feedback;
using Gainer.Core.Security;
using Gainer.Infrastructure.Feedback;
using Gainer.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace Gainer.IntegrationTests;

/// <summary>Feedback storage, limits, admin review and retention against Postgres, with two users.</summary>
[TestClass]
public sealed class FeedbackTests
{
    private static readonly string[] RemainingAfterCleanup = ["adopted", "seen"];

    public TestContext TestContext { get; set; } = null!;

    [TestMethod]
    public async Task SubmitStoresTheEntryForTheSessionUserAndValidatesTheText()
    {
        (string connectionString, Guid user, Guid other) = await CreateDatabaseAsync();
        CancellationToken token = TestContext.CancellationToken;
        var time = new ManualTimeProvider();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        var store = new FeedbackStore(context, new TestUserContext(user), time);

        Guid id = await store.SubmitAsync(
            new FeedbackSubmission(FeedbackCategory.Bug, " Training ", "  Absturz beim Speichern\r\nZeile 2 \u0007 ", FeedbackSource.App, "1.4.0 (212)"),
            token);

        FeedbackEntry stored = await context.FeedbackEntries.AsNoTracking().SingleAsync(token);
        Assert.AreEqual(id, stored.Id);
        Assert.AreEqual(user, stored.UserId);
        Assert.AreEqual("Training", stored.Area);
        Assert.AreEqual("Absturz beim Speichern\nZeile 2", stored.Text);
        Assert.AreEqual(FeedbackSource.App, stored.Source);
        Assert.AreEqual("1.4.0 (212)", stored.Client);
        Assert.AreEqual(FeedbackStatus.New, stored.Status);

        foreach (string invalid in new[] { "   ", new string('x', FeedbackRules.MaxTextLength + 1) })
        {
            FeedbackException refused = await Assert.ThrowsAsync<FeedbackException>(() => store.SubmitAsync(
                new FeedbackSubmission(FeedbackCategory.Wish, null, invalid, FeedbackSource.App, null), token));
            Assert.AreEqual(FeedbackException.Invalid, refused.Code);
        }

        await store.SubmitAsync(
            new FeedbackSubmission(FeedbackCategory.Wish, " ", new string('x', FeedbackRules.MaxTextLength), FeedbackSource.App, null),
            token);
        FeedbackException longArea = await Assert.ThrowsAsync<FeedbackException>(() => store.SubmitAsync(
            new FeedbackSubmission(FeedbackCategory.Wish, new string('a', FeedbackRules.MaxAreaLength + 1), "Text", FeedbackSource.App, null),
            token));
        Assert.AreEqual(FeedbackException.Invalid, longArea.Code);

        await using AppDbContext otherContext = PostgreSqlTestFixture.CreateContext(connectionString, other);
        Assert.AreEqual(0, await otherContext.FeedbackEntries.CountAsync(token));
    }

    [TestMethod]
    public async Task TheEleventhFeedbackIn24HoursIsRefusedForThatAccountOnly()
    {
        (string connectionString, Guid user, Guid other) = await CreateDatabaseAsync();
        CancellationToken token = TestContext.CancellationToken;
        var time = new ManualTimeProvider();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        var store = new FeedbackStore(context, new TestUserContext(user), time);
        for (int index = 0; index < FeedbackRules.MaxPerWindow; index++)
        {
            FeedbackSource source = index < 6 ? FeedbackSource.App : FeedbackSource.Mcp;
            await store.SubmitAsync(new FeedbackSubmission(FeedbackCategory.Bug, null, $"Fehler {index}", source, null), token);
            time.Advance(TimeSpan.FromMinutes(10));
        }

        FeedbackException limited = await Assert.ThrowsAsync<FeedbackException>(() => store.SubmitAsync(
            new FeedbackSubmission(FeedbackCategory.Bug, null, "Noch einer", FeedbackSource.Mcp, null), token));
        Assert.AreEqual(FeedbackException.RateLimited, limited.Code);
        Assert.AreEqual(FeedbackRules.MaxPerWindow, await context.FeedbackEntries.CountAsync(token));

        await using (AppDbContext otherContext = PostgreSqlTestFixture.CreateContext(connectionString, other))
        {
            await new FeedbackStore(otherContext, new TestUserContext(other), time).SubmitAsync(
                new FeedbackSubmission(FeedbackCategory.Question, null, "Frage", FeedbackSource.App, null), token);
        }

        // The first entry leaves the sliding window 24 hours after it arrived.
        time.Advance(FeedbackRules.RateWindow - TimeSpan.FromMinutes(101));
        await Assert.ThrowsAsync<FeedbackException>(() => store.SubmitAsync(
            new FeedbackSubmission(FeedbackCategory.Bug, null, "Zu früh", FeedbackSource.App, null), token));
        time.Advance(TimeSpan.FromMinutes(1));
        await store.SubmitAsync(new FeedbackSubmission(FeedbackCategory.Bug, null, "Wieder möglich", FeedbackSource.App, null), token);
    }

    [TestMethod]
    public async Task AdminsSeeFeedbackOfAllAccountsWithEmailAndFinishItOnce()
    {
        (string connectionString, Guid user, Guid other) = await CreateDatabaseAsync();
        CancellationToken token = TestContext.CancellationToken;
        var time = new ManualTimeProvider();
        Guid first = await SubmitAsync(connectionString, user, time, FeedbackCategory.Bug, new string('a', 250));
        time.Advance(TimeSpan.FromMinutes(1));
        Guid second = await SubmitAsync(connectionString, other, time, FeedbackCategory.Wish, "Dunkelmodus");

        // The admin's own context belongs to a third user; the review ignores the user filter on purpose.
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, Guid.NewGuid());
        var review = new FeedbackReviewService(context, time);
        FeedbackList fresh = await review.ListAsync(FeedbackListFilter.New, token);
        Assert.AreEqual(2, fresh.NewCount);
        Assert.AreSequenceEqual([second, first], fresh.Items.Select(item => item.Id).ToArray());
        Assert.AreEqual($"{user:N}@example.test", fresh.Items[1].Email);
        Assert.AreEqual(FeedbackRules.PreviewLength, fresh.Items[1].Preview.Length);

        time.Advance(TimeSpan.FromMinutes(1));
        FeedbackDetail? opened = await review.OpenAsync(first, token);
        Assert.IsNotNull(opened);
        Assert.AreEqual(FeedbackStatus.Seen, opened.Status);
        Assert.AreEqual(250, opened.Text.Length);
        Assert.AreEqual($"{user:N}@example.test", opened.Email);
        Assert.AreEqual(1, (await review.ListAsync(FeedbackListFilter.New, token)).NewCount);
        Assert.AreEqual(first, (await review.ListAsync(FeedbackListFilter.Seen, token)).Items.Single().Id);
        Assert.IsNull(await review.OpenAsync(Guid.NewGuid(), token));

        Assert.AreEqual(FeedbackStatusChange.Changed, await review.FinishAsync(first, FeedbackStatus.Discarded, token));
        Assert.AreEqual(FeedbackStatusChange.Changed, await review.FinishAsync(second, FeedbackStatus.Adopted, token));
        Assert.AreEqual(FeedbackStatusChange.AlreadyFinal, await review.FinishAsync(first, FeedbackStatus.Adopted, token));
        Assert.AreEqual(FeedbackStatusChange.NotFound, await review.FinishAsync(Guid.NewGuid(), FeedbackStatus.Adopted, token));
        FeedbackList done = await review.ListAsync(FeedbackListFilter.Done, token);
        Assert.AreEqual(0, done.NewCount);
        Assert.HasCount(2, done.Items);
        Assert.AreEqual(FeedbackStatus.Discarded, done.Items.Single(item => item.Id == first).Status);
        await Assert.ThrowsAsync<ArgumentOutOfRangeException>(() => review.FinishAsync(first, FeedbackStatus.Seen, token));
    }

    [TestMethod]
    public async Task CleanupDeletesFinishedAfter30DaysAndOpenAfter180Days()
    {
        (string connectionString, Guid user, Guid other) = await CreateDatabaseAsync();
        CancellationToken token = TestContext.CancellationToken;
        var time = new ManualTimeProvider();
        DateTime now = time.GetUtcNow().UtcDateTime;
        await using (AppDbContext seed = PostgreSqlTestFixture.CreateContext(connectionString, user))
        {
            seed.FeedbackEntries.AddRange(
                Entry("discarded", FeedbackStatus.Discarded, now.AddDays(-40), now.AddDays(-31)),
                Entry("adopted", FeedbackStatus.Adopted, now.AddDays(-40), now.AddDays(-29)),
                Entry("new", FeedbackStatus.New, now.AddDays(-181), now.AddDays(-181)),
                Entry("seen", FeedbackStatus.Seen, now.AddDays(-179), now.AddDays(-1)),
                Entry("late adopted", FeedbackStatus.Adopted, now.AddDays(-181), now.AddDays(-1)));
            await seed.SaveChangesAsync(token);
        }

        await using (AppDbContext seed = PostgreSqlTestFixture.CreateContext(connectionString, other))
        {
            seed.FeedbackEntries.Add(Entry("other new", FeedbackStatus.New, now.AddDays(-200), now.AddDays(-200)));
            await seed.SaveChangesAsync(token);
        }

        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString);
        Assert.AreEqual(4, await new FeedbackRetention(context, time).RemoveExpiredAsync(token));
        string[] left = await context.FeedbackEntries.IgnoreQueryFilters().Select(item => item.Text).OrderBy(text => text)
            .ToArrayAsync(token);
        Assert.AreSequenceEqual(RemainingAfterCleanup, left);
    }

    private static FeedbackEntry Entry(string text, FeedbackStatus status, DateTime created, DateTime changed) => new()
    {
        Id = Guid.NewGuid(),
        Category = FeedbackCategory.Bug,
        Text = text,
        Source = FeedbackSource.App,
        Status = status,
        CreatedAtUtc = created,
        StatusChangedAtUtc = changed,
    };

    private async Task<Guid> SubmitAsync(
        string connectionString, Guid user, TimeProvider time, FeedbackCategory category, string text)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        return await new FeedbackStore(context, new TestUserContext(user), time).SubmitAsync(
            new FeedbackSubmission(category, "Training", text, FeedbackSource.App, "1.0 (1)"), TestContext.CancellationToken);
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
