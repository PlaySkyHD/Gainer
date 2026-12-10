using System.Text.Json;
using Gainer.Core.Feedback;
using Gainer.Core.Memory;
using Gainer.Core.Sharing;

namespace Gainer.Core.Sync;

/// <summary>Current snapshot of one resource in an account export.</summary>
public sealed record AccountExportResource(
    string ResourceType,
    Guid ResourceId,
    long Version,
    JsonElement Snapshot);

/// <summary>
/// All existing resources of the current user as of one server revision, plus the user memory and the user's own
/// feedback, which live outside the sync change feed.
/// </summary>
public sealed record AccountDataExport(
    long AsOfRevision,
    IReadOnlyList<AccountExportResource> Resources,
    IReadOnlyList<UserMemoryItem> UserMemories,
    IReadOnlyList<FeedbackExportItem> Feedback)
{
    /// <summary>The user's share links without token, hash and snapshot.</summary>
    public IReadOnlyList<ShareLinkSummary> ShareLinks { get; init; } = [];
}

/// <summary>Builds the data export of the authenticated user from the sync change feed.</summary>
public interface IAccountDataExport
{
    Task<AccountDataExport> ExportAsync(CancellationToken cancellationToken = default);
}
