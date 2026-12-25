using Gainer.Core.Insights;

namespace Gainer.Core.Training;

/// <summary>Ein Training mit den Angaben, die die Vorwerte brauchen.</summary>
public sealed record PreviousValuesWorkout(
    Guid WorkoutId,
    DateTime StartedAtUtc,
    DateTime? DeletedAtUtc,
    PreviousValueSource Source,
    Guid? SourcePlanId,
    Guid? SourceWorkoutId,
    IReadOnlyList<TrainingBlockInput> Exercises);

/// <summary>
/// Port von <c>previousValuesFor</c> der App (<c>previous_values.dart</c>, Fixture
/// <c>contracts/fixtures/previous-values.json</c>). Die Verlaufsliste darf nur Trainings desselben Kontos enthalten;
/// diese Klasse kennt keine Nutzer.
/// </summary>
public static class PreviousValues
{
    /// <summary>
    /// Je Block-<c>WorkoutExerciseId</c> ein Eintrag je aktuellem Satz, <c>null</c> ohne Vorwert. Zugeordnet wird die
    /// Position innerhalb desselben Satztyps.
    /// </summary>
    public static IReadOnlyDictionary<Guid, IReadOnlyList<TrainingSetInput?>> For(
        PreviousValuesWorkout current,
        IEnumerable<PreviousValuesWorkout> history)
    {
        PreviousValuesWorkout[] candidates = history
            .Where(workout => workout.DeletedAtUtc is null && workout.StartedAtUtc < current.StartedAtUtc)
            .OrderByDescending(workout => workout.StartedAtUtc)
            .ToArray();

        var occurrences = new Dictionary<Guid, int>();
        var result = new Dictionary<Guid, IReadOnlyList<TrainingSetInput?>>();
        foreach (TrainingBlockInput block in current.Exercises)
        {
            int occurrence = occurrences.TryGetValue(block.SourceExerciseId, out int count) ? count + 1 : 0;
            occurrences[block.SourceExerciseId] = occurrence;
            TrainingBlockInput? source = SourceBlock(current, candidates, block, occurrence);
            result[block.WorkoutExerciseId] = MatchBySetType(block, source);
        }

        return result;
    }

    private static TrainingSetInput?[] MatchBySetType(TrainingBlockInput target, TrainingBlockInput? source)
    {
        IReadOnlyList<TrainingSetInput> sets = target.Sets;
        if (source is null) return new TrainingSetInput?[sets.Count];
        Dictionary<WorkoutSetType, TrainingSetInput[]> sourceByType = source.Sets
            .GroupBy(set => set.SetType)
            .ToDictionary(group => group.Key, group => group.ToArray());
        var seen = new Dictionary<WorkoutSetType, int>();
        var matched = new TrainingSetInput?[sets.Count];
        for (int i = 0; i < sets.Count; i++)
        {
            WorkoutSetType type = sets[i].SetType;
            int index = seen.TryGetValue(type, out int count) ? count + 1 : 0;
            seen[type] = index;
            matched[i] = sourceByType.TryGetValue(type, out TrainingSetInput[]? candidates) && index < candidates.Length
                ? candidates[index] with { WeightKg = TimedSets.WeightOf(target.ExerciseType, candidates[index].WeightKg) }
                : null;
        }

        return matched;
    }

    private static TrainingBlockInput? SourceBlock(
        PreviousValuesWorkout current,
        PreviousValuesWorkout[] candidates,
        TrainingBlockInput target,
        int occurrence)
    {
        if (current.Source == PreviousValueSource.Workout)
        {
            PreviousValuesWorkout? source = candidates.FirstOrDefault(workout => workout.WorkoutId == current.SourceWorkoutId);
            TrainingBlockInput? block = source is null ? null : PickBlock(source, target, occurrence);
            if (block is not null) return block;
        }

        if (current.Source == PreviousValueSource.Plan && current.SourcePlanId is { } planId)
        {
            TrainingBlockInput? block = LatestBlock(candidates, target, occurrence, workout => workout.SourcePlanId == planId);
            if (block is not null) return block;
        }

        return LatestBlock(candidates, target, occurrence, _ => true);
    }

    private static TrainingBlockInput? LatestBlock(
        PreviousValuesWorkout[] candidates,
        TrainingBlockInput target,
        int occurrence,
        Func<PreviousValuesWorkout, bool> matches)
    {
        foreach (PreviousValuesWorkout workout in candidates)
        {
            if (!matches(workout)) continue;
            TrainingBlockInput? block = PickBlock(workout, target, occurrence);
            if (block is not null) return block;
        }

        return null;
    }

    /// <summary>
    /// Das n-te Vorkommen trifft den n-ten geeigneten Block, sonst den ersten. Geeignet sind nur Blöcke derselben
    /// Messart: Wiederholungen sind kein Vorwert für eine Übung auf Zeit (#1189).
    /// </summary>
    private static TrainingBlockInput? PickBlock(PreviousValuesWorkout workout, TrainingBlockInput target, int occurrence)
    {
        SetMeasure measure = ExerciseTypes.MeasureOf(target.ExerciseType);
        TrainingBlockInput[] eligible = workout.Exercises
            .Where(block => block.SourceExerciseId == target.SourceExerciseId
                && ExerciseTypes.MeasureOf(block.ExerciseType) == measure && HasRecordedSet(block))
            .ToArray();
        if (eligible.Length == 0) return null;
        return occurrence < eligible.Length ? eligible[occurrence] : eligible[0];
    }

    /// <summary>Bei Kraftübungen genügen Wiederholungen größer 0, sonst gilt <see cref="TrainingStatistics.IsRecorded"/>.</summary>
    private static bool HasRecordedSet(TrainingBlockInput block) =>
        block.ExerciseType == ExerciseType.Strength
            ? block.Sets.Any(set => set.Repetitions is > 0)
            : block.Sets.Any(set => TrainingStatistics.IsRecorded(set, block.ExerciseType));
}
