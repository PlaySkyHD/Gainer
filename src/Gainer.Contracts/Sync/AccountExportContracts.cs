using System.Text.Json;
using Gainer.Contracts.Coach;

namespace Gainer.Contracts.Sync;

public static class AccountExportFormat
{
    public const string Name = "gainer-account-export";
    public const int SchemaVersion = 1;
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

/// <summary>
/// The account export file. <see cref="CoachMemories" /> and <see cref="UserMemories" /> were added later without a new
/// schema version: readers of schema version 1 that do not know the fields can ignore them.
/// </summary>
public sealed record AccountExportResponse(
    string Format,
    int SchemaVersion,
    int SyncProtocolVersion,
    DateTimeOffset ExportedAtUtc,
    long AsOfRevision,
    IReadOnlyList<AccountExportResourceResponse> Resources,
    IReadOnlyList<CoachMemoryResponse>? CoachMemories = null,
    IReadOnlyList<UserMemoryExportResponse>? UserMemories = null);
