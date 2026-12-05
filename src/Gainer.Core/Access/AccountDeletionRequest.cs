using Gainer.Core.Security;

namespace Gainer.Core.Access;

/// <summary>Why an account asked for deletion.</summary>
public enum AccountDeletionRequestReason
{
    /// <summary>The person revoked the health-data consent.</summary>
    ConsentWithdrawn,

    /// <summary>The person asked for deletion in the app.</summary>
    DeletionRequested,
}

/// <summary>
/// Mark "deletion requested" of a locked account: the operator then deletes it. Only reason and time; a reactivation
/// removes the mark.
/// </summary>
public sealed class AccountDeletionRequest : UserOwnedEntity
{
    public AccountDeletionRequestReason Reason { get; set; }

    public DateTime RequestedAtUtc { get; set; }
}

/// <summary>Outcome of locking the signed-in account on its own request.</summary>
public enum AccountDeletionRequestResult
{
    /// <summary>The account is deactivated and marked.</summary>
    Requested,

    /// <summary>The account is the last active admin; nothing changed.</summary>
    LastAccountOperator,
}

/// <summary>Locks and marks the account of the session for deletion by the operator.</summary>
public interface IAccountDeletionRequests
{
    /// <summary>
    /// Deactivates the account, which revokes its app and connector sessions, then marks it. A repeated request keeps
    /// the first reason and time. Refuses for the last active admin.
    /// </summary>
    Task<AccountDeletionRequestResult> RequestAsync(
        AccountDeletionRequestReason reason,
        CancellationToken cancellationToken = default);
}

/// <summary>Stable API names of the reasons.</summary>
public static class AccountDeletionRequestReasons
{
    public const string ConsentWithdrawn = "consent_withdrawn";
    public const string DeletionRequested = "deletion_requested";

    public static string Name(AccountDeletionRequestReason reason) => reason switch
    {
        AccountDeletionRequestReason.ConsentWithdrawn => ConsentWithdrawn,
        AccountDeletionRequestReason.DeletionRequested => DeletionRequested,
        _ => throw new ArgumentOutOfRangeException(nameof(reason), reason, "Unknown deletion reason."),
    };
}
