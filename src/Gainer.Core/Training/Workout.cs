using Gainer.Core.Security;

namespace Gainer.Core.Training;

public sealed class Workout : UserOwnedEntity
{
    public Guid Id { get; init; }
    public string Title { get; set; } = string.Empty;
    public string? Notes { get; set; }
    public DateTime StartedAtUtc { get; set; }

    /// <summary>Null while the workout is active.</summary>
    public DateTime? EndedAtUtc { get; set; }
    public PreviousValueSource PreviousValueSource { get; set; }
    public Guid? SourcePlanId { get; set; }
    public Guid? SourceWorkoutId { get; set; }

    /// <summary>Interval of <see cref="HeartRateBpm"/> in seconds, as with cardio sessions.</summary>
    public int SampleIntervalSeconds { get; set; } = WorkoutHeartRateSeries.DefaultSampleIntervalSeconds;

    /// <summary>
    /// Heart rate recorded by the phone over the whole workout, one value per sample interval from
    /// <see cref="StartedAtUtc"/>; 0 means no signal, an empty array means no recording.
    /// </summary>
    public int[] HeartRateBpm { get; set; } = [];

    /// <summary>Name of the heart rate source (Apple Watch or strap) of <see cref="HeartRateBpm"/>.</summary>
    public string? HeartRateSensorName { get; set; }

    /// <summary>Active energy above the basal metabolic rate (#820); null without energy.</summary>
    public decimal? EnergyKcal { get; set; }

    /// <summary>One of <see cref="UnitEnergyMethods.Known"/>; null exactly when <see cref="EnergyKcal"/> is null.</summary>
    public string? EnergyMethod { get; set; }

    /// <summary>Version of the estimate (<see cref="UnitEnergy.AlgorithmVersion"/>); null unless estimated.</summary>
    public string? EnergyAlgorithm { get; set; }
    public DateTime? DeletedAtUtc { get; set; }
    public DateTime CreatedAtUtc { get; init; }
    public DateTime UpdatedAtUtc { get; set; }
    public long Version { get; set; }
}

public sealed class WorkoutExercise : UserOwnedEntity
{
    public Guid Id { get; init; }
    public Guid WorkoutId { get; init; }
    public Guid SourceExerciseId { get; set; }
    public string ExerciseNameSnapshot { get; set; } = string.Empty;
    public ExerciseType ExerciseTypeSnapshot { get; set; }
    public int Position { get; set; }
    public string? Notes { get; set; }
    public Guid? SupersetId { get; set; }
}

public sealed class WorkoutSet : UserOwnedEntity
{
    public Guid Id { get; init; }
    public Guid WorkoutId { get; init; }
    public Guid WorkoutExerciseId { get; init; }
    public int Position { get; set; }
    public WorkoutSetType SetType { get; set; }
    public decimal? WeightKg { get; set; }
    public int? Repetitions { get; set; }
    public decimal? Rir { get; set; }

    /// <summary>Held or carried time in seconds, for exercises measured in time or carries.</summary>
    public int? DurationSeconds { get; set; }

    /// <summary>Carried distance in metres.</summary>
    public int? DistanceMeters { get; set; }
    public string? Notes { get; set; }

    /// <summary>
    /// When the set became complete in the active workout, on the phone or from the watch; null for older sets, sets
    /// completed after the workout ended and sets logged by the assistant.
    /// </summary>
    public DateTime? CompletedAtUtc { get; set; }
}

/// <summary>
/// One entry of the workout's "Dehnen &amp; Mobilität" block. It is no <see cref="WorkoutSet"/>, so volume, statistics,
/// records, previous values and alternatives never see it.
/// </summary>
public sealed class WorkoutMobilityEntry : UserOwnedEntity
{
    public Guid Id { get; init; }
    public Guid WorkoutId { get; init; }
    public Guid MobilityExerciseId { get; set; }
    public int Position { get; set; }

    /// <summary>Duration in seconds; with <see cref="PerSide"/> it applies to each side.</summary>
    public int DurationSeconds { get; set; }

    /// <summary>Copied from the catalog entry when the app added it.</summary>
    public bool PerSide { get; set; }
}

public enum WorkoutSetType
{
    Normal,
    Warmup,
    Dropset,
}

/// <summary>Maps set types to their persisted values; unknown values fall back to a normal set.</summary>
public static class WorkoutSetTypes
{
    public static string ToStorageValue(WorkoutSetType value) => value switch
    {
        WorkoutSetType.Normal => "normal",
        WorkoutSetType.Warmup => "warmup",
        WorkoutSetType.Dropset => "dropset",
        _ => throw new ArgumentOutOfRangeException(nameof(value), value, "Unknown set type."),
    };

    public static WorkoutSetType ParseOrNormal(string? value) =>
        TryParse(value, out WorkoutSetType type) ? type : WorkoutSetType.Normal;

    public static bool TryParse(string? value, out WorkoutSetType type)
    {
        WorkoutSetType[] matches = Enum.GetValues<WorkoutSetType>()
            .Where(candidate => string.Equals(value, ToStorageValue(candidate), StringComparison.OrdinalIgnoreCase))
            .ToArray();
        type = matches.Length > 0 ? matches[0] : default;
        return matches.Length > 0;
    }
}

public enum PreviousValueSource
{
    Exercise,
    Plan,
    Workout,
}

/// <summary>Maps previous-value sources to their wire values.</summary>
public static class PreviousValueSources
{
    public static string ToStorageValue(PreviousValueSource value) => value switch
    {
        PreviousValueSource.Exercise => "exercise",
        PreviousValueSource.Plan => "plan",
        PreviousValueSource.Workout => "workout",
        _ => throw new ArgumentOutOfRangeException(nameof(value), value, "Unknown previous value source."),
    };

    public static PreviousValueSource Parse(string? value) =>
        TryParse(value, out PreviousValueSource source) ? source : throw new UnknownPreviousValueSourceException(value);

    public static bool TryParse(string? value, out PreviousValueSource source)
    {
        PreviousValueSource[] matches = Enum.GetValues<PreviousValueSource>()
            .Where(candidate => string.Equals(value, ToStorageValue(candidate), StringComparison.Ordinal))
            .ToArray();
        source = matches.Length > 0 ? matches[0] : default;
        return matches.Length > 0;
    }
}

public sealed class UnknownPreviousValueSourceException(string? value)
    : ArgumentException($"The previous value source '{value}' is unknown.");
