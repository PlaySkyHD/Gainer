using System.Data;
using Gainer.Core.Mutations;
using Gainer.Core.Security;
using Gainer.Core.Sync;
using Gainer.Core.Training;
using Microsoft.EntityFrameworkCore;

namespace Gainer.Infrastructure.Persistence;

/// <summary>
/// Corrects the muscles of the current user's own exercises. Each change runs through
/// <see cref="CustomExerciseMutationHandler.UpdateAsync" /> with a change collector, exactly like an
/// <c>updateCustomExercise</c> sync push, and all changes land in one change-feed batch without an origin mutation.
/// Devices therefore pull them as a foreign change. A dry run takes the same path, including the sync-state lock, the
/// handover check and the batch, and rolls back, so it reports exactly what an applying run would do.
/// </summary>
public sealed class ExerciseMuscleCorrector(
    AppDbContext context,
    IUserContext userContext,
    TimeProvider timeProvider) : IExerciseMuscleCorrector
{
    public async Task<ExerciseMuscleCorrectionResult> CorrectAsync(
        IReadOnlyList<ExerciseMuscleChange> changes,
        bool apply,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(changes);
        Guid userId = userContext.UserId
            ?? throw new UnauthorizedAccessException("An authenticated user is required.");
        try
        {
            return await RunAsync(userId, changes, apply, cancellationToken);
        }
        catch (Exception exception) when (context.IsConcurrentChangeFeedWrite(exception))
        {
            throw new CustomExerciseConflictException("Another write changed the user's data concurrently.");
        }
    }

    private async Task<ExerciseMuscleCorrectionResult> RunAsync(
        Guid userId,
        IReadOnlyList<ExerciseMuscleChange> changes,
        bool apply,
        CancellationToken cancellationToken)
    {
        await using var transaction = await context.Database.BeginTransactionAsync(
            IsolationLevel.Serializable,
            cancellationToken);
        // Same lock order as a sync push: the user state first, so a parallel push waits instead of interleaving.
        UserSyncState state = await SyncChangeFeedWriter.LockStateAsync(context, userId, cancellationToken)
            ?? throw new ExerciseMuscleCorrectionStateException(
                "The account has no sync state; no device has registered yet.");
        DateTime now = timeProvider.GetUtcNow().UtcDateTime;
        await SyncChangeFeedWriter.EnsureNoHandoverInProgressAsync(context, userId, now, cancellationToken);

        StoredExercises stored = await LoadAsync(userId, cancellationToken);
        ExerciseMuscleCorrectionPlan plan = ExerciseMuscleCorrectionPlanner.Plan(changes, stored.ToCandidates());
        var collector = new ChangeCollector();
        plan = await ExecuteAsync(plan, stored, collector, cancellationToken);
        long? revision = collector.Changes.Count > 0
            ? SyncChangeFeedWriter.Append(context, state, mutationId: null, SyncMutationExecutor.Result(collector).Changes, now)
            : null;
        await context.SaveChangesAsync(cancellationToken);

        if (!apply || !plan.CanApply || revision is null)
        {
            await transaction.RollbackAsync(cancellationToken);
            return new ExerciseMuscleCorrectionResult(plan, Applied: false, Revision: null);
        }
        await transaction.CommitAsync(cancellationToken);
        return new ExerciseMuscleCorrectionResult(plan, Applied: true, revision);
    }

    /// <summary>
    /// Runs every matched change through the handler. A validation rejection leaves nothing modified (the handler
    /// validates before it changes tracked state), so the remaining changes still run and the report names them all.
    /// </summary>
    private async Task<ExerciseMuscleCorrectionPlan> ExecuteAsync(
        ExerciseMuscleCorrectionPlan plan,
        StoredExercises stored,
        ChangeCollector collector,
        CancellationToken cancellationToken)
    {
        var handler = new CustomExerciseMutationHandler(context, userContext, timeProvider, collector);
        var items = new List<ExerciseMuscleCorrectionItem>(plan.Items.Count);
        foreach (ExerciseMuscleCorrectionItem item in plan.Items)
        {
            items.Add(item.Status == ExerciseMuscleCorrectionStatus.Matched
                ? await UpdateAsync(handler, item, stored, cancellationToken)
                : item);
        }
        return new ExerciseMuscleCorrectionPlan(items);
    }

    private async Task<StoredExercises> LoadAsync(Guid userId, CancellationToken cancellationToken)
    {
        // Tracked once: the handler's own lookups then reuse these instances.
        List<Exercise> exercises = await context.Exercises
            .Where(item => item.OwnerUserId == userId && !item.IsArchived)
            .ToListAsync(cancellationToken);
        Guid[] exerciseIds = exercises.Select(item => item.Id).ToArray();
        var assignments = await context.ExerciseCategoryAssignments.AsNoTracking()
            .Where(item => exerciseIds.Contains(item.ExerciseId))
            .Select(item => new { item.ExerciseId, item.CategoryId })
            .ToListAsync(cancellationToken);
        ILookup<Guid, Guid> categories = assignments.ToLookup(item => item.ExerciseId, item => item.CategoryId);
        return new StoredExercises(exercises.ToDictionary(item => item.Id), categories);
    }

    /// <summary>Sends the stored values unchanged except for the muscles, based on the version the plan saw.</summary>
    private static async Task<ExerciseMuscleCorrectionItem> UpdateAsync(
        CustomExerciseMutationHandler handler,
        ExerciseMuscleCorrectionItem item,
        StoredExercises stored,
        CancellationToken cancellationToken)
    {
        ExerciseMuscleCandidate candidate = item.Exercise!;
        MuscleAssignment requested = item.Requested!;
        Exercise exercise = stored.Exercises[candidate.ExerciseId];
        Guid[] categoryIds = [.. stored.Categories[candidate.ExerciseId]];
        CustomExerciseValues values = CustomExerciseMutationHandler.Snapshot(exercise, categoryIds).Values with
        {
            PrimaryMuscles = requested.Primary,
            SecondaryMuscles = requested.Secondary,
        };
        // The handler ignores the metadata; a server-side change has no client and no client sequence.
        MutationMetadata metadata = MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1);
        try
        {
            await handler.UpdateAsync(
                UpdateCustomExerciseMutation.Create(metadata, candidate.ExerciseId, candidate.Version, values),
                cancellationToken);
            return item;
        }
        catch (CustomExerciseValidationException exception)
        {
            return item with
            {
                Status = ExerciseMuscleCorrectionStatus.Rejected,
                Error = $"The stored exercise does not pass the update check ({string.Join(", ", exception.Errors.Keys.Order(StringComparer.Ordinal))}).",
            };
        }
    }

    private sealed record StoredExercises(Dictionary<Guid, Exercise> Exercises, ILookup<Guid, Guid> Categories)
    {
        public List<ExerciseMuscleCandidate> ToCandidates() => Exercises.Values
            .Select(exercise => new ExerciseMuscleCandidate(
                exercise.Id,
                exercise.Name,
                exercise.Version,
                new MuscleAssignment(exercise.PrimaryMuscles, exercise.SecondaryMuscles)))
            .ToList();
    }
}
