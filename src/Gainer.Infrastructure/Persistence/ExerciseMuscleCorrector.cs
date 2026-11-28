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
/// Devices therefore pull them as a foreign change and rebase their own pending edits on the new version.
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

        await using var transaction = await context.Database.BeginTransactionAsync(
            IsolationLevel.Serializable,
            cancellationToken);
        // Same lock order as a sync push: the user state first, so a parallel push waits instead of interleaving.
        UserSyncState? state = apply
            ? await SyncChangeFeedWriter.LockStateAsync(context, userId, cancellationToken)
            : null;
        ExerciseMuscleCorrectionPlan plan = ExerciseMuscleCorrectionPlanner.Plan(
            changes,
            await LoadCandidatesAsync(userId, cancellationToken));
        if (!apply || !plan.CanApply || !plan.Pending.Any())
        {
            await transaction.RollbackAsync(cancellationToken);
            return new ExerciseMuscleCorrectionResult(plan, Applied: false, Revision: null);
        }
        if (state is null)
        {
            throw new InvalidOperationException("The user has no sync state; no device has registered yet.");
        }

        DateTime now = timeProvider.GetUtcNow().UtcDateTime;
        await SyncChangeFeedWriter.EnsureNoHandoverInProgressAsync(context, userId, now, cancellationToken);
        var collector = new ChangeCollector();
        var handler = new CustomExerciseMutationHandler(context, userContext, timeProvider, collector);
        foreach (ExerciseMuscleCorrectionItem item in plan.Pending)
        {
            await UpdateAsync(handler, item, cancellationToken);
        }

        long revision = SyncChangeFeedWriter.Append(
            context,
            state,
            mutationId: null,
            SyncMutationExecutor.Result(collector).Changes,
            now);
        await context.SaveChangesAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);
        return new ExerciseMuscleCorrectionResult(plan, Applied: true, revision);
    }

    private async Task<List<ExerciseMuscleCandidate>> LoadCandidatesAsync(
        Guid userId,
        CancellationToken cancellationToken)
    {
        var rows = await context.Exercises.AsNoTracking()
            .Where(item => item.OwnerUserId == userId && !item.IsArchived)
            .Select(item => new { item.Id, item.Name, item.Version, item.PrimaryMuscles, item.SecondaryMuscles })
            .ToListAsync(cancellationToken);
        return rows
            .Select(row => new ExerciseMuscleCandidate(
                row.Id,
                row.Name,
                row.Version,
                new MuscleAssignment(row.PrimaryMuscles, row.SecondaryMuscles)))
            .ToList();
    }

    /// <summary>Sends the stored values unchanged except for the muscles, based on the version the plan saw.</summary>
    private async Task UpdateAsync(
        CustomExerciseMutationHandler handler,
        ExerciseMuscleCorrectionItem item,
        CancellationToken cancellationToken)
    {
        ExerciseMuscleCandidate exercise = item.Exercise!;
        MuscleAssignment requested = item.Requested!;
        Exercise stored = await context.Exercises.SingleAsync(
            entry => entry.Id == exercise.ExerciseId,
            cancellationToken);
        Guid[] categoryIds = await context.ExerciseCategoryAssignments.AsNoTracking()
            .Where(entry => entry.ExerciseId == exercise.ExerciseId)
            .Select(entry => entry.CategoryId)
            .ToArrayAsync(cancellationToken);
        CustomExerciseValues values = CustomExerciseMutationHandler.Snapshot(stored, categoryIds).Values with
        {
            PrimaryMuscles = requested.Primary,
            SecondaryMuscles = requested.Secondary,
        };
        // The handler ignores the metadata; a server-side change has no client and no client sequence.
        MutationMetadata metadata = MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1);
        await handler.UpdateAsync(
            UpdateCustomExerciseMutation.Create(metadata, exercise.ExerciseId, exercise.Version, values),
            cancellationToken);
    }
}
