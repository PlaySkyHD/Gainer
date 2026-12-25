namespace Gainer.Core.Training;

/// <summary>Determines which inputs a set of an exercise requires and how its load is evaluated.</summary>
public enum ExerciseType
{
    Strength,
    BodyweightLoaded,
    BodyweightOnly,
    Assisted,

    /// <summary>Held for a time without added weight, such as a plank.</summary>
    Duration,

    /// <summary>Held for a time with optional added weight.</summary>
    DurationLoaded,

    /// <summary>Weight carried over a distance or for a time, such as a farmer's walk.</summary>
    Carry,
}

/// <summary>What the sets of an exercise measure; previous values, records and comparisons never mix measures.</summary>
public enum SetMeasure
{
    Repetitions,
    Duration,
    Carry,
}

/// <summary>Maps exercise types to their persisted, case-insensitive storage values.</summary>
public static class ExerciseTypes
{
    public static string ToStorageValue(ExerciseType value) => value switch
    {
        ExerciseType.Strength => "strength",
        ExerciseType.BodyweightLoaded => "bodyweightLoaded",
        ExerciseType.BodyweightOnly => "bodyweightOnly",
        ExerciseType.Assisted => "assisted",
        ExerciseType.Duration => "duration",
        ExerciseType.DurationLoaded => "durationLoaded",
        ExerciseType.Carry => "carry",
        _ => throw new ArgumentOutOfRangeException(nameof(value), value, "Unknown exercise type."),
    };

    public static SetMeasure MeasureOf(ExerciseType value) => value switch
    {
        ExerciseType.Duration or ExerciseType.DurationLoaded => SetMeasure.Duration,
        ExerciseType.Carry => SetMeasure.Carry,
        _ => SetMeasure.Repetitions,
    };

    /// <summary>
    /// The closest type an app before <c>SyncProtocol.TimedSetsVersion</c> knows; such an app fails on the whole catalog
    /// at the first unknown type.
    /// </summary>
    public static ExerciseType BeforeTimedSets(ExerciseType value) => value switch
    {
        ExerciseType.Duration => ExerciseType.BodyweightOnly,
        ExerciseType.DurationLoaded => ExerciseType.BodyweightLoaded,
        ExerciseType.Carry => ExerciseType.Strength,
        _ => value,
    };

    /// <summary>Parses a storage value; unknown or empty values are rejected instead of falling back to a default.</summary>
    public static ExerciseType Parse(string? value) =>
        TryParse(value, out ExerciseType type) ? type : throw new UnknownExerciseTypeException(value);

    public static bool TryParse(string? value, out ExerciseType type)
    {
        ExerciseType[] matches = Enum.GetValues<ExerciseType>()
            .Where(candidate => string.Equals(value, ToStorageValue(candidate), StringComparison.OrdinalIgnoreCase))
            .ToArray();
        type = matches.Length > 0 ? matches[0] : default;
        return matches.Length > 0;
    }
}
