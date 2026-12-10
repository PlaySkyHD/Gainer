using System.Text.Json;

namespace Gainer.Contracts.Sync;

public static class AccountExportFormat
{
    public const string Name = "gainer-account-export";
    public const int SchemaVersion = 3;
}

public sealed record AccountExportResourceResponse(
    string ResourceType,
    Guid ResourceId,
    long Version,
    JsonElement Snapshot);

/// <summary>One fact of the user memory in the account export.</summary>
public sealed record UserMemoryExportResponse(
    Guid Id,
    string Category,
    string Text,
    DateTime CreatedAtUtc,
    DateTime UpdatedAtUtc,
    long Version);

/// <summary>One feedback the user sent, without admin data.</summary>
public sealed record FeedbackExportResponse(
    string Category,
    string? Area,
    string Source,
    string Text,
    string Status,
    DateTime CreatedAtUtc);

/// <summary>
/// The GPS track of one cardio session: offsets from the start in milliseconds, latitudes and longitudes in millionths
/// of a degree, altitudes in decimetres (null without altitude).
/// </summary>
public sealed record CardioTrackExportResponse(
    Guid SessionId,
    IReadOnlyList<int> OffsetsMs,
    IReadOnlyList<int> LatitudesE6,
    IReadOnlyList<int> LongitudesE6,
    IReadOnlyList<int?>? AltitudesDm);

/// <summary>
/// The account export file. <see cref="UserMemories" /> was added later without a new schema version; schema version 2
/// added <see cref="Feedback" />, schema version 3 <see cref="CardioTracks" />. These fields are additive: older readers
/// can ignore them.
/// </summary>
public sealed record AccountExportResponse(
    string Format,
    int SchemaVersion,
    int SyncProtocolVersion,
    DateTimeOffset ExportedAtUtc,
    long AsOfRevision,
    IReadOnlyList<AccountExportResourceResponse> Resources,
    IReadOnlyList<UserMemoryExportResponse>? UserMemories = null,
    IReadOnlyList<FeedbackExportResponse>? Feedback = null,
    IReadOnlyList<CardioTrackExportResponse>? CardioTracks = null)
{
    /// <summary>The user's share links, without token, hash and snapshot; added without a new schema version.</summary>
    public IReadOnlyList<Gainer.Contracts.Sharing.ShareLinkExportResponse>? ShareLinks { get; init; }
}
