using Gainer.Core.Training;

namespace Gainer.Core.Insights;

public enum AnalysisCauseKind
{
    /// <summary>Weekly sets of a muscle of the exercise fell by at least 20 % from the first to the second half.</summary>
    MuscleVolumeDecreased,

    /// <summary>Weekly sets of a muscle of the exercise rose by at least 20 % from the first to the second half.</summary>
    MuscleVolumeIncreased,

    /// <summary>Another exercise with the same primary muscle has a fatigue signal.</summary>
    SharedMuscleFatigue,

    /// <summary>The overall analysis is fatigued.</summary>
    OverallFatigue,
}

/// <summary>
/// Explanatory signal for a stagnating or regressing exercise; fields that do not belong to the kind are null.
/// Weekly sets weight secondary muscles half, as on the muscle map.
/// </summary>
public sealed record AnalysisCause(
    AnalysisCauseKind Kind,
    string? Muscle = null,
    MuscleRole? Role = null,
    decimal? FirstHalfSetsPerWeek = null,
    decimal? SecondHalfSetsPerWeek = null,
    decimal? ChangePercent = null,
    Guid? OtherExerciseId = null,
    string? OtherExerciseName = null,
    int? ExercisesWithFatigue = null,
    int? EligibleExercises = null);

/// <summary>Weighted working sets per muscle and exercise from the sessions of a training analysis.</summary>
internal static class AnalysisMuscleSets
{
    /// <summary>Sets of the sessions whose day lies in [<paramref name="from"/>, <paramref name="through"/>].</summary>
    public static Dictionary<string, Dictionary<Guid, decimal>> Of(
        IEnumerable<ExerciseAnalysis> analyses,
        IReadOnlyDictionary<Guid, ExerciseMuscles> muscles,
        DateOnly from,
        DateOnly through)
    {
        var result = new Dictionary<string, Dictionary<Guid, decimal>>(StringComparer.Ordinal);
        foreach (ExerciseAnalysis analysis in analyses)
        {
            if (!muscles.TryGetValue(analysis.ExerciseId, out ExerciseMuscles? exercise)) continue;
            int sets = analysis.Sessions.Where(item => item.Day >= from && item.Day <= through).Sum(item => item.WorkingSets);
            if (sets == 0) continue;
            foreach ((string muscle, MuscleRole role) in exercise.All)
            {
                if (!result.TryGetValue(muscle, out Dictionary<Guid, decimal>? byExercise))
                {
                    byExercise = [];
                    result[muscle] = byExercise;
                }
                byExercise[analysis.ExerciseId] = byExercise.GetValueOrDefault(analysis.ExerciseId)
                    + (role == MuscleRole.Primary ? sets : sets * 0.5m);
            }
        }
        return result;
    }

    public static decimal Total(Dictionary<string, Dictionary<Guid, decimal>> sets, string muscle) =>
        sets.TryGetValue(muscle, out Dictionary<Guid, decimal>? byExercise) ? byExercise.Values.Sum() : 0m;
}

/// <summary>
/// Weighted sets per muscle in the first and second half of the period, computed once per analysis. The period is
/// split at day count / 2 (rounded down); the first half has that many days, the second the rest.
/// </summary>
internal sealed record AnalysisHalves(
    Dictionary<string, Dictionary<Guid, decimal>> First,
    Dictionary<string, Dictionary<Guid, decimal>> Second,
    int FirstDays,
    int SecondDays)
{
    public static AnalysisHalves Of(
        IReadOnlyList<ExerciseAnalysis> analyses,
        IReadOnlyDictionary<Guid, ExerciseMuscles> muscles,
        DateOnly start,
        DateOnly today)
    {
        int days = today.DayNumber - start.DayNumber + 1;
        int firstDays = days / 2;
        DateOnly middle = start.AddDays(firstDays);
        return new AnalysisHalves(
            AnalysisMuscleSets.Of(analyses, muscles, start, middle.AddDays(-1)),
            AnalysisMuscleSets.Of(analyses, muscles, middle, today),
            firstDays,
            days - firstDays);
    }
}

/// <summary>
/// Cause chain of the training analysis; the rules are in contracts/fixtures/training-analysis.json. The period is
/// split at day count / 2 (rounded down); the first half has that many days, the second the rest.
/// </summary>
internal static class AnalysisCauses
{
    public static IReadOnlyList<AnalysisCause> Of(
        ExerciseAnalysis analysis,
        IReadOnlyList<ExerciseAnalysis> all,
        TrainingAnalysisOverall overall,
        IReadOnlyDictionary<Guid, ExerciseMuscles> muscles,
        AnalysisHalves halves)
    {
        if (analysis.Status is not (ExerciseProgressStatus.Stagnating or ExerciseProgressStatus.Regressing)) return [];
        var causes = new List<AnalysisCause>();
        if (muscles.TryGetValue(analysis.ExerciseId, out ExerciseMuscles? own))
        {
            causes.AddRange(VolumeCauses(own, halves));
            causes.AddRange(SharedFatigue(analysis, own, all, muscles));
        }
        if (overall.Fatigued)
        {
            causes.Add(new AnalysisCause(AnalysisCauseKind.OverallFatigue,
                ExercisesWithFatigue: overall.ExercisesWithFatigue, EligibleExercises: overall.EligibleExercises));
        }
        return causes;
    }

    private static IEnumerable<AnalysisCause> VolumeCauses(ExerciseMuscles own, AnalysisHalves halves)
    {
        const decimal threshold = 20m;
        int firstDays = halves.FirstDays;
        int secondDays = halves.SecondDays;
        foreach ((string muscle, MuscleRole role) in own.All)
        {
            decimal firstSets = AnalysisMuscleSets.Total(halves.First, muscle);
            decimal secondSets = AnalysisMuscleSets.Total(halves.Second, muscle);
            // Compares sets per day without a repeating division: (second / secondDays) / (first / firstDays).
            decimal? change = TrainingAnalysis.Percent(firstSets * secondDays, secondSets * firstDays);
            AnalysisCauseKind? kind = change switch
            {
                <= -threshold => AnalysisCauseKind.MuscleVolumeDecreased,
                >= threshold => AnalysisCauseKind.MuscleVolumeIncreased,
                _ => null,
            };
            if (kind is { } found)
            {
                yield return new AnalysisCause(found, muscle, role,
                    firstSets * 7m / firstDays, secondSets * 7m / secondDays, change);
            }
        }
    }

    /// <summary>Other exercises with 3 or more trend sessions and a fatigue signal that share a primary muscle.</summary>
    private static IEnumerable<AnalysisCause> SharedFatigue(
        ExerciseAnalysis analysis,
        ExerciseMuscles own,
        IReadOnlyList<ExerciseAnalysis> all,
        IReadOnlyDictionary<Guid, ExerciseMuscles> muscles)
    {
        const int minimumSessions = 3;
        return all
            .Where(item => item.ExerciseId != analysis.ExerciseId
                && item.TrendSessions >= minimumSessions
                && item.FatigueSignals.Count > 0)
            .Select(item => (Item: item,
                Muscle: muscles.TryGetValue(item.ExerciseId, out ExerciseMuscles? other)
                    ? own.Primary.FirstOrDefault(key => other.Primary.Contains(key, StringComparer.Ordinal))
                    : null))
            .Where(pair => pair.Muscle is not null)
            .OrderBy(pair => pair.Item.Name, StringComparer.Ordinal)
            .ThenBy(pair => pair.Item.ExerciseId.ToString(), StringComparer.Ordinal)
            .Select(pair => new AnalysisCause(AnalysisCauseKind.SharedMuscleFatigue, pair.Muscle, MuscleRole.Primary,
                OtherExerciseId: pair.Item.ExerciseId, OtherExerciseName: pair.Item.Name));
    }
}
