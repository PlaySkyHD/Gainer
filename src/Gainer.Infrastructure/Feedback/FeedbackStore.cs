using Gainer.Core.Feedback;
using Gainer.Core.Security;
using Gainer.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Storage;

namespace Gainer.Infrastructure.Feedback;

/// <summary>Stores feedback of the session's user; the query filter limits the rate count to that user.</summary>
public sealed class FeedbackStore(AppDbContext context, IUserContext userContext, TimeProvider timeProvider)
    : IFeedbackService
{
    /// <summary>Second key of the per-user advisory lock, so it cannot collide with other lock users.</summary>
    private const int LockNamespace = 130;

    public async Task<Guid> SubmitAsync(FeedbackSubmission submission, CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(submission);
        Guid userId = userContext.UserId ?? throw new UserIsolationViolationException();
        if (!Enum.IsDefined(submission.Category) || !Enum.IsDefined(submission.Source))
        {
            throw new FeedbackException(FeedbackException.Invalid, "The feedback category is unknown.");
        }

        string text = FeedbackRules.RequireValidText(submission.Text);
        string? area = FeedbackRules.OptionalLine(submission.Area, FeedbackRules.MaxAreaLength, "area");
        string? client = FeedbackRules.OptionalLine(submission.Client, FeedbackRules.MaxClientLength, "client");

        // Serializes submissions per user so parallel calls cannot pass the limit together.
        await using IDbContextTransaction transaction = await context.Database.BeginTransactionAsync(cancellationToken);
        await context.Database.ExecuteSqlInterpolatedAsync(
            $"SELECT pg_advisory_xact_lock({LockNamespace}, {userId.GetHashCode()})", cancellationToken);
        DateTime now = timeProvider.GetUtcNow().UtcDateTime;
        DateTime windowStart = now - FeedbackRules.RateWindow;
        int recent = await context.FeedbackEntries
            .CountAsync(item => item.CreatedAtUtc > windowStart, cancellationToken);
        if (recent >= FeedbackRules.MaxPerWindow)
        {
            throw new FeedbackException(
                FeedbackException.RateLimited,
                $"At most {FeedbackRules.MaxPerWindow} feedback entries per 24 hours.");
        }

        var entry = new FeedbackEntry
        {
            Id = Guid.NewGuid(),
            Category = submission.Category,
            Area = area,
            Text = text,
            Source = submission.Source,
            Client = client,
            Status = FeedbackStatus.New,
            CreatedAtUtc = now,
            StatusChangedAtUtc = now,
        };
        context.FeedbackEntries.Add(entry);
        await context.SaveChangesAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);
        return entry.Id;
    }
}

/// <summary>
/// Admin access across accounts on purpose: only the feedback and the sender's email leave these queries. Status
/// changes run as set-based updates, so the ownership interceptor never sees another user's row as tracked change.
/// </summary>
public sealed class FeedbackReviewService(AppDbContext context, TimeProvider timeProvider) : IFeedbackReviewService
{
    public async Task<FeedbackList> ListAsync(
        FeedbackListFilter filter, CancellationToken cancellationToken = default)
    {
        IQueryable<FeedbackEntry> entries = AllFeedback();
        entries = filter switch
        {
            FeedbackListFilter.New => entries.Where(item => item.Status == FeedbackStatus.New),
            FeedbackListFilter.Seen => entries.Where(item => item.Status == FeedbackStatus.Seen),
            _ => entries.Where(item =>
                item.Status == FeedbackStatus.Adopted || item.Status == FeedbackStatus.Discarded),
        };
        var rows = await (
                from item in entries
                join user in context.Users.AsNoTracking() on item.UserId equals user.Id
                orderby item.CreatedAtUtc descending, item.Id
                select new
                {
                    item.Id,
                    item.Category,
                    item.Area,
                    item.Source,
                    item.Client,
                    item.CreatedAtUtc,
                    item.Status,
                    Email = user.Email ?? user.UserName ?? string.Empty,
                    item.Text,
                })
            .ToListAsync(cancellationToken);
        int newCount = await AllFeedback().CountAsync(item => item.Status == FeedbackStatus.New, cancellationToken);
        return new FeedbackList(
            newCount,
            rows.Select(row => new FeedbackSummary(
                row.Id,
                row.Category,
                row.Area,
                row.Source,
                row.Client,
                Utc(row.CreatedAtUtc),
                row.Status,
                row.Email,
                FeedbackRules.Preview(row.Text))).ToList());
    }

    public async Task<FeedbackDetail?> OpenAsync(Guid id, CancellationToken cancellationToken = default)
    {
        DateTime now = timeProvider.GetUtcNow().UtcDateTime;
        await AllFeedback()
            .Where(item => item.Id == id && item.Status == FeedbackStatus.New)
            .ExecuteUpdateAsync(
                setters => setters
                    .SetProperty(item => item.Status, FeedbackStatus.Seen)
                    .SetProperty(item => item.StatusChangedAtUtc, now),
                cancellationToken);
        var row = await (
                from item in AllFeedback()
                join user in context.Users.AsNoTracking() on item.UserId equals user.Id
                where item.Id == id
                select new { Item = item, Email = user.Email ?? user.UserName ?? string.Empty })
            .SingleOrDefaultAsync(cancellationToken);
        if (row is null)
        {
            return null;
        }

        FeedbackEntry entry = row.Item;
        return new FeedbackDetail(
            entry.Id,
            entry.Category,
            entry.Area,
            entry.Source,
            entry.Client,
            Utc(entry.CreatedAtUtc),
            Utc(entry.StatusChangedAtUtc),
            entry.Status,
            row.Email,
            entry.Text);
    }

    public async Task<FeedbackStatusChange> FinishAsync(
        Guid id, FeedbackStatus status, CancellationToken cancellationToken = default)
    {
        if (status is not (FeedbackStatus.Adopted or FeedbackStatus.Discarded))
        {
            throw new ArgumentOutOfRangeException(nameof(status), "Only adopted or discarded finish a feedback.");
        }

        DateTime now = timeProvider.GetUtcNow().UtcDateTime;
        int changed = await AllFeedback()
            .Where(item => item.Id == id &&
                (item.Status == FeedbackStatus.New || item.Status == FeedbackStatus.Seen))
            .ExecuteUpdateAsync(
                setters => setters
                    .SetProperty(item => item.Status, status)
                    .SetProperty(item => item.StatusChangedAtUtc, now),
                cancellationToken);
        if (changed > 0)
        {
            return FeedbackStatusChange.Changed;
        }

        bool exists = await AllFeedback().AnyAsync(item => item.Id == id, cancellationToken);
        return exists ? FeedbackStatusChange.AlreadyFinal : FeedbackStatusChange.NotFound;
    }

    private IQueryable<FeedbackEntry> AllFeedback() => context.FeedbackEntries.AsNoTracking().IgnoreQueryFilters();

    private static DateTime Utc(DateTime value) => DateTime.SpecifyKind(value, DateTimeKind.Utc);
}

/// <summary>Deletes finished feedback after 30 days and any feedback 180 days after it arrived, across accounts.</summary>
public sealed class FeedbackRetention(AppDbContext context, TimeProvider timeProvider) : IFeedbackRetention
{
    public async Task<int> RemoveExpiredAsync(CancellationToken cancellationToken = default)
    {
        DateTime now = timeProvider.GetUtcNow().UtcDateTime;
        DateTime finishedBefore = now - FeedbackRules.FinishedRetention;
        DateTime arrivedBefore = now - FeedbackRules.OpenRetention;
        return await context.FeedbackEntries
            .IgnoreQueryFilters()
            .Where(item =>
                ((item.Status == FeedbackStatus.Adopted || item.Status == FeedbackStatus.Discarded) &&
                    item.StatusChangedAtUtc < finishedBefore) ||
                ((item.Status == FeedbackStatus.New || item.Status == FeedbackStatus.Seen) &&
                    item.CreatedAtUtc < arrivedBefore))
            .ExecuteDeleteAsync(cancellationToken);
    }
}
