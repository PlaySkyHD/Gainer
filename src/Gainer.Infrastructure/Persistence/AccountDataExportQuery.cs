using System.Data;
using System.Text.Json;
using Gainer.Core.Feedback;
using Gainer.Core.Sharing;
using Gainer.Core.Memory;
using Gainer.Core.Sync;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Storage;

namespace Gainer.Infrastructure.Persistence;

/// <summary>
/// Takes the newest change of every resource from the user-scoped change feed and drops
/// tombstones. Ordering uses the batch revision, not the resource version, because a hard
/// deleted resource recreated under the same id starts again at version 1. The user memory, the user's feedback and the
/// GPS tracks of cardio sessions are not part of the change feed and are read from their own tables.
/// </summary>
public sealed class AccountDataExportQuery(AppDbContext context) : IAccountDataExport
{
    public async Task<AccountDataExport> ExportAsync(CancellationToken cancellationToken = default)
    {
        await using IDbContextTransaction transaction = await context.Database.BeginTransactionAsync(
            IsolationLevel.RepeatableRead, cancellationToken);
        long revision = await context.ChangeBatches.AsNoTracking()
            .MaxAsync(batch => (long?)batch.Revision, cancellationToken) ?? 0;
        var latest = await (
                from item in context.ChangeItems.AsNoTracking()
                join batch in context.ChangeBatches.AsNoTracking() on item.BatchId equals batch.Id
                where !item.IsTombstone
                      && !(from newerItem in context.ChangeItems
                           join newerBatch in context.ChangeBatches on newerItem.BatchId equals newerBatch.Id
                           where newerItem.ResourceType == item.ResourceType
                                 && newerItem.ResourceId == item.ResourceId
                                 && newerBatch.Revision > batch.Revision
                           select newerItem.Id).Any()
                orderby item.ResourceType, item.ResourceId
                select new { item.ResourceType, item.ResourceId, item.ResourceVersion, item.SnapshotJson })
            .ToListAsync(cancellationToken);
        // Same snapshot as the resources; the query filter keeps it to the current user. The review flag only
        // matters to assistants; the export keeps the stored facts.
        List<UserMemoryItem> userMemories = await context.UserMemoryEntries.AsNoTracking()
            .OrderBy(item => item.CreatedAtUtc)
            .ThenBy(item => item.Id)
            .Select(item => new UserMemoryItem(
                item.Id, item.Category, item.Text, item.CreatedAtUtc, item.UpdatedAtUtc, item.Version, false))
            .ToListAsync(cancellationToken);
        List<FeedbackExportItem> feedback = await context.FeedbackEntries.AsNoTracking()
            .OrderBy(item => item.CreatedAtUtc)
            .ThenBy(item => item.Id)
            .Select(item => new FeedbackExportItem(
                item.Category, item.Area, item.Source, item.Text, item.Status, item.CreatedAtUtc))
            .ToListAsync(cancellationToken);
        // A track is deleted with its session, so only tracks of existing own sessions remain.
        List<CardioTrackExportItem> cardioTracks = await context.CardioTracks.AsNoTracking()
            .OrderBy(item => item.SessionId)
            .Select(item => new CardioTrackExportItem(
                item.SessionId, item.OffsetsMs, item.LatitudesE6, item.LongitudesE6, item.AltitudesDm))
            .ToListAsync(cancellationToken);
        var shareLinks = await context.ShareLinks.AsNoTracking()
            .OrderBy(item => item.CreatedAtUtc)
            .ThenBy(item => item.Id)
            .Select(item => new
            {
                item.Id,
                item.Kind,
                item.WorkoutId,
                item.LocalDate,
                item.CardioSessionId,
                item.Title,
                item.IncludeNotes,
                item.IncludeBodyWeight,
                item.IncludeMeals,
                item.IncludeHeartRate,
                item.DisplayName,
                item.CreatedAtUtc,
                item.ExpiresAtUtc,
            })
            .ToListAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);
        return new AccountDataExport(
            revision,
            latest.Select(item => new AccountExportResource(
                item.ResourceType,
                item.ResourceId,
                item.ResourceVersion,
                JsonDocument.Parse(item.SnapshotJson!).RootElement.Clone())).ToList(),
            userMemories,
            feedback,
            cardioTracks)
        {
            ShareLinks = shareLinks.Select(item => new ShareLinkSummary(
                item.Id,
                new ShareLinkTarget(item.Kind, item.WorkoutId, item.LocalDate, item.CardioSessionId),
                item.Title,
                new ShareLinkInclude(item.IncludeNotes, item.IncludeBodyWeight, item.IncludeMeals, item.IncludeHeartRate),
                item.DisplayName,
                DateTime.SpecifyKind(item.CreatedAtUtc, DateTimeKind.Utc),
                item.ExpiresAtUtc is { } expires ? DateTime.SpecifyKind(expires, DateTimeKind.Utc) : null)).ToList(),
        };
    }
}
