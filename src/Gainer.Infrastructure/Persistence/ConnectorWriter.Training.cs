using Gainer.Core.Connectors;
using Gainer.Core.Security;
using Gainer.Core.Training;
using Microsoft.EntityFrameworkCore;

namespace Gainer.Infrastructure.Persistence;

/// <summary>
/// Training handlers of a connector write, cardio sessions included. Workouts the phone is recording (without end) stay
/// untouched.
/// </summary>
public sealed partial class ConnectorWriter
{
    private const string ActiveWorkoutMessage = "The phone is recording this workout right now; it can be changed " +
        "once the user has finished it in the Gainer app.";

    private sealed partial class Session
    {
        public Task<TrainingPlanSnapshot> CreateTrainingPlanAsync(
            TrainingPlanValues plan,
            CancellationToken cancellationToken) =>
            Plans().CreateAsync(CreateTrainingPlanMutation.Create(Metadata(), plan), cancellationToken);

        public Task<TrainingPlanSnapshot> UpdateTrainingPlanAsync(
            long baseVersion,
            TrainingPlanValues plan,
            CancellationToken cancellationToken) =>
            Plans().UpdateAsync(UpdateTrainingPlanMutation.Create(Metadata(), baseVersion, plan), cancellationToken);

        public Task<TrainingPlanSnapshot> ArchiveTrainingPlanAsync(
            Guid planId,
            long baseVersion,
            CancellationToken cancellationToken) =>
            Plans().ArchiveAsync(ArchiveTrainingPlanMutation.Create(Metadata(), planId, baseVersion), cancellationToken);

        public Task<IReadOnlyList<TrainingPlanSnapshot>> ReorderTrainingPlansAsync(
            IReadOnlyList<TrainingPlanVersion> plans,
            CancellationToken cancellationToken) =>
            Plans().ReorderAsync(ReorderTrainingPlansMutation.Create(Metadata(), plans), cancellationToken);

        public Task<TrainingScheduleSnapshot> SaveTrainingScheduleAsync(
            long baseVersion,
            TrainingScheduleValues schedule,
            CancellationToken cancellationToken) =>
            Schedules().SaveAsync(SaveTrainingScheduleMutation.Create(Metadata(), baseVersion, schedule), cancellationToken);

        public async Task DeleteTrainingScheduleAsync(Guid scheduleId, long baseVersion, CancellationToken cancellationToken) =>
            _ = await Schedules().DeleteAsync(
                DeleteTrainingScheduleMutation.Create(Metadata(), scheduleId, baseVersion),
                cancellationToken);

        public Task<WorkoutSnapshot> CreateWorkoutAsync(WorkoutValues workout, CancellationToken cancellationToken)
        {
            ArgumentNullException.ThrowIfNull(workout);
            EnsureFinished(workout);
            return Workouts().CreateAsync(CreateWorkoutMutation.Create(Metadata(), workout), cancellationToken);
        }

        public async Task<WorkoutSnapshot> SaveWorkoutAsync(
            long baseVersion,
            WorkoutValues workout,
            CancellationToken cancellationToken)
        {
            ArgumentNullException.ThrowIfNull(workout);
            EnsureFinished(workout);
            await EnsureStoredWorkoutFinishedAsync(workout.WorkoutId, cancellationToken);
            return await Workouts().SaveAsync(SaveWorkoutMutation.Create(Metadata(), baseVersion, workout), cancellationToken);
        }

        public async Task DeleteWorkoutAsync(Guid workoutId, long baseVersion, CancellationToken cancellationToken)
        {
            await EnsureStoredWorkoutFinishedAsync(workoutId, cancellationToken);
            _ = await Workouts().DeleteAsync(DeleteWorkoutMutation.Create(Metadata(), workoutId, baseVersion), cancellationToken);
        }

        public async Task<CardioSessionSnapshot> CreateCardioSessionAsync(
            CardioSessionValues session,
            CancellationToken cancellationToken)
        {
            // Invalid values fail before the overlap check, so the caller learns about them first.
            CardioSessionValues normalized = CardioSessionValidation.Normalize(session);
            DateTime start = normalized.StartedAtUtc;
            DateTime end = normalized.EndedAtUtc;
            List<CardioSession> touching = await Context.CardioSessions.AsNoTracking()
                .Where(item => item.StartedAtUtc < end && item.EndedAtUtc > start)
                .OrderBy(item => item.StartedAtUtc)
                .ThenBy(item => item.Id)
                .ToListAsync(cancellationToken);
            CardioSession? overlapping = touching.Find(item =>
                CardioSessionOverlap.IsSameActivity(item.StartedAtUtc, item.EndedAtUtc, start, end));
            if (overlapping is not null)
            {
                throw new CardioSessionOverlapException(TrainingSnapshots.Cardio(overlapping));
            }
            return await Cardio().SaveAsync(SaveCardioSessionMutation.Create(Metadata(), 0, normalized), cancellationToken);
        }

        public Task<CardioSessionSnapshot> UpdateCardioSessionAsync(
            long baseVersion,
            CardioSessionValues session,
            CancellationToken cancellationToken)
        {
            // Base version 0 would create the session; a connector only changes stored ones here.
            ArgumentOutOfRangeException.ThrowIfNegativeOrZero(baseVersion);
            return Cardio().SaveAsync(SaveCardioSessionMutation.Create(Metadata(), baseVersion, session), cancellationToken);
        }

        public async Task DeleteCardioSessionAsync(Guid sessionId, long baseVersion, CancellationToken cancellationToken) =>
            _ = await Cardio().DeleteAsync(
                DeleteCardioSessionMutation.Create(Metadata(), sessionId, baseVersion),
                cancellationToken);

        public Task<CustomExerciseSnapshot> CreateCustomExerciseAsync(
            Guid exerciseId,
            CustomExerciseValues values,
            CancellationToken cancellationToken) =>
            Exercises().CreateAsync(CreateCustomExerciseMutation.Create(Metadata(), exerciseId, values), cancellationToken);

        public Task<CustomExerciseSnapshot> UpdateCustomExerciseAsync(
            Guid exerciseId,
            long baseVersion,
            CustomExerciseValues values,
            CancellationToken cancellationToken) =>
            Exercises().UpdateAsync(
                UpdateCustomExerciseMutation.Create(Metadata(), exerciseId, baseVersion, values),
                cancellationToken);

        public Task<CustomExerciseSnapshot> ArchiveCustomExerciseAsync(
            Guid exerciseId,
            long baseVersion,
            CancellationToken cancellationToken) =>
            Exercises().ArchiveAsync(ArchiveCustomExerciseMutation.Create(Metadata(), exerciseId, baseVersion), cancellationToken);

        public async Task<MergeExercisesResult> MergeExercisesAsync(
            Guid sourceExerciseId,
            long sourceBaseVersion,
            Guid targetExerciseId,
            long? targetBaseVersion,
            CancellationToken cancellationToken)
        {
            // The merge repoints every workout block of the source, also those of a workout the phone is recording.
            bool recording = await Context.WorkoutExercises.AsNoTracking()
                .Where(block => block.SourceExerciseId == sourceExerciseId)
                .Join(
                    Context.Workouts.Where(workout => workout.EndedAtUtc == null && workout.DeletedAtUtc == null),
                    block => block.WorkoutId,
                    workout => workout.Id,
                    (block, _) => block.Id)
                .AnyAsync(cancellationToken);
            if (recording)
            {
                throw new ConnectorWriteException(ConnectorWriteException.ActiveWorkout, ActiveWorkoutMessage);
            }

            return await new ExerciseMergeMutationHandler(Context, UserContext, Clock, Collector).MergeAsync(
                MergeExercisesMutation.Create(
                    Metadata(), sourceExerciseId, sourceBaseVersion, targetExerciseId, targetBaseVersion),
                cancellationToken);
        }

        private static void EnsureFinished(WorkoutValues workout)
        {
            if (workout.EndedAtUtc is null)
            {
                throw new ConnectorWriteException(ConnectorWriteException.ActiveWorkout,
                    "Only finished workouts can be logged; the phone records running ones.");
            }
        }

        /// <summary>A stored workout without end is the one the phone is recording.</summary>
        private async Task EnsureStoredWorkoutFinishedAsync(Guid workoutId, CancellationToken cancellationToken)
        {
            bool active = await Context.Workouts.AsNoTracking().AnyAsync(
                workout => workout.Id == workoutId && workout.EndedAtUtc == null && workout.DeletedAtUtc == null,
                cancellationToken);
            if (active)
            {
                throw new ConnectorWriteException(ConnectorWriteException.ActiveWorkout, ActiveWorkoutMessage);
            }
        }

        private TrainingPlanMutationHandler Plans() => new(Context, UserContext, Clock, Collector);

        private TrainingScheduleMutationHandler Schedules() => new(Context, UserContext, Clock, Collector);

        private WorkoutMutationHandler Workouts() => new(Context, UserContext, Clock, Collector);

        private CustomExerciseMutationHandler Exercises() => new(Context, UserContext, Clock, Collector);

        private CardioSessionMutationHandler Cardio() => new(Context, UserContext, Clock, Collector);
    }
}
