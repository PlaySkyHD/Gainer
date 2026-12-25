using System.Data;
using Gainer.Core.Insights;
using Gainer.Core.Security;
using Gainer.Core.Sharing;
using Gainer.Core.Training;
using Gainer.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace Gainer.Infrastructure.Sharing;

/// <summary>
/// Loads the training part of a share snapshot in one repeatable-read transaction. The user filter limits every query
/// to the session's user; foreign workouts are not found.
/// </summary>
public sealed class ShareTrainingSource(AppDbContext context, IUserContext userContext) : IShareTrainingSource
{
    public async Task<ShareWorkoutData?> WorkoutAsync(Guid workoutId, CancellationToken cancellationToken = default)
    {
        Guid userId = userContext.UserId ?? throw new UserIsolationViolationException();
        await using var transaction = await context.Database.BeginTransactionAsync(
            IsolationLevel.RepeatableRead, cancellationToken);
        Workout? workout = await context.Workouts.AsNoTracking().SingleOrDefaultAsync(
            item => item.Id == workoutId && item.EndedAtUtc != null && item.DeletedAtUtc == null,
            cancellationToken);
        if (workout is null)
        {
            return null;
        }

        List<ShareExerciseInput> exercises = await ExercisesAsync([workout.Id], cancellationToken);
        Guid[] exerciseIds = exercises.Select(block => block.SourceExerciseId).Distinct().ToArray();
        List<PreviousValuesWorkout> history = await HistoryAsync(workout, exerciseIds, cancellationToken);
        TrainingWorkoutInput? previousSamePlan = await PreviousSamePlanAsync(workout, cancellationToken);
        DateOnly lastDay = LocalDays.DateOf(workout.StartedAtUtc, LocalDays.Default);
        List<CheckInWeight> checkIns = await context.DailyCheckIns.AsNoTracking()
            .Where(item => item.LocalDate <= lastDay)
            .OrderBy(item => item.LocalDate)
            .Select(item => new CheckInWeight(item.LocalDate, item.WeightKg))
            .ToListAsync(cancellationToken);
        Guid[] allExerciseIds = exerciseIds
            .Concat(previousSamePlan?.Exercises.Select(block => block.SourceExerciseId) ?? [])
            .Distinct()
            .ToArray();
        List<Exercise> catalog = await context.Exercises.AsNoTracking()
            .Where(item => allExerciseIds.Contains(item.Id) && (item.OwnerUserId == null || item.OwnerUserId == userId))
            .ToListAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);

        return new ShareWorkoutData
        {
            Workout = new ShareWorkoutInput
            {
                WorkoutId = workout.Id,
                Title = workout.Title,
                Notes = workout.Notes,
                StartedAtUtc = Utc(workout.StartedAtUtc),
                EndedAtUtc = Utc(workout.EndedAtUtc!.Value),
                Source = workout.PreviousValueSource,
                SourcePlanId = workout.SourcePlanId,
                SourceWorkoutId = workout.SourceWorkoutId,
                Exercises = exercises,
                HeartRate = WorkoutSnapshots.HeartRate(workout),
                EnergyKcal = workout.EnergyKcal,
                EnergyMethod = workout.EnergyKcal is null ? null : workout.EnergyMethod,
            },
            History = history,
            PreviousSamePlan = previousSamePlan,
            Factors = catalog.ToDictionary(
                item => item.Id,
                item => new ExerciseFactorInput(item.Id, item.BodyweightFactor, item.WeightFactor)),
            CheckIns = checkIns,
            MuscleExercises = catalog.ToDictionary(
                item => item.Id,
                item => new MuscleExerciseInput(item.Id, item.Name, item.PrimaryMuscles, item.SecondaryMuscles)),
        };
    }

    public async Task<IReadOnlyList<Guid>> CompletedWorkoutsOnAsync(
        DateOnly date,
        TimeZoneInfo timeZone,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(timeZone);
        _ = userContext.UserId ?? throw new UserIsolationViolationException();
        DateTime fromUtc = LocalDays.StartOfDayUtc(date, timeZone);
        DateTime toUtc = LocalDays.StartOfDayUtc(date.AddDays(1), timeZone);
        return await context.Workouts.AsNoTracking()
            .Where(item => item.EndedAtUtc != null && item.DeletedAtUtc == null &&
                item.StartedAtUtc >= fromUtc && item.StartedAtUtc < toUtc)
            .OrderBy(item => item.StartedAtUtc)
            .ThenBy(item => item.Id)
            .Select(item => item.Id)
            .ToListAsync(cancellationToken);
    }

    public async Task<SharePeriodTraining> PeriodAsync(
        DateOnly from,
        DateOnly through,
        TimeZoneInfo timeZone,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(timeZone);
        Guid userId = userContext.UserId ?? throw new UserIsolationViolationException();
        DateTime fromUtc = LocalDays.StartOfDayUtc(from, timeZone);
        DateTime toUtc = LocalDays.StartOfDayUtc(through.AddDays(1), timeZone);
        await using var transaction = await context.Database.BeginTransactionAsync(
            IsolationLevel.RepeatableRead, cancellationToken);
        List<Workout> workouts = await context.Workouts.AsNoTracking()
            .Where(item => item.EndedAtUtc != null && item.DeletedAtUtc == null &&
                item.StartedAtUtc >= fromUtc && item.StartedAtUtc < toUtc)
            .OrderBy(item => item.StartedAtUtc)
            .ThenBy(item => item.Id)
            .ToListAsync(cancellationToken);
        ILookup<Guid, ShareExerciseInput> exercises = await ExerciseLookupAsync(
            workouts.Select(item => item.Id).ToArray(), withNotes: false, cancellationToken);
        Guid[] exerciseIds = exercises.SelectMany(group => group).Select(block => block.SourceExerciseId).Distinct().ToArray();
        List<CheckInWeight> checkIns = await context.DailyCheckIns.AsNoTracking()
            .Where(item => item.LocalDate <= through)
            .OrderBy(item => item.LocalDate)
            .Select(item => new CheckInWeight(item.LocalDate, item.WeightKg))
            .ToListAsync(cancellationToken);
        List<Exercise> catalog = await context.Exercises.AsNoTracking()
            .Where(item => exerciseIds.Contains(item.Id) && (item.OwnerUserId == null || item.OwnerUserId == userId))
            .ToListAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);

        return new SharePeriodTraining
        {
            Workouts = workouts
                .Select(workout => new SharePeriodWorkout
                {
                    WorkoutId = workout.Id,
                    Title = workout.Title,
                    StartedAtUtc = Utc(workout.StartedAtUtc),
                    EndedAtUtc = Utc(workout.EndedAtUtc!.Value),
                    EnergyKcal = workout.EnergyKcal,
                    EnergyMethod = workout.EnergyMethod,
                    Exercises = exercises[workout.Id].ToArray(),
                })
                .ToArray(),
            Factors = catalog.ToDictionary(
                item => item.Id,
                item => new ExerciseFactorInput(item.Id, item.BodyweightFactor, item.WeightFactor)),
            CheckIns = checkIns,
            MuscleExercises = catalog.ToDictionary(
                item => item.Id,
                item => new MuscleExerciseInput(item.Id, item.Name, item.PrimaryMuscles, item.SecondaryMuscles)),
        };
    }

    /// <summary>Earlier, not deleted workouts with blocks of the given exercises, as previous-value candidates.</summary>
    private async Task<List<PreviousValuesWorkout>> HistoryAsync(
        Workout workout,
        Guid[] exerciseIds,
        CancellationToken cancellationToken)
    {
        var earlier = await context.Workouts.AsNoTracking()
            .Where(item => item.DeletedAtUtc == null && item.StartedAtUtc < workout.StartedAtUtc)
            .Select(item => new
            {
                item.Id,
                item.StartedAtUtc,
                item.PreviousValueSource,
                item.SourcePlanId,
                item.SourceWorkoutId,
            })
            .ToListAsync(cancellationToken);
        ILookup<Guid, TrainingBlockInput> blocks = await BlocksAsync(
            earlier.Select(item => item.Id).ToArray(), exerciseIds, cancellationToken);
        return earlier
            .Select(item => new PreviousValuesWorkout(
                item.Id,
                Utc(item.StartedAtUtc),
                null,
                item.PreviousValueSource,
                item.SourcePlanId,
                item.SourceWorkoutId,
                blocks[item.Id].ToArray()))
            .ToList();
    }

    /// <summary>The last earlier completed, not deleted workout of the same plan; null without a plan.</summary>
    private async Task<TrainingWorkoutInput?> PreviousSamePlanAsync(Workout workout, CancellationToken cancellationToken)
    {
        if (workout.SourcePlanId is not { } planId)
        {
            return null;
        }

        var previous = await context.Workouts.AsNoTracking()
            .Where(item => item.SourcePlanId == planId && item.Id != workout.Id && item.EndedAtUtc != null &&
                item.DeletedAtUtc == null && item.StartedAtUtc < workout.StartedAtUtc)
            .OrderByDescending(item => item.StartedAtUtc)
            .Select(item => new { item.Id, item.StartedAtUtc, item.EndedAtUtc })
            .FirstOrDefaultAsync(cancellationToken);
        if (previous is null)
        {
            return null;
        }

        ILookup<Guid, TrainingBlockInput> blocks = await BlocksAsync([previous.Id], null, cancellationToken);
        return new TrainingWorkoutInput(
            previous.Id,
            Utc(previous.StartedAtUtc),
            Utc(previous.EndedAtUtc!.Value),
            null,
            blocks[previous.Id].ToArray());
    }

    private async Task<ILookup<Guid, TrainingBlockInput>> BlocksAsync(
        Guid[] workoutIds,
        Guid[]? exerciseIds,
        CancellationToken cancellationToken)
    {
        IQueryable<WorkoutExercise> query = context.WorkoutExercises.AsNoTracking()
            .Where(item => workoutIds.Contains(item.WorkoutId));
        if (exerciseIds is not null) query = query.Where(item => exerciseIds.Contains(item.SourceExerciseId));
        var blocks = await query
            .OrderBy(item => item.Position)
            .Select(item => new { item.Id, item.WorkoutId, item.SourceExerciseId, item.ExerciseNameSnapshot, item.ExerciseTypeSnapshot })
            .ToListAsync(cancellationToken);
        Guid[] blockIds = blocks.Select(item => item.Id).ToArray();
        var sets = await context.WorkoutSets.AsNoTracking()
            .Where(item => blockIds.Contains(item.WorkoutExerciseId))
            .OrderBy(item => item.Position)
            .Select(item => new { item.WorkoutExerciseId, item.SetType, item.WeightKg, item.Repetitions, item.Rir, item.DurationSeconds, item.DistanceMeters })
            .ToListAsync(cancellationToken);
        ILookup<Guid, TrainingSetInput> setsByBlock = sets.ToLookup(
            item => item.WorkoutExerciseId,
            item => new TrainingSetInput(
                item.SetType, item.WeightKg, item.Repetitions, item.Rir, item.DurationSeconds, item.DistanceMeters));
        return blocks.ToLookup(
            item => item.WorkoutId,
            item => new TrainingBlockInput(item.Id, item.SourceExerciseId, item.ExerciseTypeSnapshot,
                setsByBlock[item.Id].ToArray(), item.ExerciseNameSnapshot));
    }

    /// <summary>The blocks of the workouts with all set details, including notes.</summary>
    private async Task<List<ShareExerciseInput>> ExercisesAsync(Guid[] workoutIds, CancellationToken cancellationToken) =>
        (await ExerciseLookupAsync(workoutIds, withNotes: true, cancellationToken)).SelectMany(group => group).ToList();

    /// <summary>The blocks per workout with all set details; notes only when asked for.</summary>
    private async Task<ILookup<Guid, ShareExerciseInput>> ExerciseLookupAsync(
        Guid[] workoutIds,
        bool withNotes,
        CancellationToken cancellationToken)
    {
        List<WorkoutExercise> blocks = await context.WorkoutExercises.AsNoTracking()
            .Where(item => workoutIds.Contains(item.WorkoutId))
            .OrderBy(item => item.Position)
            .ToListAsync(cancellationToken);
        Guid[] blockIds = blocks.Select(item => item.Id).ToArray();
        ILookup<Guid, WorkoutSet> sets = (await context.WorkoutSets.AsNoTracking()
                .Where(item => blockIds.Contains(item.WorkoutExerciseId))
                .OrderBy(item => item.Position)
                .ToListAsync(cancellationToken))
            .ToLookup(item => item.WorkoutExerciseId);
        return blocks.ToLookup(
            block => block.WorkoutId,
            block => new ShareExerciseInput(
                block.Id,
                block.SourceExerciseId,
                block.ExerciseNameSnapshot,
                block.ExerciseTypeSnapshot,
                withNotes ? block.Notes : null,
                sets[block.Id]
                    .Select(set => new ShareSetInput(
                        set.SetType,
                        set.WeightKg,
                        set.Repetitions,
                        set.Rir,
                        withNotes ? set.Notes : null,
                        set.CompletedAtUtc is { } completedAt ? Utc(completedAt) : null,
                        set.DurationSeconds,
                        set.DistanceMeters))
                    .ToArray()));
    }

    private static DateTime Utc(DateTime value) => DateTime.SpecifyKind(value, DateTimeKind.Utc);
}
