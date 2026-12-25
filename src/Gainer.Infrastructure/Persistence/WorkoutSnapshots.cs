using Gainer.Core.Training;

namespace Gainer.Infrastructure.Persistence;

internal static class WorkoutSnapshots
{
    internal static WorkoutSnapshot Create(
        Workout workout,
        IReadOnlyList<WorkoutExerciseValues> exercises,
        IReadOnlyList<WorkoutMobilityEntryValues> mobilityEntries,
        IReadOnlyList<WorkoutCardioBlockValues> cardioBlocks) => new(
        workout.Id,
        workout.Title,
        workout.Notes,
        workout.StartedAtUtc,
        workout.EndedAtUtc,
        PreviousValueSources.ToStorageValue(workout.PreviousValueSource),
        workout.SourcePlanId,
        workout.SourceWorkoutId,
        exercises,
        workout.DeletedAtUtc,
        workout.CreatedAtUtc,
        workout.UpdatedAtUtc,
        workout.Version,
        mobilityEntries,
        cardioBlocks,
        HeartRate(workout),
        workout.EnergyKcal,
        workout.EnergyMethod,
        workout.EnergyAlgorithm);

    /// <summary>The stored series; null when the workout has none.</summary>
    internal static WorkoutHeartRateValues? HeartRate(Workout workout) =>
        workout.HeartRateBpm.Length == 0 && workout.HeartRateSensorName is null
            ? null
            : new WorkoutHeartRateValues(workout.SampleIntervalSeconds, workout.HeartRateBpm, workout.HeartRateSensorName);

    internal static IReadOnlyList<WorkoutMobilityEntryValues> ToMobilityValues(IEnumerable<WorkoutMobilityEntry> entries) =>
        entries.OrderBy(item => item.Position)
            .Select(item => new WorkoutMobilityEntryValues(item.Id, item.MobilityExerciseId, item.DurationSeconds, item.PerSide))
            .ToList();

    internal static IReadOnlyList<WorkoutExerciseValues> ToExerciseValues(
        IReadOnlyList<WorkoutExercise> exercises,
        IReadOnlyList<WorkoutSet> sets) =>
        exercises.OrderBy(item => item.Position).Select(exercise =>
            new WorkoutExerciseValues(
                exercise.Id,
                exercise.SourceExerciseId,
                exercise.ExerciseNameSnapshot,
                ExerciseTypes.ToStorageValue(exercise.ExerciseTypeSnapshot),
                exercise.Notes,
                exercise.SupersetId,
                sets.Where(set => set.WorkoutExerciseId == exercise.Id)
                    .OrderBy(set => set.Position)
                    .Select(set => new WorkoutSetValues(
                        set.Id,
                        WorkoutSetTypes.ToStorageValue(set.SetType),
                        set.WeightKg,
                        set.Repetitions,
                        set.Rir,
                        set.Notes,
                        set.CompletedAtUtc,
                        set.DurationSeconds,
                        set.DistanceMeters))
                    .ToList()))
            .ToList();
}
