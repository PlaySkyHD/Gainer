namespace Gainer.Infrastructure.Persistence;

/// <summary>
/// What is left of an app session after its account was deleted: only hashes, the account GUID and the time, so a
/// device that refreshes learns about the deletion and removes its local copy. Removed after
/// <see cref="Gainer.Core.Access.AccountSignalPolicy.Retention"/>; no foreign key, because the account no longer exists.
/// </summary>
public sealed class DeletedAccountSession
{
    /// <summary>ID of the deleted session.</summary>
    public Guid Id { get; set; }

    /// <summary>GUID of the deleted account.</summary>
    public Guid AccountId { get; set; }

    /// <summary>SHA-256 hash of the session's current refresh token.</summary>
    public byte[] RefreshTokenHash { get; set; } = [];

    /// <summary>SHA-256 hash of the token replaced by the last rotation, for a device whose last response was lost.</summary>
    public byte[]? PreviousRefreshTokenHash { get; set; }

    /// <summary>When the account was deleted.</summary>
    public DateTimeOffset DeletedAt { get; set; }
}
