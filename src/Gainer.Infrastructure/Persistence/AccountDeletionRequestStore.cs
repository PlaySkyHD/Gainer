using Gainer.Core.Access;
using Gainer.Core.Security;
using Microsoft.EntityFrameworkCore;

namespace Gainer.Infrastructure.Persistence;

/// <summary>Locks and marks the account of the session; the user always comes from the session.</summary>
public sealed class AccountDeletionRequestStore(
    AppDbContext context,
    IUserContext userContext,
    IAccountStatusService accounts,
    TimeProvider timeProvider) : IAccountDeletionRequests
{
    /// <inheritdoc />
    public async Task<AccountDeletionRequestResult> RequestAsync(
        AccountDeletionRequestReason reason,
        CancellationToken cancellationToken = default)
    {
        Guid userId = userContext.UserId ?? throw new UserIsolationViolationException();
        // Deactivate first: the last-admin rule runs in that transaction, and a failure after it still leaves the
        // account locked. Deactivating revokes every app and connector session of the account.
        AccountChangeResult result = await accounts.SetActiveAsync(userId, false, cancellationToken);
        if (result == AccountChangeResult.LastAccountOperator)
        {
            return AccountDeletionRequestResult.LastAccountOperator;
        }

        if (result != AccountChangeResult.Changed)
        {
            throw new InvalidOperationException("The account of the session could not be deactivated.");
        }

        DateTime requestedAtUtc = timeProvider.GetUtcNow().UtcDateTime;
        string reasonName = reason.ToString();
        // A repeated request keeps the first reason and time.
        await context.Database.ExecuteSqlInterpolatedAsync(
            $"""
            INSERT INTO identity.account_deletion_requests ("UserId", "Reason", "RequestedAtUtc")
            VALUES ({userId}, {reasonName}, {requestedAtUtc})
            ON CONFLICT ("UserId") DO NOTHING
            """,
            CancellationToken.None);
        return AccountDeletionRequestResult.Requested;
    }
}
