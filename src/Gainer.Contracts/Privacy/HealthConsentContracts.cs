namespace Gainer.Contracts.Privacy;

/// <summary>Consent of the signed-in account to the processing of its health data.</summary>
/// <param name="Granted">True only for consent to <paramref name="CurrentVersion" /> without a later revocation.</param>
/// <param name="Version">Stored version, or null without consent.</param>
/// <param name="GrantedAt">When the stored consent was given, or null.</param>
/// <param name="RevokedAt">When the consent was revoked, or null.</param>
/// <param name="CurrentVersion">Version of the notice the app must show.</param>
public sealed record HealthConsentResponse(
    bool Granted,
    int? Version,
    DateTimeOffset? GrantedAt,
    DateTimeOffset? RevokedAt,
    int CurrentVersion);

/// <summary>Grants consent to the given notice version.</summary>
public sealed record GrantHealthConsentRequest(int Version);
