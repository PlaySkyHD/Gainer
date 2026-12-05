namespace Gainer.Core.Access;

/// <summary>Outcome of an admin's request to delete an account permanently.</summary>
public enum AccountDeletionResult
{
    /// <summary>The account and all of its data are gone.</summary>
    Deleted,

    /// <summary>No account has the given ID.</summary>
    NotFound,

    /// <summary>Only deactivated accounts can be deleted; active and pending ones are refused.</summary>
    NotDeactivated,
}

/// <summary>
/// Deletes a deactivated account with every row that belongs to it. It never returns or reads out fitness data; the
/// app sessions of the account stay only as hash markers so devices can remove their local copy.
/// </summary>
public interface IAccountDeletionService
{
    /// <summary>Deletes the deactivated account; disconnects Strava first on a best-effort basis.</summary>
    Task<AccountDeletionResult> DeleteAsync(Guid accountId, CancellationToken cancellationToken = default);
}

/// <summary>How long devices learn that their account was deactivated or deleted.</summary>
public static class AccountSignalPolicy
{
    /// <summary>Revoked sessions and deletion markers older than this are removed and refresh like unknown tokens.</summary>
    public static readonly TimeSpan Retention = TimeSpan.FromDays(90);
}
