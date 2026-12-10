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

/// <summary>The GPS track of one own cardio session in an account export, in the units it is stored in.</summary>
public sealed record CardioTrackExportItem(
    Guid SessionId,
    IReadOnlyList<int> OffsetsMs,
    IReadOnlyList<int> LatitudesE6,
    IReadOnlyList<int> LongitudesE6,
    IReadOnlyList<int?>? AltitudesDm);

/// <summary>
/// All existing resources of the current user as of one server revision, plus the user memory, the user's own
/// feedback and the GPS tracks of cardio sessions, which live outside the sync change feed.
/// </summary>
public sealed record AccountDataExport(
    long AsOfRevision,
    IReadOnlyList<AccountExportResource> Resources,
    IReadOnlyList<UserMemoryItem> UserMemories,
    IReadOnlyList<FeedbackExportItem> Feedback,
    IReadOnlyList<CardioTrackExportItem> CardioTracks)
{
    /// <summary>The user's share links without token, hash and snapshot.</summary>
    public IReadOnlyList<ShareLinkSummary> ShareLinks { get; init; } = [];
}

/// <summary>Builds the data export of the authenticated user from the sync change feed.</summary>
public interface IAccountDataExport
{
    Task<AccountDataExport> ExportAsync(CancellationToken cancellationToken = default);
}
