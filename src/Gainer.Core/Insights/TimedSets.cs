using Gainer.Core.Training;

namespace Gainer.Core.Insights;

/// <summary>
/// Ein erfasster Satz auf Zeit oder Strecke (#1189). <paramref name="LoadKg"/> ist das eingetragene Gewicht mal
/// Gewichtsfaktor ohne Körpergewicht, null ohne oder mit 0 kg.
/// </summary>
public sealed record TimedSet(SetMeasure Measure, decimal? LoadKg, int? DurationSeconds, int? DistanceMeters);

/// <summary>Bester Satz des letzten Trainings, in dem die Übung in derselben Messart erfasst wurde.</summary>
public sealed record PreviousTimedBest(Guid WorkoutId, DateTime StartedAtUtc, TimedSet Best);

/// <summary>
/// Vergleich einer Übung auf Zeit oder Strecke mit dem letzten Mal. Ohne <paramref name="Previous"/> ist es das erste Mal
/// in dieser Messart. Hat nur einer der beiden Sätze eine Strecke, fehlen Änderungen und Richtung.
/// </summary>
public sealed record TimedComparison(
    Guid ExerciseId,
    TimedSet Best,
    PreviousTimedBest? Previous = null,
    decimal? LoadChangeKg = null,
    int? DurationChangeSeconds = null,
    int? DistanceChangeMeters = null,
    ComparisonTrend? Trend = null);

/// <summary>
/// Regeln für Sätze auf Zeit oder Strecke, gleich in der App (<c>timed_sets.dart</c>) und nach
/// contracts/fixtures/training-statistics.json.
/// </summary>
public static class TimedSets
{
    /// <summary>
    /// Gewicht, das ein Satz dieses Typs zeigt und zählt. „Auf Zeit“ hat kein Gewichtsfeld; ein gespeicherter Wert, etwa
    /// aus der Zeit vor einem Typwechsel, bleibt liegen und zählt nicht.
    /// </summary>
    public static decimal? WeightOf(ExerciseType type, decimal? weightKg) => type == ExerciseType.Duration ? null : weightKg;

    /// <summary>Werte, die nicht zum Übungstyp gehören (Strecke eines Halts), zählen nicht.</summary>
    internal static TimedSet Of(ExerciseType type, TrainingSetInput set, decimal weightFactor) => new(
        ExerciseTypes.MeasureOf(type),
        WeightOf(type, set.WeightKg) is > 0m and var weightKg ? weightKg * weightFactor : null,
        set.DurationSeconds is >= 1 ? set.DurationSeconds : null,
        type == ExerciseType.Carry && set.DistanceMeters is >= 1 ? set.DistanceMeters : null);

    /// <summary>Höchstes Gewicht, dann weiteste Strecke, dann längste Dauer; bei Gleichstand der erste.</summary>
    public static TimedSet? Best(IEnumerable<TimedSet> sets) => sets
        .OrderByDescending(set => set.LoadKg ?? 0m)
        .ThenByDescending(set => set.DistanceMeters ?? 0)
        .ThenByDescending(set => set.DurationSeconds ?? 0)
        .FirstOrDefault();

    internal static IReadOnlyList<TimedSet> BestPerMeasure(IEnumerable<TimedSet> sets) => sets
        .GroupBy(set => set.Measure)
        .Select(group => Best(group)!)
        .ToArray();

    /// <summary>
    /// Je Messart dieses Trainings ein Vergleich mit dem letzten Eintrag davor in derselben Messart. Gewichte werden erst
    /// gerundet, dann verglichen und abgezogen.
    /// </summary>
    internal static IEnumerable<TimedComparison> Compare(
        Guid exerciseId, Guid workoutId, IReadOnlyList<ExerciseWorkoutTotals> performed)
    {
        ExerciseWorkoutTotals[] before = performed.TakeWhile(item => item.WorkoutId != workoutId).ToArray();
        if (before.Length == performed.Count) yield break;
        foreach (TimedSet best in performed[before.Length].TimedBests)
        {
            ExerciseWorkoutTotals? last = before.LastOrDefault(item => Of(item, best.Measure) is not null);
            yield return last is null
                ? new TimedComparison(exerciseId, Rounded(best))
                : Compare(exerciseId, Rounded(best), last);
        }
    }

    private static TimedComparison Compare(Guid exerciseId, TimedSet now, ExerciseWorkoutTotals last)
    {
        TimedSet before = Rounded(Of(last, now.Measure)!);
        var previous = new PreviousTimedBest(last.WorkoutId, last.StartedAtUtc, before);
        if (now.DistanceMeters is null != before.DistanceMeters is null)
        {
            return new TimedComparison(exerciseId, now, previous);
        }

        decimal load = (now.LoadKg ?? 0m) - (before.LoadKg ?? 0m);
        int? distance = now.DistanceMeters - before.DistanceMeters;
        int? duration = now.DurationSeconds - before.DurationSeconds;
        int order = (load, distance ?? 0, duration ?? 0).CompareTo((0m, 0, 0));
        ComparisonTrend trend = order > 0 ? ComparisonTrend.Up : ComparisonTrend.Down;
        return new TimedComparison(
            exerciseId, now, previous, load, duration, distance, order == 0 ? ComparisonTrend.Same : trend);
    }

    private static TimedSet? Of(ExerciseWorkoutTotals totals, SetMeasure measure) =>
        totals.TimedBests.FirstOrDefault(set => set.Measure == measure);

    private static TimedSet Rounded(TimedSet set) => set with { LoadKg = TrainingStatistics.RoundForOutput(set.LoadKg) };
}
