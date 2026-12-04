using Gainer.Core.Ai;
using Gainer.Core.Security;
using Gainer.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace Gainer.Infrastructure.Ai;

/// <summary>Postgres adapter of the AI consent; the user always comes from the session.</summary>
public sealed class AiConsentStore(AppDbContext context, IUserContext userContext, TimeProvider timeProvider)
    : IAiConsents
{
    public async Task<AiConsentStatus> GetAsync(CancellationToken cancellationToken = default)
    {
        Guid userId = CurrentUserId();
        AiConsent? consent = await context.AiConsents
            .AsNoTracking()
            .SingleOrDefaultAsync(item => item.UserId == userId, cancellationToken);
        return consent is null ? AiConsentStatus.None : new AiConsentStatus(consent.Version, consent.GrantedAtUtc);
    }

    public async Task<AiConsentStatus> GrantAsync(int version, CancellationToken cancellationToken = default)
    {
        if (!AiConsentPolicy.IsCurrent(version))
        {
            throw new AiConsentVersionMismatchException(version);
        }

        Guid userId = CurrentUserId();
        DateTime grantedAtUtc = timeProvider.GetUtcNow().UtcDateTime;
        // One statement, so two concurrent grants of the same account cannot collide on the primary key.
        await context.Database.ExecuteSqlInterpolatedAsync(
            $"""
            INSERT INTO ai.ai_consents ("UserId", "Version", "GrantedAtUtc")
            VALUES ({userId}, {version}, {grantedAtUtc})
            ON CONFLICT ("UserId") DO UPDATE SET "Version" = EXCLUDED."Version", "GrantedAtUtc" = EXCLUDED."GrantedAtUtc"
            """,
            cancellationToken);
        return new AiConsentStatus(version, grantedAtUtc);
    }

    public async Task RevokeAsync(CancellationToken cancellationToken = default)
    {
        Guid userId = CurrentUserId();
        await context.AiConsents
            .Where(item => item.UserId == userId)
            .ExecuteDeleteAsync(cancellationToken);
    }

    private Guid CurrentUserId() => userContext.UserId ?? throw new UserIsolationViolationException();
}
