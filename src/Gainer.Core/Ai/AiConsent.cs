using Gainer.Core.Security;

namespace Gainer.Core.Ai;

/// <summary>
/// The account's consent to send photos and texts to OpenAI. A missing row means no consent; revoking deletes it.
/// </summary>
public sealed class AiConsent : UserOwnedEntity
{
    /// <summary>Version of the consent notice the user agreed to.</summary>
    public int Version { get; set; }

    public DateTime GrantedAtUtc { get; set; }
}

/// <summary>The current version of the consent notice and the rule which stored consent still counts.</summary>
public static class AiConsentPolicy
{
    /// <summary>Raise when the notice text changes materially; older consent then counts as not given.</summary>
    public const int CurrentVersion = 1;

    /// <summary>Only consent to the current notice counts; a missing or older version does not.</summary>
    public static bool IsCurrent(int? version) => version == CurrentVersion;
}

/// <summary>Consent of the signed-in user. <see cref="IsGranted" /> is true only for the current version.</summary>
public sealed record AiConsentStatus(int? Version, DateTime? GrantedAtUtc)
{
    public static AiConsentStatus None { get; } = new(null, null);

    public bool IsGranted => AiConsentPolicy.IsCurrent(Version);
}

/// <summary>Reads, grants and revokes the AI consent of the user from the session.</summary>
public interface IAiConsents
{
    Task<AiConsentStatus> GetAsync(CancellationToken cancellationToken = default);

    /// <summary>Grants or renews consent; throws <see cref="AiConsentVersionMismatchException" /> for any other version.</summary>
    Task<AiConsentStatus> GrantAsync(int version, CancellationToken cancellationToken = default);

    /// <summary>Removes the consent; succeeds when there is none.</summary>
    Task RevokeAsync(CancellationToken cancellationToken = default);
}

/// <summary>The client agreed to a notice version other than the current one.</summary>
public sealed class AiConsentVersionMismatchException(int version)
    : Exception($"Consent version {version} is not the current version {AiConsentPolicy.CurrentVersion}.")
{
    public const string Code = "ai_consent_version_mismatch";
}
