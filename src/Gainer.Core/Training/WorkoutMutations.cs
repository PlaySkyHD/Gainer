using Gainer.Core.Mutations;

namespace Gainer.Core.Training;

/// <summary>
/// One set; <paramref name="CompletedAtUtc"/> is when it became complete in the active workout (null for older sets,
/// sets completed after the workout ended and sets logged by the assistant). <paramref name="DurationSeconds"/> and
/// <paramref name="DistanceMeters"/> belong to exercises measured in time or carries.
/// </summary>
public sealed record WorkoutSetValues(
    Guid SetId,
    string SetType,
    decimal? WeightKg,
    int? Repetitions,
    decimal? Rir,
    string? Notes,
    DateTime? CompletedAtUtc = null,
    int? DurationSeconds = null,
    int? DistanceMeters = null);

/// <summary>
/// Heart rate recorded over a strength workout: one value per <paramref name="SampleIntervalSeconds"/> from the start,
/// 0 means no signal; <paramref name="SensorName"/> names the source.
/// </summary>
public sealed record WorkoutHeartRateValues(
    int SampleIntervalSeconds,
    IReadOnlyList<int> HeartRateBpm,
    string? SensorName);

public sealed record WorkoutExerciseValues(
    Guid WorkoutExerciseId,
    Guid SourceExerciseId,
    string ExerciseNameSnapshot,
    string ExerciseTypeSnapshot,
    string? Notes,
    Guid? SupersetId,
    IReadOnlyList<WorkoutSetValues> Sets);

/// <summary>One entry of the "Dehnen &amp; Mobilität" block; the position is the order of the list.</summary>
public sealed record WorkoutMobilityEntryValues(
    Guid MobilityEntryId,
    Guid MobilityExerciseId,
    int DurationSeconds,
    bool PerSide);

/// <summary>
/// Complete editable state of a workout; the client builds it and the server validates it as one aggregate.
/// <paramref name="MobilityEntries"/> null keeps the stored mobility entries (older apps, MCP writes), an empty list
/// removes them and a list replaces them. <paramref name="CardioBlocks"/> follows the same rule.
/// <paramref name="HeartRate"/> null keeps the stored heart rate series; a value replaces it. The energy fields
/// (#820) are always written: null means the workout has no energy.
/// </summary>
public sealed record WorkoutValues(
    Guid WorkoutId,
    string Title,
    string? Notes,
    DateTime StartedAtUtc,
    DateTime? EndedAtUtc,
    string PreviousValueSource,
    Guid? SourcePlanId,
    Guid? SourceWorkoutId,
    IReadOnlyList<WorkoutExerciseValues> Exercises,
    IReadOnlyList<WorkoutMobilityEntryValues>? MobilityEntries = null,
    IReadOnlyList<WorkoutCardioBlockValues>? CardioBlocks = null,
    WorkoutHeartRateValues? HeartRate = null,
    decimal? EnergyKcal = null,
    string? EnergyMethod = null,
    string? EnergyAlgorithm = null)
{
    /// <summary>The energy fields as one value.</summary>
    public UnitEnergyValue Energy => new(EnergyKcal, EnergyMethod, EnergyAlgorithm);

    /// <summary>The same workout with <paramref name="energy"/>.</summary>
    public WorkoutValues WithEnergy(UnitEnergyValue energy)
    {
        ArgumentNullException.ThrowIfNull(energy);
        return this with { EnergyKcal = energy.EnergyKcal, EnergyMethod = energy.Method, EnergyAlgorithm = energy.Algorithm };
    }
}

public sealed record CreateWorkoutMutation : ITypedMutation
{
    private CreateWorkoutMutation(MutationMetadata metadata, WorkoutValues workout)
    {
        Metadata = metadata;
        Workout = workout;
        Scope = AtomicMutationScope.Create(ResourceVersionExpectation.Create(
            ResourceKey.Create(ResourceKind.Workout, workout.WorkoutId), 0));
    }

    public MutationMetadata Metadata { get; }
    public AtomicMutationScope Scope { get; }
    public WorkoutValues Workout { get; }

    public static CreateWorkoutMutation Create(MutationMetadata metadata, WorkoutValues workout)
    {
        ArgumentNullException.ThrowIfNull(metadata);
        ArgumentNullException.ThrowIfNull(workout);
        if (workout.WorkoutId == Guid.Empty)
        {
            throw new ArgumentException("The workout identifier cannot be empty.", nameof(workout));
        }
        return new(metadata, workout);
    }
}

public sealed record SaveWorkoutMutation : ITypedMutation
{
    private SaveWorkoutMutation(MutationMetadata metadata, long baseVersion, WorkoutValues workout)
    {
        Metadata = metadata;
        BaseVersion = baseVersion;
        Workout = workout;
        Scope = AtomicMutationScope.Create(ResourceVersionExpectation.Create(
            ResourceKey.Create(ResourceKind.Workout, workout.WorkoutId), baseVersion));
    }

    public MutationMetadata Metadata { get; }
    public AtomicMutationScope Scope { get; }
    public long BaseVersion { get; }
    public WorkoutValues Workout { get; }

    public static SaveWorkoutMutation Create(MutationMetadata metadata, long baseVersion, WorkoutValues workout)
    {
        ArgumentNullException.ThrowIfNull(metadata);
        ArgumentNullException.ThrowIfNull(workout);
        if (workout.WorkoutId == Guid.Empty)
        {
            throw new ArgumentException("The workout identifier cannot be empty.", nameof(workout));
        }
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(baseVersion);
        return new(metadata, baseVersion, workout);
    }
}

public sealed record DeleteWorkoutMutation : ITypedMutation
{
    private DeleteWorkoutMutation(MutationMetadata metadata, Guid workoutId, long baseVersion)
    {
        Metadata = metadata;
        WorkoutId = workoutId;
        BaseVersion = baseVersion;
        Scope = AtomicMutationScope.Create(ResourceVersionExpectation.Create(
            ResourceKey.Create(ResourceKind.Workout, workoutId), baseVersion));
    }

    public MutationMetadata Metadata { get; }
    public AtomicMutationScope Scope { get; }
    public Guid WorkoutId { get; }
    public long BaseVersion { get; }

    public static DeleteWorkoutMutation Create(MutationMetadata metadata, Guid workoutId, long baseVersion)
    {
        ArgumentNullException.ThrowIfNull(metadata);
        if (workoutId == Guid.Empty)
        {
            throw new ArgumentException("The workout identifier cannot be empty.", nameof(workoutId));
        }
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(baseVersion);
        return new(metadata, workoutId, baseVersion);
    }
}

/// <summary>Result of a deletion; the tombstone is captured through the change collector.</summary>
public sealed record DeleteWorkoutResult(Guid WorkoutId, long Version);

/// <summary>
/// Flat pull snapshot: the workout fields plus server metadata. <paramref name="HeartRate"/> is null without a
/// recorded series.
/// </summary>
public sealed record WorkoutSnapshot(
    Guid WorkoutId,
    string Title,
    string? Notes,
    DateTime StartedAtUtc,
    DateTime? EndedAtUtc,
    string PreviousValueSource,
    Guid? SourcePlanId,
    Guid? SourceWorkoutId,
    IReadOnlyList<WorkoutExerciseValues> Exercises,
    DateTime? DeletedAtUtc,
    DateTime CreatedAtUtc,
    DateTime UpdatedAtUtc,
    long Version,
    IReadOnlyList<WorkoutMobilityEntryValues> MobilityEntries,
    IReadOnlyList<WorkoutCardioBlockValues> CardioBlocks,
    WorkoutHeartRateValues? HeartRate = null,
    decimal? EnergyKcal = null,
    string? EnergyMethod = null,
    string? EnergyAlgorithm = null) : IResourceSnapshot
{
    /// <summary>The energy fields as one value.</summary>
    public UnitEnergyValue Energy => new(EnergyKcal, EnergyMethod, EnergyAlgorithm);

    public ResourceKey Resource => ResourceKey.Create(ResourceKind.Workout, WorkoutId);
}

public interface IWorkoutMutationHandler
{
    Task<WorkoutSnapshot> CreateAsync(CreateWorkoutMutation mutation, CancellationToken cancellationToken = default);
    Task<WorkoutSnapshot> SaveAsync(SaveWorkoutMutation mutation, CancellationToken cancellationToken = default);
    Task<DeleteWorkoutResult> DeleteAsync(DeleteWorkoutMutation mutation, CancellationToken cancellationToken = default);
}

public sealed class WorkoutValidationException(IReadOnlyDictionary<string, string> errors)
    : Exception("The workout is invalid.")
{
    public IReadOnlyDictionary<string, string> Errors { get; } = errors;
}

public sealed class WorkoutConflictException(string message) : Exception(message);

/// <summary>The user already has an active workout; the client must resume or end it first.</summary>
public sealed class ActiveWorkoutExistsException : Exception
{
    public ActiveWorkoutExistsException()
        : base("An active workout already exists for this user.")
    {
    }
}

public sealed class WorkoutNotFoundException : Exception;
