using System.Text.Json;
using Gainer.Core.Coach;
using Gainer.Core.Memory;

namespace Gainer.Core.Sync;

/// <summary>Current snapshot of one resource in an account export.</summary>
public sealed record AccountExportResource(
    string ResourceType,
    Guid ResourceId,
    long Version,
    JsonElement Snapshot);

/// <summary>
/// All existing resources of the current user as of one server revision, plus the coach memory and the user memory,
/// which live outside the sync change feed.
/// </summary>
public sealed record AccountDataExport(
    long AsOfRevision,
    IReadOnlyList<AccountExportResource> Resources,
    IReadOnlyList<CoachMemoryItem> CoachMemories,
    IReadOnlyList<UserMemoryItem> UserMemories);

/// <summary>Builds the data export of the authenticated user from the sync change feed.</summary>
public interface IAccountDataExport
{
    Task<AccountDataExport> ExportAsync(CancellationToken cancellationToken = default);
}
