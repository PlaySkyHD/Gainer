using Gainer.Core.Access;
using Gainer.Core.Security;

namespace Gainer.Infrastructure.Persistence;

/// <summary>Locks and marks the account of the session; the user always comes from the session.</summary>
public sealed class AccountDeletionRequestStore(IUserContext userContext, IAccountStatusService accounts)
    : IAccountDeletionRequests
{
    /// <inheritdoc />
    public async Task<AccountDeletionRequestResult> RequestAsync(
        AccountDeletionRequestReason reason,
        CancellationToken cancellationToken = default)
    {
        Guid userId = userContext.UserId ?? throw new UserIsolationViolationException();
        // One transaction: lock, revoked sessions, mark and, for a withdrawn consent, its revocation time.
        AccountChangeResult result = await accounts.LockForDeletionAsync(userId, reason, cancellationToken);
        return result switch
        {
            AccountChangeResult.Changed => AccountDeletionRequestResult.Requested,
            AccountChangeResult.LastAccountOperator => AccountDeletionRequestResult.LastAccountOperator,
            _ => throw new InvalidOperationException("The account of the session could not be locked."),
        };
    }
}
