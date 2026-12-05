using System.Security.Cryptography;
using Gainer.Core.Access;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;

namespace Gainer.Infrastructure.Persistence;

/// <summary>Lifetime settings of mobile device sessions, bound from <c>Security:DeviceSessions</c>.</summary>
public sealed class DeviceSessionOptions
{
    /// <summary>Configuration section of these settings.</summary>
    public const string SectionName = "Security:DeviceSessions";

    internal const int TokenBytes = 32;

    internal const int MaximumDeviceNameLength = 100;

    /// <summary>Grace-period retries allowed per rotation; one more revokes the session.</summary>
    internal const int MaximumGraceRetries = 10;

    /// <summary>Discarded tokens stored per session; a retry that would store one more revokes the session.</summary>
    internal const int MaximumStoredDiscardedTokens = 50;

    /// <summary>A session expires after this long without a refresh.</summary>
    public TimeSpan IdleLifetime { get; set; } = TimeSpan.FromDays(60);

    /// <summary>Optional upper bound from sign-in; unlimited when unset.</summary>
    public TimeSpan? AbsoluteLifetime { get; set; }

    /// <summary>
    /// How long the token replaced by the last rotation is still accepted, for responses lost in transit.
    /// Mobile clients may be backgrounded or offline for hours before they retry; older tokens never get a grace.
    /// </summary>
    public TimeSpan ReuseGracePeriod { get; set; } = TimeSpan.FromHours(6);
}

internal sealed class DeviceSessionService(
    AppDbContext database,
    IOptions<DeviceSessionOptions> options,
    TimeProvider timeProvider) : IDeviceSessionService
{
    /// <summary>Reads and saves of one refresh; each further attempt follows a parallel change to the session.</summary>
    private const int MaximumRefreshAttempts = 3;

    private readonly DeviceSessionOptions settings = options.Value;

    public Task<IssuedDeviceSession> CreateAsync(
        Guid userId,
        string deviceName,
        CancellationToken cancellationToken = default) =>
        CreateAsync(userId, deviceName, DeviceSessionKind.App, null, false, cancellationToken);

    public async Task<IssuedDeviceSession> CreateConnectorAsync(
        Guid userId,
        string clientName,
        string connectorClient,
        bool canWrite = false,
        CancellationToken cancellationToken = default)
    {
        byte[] clientHash = HashToken(connectorClient);
        await RevokeWhereAsync(
            item => item.UserId == userId
                && item.Kind == DeviceSessionKind.Connector
                && item.ConnectorClientHash == clientHash,
            cancellationToken);
        return await CreateAsync(userId, clientName, DeviceSessionKind.Connector, clientHash, canWrite, cancellationToken);
    }

    public async Task<IReadOnlyList<ConnectorSessionSummary>> ListConnectorsAsync(
        Guid userId,
        CancellationToken cancellationToken = default)
    {
        DateTimeOffset now = timeProvider.GetUtcNow();
        return await database.DeviceSessions
            .Where(item => item.UserId == userId
                && item.Kind == DeviceSessionKind.Connector
                && item.RevokedAt == null
                && item.ExpiresAt > now)
            .OrderByDescending(item => item.CreatedAt)
            .Select(item => new ConnectorSessionSummary(
                item.Id, item.DeviceName, item.CreatedAt, item.LastUsedAt, item.ConnectorCanWrite))
            .ToListAsync(cancellationToken);
    }

    public async Task<bool> RevokeConnectorAsync(
        Guid sessionId,
        Guid userId,
        CancellationToken cancellationToken = default) =>
        await RevokeWhereAsync(
            item => item.Id == sessionId && item.UserId == userId && item.Kind == DeviceSessionKind.Connector,
            cancellationToken) > 0;

    private async Task<IssuedDeviceSession> CreateAsync(
        Guid userId,
        string deviceName,
        DeviceSessionKind kind,
        byte[]? connectorClientHash,
        bool canWrite,
        CancellationToken cancellationToken)
    {
        DateTimeOffset now = timeProvider.GetUtcNow();
        await database.DeviceSessions
            .Where(item => item.UserId == userId && (item.RevokedAt != null || item.ExpiresAt <= now))
            .ExecuteDeleteAsync(cancellationToken);

        string token = CreateToken();
        var session = new DeviceSession
        {
            Id = Guid.NewGuid(),
            UserId = userId,
            DeviceName = NormalizeDeviceName(deviceName),
            Kind = kind,
            ConnectorClientHash = connectorClientHash,
            ConnectorCanWrite = kind == DeviceSessionKind.Connector && canWrite,
            RefreshTokenHash = HashToken(token),
            CreatedAt = now,
            LastUsedAt = now,
            Version = 1,
        };
        session.ExpiresAt = NextExpiry(session, now);
        database.DeviceSessions.Add(session);
        await database.SaveChangesAsync(cancellationToken);
        return new IssuedDeviceSession(session.Id, userId, token, session.ExpiresAt, kind, session.ConnectorCanWrite);
    }

    public Task<DeviceSessionRefreshResult> RefreshAsync(
        string refreshToken,
        CancellationToken cancellationToken = default) =>
        RefreshAsync(refreshToken, DeviceSessionKind.App, null, cancellationToken);

    public Task<DeviceSessionRefreshResult> RefreshConnectorAsync(
        string refreshToken,
        string connectorClient,
        CancellationToken cancellationToken = default) =>
        RefreshAsync(refreshToken, DeviceSessionKind.Connector, HashToken(connectorClient), cancellationToken);

    private async Task<DeviceSessionRefreshResult> RefreshAsync(
        string refreshToken,
        DeviceSessionKind kind,
        byte[]? connectorClientHash,
        CancellationToken cancellationToken)
    {
        if (string.IsNullOrWhiteSpace(refreshToken))
        {
            return new DeviceSessionRefreshResult(DeviceSessionRefreshStatus.Invalid);
        }

        byte[] presentedHash = HashToken(refreshToken.Trim());
        for (int attempt = 0; attempt < MaximumRefreshAttempts; attempt++)
        {
            DeviceSessionRefreshResult? result = await TryRefreshAsync(
                presentedHash,
                attempt > 0,
                kind,
                session => session.Kind == kind
                    && (connectorClientHash is null
                        || (session.ConnectorClientHash is { } stored && stored.AsSpan().SequenceEqual(connectorClientHash))),
                cancellationToken);
            if (result is not null)
            {
                return result;
            }

            // A parallel refresh changed the session between reading and saving: decide again on its new state,
            // so a reused token is still detected.
            database.ChangeTracker.Clear();
        }

        return new DeviceSessionRefreshResult(DeviceSessionRefreshStatus.Invalid);
    }

    /// <summary>One refresh attempt; returns null when a parallel refresh changed the session before the save.</summary>
    private async Task<DeviceSessionRefreshResult?> TryRefreshAsync(
        byte[] presentedHash,
        bool afterConflict,
        DeviceSessionKind kind,
        Func<DeviceSession, bool> presentedByOwner,
        CancellationToken cancellationToken)
    {
        DeviceSession? session = await FindSessionAsync(presentedHash, cancellationToken);
        DateTimeOffset now = timeProvider.GetUtcNow();
        if (session is null)
        {
            return new DeviceSessionRefreshResult(
                kind == DeviceSessionKind.App && await IsDeletedAccountSessionAsync(presentedHash, now, cancellationToken)
                    ? DeviceSessionRefreshStatus.AccountDeleted
                    : DeviceSessionRefreshStatus.Invalid);
        }

        // A token of another session kind or client is rejected before anything changes, so it
        // neither rotates nor revokes the session it belongs to.
        if (!presentedByOwner(session))
        {
            return new DeviceSessionRefreshResult(DeviceSessionRefreshStatus.Invalid);
        }

        if (IsDeactivatedAccountSession(session, now))
        {
            return new DeviceSessionRefreshResult(DeviceSessionRefreshStatus.AccountDeactivated);
        }

        if (session.RevokedAt is not null
            || session.ExpiresAt <= now
            || !session.User.IsActive
            || !session.User.EmailConfirmed)
        {
            return new DeviceSessionRefreshResult(DeviceSessionRefreshStatus.Invalid);
        }

        bool presentedCurrent = CryptographicOperations.FixedTimeEquals(session.RefreshTokenHash, presentedHash);
        if (afterConflict && !presentedCurrent && IsWithinGracePeriod(session, presentedHash, now))
        {
            // A parallel request with the same token won the race. Rotating again would discard the token it issued,
            // and the server cannot know which response the client keeps, so this one leaves the session unchanged.
            return new DeviceSessionRefreshResult(DeviceSessionRefreshStatus.Invalid);
        }

        if (!presentedCurrent && !await TryDiscardForRetryAsync(session, presentedHash, now, cancellationToken))
        {
            // An old or discarded token came back, or retries piled up: either copy may be stolen. The revocation
            // skips the version check, so a parallel rotation cannot make it fail.
            await RevokeAsync(session.Id, session.UserId, cancellationToken);
            return new DeviceSessionRefreshResult(DeviceSessionRefreshStatus.ReuseDetected);
        }

        // Within the grace period the previous token stays the reference, so a client whose
        // response was lost can retry until the grace period ends or a retry limit is hit.
        // Each retry has discarded the last issued token and remembered it: the real device never
        // presents a discarded token again, so if one shows up, someone else used the previous
        // token and the session is revoked. Once the issued successor is used, the previous
        // token no longer qualifies.
        string token = CreateToken();
        if (presentedCurrent)
        {
            session.PreviousRefreshTokenHash = session.RefreshTokenHash;
            session.RotatedAt = now;
        }

        session.RefreshTokenHash = HashToken(token);
        session.LastUsedAt = now;
        session.ExpiresAt = NextExpiry(session, now);
        session.Version++;
        if (!await SaveIgnoringConcurrencyAsync(cancellationToken))
        {
            return null;
        }

        return new DeviceSessionRefreshResult(
            DeviceSessionRefreshStatus.Refreshed,
            new IssuedDeviceSession(
                session.Id, session.UserId, token, session.ExpiresAt, session.Kind, session.ConnectorCanWrite));
    }

    public Task<bool> IsActiveAsync(
        Guid sessionId,
        Guid userId,
        CancellationToken cancellationToken = default)
    {
        DateTimeOffset now = timeProvider.GetUtcNow();
        return database.DeviceSessions.AnyAsync(
            item => item.Id == sessionId
                && item.UserId == userId
                && item.RevokedAt == null
                && item.ExpiresAt > now
                && item.User.IsActive,
            cancellationToken);
    }

    public async Task<DateTimeOffset?> GetSignedInAtAsync(
        Guid sessionId,
        Guid userId,
        CancellationToken cancellationToken = default)
    {
        DateTimeOffset now = timeProvider.GetUtcNow();
        return await database.DeviceSessions
            .Where(item => item.Id == sessionId
                && item.UserId == userId
                && item.RevokedAt == null
                && item.ExpiresAt > now)
            .Select(item => (DateTimeOffset?)item.CreatedAt)
            .SingleOrDefaultAsync(cancellationToken);
    }

    public Task RevokeAsync(
        Guid sessionId,
        Guid userId,
        CancellationToken cancellationToken = default) =>
        RevokeWhereAsync(item => item.Id == sessionId && item.UserId == userId, cancellationToken);

    public Task RevokeAllAsync(Guid userId, CancellationToken cancellationToken = default) =>
        RevokeWhereAsync(item => item.UserId == userId, cancellationToken);

    public async Task RemoveExpiredSignalsAsync(CancellationToken cancellationToken = default)
    {
        DateTimeOffset cutoff = timeProvider.GetUtcNow() - AccountSignalPolicy.Retention;
        await database.DeletedAccountSessions
            .Where(item => item.DeletedAt <= cutoff)
            .ExecuteDeleteAsync(cancellationToken);
        await database.DeviceSessions
            .Where(item => item.RevokedAt != null && item.RevokedAt <= cutoff)
            .ExecuteDeleteAsync(cancellationToken);
    }

    /// <summary>
    /// An app session the deactivation revoked, within the signal period. The reason comes from the account's state,
    /// so a device keeps asking until the account is deleted; after a reactivation the session is simply invalid.
    /// </summary>
    private static bool IsDeactivatedAccountSession(DeviceSession session, DateTimeOffset now) =>
        session.Kind == DeviceSessionKind.App
        && session.User.EmailConfirmed
        && !session.User.IsActive
        && session.RevokedAt is DateTimeOffset revokedAt
        && now - revokedAt < AccountSignalPolicy.Retention;

    private Task<bool> IsDeletedAccountSessionAsync(
        byte[] presentedHash,
        DateTimeOffset now,
        CancellationToken cancellationToken)
    {
        DateTimeOffset cutoff = now - AccountSignalPolicy.Retention;
        return database.DeletedAccountSessions.AnyAsync(
            item => (item.RefreshTokenHash == presentedHash || item.PreviousRefreshTokenHash == presentedHash)
                && item.DeletedAt > cutoff,
            cancellationToken);
    }

    /// <summary>Revokes the matching sessions that are not revoked yet; returns how many.</summary>
    private Task<int> RevokeWhereAsync(
        System.Linq.Expressions.Expression<Func<DeviceSession, bool>> filter,
        CancellationToken cancellationToken)
    {
        DateTimeOffset now = timeProvider.GetUtcNow();
        return database.DeviceSessions
            .Where(filter)
            .Where(item => item.RevokedAt == null)
            .ExecuteUpdateAsync(
                update => update
                    .SetProperty(item => item.RevokedAt, now)
                    .SetProperty(item => item.Version, item => item.Version + 1),
                cancellationToken);
    }

    /// <summary>
    /// Finds the session by its current or previous token. Only when neither matches, which a normal refresh never hits,
    /// a second query looks for a session that discarded the token.
    /// </summary>
    private async Task<DeviceSession?> FindSessionAsync(byte[] presentedHash, CancellationToken cancellationToken)
    {
        DeviceSession? session = await database.DeviceSessions
            .Include(item => item.User)
            .SingleOrDefaultAsync(
                item => item.RefreshTokenHash == presentedHash || item.PreviousRefreshTokenHash == presentedHash,
                cancellationToken);
        return session ?? await database.DeviceSessions
            .Include(item => item.User)
            .SingleOrDefaultAsync(
                item => item.DiscardedTokens.Any(discarded => discarded.TokenHash == presentedHash),
                cancellationToken);
    }

    private bool IsWithinGracePeriod(DeviceSession session, byte[] presentedHash, DateTimeOffset now) =>
        session.PreviousRefreshTokenHash is byte[] previous
        && CryptographicOperations.FixedTimeEquals(previous, presentedHash)
        && session.RotatedAt is DateTimeOffset rotatedAt
        && now - rotatedAt <= settings.ReuseGracePeriod;

    /// <summary>
    /// Accepts a grace-period retry by remembering the last issued token as discarded. Returns false, so the caller
    /// revokes the session, when the token is no grace retry or a limit is reached: at most
    /// <see cref="DeviceSessionOptions.MaximumGraceRetries"/> retries per rotation and
    /// <see cref="DeviceSessionOptions.MaximumStoredDiscardedTokens"/> stored tokens per session.
    /// </summary>
    private async Task<bool> TryDiscardForRetryAsync(
        DeviceSession session,
        byte[] presentedHash,
        DateTimeOffset now,
        CancellationToken cancellationToken)
    {
        if (!IsWithinGracePeriod(session, presentedHash, now))
        {
            return false;
        }

        await database.Entry(session).Collection(item => item.DiscardedTokens).LoadAsync(cancellationToken);

        // Discarded tokens stay revocation triggers through later rotations and retries; dropping them earlier would
        // let an attacker hide the device's token by rotating and retrying again. Only a token older than the idle
        // lifetime goes: the device holding it has not refreshed since it was discarded, so its session would have
        // expired anyway.
        session.DiscardedTokens.RemoveAll(item => now - item.DiscardedAt >= settings.IdleLifetime);
        DateTimeOffset rotatedAt = session.RotatedAt.GetValueOrDefault();
        if (session.DiscardedTokens.Count(item => item.DiscardedAt >= rotatedAt) >= DeviceSessionOptions.MaximumGraceRetries
            || session.DiscardedTokens.Count >= DeviceSessionOptions.MaximumStoredDiscardedTokens)
        {
            return false;
        }

        session.DiscardedTokens.Add(new DeviceSessionDiscardedToken
        {
            SessionId = session.Id,
            TokenHash = session.RefreshTokenHash,
            DiscardedAt = now,
        });
        return true;
    }

    private DateTimeOffset NextExpiry(DeviceSession session, DateTimeOffset now)
    {
        DateTimeOffset idleExpiry = now + settings.IdleLifetime;
        return settings.AbsoluteLifetime is TimeSpan absolute && session.CreatedAt + absolute < idleExpiry
            ? session.CreatedAt + absolute
            : idleExpiry;
    }

    private async Task<bool> SaveIgnoringConcurrencyAsync(CancellationToken cancellationToken)
    {
        try
        {
            await database.SaveChangesAsync(cancellationToken);
            return true;
        }
        catch (DbUpdateConcurrencyException)
        {
            return false;
        }
        catch (DbUpdateException exception) when (database.IsKeyViolation<DeviceSessionDiscardedToken>(exception))
        {
            // A parallel retry already discarded the same token.
            return false;
        }
    }

    private static string NormalizeDeviceName(string deviceName)
    {
        string trimmed = deviceName.Trim();
        if (trimmed.Length == 0)
        {
            return "Gainer";
        }

        return trimmed.Length <= DeviceSessionOptions.MaximumDeviceNameLength
            ? trimmed
            : trimmed[..DeviceSessionOptions.MaximumDeviceNameLength];
    }

    private static string CreateToken() =>
        Microsoft.AspNetCore.WebUtilities.WebEncoders.Base64UrlEncode(
            RandomNumberGenerator.GetBytes(DeviceSessionOptions.TokenBytes));

    private static byte[] HashToken(string token) => SHA256.HashData(System.Text.Encoding.UTF8.GetBytes(token));
}
