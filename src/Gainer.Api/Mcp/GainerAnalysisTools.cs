using System.ComponentModel;
using Gainer.Core.BodyTracking;
using Gainer.Core.Insights;
using Gainer.Core.Training;
using ModelContextProtocol;
using ModelContextProtocol.Server;

namespace Gainer.Api.Mcp;

/// <summary>The app's training analysis: progress status, fatigue signals and a rule-based recommendation per exercise.</summary>
[McpServerToolType]
public sealed class GainerAnalysisTools(ITrainingAnalysisQueries analysis, IExerciseResolver exercises, TimeProvider timeProvider)
{
    [McpServerTool(Name = "get_training_analysis", Title = "Trainingsanalyse", ReadOnly = true, Idempotent = true,
        OpenWorld = false, UseStructuredContent = true)]
    [Description("The app's training analysis for a period ending today (local days, Europe/Berlin), computed exactly " +
        "as in the app. Per exercise trained in the period: sessions (completed workouts with at least one recorded " +
        "working set; warm-ups never count; exercises without one are omitted). Sessions of exercises with a body " +
        "weight share before the first check-in (BodyweightMissing) are listed but stay out of trends, status and " +
        "fatigue. All percentages are rounded to two decimals before they are compared with a threshold. Per exercise: " +
        "first and last day, best estimated one-rep max (Epley, effective weight " +
        "as in get_workout_summary), trends that compare the mean of the first third with the mean of the last third " +
        "of the sessions (at least one session each, from two sessions) for e1RM, top weight, top-set repetitions and " +
        "session volume, plus volume (kg × repetitions) and working sets per week. Status: InsufficientData below 3 " +
        "sessions; Regressing when the e1RM change is -2.5 % or less; Progressing when it is +2.5 % or more and the " +
        "best e1RM was reached within the last 3 sessions; otherwise Stagnating. Fatigue signals with evidence: " +
        "DecliningRepetitions (top-set repetitions fell twice in a row over the last 3 sessions at the same or a " +
        "lower top weight), FailureOnMostSets (in each of the last 2 sessions at least 2 working sets have an RIR " +
        "and more than half of them RIR 0), VolumeAndStrengthDrop (last session at least 20 % less volume and 5 % " +
        "less e1RM than the mean of up to 3 sessions before). Recommendation for the next session from the last " +
        "session: Deload (90 % of the logged weight rounded down to a multiple of the step, WeightChangePercent gives the real " +
        "change) on any fatigue signal or Regressing; " +
        "ChangeStimulus when Stagnating with at least 4 sessions since the best e1RM; otherwise double progression " +
        "in the repetition target of the plan, else in a range chosen by the best top set (up to 5 reps: 3-5, up to 12: " +
        "6-12, above: 13-20). The plan is planId when it holds the exercise, else the only active plan that does; with " +
        "several active plans and no planId the target is not used. When another active plan holds the exercise too, " +
        "double progression and Hold start from the last session trained from that plan (status, fatigue, deload and " +
        "step still use all sessions). TargetPlanId names the plan of the target, null without one; " +
        "PlanTargetWithoutSession is true when there is no session from that plan in the period: the recommendation then ignores " +
        "the target, and in a workout from that plan the app shows only a deload or a plateau ChangeStimulus. In the range: all " +
        "top sets at the top of the range -> IncreaseWeight by the step (smallest difference of at least 1 kg between " +
        "logged working weights in the period, at most 2.5 kg, default 2.5 kg) for strength and weighted bodyweight " +
        "exercises, " +
        "ChangeStimulus for bodyweight-only and assisted ones; a top set below the range -> KeepWeight; otherwise " +
        "IncreaseReps by one. Sleep brake, a conservative Gainer heuristic and not a research threshold: when today " +
        "(Europe/Berlin; it holds the night before) has 360 minutes of sleep or less, from the check-in or else from Apple Health, IncreaseWeight " +
        "becomes KeepWeight with the last top set's logged weight and repetitions and SleepMinutes gives the sleep; " +
        "without a sleep value today there is no brake. Recovery brake, also a heuristic: when resting heart rate is clearly " +
        "above and HRV (SDNN) clearly below the own average today (both; rules in get_recovery) and the sleep brake does " +
        "not apply, IncreaseWeight becomes KeepWeight the same way and Recovery gives both values with their averages; one " +
        "value alone or a missing one never brakes. Body goal: BodyGoal is the active goal (not ended, " +
        "start on or before today; the latest start wins), null without one; without a goal and with Bulk the rules " +
        "above apply unchanged. With Maintain or Cut: Holding replaces Stagnating (no causes, no ChangeStimulus from a " +
        "plateau); a fatigue signal still gives Deload; without one Regressing deloads only at an e1RM change of -10 % " +
        "or less, a conservative Gainer heuristic and not a research threshold, otherwise the recommendation is Hold " +
        "with the last top set's logged weight and smallest repetitions (HoldReason SlightDecline). With Cut, " +
        "IncreaseReps inside the range becomes Hold (HoldReason InRange); the top of the range keeps IncreaseWeight " +
        "with both brakes and below the range KeepWeight. Hold carries BodyGoal and HoldReason; the brakes " +
        "do not change it. AlgorithmVersion names the rules (training-analysis-v5). " +
        "Exercises whose latest sets are measured in time or carries are missing here, because the rules need " +
        "repetitions; their sets still count in the weekly sets. Weights in recommendations are the logged weights (added or assistance weight); " +
        "Text is the German reason the app shows. ChangeStimulus recommendations list up to 3 Alternatives ranked " +
        "as in get_exercise_alternatives. Causes (only for Stagnating and Regressing, never for Holding): the period is split at day " +
        "count / 2 (rounded down); MuscleVolumeDecreased / MuscleVolumeIncreased when the weekly working sets of a " +
        "primary or secondary muscle of the exercise (all exercises, secondary muscles count half) changed by -20 % " +
        "or less / +20 % or more from the first to the second half (no cause without sets in the first half); " +
        "SharedMuscleFatigue for every other exercise with 3 or more trend sessions and a fatigue signal that shares a " +
        "primary muscle; OverallFatigue when Overall.Fatigued. Overall: 7-day buckets from the period start across all " +
        "exercises (also with exerciseId), the weekly volume trend over complete buckets and Fatigued when at least " +
        "one exercise with 3 or more trend sessions has a signal and those are at least a third of such exercises. The " +
        "recommendations are rule-based suggestions from logged data, not medical or coaching advice. Values in " +
        "results are PascalCase; inputs accept any case.")]
    public async Task<TrainingAnalysisResult> GetTrainingAnalysis(
        [Description("fourWeeks (4 weeks from Monday), threeMonths (13 weeks, default) or year (12 months).")]
        string? period = "threeMonths",
        [Description("Only this exercise (ID from search_exercises); omit for all exercises of the period.")]
        Guid? exerciseId = null,
        [Description("Plan whose repetition targets apply (ID from list_training_plans), e.g. before a workout from it; " +
            "omit to use the only active plan of each exercise.")]
        Guid? planId = null,
        CancellationToken cancellationToken = default)
    {
        TrendPeriod parsed = McpPeriods.Parse(period, allowAll: false);
        if (exerciseId is { } id && await exercises.ResolveAsync(id, includeArchived: true, cancellationToken) is null)
        {
            throw new McpException("The exercise was not found.");
        }

        TrainingAnalysisSnapshot snapshot = await analysis.AnalysisAsync(
            parsed, McpDates.Today(timeProvider), McpDates.TimeZone, planId, cancellationToken)
            ?? throw new McpException("No training plan with this ID.");
        return new TrainingAnalysisResult(
            snapshot.AlgorithmVersion,
            snapshot.BodyGoal,
            parsed,
            snapshot.Start,
            snapshot.Today,
            snapshot.Exercises
                .Where(item => exerciseId is null || item.ExerciseId == exerciseId)
                .Select(ToResult)
                .ToList(),
            new TrainingAnalysisOverallResult(
                Round(snapshot.Overall.WeeklyVolumeChangePercent),
                snapshot.Overall.ExercisesWithFatigue,
                snapshot.Overall.EligibleExercises,
                snapshot.Overall.Fatigued,
                snapshot.Overall.Weeks
                    .Select(week => new AnalysisWeekResult(
                        week.Start,
                        Min(week.Start.AddDays(6), snapshot.Today),
                        week.Complete,
                        Round(week.VolumeKg),
                        week.WorkingSets))
                    .ToList()));
    }

    private static ExerciseAnalysisResult ToResult(ExerciseAnalysis item) => ToResult(item, includeSessions: true);

    /// <summary>Without sessions, SessionDetails is null (get_exercise_context lists RecentSessions instead).</summary>
    internal static ExerciseAnalysisResult ToResult(ExerciseAnalysis item, bool includeSessions) => new(
        item.ExerciseId,
        item.Name,
        item.ExerciseType,
        item.Status,
        item.Sessions.Count,
        item.Sessions.Count == 0 ? null : item.Sessions[0].Day,
        item.Sessions.Count == 0 ? null : item.Sessions[^1].Day,
        Round(item.BestEstimatedOneRepMaxKg),
        item.SessionsSinceBest,
        new ExerciseTrendResult(
            Round(item.EstimatedOneRepMaxFirstKg),
            Round(item.EstimatedOneRepMaxLastKg),
            Round(item.EstimatedOneRepMaxChangePercent),
            Round(item.TopWeightChangePercent),
            Round(item.TopRepetitionsChange),
            Round(item.VolumeChangePercent),
            Round(item.VolumePerWeekKg),
            Round(item.WorkingSetsPerWeek)),
        item.FatigueSignals
            .Select(signal => new FatigueSignalResult(
                signal.Kind,
                signal.Sessions,
                signal.FromRepetitions,
                signal.ToRepetitions,
                Round(signal.WeightKg),
                signal.ZeroRirSets,
                signal.RatedSets,
                Round(signal.VolumeChangePercent),
                Round(signal.EstimatedOneRepMaxChangePercent)))
            .ToList(),
        new RecommendationResult(
            item.Recommendation.Kind,
            Round(item.Recommendation.SuggestedWeightKg),
            item.Recommendation.SuggestedRepetitions,
            item.Recommendation.RepetitionRangeLow,
            item.Recommendation.RepetitionRangeHigh,
            Round(item.Recommendation.WeightStepKg),
            item.Recommendation.WeightChangePercent,
            item.Recommendation.Text,
            item.Recommendation.Alternatives.Select(GainerExerciseTools.ToResult).ToList())
        {
            SleepMinutes = item.Recommendation.SleepMinutes,
            Recovery = item.Recommendation.Recovery,
            BodyGoal = item.Recommendation.BodyGoal,
            HoldReason = item.Recommendation.HoldReason,
        },
        !includeSessions ? null : item.Sessions
            .Select(session => new AnalysisSessionResult(
                session.WorkoutId,
                session.Day,
                session.WorkingSets,
                Round(session.VolumeKg),
                Round(session.EstimatedOneRepMaxKg),
                Round(session.TopWeightKg),
                session.TopSetMinRepetitions,
                session.TopSetMaxRepetitions,
                session.TopLoggedWeightKg,
                session.BodyweightMissing))
            .ToList(),
        item.Causes
            .Select(cause => new AnalysisCauseResult(
                cause.Kind,
                cause.Muscle,
                cause.Role,
                Round(cause.FirstHalfSetsPerWeek),
                Round(cause.SecondHalfSetsPerWeek),
                cause.ChangePercent,
                cause.OtherExerciseId,
                cause.OtherExerciseName,
                cause.ExercisesWithFatigue,
                cause.EligibleExercises))
            .ToList())
    {
        TargetPlanId = item.TargetPlanId,
        PlanTargetWithoutSession = item.PlanTargetWithoutSession,
    };

    private static DateOnly Min(DateOnly left, DateOnly right) => left < right ? left : right;

    private static decimal Round(decimal value) => TrainingStatistics.RoundForOutput(value);

    private static decimal? Round(decimal? value) => TrainingStatistics.RoundForOutput(value);
}

/// <summary><paramref name="BodyGoal"/>: the active body goal the rules followed; null without one.</summary>
public sealed record TrainingAnalysisResult(
    string AlgorithmVersion,
    BodyGoalKind? BodyGoal,
    TrendPeriod Period,
    DateOnly From,
    DateOnly Through,
    IReadOnlyList<ExerciseAnalysisResult> Exercises,
    TrainingAnalysisOverallResult Overall);

public sealed record ExerciseAnalysisResult(
    Guid ExerciseId,
    string Name,
    ExerciseType ExerciseType,
    ExerciseProgressStatus Status,
    int Sessions,
    DateOnly? FirstDay,
    DateOnly? LastDay,
    decimal? BestEstimatedOneRepMaxKg,
    int SessionsSinceBest,
    ExerciseTrendResult Trend,
    IReadOnlyList<FatigueSignalResult> FatigueSignals,
    RecommendationResult Recommendation,
    IReadOnlyList<AnalysisSessionResult>? SessionDetails,
    IReadOnlyList<AnalysisCauseResult> Causes)
{
    /// <summary>The plan whose repetition target applies; null without one.</summary>
    public Guid? TargetPlanId { get; init; }

    /// <summary>True when no session from that plan is in the period, so the recommendation ignores the target.</summary>
    public bool PlanTargetWithoutSession { get; init; }
}

/// <summary>Explanatory signal of a stagnating or regressing exercise; fields that do not belong to the kind are null.</summary>
public sealed record AnalysisCauseResult(
    AnalysisCauseKind Kind,
    string? Muscle,
    MuscleRole? Role,
    decimal? FirstHalfSetsPerWeek,
    decimal? SecondHalfSetsPerWeek,
    decimal? ChangePercent,
    Guid? OtherExerciseId,
    string? OtherExerciseName,
    int? ExercisesWithFatigue,
    int? EligibleExercises);

/// <summary>First-third and last-third means and their changes; null below two sessions.</summary>
public sealed record ExerciseTrendResult(
    decimal? EstimatedOneRepMaxFirstKg,
    decimal? EstimatedOneRepMaxLastKg,
    decimal? EstimatedOneRepMaxChangePercent,
    decimal? TopWeightChangePercent,
    decimal? TopSetRepetitionsChange,
    decimal? SessionVolumeChangePercent,
    decimal VolumePerWeekKgRepetitions,
    decimal WorkingSetsPerWeek);

public sealed record FatigueSignalResult(
    FatigueSignalKind Kind,
    int Sessions,
    int? FromRepetitions,
    int? ToRepetitions,
    decimal? TopWeightKg,
    int? ZeroRirSets,
    int? RatedSets,
    decimal? VolumeChangePercent,
    decimal? EstimatedOneRepMaxChangePercent);

public sealed record RecommendationResult(
    RecommendationKind Kind,
    decimal? SuggestedWeightKg,
    int? SuggestedRepetitions,
    int? RepetitionRangeLow,
    int? RepetitionRangeHigh,
    decimal? WeightStepKg,
    decimal? WeightChangePercent,
    string Text,
    IReadOnlyList<ExerciseAlternativeResult> Alternatives)
{
    /// <summary>Minutes of sleep last night when the sleep brake turned IncreaseWeight into KeepWeight; else null.</summary>
    public int? SleepMinutes { get; init; }

    /// <summary>Resting heart rate and HRV with averages when the recovery brake turned IncreaseWeight into KeepWeight; else null.</summary>
    public RecoveryBrake? Recovery { get; init; }

    /// <summary>For Hold: the body goal (Maintain or Cut) behind it; else null.</summary>
    public BodyGoalKind? BodyGoal { get; init; }

    /// <summary>For Hold: InRange (cut, inside the range) or SlightDecline (e1RM down by less than 10 %); else null.</summary>
    public HoldReason? HoldReason { get; init; }
}

public sealed record AnalysisSessionResult(
    Guid WorkoutId,
    DateOnly Day,
    int WorkingSets,
    decimal VolumeKgRepetitions,
    decimal EstimatedOneRepMaxKg,
    decimal TopEffectiveWeightKg,
    int TopSetMinRepetitions,
    int TopSetMaxRepetitions,
    decimal? TopLoggedWeightKg,
    bool BodyweightMissing);

public sealed record AnalysisWeekResult(DateOnly From, DateOnly Through, bool Complete, decimal VolumeKgRepetitions, int WorkingSets);

public sealed record TrainingAnalysisOverallResult(
    decimal? WeeklyVolumeChangePercent,
    int ExercisesWithFatigue,
    int ExercisesWithEnoughSessions,
    bool Fatigued,
    IReadOnlyList<AnalysisWeekResult> Weeks);
