using System.Text.Json;
using System.Text.Json.Serialization;
using Gainer.Core.Sync;
using Microsoft.EntityFrameworkCore;

namespace Gainer.Infrastructure.Persistence;

/// <summary>
/// Writes one batch of captured changes to the user's change feed. Sync pushes and server-side corrections share it,
/// so every write advances the revision and reaches the devices the same way. Callers hold a transaction.
/// </summary>
internal static class SyncChangeFeedWriter
{
    internal static JsonSerializerOptions JsonOptions { get; } = CreateJsonOptions();

    /// <summary>Locks the user's sync state for the rest of the transaction; null when no device ever registered.</summary>
    internal static Task<UserSyncState?> LockStateAsync(
        AppDbContext context,
        Guid userId,
        CancellationToken cancellationToken) =>
        context.UserSyncStates
            .FromSqlInterpolated($"SELECT * FROM sync.user_state WHERE \"UserId\" = {userId} FOR UPDATE")
            .SingleOrDefaultAsync(cancellationToken);

    /// <summary>Expires stale handovers and refuses writes while one is pending, because it froze the revision.</summary>
    internal static async Task EnsureNoHandoverInProgressAsync(
        AppDbContext context,
        Guid userId,
        DateTime now,
        CancellationToken cancellationToken)
    {
        List<SyncHandover> expiredHandovers = await context.SyncHandovers
            .Where(item => item.UserId == userId
                && item.Status == SyncHandoverStatuses.Pending
                && item.ExpiresAtUtc <= now)
            .ToListAsync(cancellationToken);
        foreach (SyncHandover expired in expiredHandovers)
        {
            expired.Status = SyncHandoverStatuses.Expired;
            expired.ProtectedCode = null;
        }
        if (await context.SyncHandovers.AnyAsync(
                item => item.UserId == userId
                    && item.Status == SyncHandoverStatuses.Pending
                    && item.ExpiresAtUtc > now,
                cancellationToken))
        {
            throw new SyncMutationConflictException(
                "handover_in_progress",
                "Writes are paused while a device handover is in progress.");
        }
    }

    /// <summary>Advances the revision and adds the batch; <paramref name="mutationId"/> is null for server-side changes.</summary>
    internal static long Append(
        AppDbContext context,
        UserSyncState state,
        Guid? mutationId,
        IReadOnlyList<ExecutedSyncChange> changes,
        DateTime now)
    {
        if (changes.Count is < 1 or > SyncChangeBatchLimits.MaximumChanges)
        {
            throw new InvalidOperationException(
                $"A change batch must hold between one and {SyncChangeBatchLimits.MaximumChanges} changes.");
        }
        long revision = checked(state.CurrentRevision + 1);
        state.CurrentRevision = revision;
        state.UpdatedAtUtc = now;
        state.Version++;

        Guid batchId = Guid.NewGuid();
        context.ChangeBatches.Add(new ChangeBatch
        {
            Id = batchId,
            Revision = revision,
            MutationId = mutationId,
            CreatedAtUtc = now,
        });
        for (int position = 0; position < changes.Count; position++)
        {
            ExecutedSyncChange change = changes[position];
            context.ChangeItems.Add(new ChangeItem
            {
                Id = Guid.NewGuid(),
                BatchId = batchId,
                Position = position,
                ResourceType = change.Resource.Kind.ToString(),
                ResourceId = change.Resource.ResourceId,
                ResourceVersion = change.Version,
                IsTombstone = change.IsTombstone,
                SnapshotJson = change.IsTombstone ? null : JsonSerializer.Serialize(change.Snapshot, JsonOptions),
            });
        }
        return revision;
    }

    private static JsonSerializerOptions CreateJsonOptions()
    {
        var options = new JsonSerializerOptions(JsonSerializerDefaults.Web);
        options.Converters.Add(new JsonStringEnumConverter());
        return options;
    }
}
