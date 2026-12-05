using Gainer.Core.Security;

namespace Gainer.Core.Access;

/// <summary>
/// The account's explicit consent to store and process its health data in Gainer (Art. 9 (2) (a) GDPR). A revocation
/// keeps the row with its time, so admins see that the account asked for deletion.
/// </summary>
public sealed class HealthConsent : UserOwnedEntity
{
    /// <summary>Version of the consent notice the user agreed to; null when the account revoked without consenting.</summary>
    public int? Version { get; set; }

    public DateTime? GrantedAtUtc { get; set; }

    /// <summary>When the user revoked the consent; null while the consent stands.</summary>
    public DateTime? RevokedAtUtc { get; set; }
}

/// <summary>The current version of the consent notice and the rule which stored consent still counts.</summary>
public static class HealthConsentPolicy
{
    /// <summary>Raise when the notice text changes materially; older consent then counts as not given.</summary>
    public const int CurrentVersion = 1;

    /// <summary>Only consent to the current notice without a later revocation counts.</summary>
    public static bool IsCurrent(int? version, DateTime? revokedAtUtc) =>
        IsCurrent(version, revokedAtUtc, CurrentVersion);

    /// <summary>Same rule against an explicit notice version, so tests can raise it.</summary>
    public static bool IsCurrent(int? version, DateTime? revokedAtUtc, int currentVersion) =>
        revokedAtUtc is null && version == currentVersion;
}

/// <summary>Consent of the signed-in user. <see cref="IsGranted" /> is true only for the current version.</summary>
public sealed record HealthConsentStatus(int? Version, DateTime? GrantedAtUtc, DateTime? RevokedAtUtc)
{
    public static HealthConsentStatus None { get; } = new(null, null, null);

    public bool IsGranted => HealthConsentPolicy.IsCurrent(Version, RevokedAtUtc);
}

/// <summary>Reads, grants and revokes the health-data consent of the user from the session.</summary>
public interface IHealthConsents
{
    Task<HealthConsentStatus> GetAsync(CancellationToken cancellationToken = default);

    /// <summary>
    /// Grants or renews consent; throws <see cref="HealthConsentVersionMismatchException" /> for any other version.
    /// </summary>
    Task<HealthConsentStatus> GrantAsync(int version, CancellationToken cancellationToken = default);

    /// <summary>
    /// Locks and marks the account like a deletion request with reason <see cref="AccountDeletionRequestReason.ConsentWithdrawn" />,
    /// then stores the revocation time. Refuses for the last active admin.
    /// </summary>
    Task<AccountDeletionRequestResult> RevokeAsync(CancellationToken cancellationToken = default);
}

/// <summary>The client agreed to a notice version other than the current one.</summary>
public sealed class HealthConsentVersionMismatchException(int version)
    : Exception($"Consent version {version} is not the current version {HealthConsentPolicy.CurrentVersion}.")
{
    public const string Code = "health_consent_version_mismatch";
}
