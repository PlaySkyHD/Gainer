using Gainer.Core.BodyTracking;
using Gainer.Core.Training;

namespace Gainer.Core.Insights;

/// <summary>A training plan with its entries in plan order.</summary>
public sealed record ContextPlanInput(
    Guid PlanId,
    string Name,
    bool IsArchived,
    int SortOrder,
    IReadOnlyList<ContextPlanEntryInput> Entries);

public sealed record ContextPlanEntryInput(
    Guid ExerciseId,
    int WarmupSets,
    int WorkingSets,
    string? Notes,
    RepetitionTarget? RepetitionTarget = null);

/// <summary>
/// An entry of an active plan that uses the exercise. <paramref name="Position"/> is 1-based in plan order.
/// The repetition range, from the plan's target if it applies, is in the recommendation.
/// </summary>
public sealed record ExercisePlanUse(
    Guid PlanId,
    string PlanName,
    int Position,
    int EntryCount,
    int WarmupSets,
    int WorkingSets,
    string? Notes);

/// <summary>
/// Share of the exercise in the weekly working sets of one of its muscles over the analysis period (secondary
/// muscles count half). <paramref name="SharePercent"/> is null without any set for the muscle.
/// </summary>
public sealed record MuscleShare(
    string Muscle,
    MuscleRole Role,
    decimal ExerciseSetsPerWeek,
    decimal MuscleSetsPerWeek,
    decimal? SharePercent);

/// <summary>
/// One exercise with muscles, active plans, recent sessions, analysis and muscle shares.
/// <paramref name="Analysis"/> is null when the exercise has no session in the period.
/// </summary>
public sealed record ExerciseContextSnapshot(
    TrendPeriod Period,
    DateOnly Start,
    DateOnly Today,
    CatalogExerciseInput Exercise,
    IReadOnlyList<ExercisePlanUse> Plans,
    IReadOnlyList<AnalysisSession> RecentSessions,
    ExerciseAnalysis? Analysis,
    IReadOnlyList<MuscleShare> MuscleShares)
{
    /// <summary>Active body goal the analysis considered, as in <see cref="TrainingAnalysisSnapshot.BodyGoal"/>.</summary>
    public BodyGoalKind? BodyGoal { get; init; }
}

/// <summary>The resolved exercise with its context, or the failed lookup.</summary>
public sealed record ExerciseContextLookup(ExerciseLookup Lookup, ExerciseContextSnapshot? Context);

/// <summary>
/// Context of one exercise from a training analysis; the rules are in contracts/fixtures/exercise-context.json and
/// the app computes identically (exercise_context.dart).
/// </summary>
public static class ExerciseContext
{
    public const int DefaultSessions = 5;
    public const int MaximumSessions = 20;

    public static ExerciseContextSnapshot Build(
        TrainingAnalysisSnapshot analysis,
        CatalogExerciseInput exercise,
        ExerciseCatalogIndex catalog,
        IEnumerable<ContextPlanInput> plans,
        int sessions)
    {
        ArgumentNullException.ThrowIfNull(analysis);
        ArgumentNullException.ThrowIfNull(exercise);
        ArgumentNullException.ThrowIfNull(catalog);
        ArgumentNullException.ThrowIfNull(plans);
        ArgumentOutOfRangeException.ThrowIfLessThan(sessions, 0);
        ExerciseAnalysis? own = analysis.Exercises.FirstOrDefault(item => item.ExerciseId == exercise.ExerciseId);
        return new ExerciseContextSnapshot(
            analysis.Period,
            analysis.Start,
            analysis.Today,
            exercise,
            PlanUses(exercise.ExerciseId, plans),
            own is null ? [] : own.Sessions.Reverse().Take(sessions).ToList(),
            own,
            Shares(analysis, exercise, catalog))
        {
            BodyGoal = analysis.BodyGoal,
        };
    }

    /// <summary>Entries of plans that are not archived; plans by sort order, name (ordinal) and ID.</summary>
    private static List<ExercisePlanUse> PlanUses(Guid exerciseId, IEnumerable<ContextPlanInput> plans) =>
        plans
            .Where(plan => !plan.IsArchived)
            .OrderBy(plan => plan.SortOrder)
            .ThenBy(plan => plan.Name, StringComparer.Ordinal)
            .ThenBy(plan => plan.PlanId.ToString(), StringComparer.Ordinal)
            .SelectMany(plan => plan.Entries
                .Select((entry, index) => (Entry: entry, Position: index + 1))
                .Where(pair => pair.Entry.ExerciseId == exerciseId)
                .Select(pair => new ExercisePlanUse(
                    plan.PlanId, plan.Name, pair.Position, plan.Entries.Count,
                    pair.Entry.WarmupSets, pair.Entry.WorkingSets, pair.Entry.Notes)))
            .ToList();

    private static List<MuscleShare> Shares(
        TrainingAnalysisSnapshot analysis,
        CatalogExerciseInput exercise,
        ExerciseCatalogIndex catalog)
    {
        Dictionary<string, Dictionary<Guid, decimal>> sets = AnalysisMuscleSets.Of(
            analysis.Loads, catalog.Muscles, analysis.Start, analysis.Today);
        int days = analysis.Today.DayNumber - analysis.Start.DayNumber + 1;
        return catalog.MusclesOf(exercise).All
            .Select(pair =>
            {
                decimal total = AnalysisMuscleSets.Total(sets, pair.Muscle);
                decimal own = sets.TryGetValue(pair.Muscle, out Dictionary<Guid, decimal>? byExercise)
                    ? byExercise.GetValueOrDefault(exercise.ExerciseId)
                    : 0m;
                decimal? share = total == 0m
                    ? null
                    : decimal.Round(own / total * 100m, 2, MidpointRounding.AwayFromZero);
                return new MuscleShare(pair.Muscle, pair.Role, own * 7m / days, total * 7m / days, share);
            })
            .ToList();
    }
}
