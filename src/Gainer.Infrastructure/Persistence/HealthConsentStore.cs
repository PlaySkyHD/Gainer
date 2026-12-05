using Gainer.Core.Access;
using Gainer.Core.Security;
using Microsoft.EntityFrameworkCore;

namespace Gainer.Infrastructure.Persistence;

/// <summary>Postgres adapter of the health-data consent; the user always comes from the session.</summary>
public sealed class HealthConsentStore(
    AppDbContext context,
    IUserContext userContext,
    IAccountDeletionRequests deletionRequests,
    TimeProvider timeProvider) : IHealthConsents
{
    /// <inheritdoc />
    public async Task<HealthConsentStatus> GetAsync(CancellationToken cancellationToken = default)
    {
        Guid userId = CurrentUserId();
        HealthConsent? consent = await context.HealthConsents
            .AsNoTracking()
            .SingleOrDefaultAsync(item => item.UserId == userId, cancellationToken);
        return consent is null
            ? HealthConsentStatus.None
            : new HealthConsentStatus(consent.Version, consent.GrantedAtUtc, consent.RevokedAtUtc);
    }

    /// <inheritdoc />
    public async Task<HealthConsentStatus> GrantAsync(int version, CancellationToken cancellationToken = default)
    {
        if (version != HealthConsentPolicy.CurrentVersion)
        {
            throw new HealthConsentVersionMismatchException(version);
        }

        Guid userId = CurrentUserId();
        DateTime grantedAtUtc = timeProvider.GetUtcNow().UtcDateTime;
        // One statement, so two concurrent grants of the same account cannot collide on the primary key. A new grant
        // clears an earlier revocation, for example after an admin reactivated the account.
        await context.Database.ExecuteSqlInterpolatedAsync(
            $"""
            INSERT INTO identity.health_consents ("UserId", "Version", "GrantedAtUtc", "RevokedAtUtc")
            VALUES ({userId}, {version}, {grantedAtUtc}, NULL)
            ON CONFLICT ("UserId") DO UPDATE SET
                "Version" = EXCLUDED."Version",
                "GrantedAtUtc" = EXCLUDED."GrantedAtUtc",
                "RevokedAtUtc" = NULL
            """,
            cancellationToken);
        return new HealthConsentStatus(version, grantedAtUtc, null);
    }

    /// <inheritdoc />
    public async Task<AccountDeletionRequestResult> RevokeAsync(CancellationToken cancellationToken = default)
    {
        Guid userId = CurrentUserId();
        AccountDeletionRequestResult result = await deletionRequests.RequestAsync(
            AccountDeletionRequestReason.ConsentWithdrawn,
            cancellationToken);
        if (result != AccountDeletionRequestResult.Requested)
        {
            return result;
        }

        DateTime revokedAtUtc = timeProvider.GetUtcNow().UtcDateTime;
        await context.Database.ExecuteSqlInterpolatedAsync(
            $"""
            INSERT INTO identity.health_consents ("UserId", "Version", "GrantedAtUtc", "RevokedAtUtc")
            VALUES ({userId}, NULL, NULL, {revokedAtUtc})
            ON CONFLICT ("UserId") DO UPDATE SET "RevokedAtUtc" = EXCLUDED."RevokedAtUtc"
            """,
            CancellationToken.None);
        return result;
    }

    private Guid CurrentUserId() => userContext.UserId ?? throw new UserIsolationViolationException();
}
