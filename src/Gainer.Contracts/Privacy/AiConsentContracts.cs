namespace Gainer.Contracts.Privacy;

/// <summary>Consent of the signed-in account to AI evaluation by OpenAI.</summary>
/// <param name="Granted">True only for consent to <paramref name="CurrentVersion" />.</param>
/// <param name="Version">Stored version, or null without consent.</param>
/// <param name="GrantedAt">When the stored consent was given, or null.</param>
/// <param name="CurrentVersion">Version of the notice the app must show.</param>
public sealed record AiConsentResponse(bool Granted, int? Version, DateTimeOffset? GrantedAt, int CurrentVersion);

/// <summary>Grants consent to the given notice version.</summary>
public sealed record GrantAiConsentRequest(int Version);
