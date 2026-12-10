using System.Text.Json;
using Gainer.Core.Mutations;

namespace Gainer.Core.Sync;

/// <summary>Limits of one batch in the change feed.</summary>
public static class SyncChangeBatchLimits
{
    /// <summary>A batch, and therefore one mutation or one server-side correction, holds at most this many changes.</summary>
    public const int MaximumChanges = 100;
}

public sealed record ProcessSyncMutationCommand(
    Guid MutationId,
    CanonicalMutationContent Content);

public sealed record ExecutedSyncChange(
    ResourceKey Resource,
    long Version,
    object? Snapshot,
    bool IsTombstone = false);

public sealed record SyncMutationExecutionResult(IReadOnlyList<ExecutedSyncChange> Changes);

public sealed record ProcessedSyncMutationResult(
    Guid MutationId,
    bool Replayed,
    long Revision,
    IReadOnlyList<ExecutedSyncChange> Changes);

public interface ISyncMutationExecutor
{
    Task<SyncMutationExecutionResult> ExecuteAsync(
        Guid mutationId,
        CanonicalMutationContent content,
        CancellationToken cancellationToken = default);
}

public interface ISyncMutationProcessor
{
    Task<ProcessedSyncMutationResult> ProcessAsync(
        ProcessSyncMutationCommand command,
        CancellationToken cancellationToken = default);
}

public sealed record BeginSyncHandoverCommand(
    Guid RequestId,
    Guid SourceClientId,
    long ExpectedRevision);

public sealed record BeginSyncHandoverResult(
    Guid HandoverId,
    string OneTimeCode,
    long FrozenRevision,
    DateTime ExpiresAtUtc);

public sealed record CompleteSyncHandoverCommand(
    Guid HandoverId,
    string OneTimeCode,
    Guid TargetClientId,
    long CaughtUpRevision);

public sealed record CompleteSyncHandoverResult(
    Guid HandoverId,
    Guid TargetClientId,
    long FrozenRevision,
    bool IsActiveWriter,
    DateTime CompletedAtUtc);

public sealed record CancelSyncHandoverCommand(
    Guid HandoverId,
    Guid SourceClientId);

public interface ISyncHandoverService
{
    Task<BeginSyncHandoverResult> BeginAsync(
        BeginSyncHandoverCommand command,
        CancellationToken cancellationToken = default);

    Task<CompleteSyncHandoverResult> CompleteAsync(
        CompleteSyncHandoverCommand command,
        CancellationToken cancellationToken = default);

    Task CancelAsync(
        CancelSyncHandoverCommand command,
        CancellationToken cancellationToken = default);
}

public sealed class SyncHandoverException(string code, string message, int statusCode = 409)
    : Exception(message)
{
    public string Code { get; } = code;
    public int StatusCode { get; } = statusCode;
}

public abstract class SyncMutationException(string code, string message, Exception? innerException = null)
    : Exception(message, innerException)
{
    public string Code { get; } = code;
}

public class SyncMutationConflictException(string code, string message)
    : SyncMutationException(code, message)
{
    /// <summary>
    /// A stale base version that names the server's current version of the single resource, so the
    /// writing device can rebase its own state on it.
    /// </summary>
    public SyncMutationConflictException(long serverVersion, bool serverDeleted)
        : this("stale_base_version", "The resource changed since the supplied base version.")
    {
        ServerVersion = serverVersion;
        ServerDeleted = serverDeleted;
    }

    /// <summary>Current server version of the resource of a stale mutation; null when unknown.</summary>
    public long? ServerVersion { get; }

    /// <summary>The current server version is a deletion.</summary>
    public bool ServerDeleted { get; }

    /// <summary>
    /// Further facts of the conflict for the client, such as the other saved food that holds a barcode. Values are the
    /// user's own data; they go into the problem response, never into logs.
    /// </summary>
    public IReadOnlyDictionary<string, object?> Details { get; init; } = new Dictionary<string, object?>();
}

/// <summary>A permanent rejection; <paramref name="innerException"/> keeps the server-side cause for logs only.</summary>
public sealed class SyncMutationValidationException(string code, string message, Exception? innerException = null)
    : SyncMutationException(code, message, innerException);

public sealed class SyncUpgradeRequiredException()
    : SyncMutationConflictException("upgrade_required", "The client protocol is no longer supported.");
