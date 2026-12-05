namespace Gainer.Core.Access;

/// <summary>Outcome of an admin change to an account's status or admin role.</summary>
public enum AccountChangeResult
{
    /// <summary>The account now has the requested state; it may already have had it.</summary>
    Changed,

    /// <summary>No account has the given ID.</summary>
    NotFound,

    /// <summary>The role of a pending or deactivated account cannot change.</summary>
    AccountNotActive,

    /// <summary>The change would leave no active admin.</summary>
    LastAccountOperator,
}

/// <summary>Changes Identity account availability and the admin role without accessing user fitness data.</summary>
public interface IAccountStatusService
{
    /// <summary>
    /// Sets an account's active state and revokes its existing sessions when it is deactivated. Refuses to deactivate
    /// the last active admin. A reactivation removes a deletion request of the account.
    /// </summary>
    Task<AccountChangeResult> SetActiveAsync(Guid accountId, bool isActive, CancellationToken cancellationToken = default);

    /// <summary>
    /// Locks the account on its own request in one transaction: deactivates it, revokes its sessions, marks it for
    /// deletion with the reason (keeping an earlier mark) and, for <see cref="AccountDeletionRequestReason.ConsentWithdrawn" />,
    /// stores the revocation of the health-data consent. Refuses for the last active admin and then changes nothing.
    /// </summary>
    Task<AccountChangeResult> LockForDeletionAsync(
        Guid accountId,
        AccountDeletionRequestReason reason,
        CancellationToken cancellationToken = default);

    /// <summary>Grants or revokes the admin role of an active account; refuses to revoke the last active admin.</summary>
    Task<AccountChangeResult> SetAccountOperatorAsync(
        Guid accountId,
        bool isAccountOperator,
        CancellationToken cancellationToken = default);
}

/// <summary>Lifecycle state of an account as shown to admins.</summary>
public enum AccountLifecycleStatus
{
    /// <summary>The invitation was accepted and the account may sign in.</summary>
    Active,

    /// <summary>The invitation was not accepted yet.</summary>
    Pending,

    /// <summary>The invitation was accepted, but an admin deactivated the account.</summary>
    Deactivated,
}

/// <summary>
/// Account metadata used by the operator boundary: Identity fields and, as the only other values, time and reason of a
/// deletion request.
/// </summary>
public sealed record AccountIdentitySummary(
    Guid AccountId,
    string Email,
    bool IsActive,
    bool IsAccountOperator,
    AccountLifecycleStatus Status,
    DateTimeOffset? DeletionRequestedAt = null,
    AccountDeletionRequestReason? DeletionRequestReason = null);

/// <summary>Lists account metadata without exposing any fitness repositories.</summary>
public interface IAccountDirectoryService
{
    /// <summary>Returns the small private-beta account directory.</summary>
    Task<IReadOnlyList<AccountIdentitySummary>> ListAsync(CancellationToken cancellationToken = default);

    /// <summary>Counts the accounts marked for deletion that the operator still has to delete.</summary>
    Task<int> CountDeletionRequestsAsync(CancellationToken cancellationToken = default);

    /// <summary>Reads from the database whether the account is active and has the admin role right now.</summary>
    Task<bool> IsActiveAccountOperatorAsync(Guid accountId, CancellationToken cancellationToken = default);
}
