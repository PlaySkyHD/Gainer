using System.Text.Json;

namespace Gainer.Contracts.Sync;

public static class AccountExportFormat
{
    public const string Name = "gainer-account-export";
    public const int SchemaVersion = 2;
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
/// The account export file. <see cref="UserMemories" /> was added later without a new schema version; schema version 2
/// added <see cref="Feedback" />. Both fields are additive: older readers can ignore them.
/// </summary>
public sealed record AccountExportResponse(
    string Format,
    int SchemaVersion,
    int SyncProtocolVersion,
    DateTimeOffset ExportedAtUtc,
    long AsOfRevision,
    IReadOnlyList<AccountExportResourceResponse> Resources,
    IReadOnlyList<UserMemoryExportResponse>? UserMemories = null,
    IReadOnlyList<FeedbackExportResponse>? Feedback = null)
{
    /// <summary>The user's share links, without token, hash and snapshot; added without a new schema version.</summary>
    public IReadOnlyList<Gainer.Contracts.Sharing.ShareLinkExportResponse>? ShareLinks { get; init; }
}
