namespace Gainer.Core.Training;

/// <summary>Checks the shape and bounds of a workout against the sync contract and returns the normalized values.</summary>
public static class WorkoutValidation
{
    public const int MaximumExercises = 50;
    public const int MaximumSetsPerExercise = 50;
    public const int MaximumMobilityEntries = 50;
    public const int MinimumMobilityDurationSeconds = 5;
    public const int MaximumMobilityDurationSeconds = 1_800;

    public const int MaximumSetDurationSeconds = 7_200;
    public const int MaximumSetDistanceMeters = 10_000;

    private const int MaximumTitleLength = 160;
    private const int MaximumNotesLength = 2_000;
    private const int MaximumRepetitions = 10_000;

    public static WorkoutValues Normalize(WorkoutValues workout)
    {
        ArgumentNullException.ThrowIfNull(workout);
        var errors = new Dictionary<string, string>(StringComparer.Ordinal);
        string title = workout.Title?.Trim() ?? string.Empty;
        if (title.Length is < 1 or > MaximumTitleLength)
        {
            errors[nameof(WorkoutValues.Title)] = "Title must contain between 1 and 160 characters.";
        }
        ValidateNotes(workout.Notes, nameof(WorkoutValues.Notes), errors);
        DateTime startedAtUtc = ToUtc(workout.StartedAtUtc);
        DateTime? endedAtUtc = workout.EndedAtUtc is { } ended ? ToUtc(ended) : null;
        if (endedAtUtc is { } end && end <= startedAtUtc)
        {
            errors[nameof(WorkoutValues.EndedAtUtc)] = "The end must be after the start.";
        }
        if (!PreviousValueSources.TryParse(workout.PreviousValueSource, out _))
        {
            errors[nameof(WorkoutValues.PreviousValueSource)] = "The previous value source is unknown.";
        }
        if (workout.SourcePlanId == Guid.Empty)
        {
            errors[nameof(WorkoutValues.SourcePlanId)] = "The source plan identifier cannot be empty.";
        }
        if (workout.SourceWorkoutId == Guid.Empty)
        {
            errors[nameof(WorkoutValues.SourceWorkoutId)] = "The source workout identifier cannot be empty.";
        }
        if (workout.Exercises.Count > MaximumExercises)
        {
            errors[nameof(WorkoutValues.Exercises)] = $"A workout cannot contain more than {MaximumExercises} exercises.";
        }
        if (workout.Exercises.Any(item => item.WorkoutExerciseId == Guid.Empty) ||
            workout.Exercises.Select(item => item.WorkoutExerciseId).Distinct().Count() != workout.Exercises.Count)
        {
            errors["Exercises.WorkoutExerciseId"] = "Workout exercise identifiers must be non-empty and unique.";
        }

        var setIds = new HashSet<Guid>();
        var normalized = new List<WorkoutExerciseValues>(workout.Exercises.Count);
        for (int index = 0; index < workout.Exercises.Count; index++)
        {
            normalized.Add(NormalizeExercise(workout.Exercises[index], $"Exercises[{index}]", setIds, errors));
        }
        ValidateMobilityEntries(workout.MobilityEntries, errors);
        CardioBlockValidation.Validate(workout.CardioBlocks, block => new TrainingPlanCardioBlockValues(
            block.CardioBlockId, block.Placement, block.Kind, block.ActivityType, block.TargetMinutes, block.Intensity,
            block.Target),
            nameof(WorkoutValues.CardioBlocks), errors);
        WorkoutHeartRateValues? heartRate = WorkoutHeartRateSeries.Normalize(workout.HeartRate, errors);
        UnitEnergyValue energy = UnitEnergyValidation.Normalize(workout.Energy, UnitEnergyMethods.Manual, errors);
        if (errors.Count > 0)
        {
            throw new WorkoutValidationException(errors);
        }
        return new WorkoutValues(
            workout.WorkoutId,
            title,
            NormalizeText(workout.Notes),
            startedAtUtc,
            endedAtUtc,
            PreviousValueSources.ToStorageValue(PreviousValueSources.Parse(workout.PreviousValueSource)),
            workout.SourcePlanId,
            workout.SourceWorkoutId,
            normalized,
            workout.MobilityEntries?.ToList(),
            workout.CardioBlocks?
                .Select(block => block with { Intensity = CardioBlockValidation.NormalizeIntensity(block.Intensity) })
                .ToList(),
            heartRate,
            energy.EnergyKcal,
            energy.Method,
            energy.Algorithm);
    }

    /// <summary>Null keeps the stored entries and is not checked; a list must fit the bounds of the block.</summary>
    private static void ValidateMobilityEntries(
        IReadOnlyList<WorkoutMobilityEntryValues>? entries,
        Dictionary<string, string> errors)
    {
        if (entries is null) return;
        const string prefix = nameof(WorkoutValues.MobilityEntries);
        if (entries.Count > MaximumMobilityEntries)
        {
            errors[prefix] = $"A workout cannot contain more than {MaximumMobilityEntries} mobility entries.";
        }
        if (entries.Any(item => item.MobilityEntryId == Guid.Empty) ||
            entries.Select(item => item.MobilityEntryId).Distinct().Count() != entries.Count)
        {
            errors[$"{prefix}.MobilityEntryId"] = "Mobility entry identifiers must be non-empty and unique.";
        }
        for (int index = 0; index < entries.Count; index++)
        {
            WorkoutMobilityEntryValues entry = entries[index];
            if (entry.MobilityExerciseId == Guid.Empty)
            {
                errors[$"{prefix}[{index}].MobilityExerciseId"] = "The mobility exercise identifier cannot be empty.";
            }
            if (entry.DurationSeconds is < MinimumMobilityDurationSeconds or > MaximumMobilityDurationSeconds)
            {
                errors[$"{prefix}[{index}].DurationSeconds"] = "Duration must be between 5 and 1800 seconds.";
            }
        }
    }

    private static WorkoutExerciseValues NormalizeExercise(
        WorkoutExerciseValues exercise,
        string prefix,
        HashSet<Guid> setIds,
        Dictionary<string, string> errors)
    {
        string name = exercise.ExerciseNameSnapshot?.Trim() ?? string.Empty;
        if (name.Length is < 1 or > MaximumTitleLength)
        {
            errors[$"{prefix}.ExerciseNameSnapshot"] = "Exercise name must contain between 1 and 160 characters.";
        }
        string storedType = ExerciseTypes.TryParse(exercise.ExerciseTypeSnapshot, out ExerciseType exerciseType)
            ? ExerciseTypes.ToStorageValue(exerciseType)
            : string.Empty;
        if (storedType.Length == 0)
        {
            errors[$"{prefix}.ExerciseTypeSnapshot"] = "The exercise type is unknown.";
        }
        if (exercise.SourceExerciseId == Guid.Empty)
        {
            errors[$"{prefix}.SourceExerciseId"] = "The source exercise identifier cannot be empty.";
        }
        if (exercise.SupersetId == Guid.Empty)
        {
            errors[$"{prefix}.SupersetId"] = "The superset identifier cannot be empty.";
        }
        ValidateNotes(exercise.Notes, $"{prefix}.Notes", errors);
        if (exercise.Sets.Count > MaximumSetsPerExercise)
        {
            errors[$"{prefix}.Sets"] = $"An exercise cannot contain more than {MaximumSetsPerExercise} sets.";
        }

        var sets = new List<WorkoutSetValues>(exercise.Sets.Count);
        for (int index = 0; index < exercise.Sets.Count; index++)
        {
            sets.Add(NormalizeSet(exercise.Sets[index], $"{prefix}.Sets[{index}]", setIds, errors));
        }

        return new WorkoutExerciseValues(
            exercise.WorkoutExerciseId,
            exercise.SourceExerciseId,
            name,
            storedType,
            NormalizeText(exercise.Notes),
            exercise.SupersetId,
            sets);
    }

    private static WorkoutSetValues NormalizeSet(
        WorkoutSetValues set,
        string setPrefix,
        HashSet<Guid> setIds,
        Dictionary<string, string> errors)
    {
        const decimal maximumWeightKg = 10_000m;
        const decimal maximumRir = 10m;
        if (set.SetId == Guid.Empty || !setIds.Add(set.SetId))
        {
            errors[$"{setPrefix}.SetId"] = "Set identifiers must be non-empty and unique.";
        }
        if (set.WeightKg is { } weight && (weight < 0 || weight > maximumWeightKg))
        {
            errors[$"{setPrefix}.WeightKg"] = "Weight must be between 0 and 10000 kg.";
        }
        if (set.Repetitions is { } repetitions && (repetitions < 0 || repetitions > MaximumRepetitions))
        {
            errors[$"{setPrefix}.Repetitions"] = "Repetitions must be between 0 and 10000.";
        }
        if (set.Rir is { } rir && (rir < 0 || rir > maximumRir))
        {
            errors[$"{setPrefix}.Rir"] = "RIR must be between 0 and 10.";
        }
        ValidateTimedValues(set, setPrefix, errors);
        ValidateNotes(set.Notes, $"{setPrefix}.Notes", errors);
        return set with
        {
            SetType = WorkoutSetTypes.ToStorageValue(WorkoutSetTypes.ParseOrNormal(set.SetType)),
            Notes = NormalizeText(set.Notes),
            CompletedAtUtc = set.CompletedAtUtc is { } completed ? ToUtc(completed) : null,
        };
    }

    /// <summary>
    /// Only bounds: a duration on an exercise in repetitions is stored but never counted, so a workout cannot get stuck in
    /// the outbox of the app over it.
    /// </summary>
    private static void ValidateTimedValues(WorkoutSetValues set, string setPrefix, Dictionary<string, string> errors)
    {
        if (set.DurationSeconds is < 1 or > MaximumSetDurationSeconds)
        {
            errors[$"{setPrefix}.DurationSeconds"] = "Duration must be between 1 and 7200 seconds.";
        }
        if (set.DistanceMeters is < 1 or > MaximumSetDistanceMeters)
        {
            errors[$"{setPrefix}.DistanceMeters"] = "Distance must be between 1 and 10000 metres.";
        }
    }

    private static void ValidateNotes(string? notes, string key, Dictionary<string, string> errors)
    {
        if (notes?.Trim().Length > MaximumNotesLength)
        {
            errors[key] = "Notes cannot exceed 2000 characters.";
        }
    }

    internal static string? NormalizeText(string? value) =>
        string.IsNullOrWhiteSpace(value) ? null : value.Trim();

    /// <summary>Client timestamps are UTC; unspecified values are treated as UTC and local values are converted.</summary>
    internal static DateTime ToUtc(DateTime value) => value.Kind switch
    {
        DateTimeKind.Utc => value,
        DateTimeKind.Local => value.ToUniversalTime(),
        _ => DateTime.SpecifyKind(value, DateTimeKind.Utc),
    };
}
