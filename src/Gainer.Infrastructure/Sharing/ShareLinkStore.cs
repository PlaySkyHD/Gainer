using Gainer.Core.Security;
using Gainer.Core.Sharing;
using Gainer.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Storage;

namespace Gainer.Infrastructure.Sharing;

/// <summary>Links of the session's user; the query filter limits list, find, revoke and the limit count to that user.</summary>
public sealed class ShareLinkStore(AppDbContext context, IUserContext userContext, TimeProvider timeProvider)
    : IShareLinkStore
{
    /// <summary>Second key of the per-user advisory lock, so it cannot collide with other lock users.</summary>
    private const int LockNamespace = 140;

    public async Task<CreatedShareLink> CreateAsync(ShareLinkDraft draft, CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(draft);
        Guid userId = CurrentUser();

        // Serializes creations per user so parallel calls cannot pass the limit together.
        await using IDbContextTransaction transaction = await context.Database.BeginTransactionAsync(cancellationToken);
        await context.Database.ExecuteSqlInterpolatedAsync(
            $"SELECT pg_advisory_xact_lock({LockNamespace}, {userId.GetHashCode()})", cancellationToken);
        DateTime now = timeProvider.GetUtcNow().UtcDateTime;
        int active = await Active(now).CountAsync(cancellationToken);
        if (active >= ShareLinkRules.MaxActiveLinks)
        {
            throw new ShareLinkException(
                ShareLinkException.LimitReached,
                $"At most {ShareLinkRules.MaxActiveLinks} active share links per account.");
        }

        ValidShareLinkRequest request = draft.Request;
        string token = ShareLinkRules.NewToken();
        var link = new ShareLink
        {
            Id = Guid.NewGuid(),
            TokenHash = ShareLinkRules.HashToken(token),
            Kind = request.Target.Kind,
            WorkoutId = request.Target.WorkoutId,
            LocalDate = request.Target.LocalDate,
            CardioSessionId = request.Target.CardioSessionId,
            Title = ShareLinkRules.ClipTitle(draft.Title),
            IncludeNotes = request.Include.Notes,
            IncludeBodyWeight = request.Include.BodyWeight,
            IncludeMeals = request.Include.Meals,
            IncludeHeartRate = request.Include.HeartRate,
            DisplayName = request.DisplayName,
            Snapshot = draft.Snapshot,
            CreatedAtUtc = now,
            ExpiresAtUtc = ShareLinkRules.ExpiresAt(now, request.ExpiresInDays),
        };
        context.ShareLinks.Add(link);
        await context.SaveChangesAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);
        return new CreatedShareLink(link.Id, token, link.Title, link.ExpiresAtUtc);
    }

    public async Task<IReadOnlyList<ShareLinkSummary>> ListAsync(CancellationToken cancellationToken = default)
    {
        CurrentUser();
        DateTime now = timeProvider.GetUtcNow().UtcDateTime;
        List<ShareLink> links = await Active(now)
            .OrderByDescending(item => item.CreatedAtUtc)
            .ThenBy(item => item.Id)
            .ToListAsync(cancellationToken);
        return links.Select(Summary).ToList();
    }

    public async Task<ShareLinkSummary?> FindAsync(Guid id, CancellationToken cancellationToken = default)
    {
        CurrentUser();
        DateTime now = timeProvider.GetUtcNow().UtcDateTime;
        ShareLink? link = await Active(now).SingleOrDefaultAsync(item => item.Id == id, cancellationToken);
        return link is null ? null : Summary(link);
    }

    public async Task<bool> RevokeAsync(Guid id, CancellationToken cancellationToken = default)
    {
        CurrentUser();
        int deleted = await context.ShareLinks.Where(item => item.Id == id).ExecuteDeleteAsync(cancellationToken);
        return deleted > 0;
    }

    /// <summary>The projection without hash and snapshot; never reads the snapshot column into memory.</summary>
    private IQueryable<ShareLink> Active(DateTime now) => context.ShareLinks.AsNoTracking()
        .Where(item => item.ExpiresAtUtc == null || item.ExpiresAtUtc > now)
        .Select(item => new ShareLink
        {
            Id = item.Id,
            Kind = item.Kind,
            WorkoutId = item.WorkoutId,
            LocalDate = item.LocalDate,
            CardioSessionId = item.CardioSessionId,
            Title = item.Title,
            IncludeNotes = item.IncludeNotes,
            IncludeBodyWeight = item.IncludeBodyWeight,
            IncludeMeals = item.IncludeMeals,
            IncludeHeartRate = item.IncludeHeartRate,
            DisplayName = item.DisplayName,
            CreatedAtUtc = item.CreatedAtUtc,
            ExpiresAtUtc = item.ExpiresAtUtc,
        });

    private static ShareLinkSummary Summary(ShareLink link) => new(
        link.Id,
        new ShareLinkTarget(link.Kind, link.WorkoutId, link.LocalDate, link.CardioSessionId),
        link.Title,
        new ShareLinkInclude(link.IncludeNotes, link.IncludeBodyWeight, link.IncludeMeals, link.IncludeHeartRate),
        link.DisplayName,
        Utc(link.CreatedAtUtc),
        link.ExpiresAtUtc is { } expires ? Utc(expires) : null);

    private Guid CurrentUser() => userContext.UserId ?? throw new UserIsolationViolationException();

    internal static DateTime Utc(DateTime value) => DateTime.SpecifyKind(value, DateTimeKind.Utc);
}

/// <summary>
/// The public lookup across accounts on purpose: it finds a link only by the hash of a well-formed token and returns
/// it only while it is not expired and its account is active.
/// </summary>
public sealed class SharedPageLookup(AppDbContext context, TimeProvider timeProvider) : ISharedPageLookup
{
    public async Task<SharedPage?> FindAsync(string? token, CancellationToken cancellationToken = default)
    {
        if (!ShareLinkRules.IsWellFormedToken(token))
        {
            return null;
        }

        byte[] hash = ShareLinkRules.HashToken(token!);
        DateTime now = timeProvider.GetUtcNow().UtcDateTime;
        var row = await (
                from link in context.ShareLinks.AsNoTracking().IgnoreQueryFilters()
                join user in context.Users.AsNoTracking() on link.UserId equals user.Id
                where link.TokenHash == hash && (link.ExpiresAtUtc == null || link.ExpiresAtUtc > now) && user.IsActive
                select new { link.Snapshot, link.DisplayName, link.CreatedAtUtc, link.ExpiresAtUtc })
            .SingleOrDefaultAsync(cancellationToken);
        if (row is null)
        {
            return null;
        }

        return new SharedPage(
            row.Snapshot,
            row.DisplayName,
            ShareLinkStore.Utc(row.CreatedAtUtc),
            row.ExpiresAtUtc is { } expires ? ShareLinkStore.Utc(expires) : null);
    }
}

/// <summary>Deletes expired links of all accounts as one set-based statement.</summary>
public sealed class ShareLinkRetention(AppDbContext context, TimeProvider timeProvider) : IShareLinkRetention
{
    public async Task<int> RemoveExpiredAsync(CancellationToken cancellationToken = default)
    {
        DateTime now = timeProvider.GetUtcNow().UtcDateTime;
        return await context.ShareLinks
            .IgnoreQueryFilters()
            .Where(item => item.ExpiresAtUtc != null && item.ExpiresAtUtc <= now)
            .ExecuteDeleteAsync(cancellationToken);
    }
}
