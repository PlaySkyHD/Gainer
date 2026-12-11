using System.Text;
using System.Threading.RateLimiting;
using Gainer.Core.Security;
using Gainer.Core.Sharing;

namespace Gainer.Api.Sharing;

/// <summary>
/// A link as it would be published: what the confirmation shows before anything is stored. The include of
/// <see cref="Request" /> is the one of the snapshot, with heart rate on only when the page shows it.
/// </summary>
public sealed record ShareLinkPreview(ValidShareLinkRequest Request, string Title, string Snapshot, DateTime? ExpiresAtUtc);

/// <summary>
/// Creates links for the app and the assistant: validation, snapshot, size limit, the shared per-account limit of
/// creations per hour and storage. The user always comes from the session.
/// </summary>
public sealed class ShareLinkService(
    ShareSnapshotBuilder builder,
    IShareLinkStore store,
    ShareLinkCreateLimiter limiter,
    IUserContext userContext,
    TimeProvider timeProvider)
{
    /// <summary>
    /// Validates the request and builds the snapshot without storing anything. Throws <see cref="ShareLinkException" />
    /// with <c>share_link_invalid</c>, <c>share_link_not_found</c> or <c>share_link_too_large</c>.
    /// </summary>
    public async Task<ShareLinkPreview> PreviewAsync(ShareLinkRequest request, CancellationToken cancellationToken)
    {
        ValidShareLinkRequest valid = ShareLinkRules.Validate(request);
        ShareSnapshot snapshot = await builder.BuildAsync(valid, cancellationToken);
        string json = ShareSnapshot.Serialize(snapshot);
        if (Encoding.UTF8.GetByteCount(json) > ShareLinkRules.MaxSnapshotBytes)
        {
            throw new ShareLinkException(
                ShareLinkException.TooLarge,
                $"The shared page would be larger than {ShareLinkRules.MaxSnapshotBytes / 1024} KB.");
        }

        DateTime now = timeProvider.GetUtcNow().UtcDateTime;
        return new ShareLinkPreview(
            valid with { Include = snapshot.Include },
            ShareLinkRules.ClipTitle(snapshot.Headline),
            json,
            ShareLinkRules.ExpiresAt(now, valid.ExpiresInDays));
    }

    /// <summary>
    /// Builds and stores the link. Throws <see cref="ShareLinkException" /> like <see cref="PreviewAsync" />, with
    /// <c>share_link_limit_reached</c> at 50 active links and <c>rate_limited</c> after 30 creations in an hour.
    /// </summary>
    public async Task<CreatedShareLink> CreateAsync(ShareLinkRequest request, CancellationToken cancellationToken)
    {
        Guid userId = userContext.UserId ?? throw new UserIsolationViolationException();
        ShareLinkRules.Validate(request);
        limiter.Acquire(userId);
        ShareLinkPreview preview = await PreviewAsync(request, cancellationToken);
        return await store.CreateAsync(
            new ShareLinkDraft(preview.Request, preview.Title, preview.Snapshot), cancellationToken);
    }
}

/// <summary>
/// At most <see cref="ShareLinkRules.CreatePermitsPerHour" /> link creations per account and hour, for the app and the
/// assistant together. In memory like the request rate limiter; a restart starts a new window.
/// </summary>
public sealed class ShareLinkCreateLimiter : IDisposable
{
    public const string RateLimited = "rate_limited";

    private readonly PartitionedRateLimiter<Guid> limiter = PartitionedRateLimiter.Create<Guid, Guid>(
        userId => RateLimitPartition.GetFixedWindowLimiter(userId, _ => new FixedWindowRateLimiterOptions
        {
            PermitLimit = ShareLinkRules.CreatePermitsPerHour,
            Window = TimeSpan.FromHours(1),
            QueueLimit = 0,
            AutoReplenishment = true,
        }));

    /// <summary>Takes one creation of the account's budget or throws with <see cref="RateLimited" />.</summary>
    public void Acquire(Guid userId)
    {
        using RateLimitLease lease = limiter.AttemptAcquire(userId);
        if (!lease.IsAcquired)
        {
            throw new ShareLinkException(
                RateLimited, $"At most {ShareLinkRules.CreatePermitsPerHour} share links per hour.");
        }
    }

    public void Dispose() => limiter.Dispose();
}
