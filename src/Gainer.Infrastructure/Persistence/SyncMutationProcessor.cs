using System.Data;
using System.Security.Cryptography;
using System.Text.Json;
using Gainer.Contracts.Sync;
using Gainer.Core.BodyTracking;
using Gainer.Core.Mutations;
using Gainer.Core.Profile;
using Gainer.Core.Security;
using Gainer.Core.Sync;
using Gainer.Core.Training;
using Gainer.Core.Nutrition;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Storage;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Logging.Abstractions;
using Npgsql;

namespace Gainer.Infrastructure.Persistence;

public sealed class SyncMutationProcessor(
    AppDbContext context,
    IUserContext userContext,
    ISyncMutationExecutor executor,
    TimeProvider timeProvider,
    ILogger<SyncMutationProcessor>? logger = null) : ISyncMutationProcessor
{
    private const string InvalidPayload = "invalid_payload";

    private static readonly JsonSerializerOptions JsonOptions = SyncChangeFeedWriter.JsonOptions;
    private readonly ILogger log = logger ?? NullLogger<SyncMutationProcessor>.Instance;

    /// <summary>
    /// Operations of the rebuilt training contract and of the contract it replaces, including the removed exercise
    /// category operations; older clients must upgrade before sending them.
    /// </summary>
    private static readonly HashSet<string> TrainingOperations = new(StringComparer.Ordinal)
    {
        "createWorkout", "saveWorkout", "deleteWorkout", "startWorkout", "editWorkout", "completeWorkout", "discardWorkout",
        "createTrainingPlan", "updateTrainingPlan", "archiveTrainingPlan", "reorderTrainingPlans",
        "saveWorkoutTemplate", "archiveWorkoutTemplate", "saveTrainingSchedule", "deleteTrainingSchedule",
        "createCustomExercise", "updateCustomExercise", "archiveCustomExercise",
        "createExerciseCategory", "updateExerciseCategory", "archiveExerciseCategory",
        "mergeExercises",
    };

    public async Task<ProcessedSyncMutationResult> ProcessAsync(
        ProcessSyncMutationCommand command,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(command);
        Guid userId = userContext.UserId ?? throw new UnauthorizedAccessException("An authenticated user is required.");
        ValidateCommand(command);
        byte[] hash = HashOrInvalid(command.Content);

        await using var transaction = await context.Database.BeginTransactionAsync(
            IsolationLevel.Serializable,
            cancellationToken);
        try
        {
            ProcessedMutation? existing = await context.ProcessedMutations.AsNoTracking()
                .SingleOrDefaultAsync(item => item.MutationId == command.MutationId, cancellationToken);
            if (existing is not null) return await ReplayAsync(command, existing, hash, transaction, cancellationToken);
            EnsureProtocolCoversMutation(command);

            SyncClient client = await context.SyncClients.SingleOrDefaultAsync(
                item => item.Id == command.Content.ClientId,
                cancellationToken) ?? throw new SyncMutationConflictException("client_not_registered", "The sync client is not registered.");
            UserSyncState state = await SyncChangeFeedWriter.LockStateAsync(context, userId, cancellationToken)
                ?? throw new InvalidOperationException("The user has no sync state.");
            DateTime now = timeProvider.GetUtcNow().UtcDateTime;
            await SyncChangeFeedWriter.EnsureNoHandoverInProgressAsync(context, userId, now, cancellationToken);
            if (state.ActiveClientId != client.Id)
            {
                throw new SyncMutationConflictException("inactive_client", "This client is not the active writing device.");
            }
            if (command.Content.DependsOnMutationId is { } dependency &&
                !await context.ProcessedMutations.AnyAsync(item => item.MutationId == dependency, cancellationToken))
            {
                throw new SyncMutationConflictException("dependency_not_applied", "The preceding mutation has not been applied.");
            }

            SyncMutationExecutionResult execution = await ExecuteDomainAsync(command, cancellationToken);
            long revision = SyncChangeFeedWriter.Append(context, state, command.MutationId, execution.Changes, now);
            client.LastSeenAtUtc = state.UpdatedAtUtc;
            var storedResult = new StoredMutationResult(revision, ToStoredChanges(execution.Changes));
            context.ProcessedMutations.Add(new ProcessedMutation
            {
                MutationId = command.MutationId,
                ClientId = client.Id,
                ClientSequence = command.Content.ClientSequence,
                ContentHash = hash,
                ResultJson = JsonSerializer.Serialize(storedResult, JsonOptions),
                Revision = revision,
                AppliedAtUtc = state.UpdatedAtUtc,
            });
            await context.SaveChangesAsync(cancellationToken);
            await transaction.CommitAsync(cancellationToken);
            return new ProcessedSyncMutationResult(command.MutationId, false, revision, execution.Changes);
        }
        catch (ActiveWorkoutExistsException)
        {
            throw new SyncMutationConflictException("active_workout_exists", "The user already has an active workout.");
        }
        catch (Exception exception) when (exception is DailyCheckInConflictException or CustomExerciseConflictException or
            BodyGoalConflictException or TrainingPlanConflictException or TrainingScheduleConflictException or WorkoutConflictException or
            NutritionDayConflictException or NutritionDayTemplateConflictException or ReusableMealConflictException or NutritionTargetScheduleConflictException or
            CardioSessionConflictException or WaterIntakeConflictException or UserProfileConflictException or DailyActivityConflictException or
            TrainingRestSettingsConflictException or SavedFoodConflictException or CardioTemplateConflictException or
            DailyRecoveryConflictException or BodyMeasurementConflictException)
        {
            throw await StaleBaseVersionAsync(command, cancellationToken);
        }
        catch (Exception exception) when (exception is DailyCheckInNotFoundException or CustomExerciseNotFoundException or
            TrainingPlanNotFoundException or TrainingScheduleNotFoundException or WorkoutNotFoundException or NutritionDayNotFoundException or
            NutritionDayTemplateNotFoundException or ReusableMealNotFoundException or NutritionTargetScheduleNotFoundException or CardioSessionNotFoundException or
            WaterIntakeNotFoundException or UserProfileNotFoundException or DailyActivityNotFoundException or
            TrainingRestSettingsNotFoundException or SavedFoodNotFoundException or CardioTemplateNotFoundException or
            DailyRecoveryNotFoundException or BodyMeasurementNotFoundException)
        {
            throw new SyncMutationConflictException("resource_not_found", "The resource is no longer available.");
        }
        catch (Exception exception) when (exception is NutritionValidationException or UserProfileValidationException
            or DailyActivityValidationException or DailyRecoveryValidationException or TrainingRestSettingsValidationException
            or BodyMeasurementValidationException)
        {
            throw new SyncMutationValidationException(
                InvalidPayload, "The nutrition, profile, daily activity, daily recovery, body measurement or rest settings payload is invalid.");
        }
        catch (Exception exception) when (exception is DailyActivityDayExistsException or DailyRecoveryDayExistsException
            or WaterIntakeDayExistsException or BodyMeasurementDayExistsException)
        {
            throw DayAlreadyStored(exception);
        }
        catch (Exception exception) when (IsRetryableConcurrency(exception))
        {
            throw new SyncMutationConflictException("concurrent_mutation", "Another mutation advanced the user state concurrently.");
        }
        catch (DbUpdateException exception) when (IsClientSequenceReuse(exception))
        {
            // Another mutation id already holds this client sequence (e.g. a reset sequence counter). Resending fails
            // the same way on every retry, so it is a permanent envelope error, not a concurrent mutation.
            log.LogWarning(
                "Sync mutation rejected: client sequence already used (SqlState {SqlState}, constraint {Constraint}).",
                PersistenceErrors.FindPostgres(exception)?.SqlState,
                PersistenceErrors.FindPostgres(exception)?.ConstraintName);
            throw new SyncMutationValidationException(
                "invalid_envelope",
                "The client sequence was already used by another mutation.",
                exception);
        }
    }

    /// <summary>Another id already holds the local date; resending cannot resolve that, so it is no version conflict.</summary>
    private static SyncMutationValidationException DayAlreadyStored(Exception exception) => exception switch
    {
        DailyActivityDayExistsException => new(
            "daily_activity_day_exists", "Another daily activity id already holds this local date."),
        DailyRecoveryDayExistsException => new(
            "daily_recovery_day_exists", "Another daily recovery id already holds this local date."),
        BodyMeasurementDayExistsException => new(
            "body_measurement_day_exists", "Another body measurement id already holds this local date."),
        _ => new("water_day_exists", "Another water intake id already holds this local date."),
    };

    /// <summary>
    /// Runs the domain handler. Every handler saves its own changes, so a database error raised here comes from the
    /// domain tables, while the sync tables are written afterwards. Integrity violations (class 23) and data
    /// exceptions such as numeric overflow (class 22) that the handler did not classify as a stored stand fail the
    /// same way on every retry: they become a permanent invalid payload. The phase decides instead of the schema of
    /// the error, because data exceptions carry no schema or table name.
    /// </summary>
    private async Task<SyncMutationExecutionResult> ExecuteDomainAsync(
        ProcessSyncMutationCommand command,
        CancellationToken cancellationToken)
    {
        try
        {
            return await executor.ExecuteAsync(command.MutationId, command.Content, cancellationToken);
        }
        catch (SavedFoodBarcodeTakenException exception)
        {
            // The app keeps its state and shows the conflict with the name of the other food.
            throw new SyncMutationConflictException(
                "saved_food_barcode_taken",
                "Another active saved food already has this barcode.")
            {
                Details = new Dictionary<string, object?>
                {
                    ["savedFoodId"] = exception.SavedFoodId,
                    ["name"] = exception.SavedFoodName,
                },
            };
        }
        catch (SavedFoodLimitReachedException)
        {
            throw new SyncMutationConflictException(
                "saved_food_limit_reached",
                $"At most {NutritionLimits.MaxSavedFoods} saved foods can be active.");
        }
        catch (DbUpdateException exception) when (
            PersistenceErrors.FindPostgres(exception) is { SqlState: { } state } &&
            (state.StartsWith("23", StringComparison.Ordinal) || state.StartsWith("22", StringComparison.Ordinal)))
        {
            PostgresException postgres = PersistenceErrors.FindPostgres(exception)!;
            // Identifiers of the violated rule only: the message and detail texts can quote stored or sent values.
            log.LogWarning(
                "Sync mutation {Operation} rejected by the database: SqlState {SqlState}, constraint {Constraint}, table {Schema}.{Table}, column {Column}.",
                ForLog(command.Content.Operation),
                postgres.SqlState,
                postgres.ConstraintName,
                postgres.SchemaName,
                postgres.TableName,
                postgres.ColumnName);
            throw new SyncMutationValidationException(
                InvalidPayload,
                "The mutation payload conflicts with stored data.",
                exception);
        }
        catch (SyncMutationValidationException exception) when (exception.InnerException is JsonException json)
        {
            // The path names the field only; the serializer message could quote payload values.
            log.LogWarning(
                "Sync mutation {Operation} has an invalid payload at {JsonPath}.",
                ForLog(command.Content.Operation),
                ForLog(json.Path));
            throw;
        }
    }

    /// <summary>
    /// Client-sent values can contain line breaks that would forge extra log entries; they are replaced before
    /// logging.
    /// </summary>
    private static string? ForLog(string? value) =>
        value?.Replace("\r", string.Empty, StringComparison.Ordinal).Replace("\n", string.Empty, StringComparison.Ordinal);

    private byte[] HashOrInvalid(CanonicalMutationContent content)
    {
        try
        {
            return CanonicalMutationHasher.Hash(content);
        }
        catch (InvalidOperationException exception)
        {
            // Missing payload, duplicate keys or numbers outside the decimal range cannot be hashed canonically. The
            // hasher's messages name the rule without quoting payload values; the operation is not validated yet and
            // stays out of the log.
            log.LogWarning("Sync mutation payload cannot be hashed canonically: {Reason}", exception.Message);
            throw new SyncMutationValidationException(InvalidPayload, "The mutation payload is invalid.", exception);
        }
    }

    /// <summary>
    /// Reports the server's latest version of the single resource of a rejected mutation. A lost
    /// response leaves the writing device one version behind its own change; with this version it
    /// can rebase instead of staying in conflict. The change feed holds the latest version of every
    /// resource; the user filter keeps foreign resources out.
    /// Like a Git push that is not a fast-forward, the version stays unnamed when any version above the
    /// base came from elsewhere (the server, such as a connected assistant, or another device): the
    /// device would otherwise resend its state on top and overwrite that change. It then pulls and
    /// merges instead.
    /// </summary>
    private async Task<SyncMutationConflictException> StaleBaseVersionAsync(
        ProcessSyncMutationCommand command,
        CancellationToken cancellationToken)
    {
        if (command.Content.Resources is not [CanonicalResourceVersion resource])
        {
            return Stale();
        }

        context.ChangeTracker.Clear();
        try
        {
            var latest = await context.ChangeItems.AsNoTracking()
                .Where(item => item.ResourceType == resource.ResourceType && item.ResourceId == resource.ResourceId)
                .OrderByDescending(item => item.ResourceVersion)
                .Select(item => new { item.ResourceVersion, item.IsTombstone })
                .FirstOrDefaultAsync(cancellationToken);
            if (latest is null)
            {
                return Stale();
            }

            return latest.ResourceVersion > resource.BaseVersion &&
                !await NewerVersionsAreOwnAsync(resource, command.Content.ClientId, cancellationToken)
                ? Stale()
                : new SyncMutationConflictException(latest.ResourceVersion, latest.IsTombstone);
        }
        catch (System.Data.Common.DbException)
        {
            // An aborted transaction cannot answer; the conflict then stays without a version, as before.
            return Stale();
        }
    }

    /// <summary>
    /// True when every version of the resource above the base came from a mutation this client sent. A batch without
    /// an origin mutation is a server-side change and never counts as own.
    /// </summary>
    private async Task<bool> NewerVersionsAreOwnAsync(
        CanonicalResourceVersion resource,
        Guid clientId,
        CancellationToken cancellationToken)
    {
        List<Guid?> origins = await context.ChangeItems.AsNoTracking()
            .Where(item => item.ResourceType == resource.ResourceType
                && item.ResourceId == resource.ResourceId
                && item.ResourceVersion > resource.BaseVersion)
            .Join(context.ChangeBatches, item => item.BatchId, batch => batch.Id, (_, batch) => batch.MutationId)
            .Distinct()
            .ToListAsync(cancellationToken);
        if (origins.Count == 0 || origins.Any(origin => origin is null))
        {
            return false;
        }

        List<Guid> mutationIds = origins.Select(origin => origin!.Value).ToList();
        int own = await context.ProcessedMutations.AsNoTracking()
            .CountAsync(item => mutationIds.Contains(item.MutationId) && item.ClientId == clientId, cancellationToken);
        return own == mutationIds.Count;
    }

    private static SyncMutationConflictException Stale() =>
        new("stale_base_version", "The resource changed since the supplied base version.");

    private static List<StoredChange> ToStoredChanges(IReadOnlyList<ExecutedSyncChange> changes) =>
        changes.Select(change => new StoredChange(
            change.Resource.Kind.ToString(),
            change.Resource.ResourceId,
            change.Version,
            change.IsTombstone ? null : JsonSerializer.SerializeToElement(change.Snapshot, JsonOptions),
            change.IsTombstone)).ToList();

    private static async Task<ProcessedSyncMutationResult> ReplayAsync(
        ProcessSyncMutationCommand command,
        ProcessedMutation existing,
        byte[] hash,
        IDbContextTransaction transaction,
        CancellationToken cancellationToken)
    {
        if (!CryptographicOperations.FixedTimeEquals(existing.ContentHash, hash))
        {
            throw new SyncMutationConflictException(
                "mutation_id_reused",
                "The mutation id was already used with different content.");
        }
        StoredMutationResult stored = JsonSerializer.Deserialize<StoredMutationResult>(existing.ResultJson, JsonOptions)
            ?? throw new InvalidOperationException("The stored mutation receipt is invalid.");
        await transaction.RollbackAsync(cancellationToken);
        return new ProcessedSyncMutationResult(
            command.MutationId, true, stored.Revision,
            stored.Changes.Select(change => new ExecutedSyncChange(
                ResourceKey.Create(StoredResourceKind(change.ResourceType), change.ResourceId),
                change.Version,
                change.Snapshot,
                change.IsTombstone)).ToList());
    }

    /// <summary>Receipts of removed resource types (such as the workout rotation) are rejected like their operation.</summary>
    private static ResourceKind StoredResourceKind(string resourceType) =>
        Enum.TryParse(resourceType, ignoreCase: false, out ResourceKind kind) && Enum.IsDefined(kind) &&
        string.Equals(kind.ToString(), resourceType, StringComparison.Ordinal)
            ? kind
            : throw new SyncMutationValidationException("unsupported_operation", "The mutation operation is not supported.");

    private static void ValidateCommand(ProcessSyncMutationCommand command)
    {
        if (command.Content.Resources is null || command.Content.Resources.Any(item => item is null))
        {
            throw new SyncMutationValidationException("invalid_resources", "The mutation resource expectations are invalid.");
        }
        if (command.MutationId == Guid.Empty || command.Content.ClientId == Guid.Empty ||
            command.Content.ClientSequence <= 0 || string.IsNullOrWhiteSpace(command.Content.Operation))
        {
            throw new SyncMutationValidationException("invalid_envelope", "The mutation envelope is invalid.");
        }
        if (command.Content.ProtocolVersion is < SyncProtocol.PreviousVersion or > SyncProtocol.CurrentVersion)
        {
            throw new SyncUpgradeRequiredException();
        }
        if (command.Content.Resources.Count is < 1 or > SyncProtocol.MaximumResourcesPerMutation ||
            command.Content.Resources.Any(item => item.ResourceId == Guid.Empty || item.BaseVersion < 0 || string.IsNullOrWhiteSpace(item.ResourceType)))
        {
            throw new SyncMutationValidationException("invalid_resources", "The mutation resource expectations are invalid.");
        }
    }

    /// <summary>
    /// Rejects a new mutation whose resources or operation its protocol does not cover. Runs after the receipt
    /// lookup: a retry of a mutation that was applied before a type got its minimum protocol must still get its
    /// receipt, or the updated app would resend the id with another protocol and hit <c>mutation_id_reused</c>.
    /// The operation check stays next to the resource check because it does not depend on the declared resources
    /// and also covers operations of removed types.
    /// </summary>
    private static void EnsureProtocolCoversMutation(ProcessSyncMutationCommand command)
    {
        int protocol = command.Content.ProtocolVersion;
        if (command.Content.Resources.Any(item => !SyncResourceProtocol.Supports(protocol, item.ResourceType)) ||
            (protocol < SyncProtocol.TrainingContractVersion && TrainingOperations.Contains(command.Content.Operation)))
        {
            throw new SyncUpgradeRequiredException();
        }
    }

    /// <summary>
    /// Serialization failures and deadlocks resolve on retry. A unique violation only does so where a parallel request
    /// won a real race: the same mutation id (receipt key or its batch) or the same revision. Every other unique
    /// violation stays on every retry. Rejections this processor already classified are never retried.
    /// </summary>
    private bool IsRetryableConcurrency(Exception exception) =>
        exception is not SyncMutationException && (
            context.IsConcurrentChangeFeedWrite(exception) ||
            context.IsKeyViolation<ProcessedMutation>(exception) ||
            context.IsUniqueIndexViolation<ChangeBatch>(exception, nameof(ChangeBatch.UserId), nameof(ChangeBatch.MutationId)));

    /// <summary>The unique index on user, client and client sequence of the mutation receipts.</summary>
    private bool IsClientSequenceReuse(DbUpdateException exception) =>
        context.IsUniqueIndexViolation<ProcessedMutation>(
            exception,
            nameof(ProcessedMutation.UserId),
            nameof(ProcessedMutation.ClientId),
            nameof(ProcessedMutation.ClientSequence));

    private sealed record StoredMutationResult(long Revision, IReadOnlyList<StoredChange> Changes);
    private sealed record StoredChange(
        string ResourceType,
        Guid ResourceId,
        long Version,
        JsonElement? Snapshot,
        bool IsTombstone);
}
