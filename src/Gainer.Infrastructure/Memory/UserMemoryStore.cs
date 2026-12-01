using Gainer.Core.Memory;
using Gainer.Core.Security;
using Gainer.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Storage;

namespace Gainer.Infrastructure.Memory;

/// <summary>Postgres adapter of the user memory; the query filter hides every other user.</summary>
public sealed class UserMemoryStore(AppDbContext context, IUserContext userContext, TimeProvider timeProvider)
    : IUserMemory
{
    /// <summary>Second key of the per-user advisory lock, so it cannot collide with other lock users.</summary>
    private const int LockNamespace = 120;

    public async Task<IReadOnlyList<UserMemoryItem>> ListAsync(
        UserMemoryCategory? category = null, CancellationToken cancellationToken = default)
    {
        _ = CurrentUserId();
        IQueryable<UserMemoryEntry> entries = context.UserMemoryEntries.AsNoTracking();
        if (category is { } only)
        {
            entries = entries.Where(item => item.Category == only);
        }

        List<UserMemoryEntry> list = await entries.ToListAsync(cancellationToken);
        DateTime now = Now();
        return list
            .OrderBy(item => item.Category)
            .ThenBy(item => item.CreatedAtUtc)
            .ThenBy(item => item.Id)
            .Select(item => ToItem(item, now))
            .ToList();
    }

    public async Task<UserMemorySaveResult> SaveAsync(
        UserMemoryCategory category,
        string text,
        Guid? id = null,
        long? baseVersion = null,
        CancellationToken cancellationToken = default)
    {
        string normalized = UserMemoryRules.RequireValidText(text);
        if (!Enum.IsDefined(category))
        {
            throw new UserMemoryException(UserMemoryException.Invalid, "The memory category is unknown.");
        }

        await using IDbContextTransaction transaction = await LockAsync(cancellationToken);
        List<UserMemoryEntry> existing = await context.UserMemoryEntries.ToListAsync(cancellationToken);
        UserMemorySaveResult result = id is { } entryId
            ? Replace(existing, entryId, category, normalized, baseVersion)
            : Add(existing, category, normalized);
        try
        {
            await context.SaveChangesAsync(cancellationToken);
        }
        catch (DbUpdateConcurrencyException)
        {
            // Deleted or changed outside the lock (delete does not take it) between reading and saving.
            throw Conflict();
        }

        await transaction.CommitAsync(cancellationToken);
        return result;
    }

    public async Task DeleteAsync(Guid id, long baseVersion, CancellationToken cancellationToken = default)
    {
        _ = CurrentUserId();
        int deleted = await context.UserMemoryEntries
            .Where(item => item.Id == id && item.Version == baseVersion)
            .ExecuteDeleteAsync(cancellationToken);
        if (deleted == 0)
        {
            bool exists = await context.UserMemoryEntries.AnyAsync(item => item.Id == id, cancellationToken);
            throw exists ? Conflict() : NotFound();
        }
    }

    private UserMemorySaveResult Add(List<UserMemoryEntry> existing, UserMemoryCategory category, string text)
    {
        string key = UserMemoryRules.DuplicateKey(text);
        DateTime now = Now();
        if (existing.FirstOrDefault(item => UserMemoryRules.DuplicateKey(item.Text) == key) is { } duplicate)
        {
            return new UserMemorySaveResult(ToItem(duplicate, now), UserMemorySaveOutcome.Unchanged);
        }

        if (existing.Count >= UserMemoryRules.MaxEntriesPerUser)
        {
            throw new UserMemoryException(UserMemoryException.LimitReached,
                $"The memory is full ({UserMemoryRules.MaxEntriesPerUser} entries). Delete or merge entries first.");
        }

        var entry = new UserMemoryEntry
        {
            Id = Guid.NewGuid(),
            Category = category,
            Text = text,
            CreatedAtUtc = now,
            UpdatedAtUtc = now,
            Version = 1,
        };
        context.UserMemoryEntries.Add(entry);
        return new UserMemorySaveResult(ToItem(entry, now), UserMemorySaveOutcome.Created);
    }

    private UserMemorySaveResult Replace(
        List<UserMemoryEntry> existing, Guid id, UserMemoryCategory category, string text, long? baseVersion)
    {
        UserMemoryEntry entry = existing.SingleOrDefault(item => item.Id == id) ?? throw NotFound();
        if (baseVersion is { } expected && entry.Version != expected)
        {
            throw Conflict();
        }

        string key = UserMemoryRules.DuplicateKey(text);
        if (existing.Any(item => item.Id != id && UserMemoryRules.DuplicateKey(item.Text) == key))
        {
            throw new UserMemoryException(UserMemoryException.Duplicate, "Another entry already has this text.");
        }

        DateTime now = Now();
        if (entry.Category == category && entry.Text == text && !ToItem(entry, now).ReviewDue)
        {
            return new UserMemorySaveResult(ToItem(entry, now), UserMemorySaveOutcome.Unchanged);
        }

        entry.Category = category;
        entry.Text = text;
        entry.UpdatedAtUtc = now;
        entry.Version++;
        return new UserMemorySaveResult(ToItem(entry, now), UserMemorySaveOutcome.Updated);
    }

    /// <summary>Serializes saves per user so the limit and the duplicate check hold under repeated calls.</summary>
    private async Task<IDbContextTransaction> LockAsync(CancellationToken cancellationToken)
    {
        int userKey = CurrentUserId().GetHashCode();
        IDbContextTransaction transaction = await context.Database.BeginTransactionAsync(cancellationToken);
        await context.Database.ExecuteSqlInterpolatedAsync(
            $"SELECT pg_advisory_xact_lock({LockNamespace}, {userKey})", cancellationToken);
        return transaction;
    }

    private DateTime Now() => timeProvider.GetUtcNow().UtcDateTime;

    private Guid CurrentUserId() => userContext.UserId ?? throw new UserIsolationViolationException();

    private static UserMemoryException NotFound() =>
        new(UserMemoryException.NotFound, "The memory entry does not exist.");

    private static UserMemoryException Conflict() =>
        new(UserMemoryException.Conflict, "The memory entry was changed in the meantime. Read it again.");

    private static UserMemoryItem ToItem(UserMemoryEntry entry, DateTime now) => new(
        entry.Id,
        entry.Category,
        entry.Text,
        entry.CreatedAtUtc,
        entry.UpdatedAtUtc,
        entry.Version,
        UserMemoryRules.NeedsReview(entry.Category) && now - entry.UpdatedAtUtc >= UserMemoryRules.ReviewAfter);
}
