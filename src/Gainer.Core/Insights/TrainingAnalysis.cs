using System.Globalization;
using Gainer.Core.BodyTracking;
using Gainer.Core.Training;

namespace Gainer.Core.Insights;

/// <summary>Development of an exercise over the period, from the estimated one-rep max.</summary>
public enum ExerciseProgressStatus
{
    Progressing,
    Stagnating,
    Regressing,
    InsufficientData,

    /// <summary>Would be <see cref="Stagnating"/>, but the body goal is maintain or cut, where holding is the aim.</summary>
    Holding,
}

public enum FatigueSignalKind
{
    /// <summary>Repetitions of the top sets fell twice in a row at the same or a lower load.</summary>
    DecliningRepetitions,

    /// <summary>In each of the last two sessions more than half of the rated working sets had RIR 0.</summary>
    FailureOnMostSets,

    /// <summary>The last session lost at least 20 % volume and 5 % estimated one-rep max against the sessions before.</summary>
    VolumeAndStrengthDrop,
}

public enum RecommendationKind
{
    IncreaseWeight,
    IncreaseReps,
    KeepWeight,
    Deload,
    ChangeStimulus,

    /// <summary>Keep weight and repetitions of the last top set; only with the body goals maintain and cut.</summary>
    Hold,
}

/// <summary>Why a <see cref="RecommendationKind.Hold"/> keeps the last top set.</summary>
public enum HoldReason
{
    /// <summary>Cut, inside the repetition range below its top.</summary>
    InRange,

    /// <summary>Maintain or cut, a decline of more than -10 % in e1RM without a fatigue signal.</summary>
    SlightDecline,
}

/// <summary>A body goal as the analysis reads it; ended goals and goals starting after today do not count.</summary>
public sealed record AnalysisBodyGoal(BodyGoalKind Kind, DateOnly StartDate, DateTime? EndedAtUtc);

/// <summary>
/// Optional inputs of <see cref="TrainingAnalysis.Compute"/>: the catalog (archived exercises included) for causes and
/// alternatives, the body goal the rules follow (<see cref="TrainingAnalysis.ActiveBodyGoal"/>), and the user's plans
/// with their repetition targets. <paramref name="PlanId"/> is the chosen plan, if any (<see cref="PlanTarget.Of"/>).
/// </summary>
public sealed record TrainingAnalysisOptions(
    ExerciseCatalogIndex? Catalog = null,
    BodyGoalKind? BodyGoal = null,
    IReadOnlyList<ContextPlanInput>? Plans = null,
    Guid? PlanId = null);

/// <summary>
/// The repetition target that replaces the estimated range of the double progression of one exercise.
/// <paramref name="OwnSessionsOnly"/>: another active plan holds the exercise too, so only sessions of this plan compare.
/// </summary>
public sealed record PlanTarget(Guid PlanId, int Low, int High, bool OwnSessionsOnly)
{
    /// <summary>
    /// The target of the first entry with one in the decisive plan: the chosen plan when it holds the exercise (archived
    /// or not), else the only active plan that does. Null without such a plan or target.
    /// </summary>
    public static PlanTarget? Of(Guid exerciseId, IReadOnlyList<ContextPlanInput>? plans, Guid? chosenPlanId)
    {
        ContextPlanInput[] holding = (plans ?? [])
            .Where(plan => plan.Entries.Any(entry => entry.ExerciseId == exerciseId))
            .ToArray();
        ContextPlanInput[] active = holding.Where(plan => !plan.IsArchived).ToArray();
        ContextPlanInput? decisive = Array.Find(holding, plan => plan.PlanId == chosenPlanId)
            ?? (active.Length == 1 ? active[0] : null);
        RepetitionTarget? target = decisive?.Entries
            .Where(entry => entry.ExerciseId == exerciseId)
            .Select(entry => entry.RepetitionTarget?.OrNull())
            .FirstOrDefault(item => item is not null);
        return target is { Low: { } low, High: { } high }
            ? new PlanTarget(decisive!.PlanId, low, high, active.Any(plan => plan.PlanId != decisive.PlanId))
            : null;
    }
}

/// <summary>
/// One workout of an exercise in the period with its recorded working sets (no warm-ups).
/// <paramref name="BodyweightMissing"/>: the exercise has a body-weight share but no check-in on or before the
/// day, so the effective weight is incomplete and the session stays out of trends, status and fatigue.
/// </summary>
public sealed record AnalysisSession(
    Guid WorkoutId,
    DateOnly Day,
    int WorkingSets,
    decimal VolumeKg,
    decimal EstimatedOneRepMaxKg,
    decimal TopWeightKg,
    int TopSetMinRepetitions,
    int TopSetMaxRepetitions,
    decimal? TopLoggedWeightKg,
    int RatedSets,
    int ZeroRirSets,
    bool BodyweightMissing)
{
    /// <summary>The plan the workout was started from; null for a free or repeated workout.</summary>
    public Guid? SourcePlanId { get; init; }
}

/// <summary>A fatigue signal with its evidence; fields that do not belong to the kind are null.</summary>
public sealed record FatigueSignal(
    FatigueSignalKind Kind,
    int Sessions,
    int? FromRepetitions = null,
    int? ToRepetitions = null,
    decimal? WeightKg = null,
    int? ZeroRirSets = null,
    int? RatedSets = null,
    decimal? VolumeChangePercent = null,
    decimal? EstimatedOneRepMaxChangePercent = null);

/// <summary>
/// Rule-based suggestion for the next session; weights are the logged weights (added or assistance weight).
/// <paramref name="SleepMinutes"/>: set when the sleep brake turned an increase into <see cref="RecommendationKind.KeepWeight"/>.
/// <paramref name="BodyGoal"/> and <paramref name="HoldReason"/>: set for <see cref="RecommendationKind.Hold"/> only.
/// </summary>
public sealed record TrainingRecommendation(
    RecommendationKind Kind,
    decimal? SuggestedWeightKg = null,
    int? SuggestedRepetitions = null,
    int? RepetitionRangeLow = null,
    int? RepetitionRangeHigh = null,
    decimal? WeightStepKg = null,
    int SessionsSinceBest = 0,
    decimal? WeightChangePercent = null,
    int? SleepMinutes = null,
    BodyGoalKind? BodyGoal = null,
    HoldReason? HoldReason = null)
{
    /// <summary>Set when the recovery brake turned an increase into <see cref="RecommendationKind.KeepWeight"/>.</summary>
    public RecoveryBrake? Recovery { get; init; }

    /// <summary>Short German reason with the numbers, worded as in the app.</summary>
    public string Text => TrainingAnalysis.RecommendationText(this);

    /// <summary>
    /// For <see cref="RecommendationKind.ChangeStimulus"/>: up to three alternatives by muscle overlap
    /// (<see cref="ExerciseAlternatives"/>); empty otherwise or without a catalog entry.
    /// </summary>
    public IReadOnlyList<ExerciseAlternative> Alternatives { get; init; } = [];
}

/// <summary>Resting heart rate and HRV (SDNN) of the analysis day with the user's own averages.</summary>
public sealed record RecoveryBrake(
    int RestingHeartRateBpm,
    int AverageRestingHeartRateBpm,
    int HrvSdnnMs,
    int AverageHrvSdnnMs);

public sealed record ExerciseAnalysis(
    Guid ExerciseId,
    string Name,
    ExerciseType ExerciseType,
    IReadOnlyList<AnalysisSession> Sessions,
    decimal? BestEstimatedOneRepMaxKg,
    int SessionsSinceBest,
    decimal? EstimatedOneRepMaxFirstKg,
    decimal? EstimatedOneRepMaxLastKg,
    decimal? EstimatedOneRepMaxChangePercent,
    decimal? TopWeightChangePercent,
    decimal? TopRepetitionsChange,
    decimal? VolumeChangePercent,
    decimal VolumePerWeekKg,
    decimal WorkingSetsPerWeek,
    ExerciseProgressStatus Status,
    IReadOnlyList<FatigueSignal> FatigueSignals,
    TrainingRecommendation Recommendation)
{
    /// <summary>Sessions with a complete effective weight; they alone decide trends, status and fatigue.</summary>
    public int TrendSessions => Sessions.Count(item => !item.BodyweightMissing);

    /// <summary>Cause chain for stagnating and regressing exercises (<see cref="AnalysisCauses"/>); empty otherwise.</summary>
    public IReadOnlyList<AnalysisCause> Causes { get; init; } = [];

    /// <summary>The plan whose repetition target applies to the exercise (<see cref="PlanTarget"/>); null without one.</summary>
    public Guid? TargetPlanId { get; init; }

    /// <summary>
    /// True when the target needs a session from its plan and the period has none: the recommendation then ignores the
    /// target, and the app hides it in a workout from that plan unless it is a deload or a plateau.
    /// </summary>
    public bool PlanTargetWithoutSession { get; init; }

    /// <summary>The session the double progression and holding start from; the last one unless a plan target needs another.</summary>
    internal AnalysisSession ProgressionSession
    {
        get => field ?? Sessions[^1];
        init;
    }
}

/// <summary>Volume and working sets of all exercises in a 7-day bucket from the period start.</summary>
public sealed record AnalysisWeek(DateOnly Start, bool Complete, decimal VolumeKg, int WorkingSets);

/// <summary>
/// <paramref name="ExercisesWithFatigue"/> counts eligible exercises (3 or more trend sessions) with a signal.
/// </summary>
public sealed record TrainingAnalysisOverall(
    IReadOnlyList<AnalysisWeek> Weeks,
    decimal? WeeklyVolumeChangePercent,
    int ExercisesWithFatigue,
    int EligibleExercises,
    bool Fatigued);

/// <summary>
/// Working sets of one exercise in one workout. Unlike the sessions of the analyses the list also holds exercises measured
/// in time or carries, which have no analysis but train their muscles.
/// </summary>
public sealed record AnalysisLoad(Guid ExerciseId, DateOnly Day, int WorkingSets, decimal VolumeKg);

public sealed record TrainingAnalysisSnapshot(
    TrendPeriod Period,
    DateOnly Start,
    DateOnly Today,
    IReadOnlyList<ExerciseAnalysis> Exercises,
    TrainingAnalysisOverall Overall)
{
    /// <summary>Version of the rules; the app reports the same.</summary>
    public string AlgorithmVersion { get; init; } = InsightAlgorithmVersions.TrainingAnalysis;

    /// <summary>Working sets of all exercises in the period, for weekly sets and shares per muscle.</summary>
    public IReadOnlyList<AnalysisLoad> Loads { get; init; } = [];

    /// <summary>The body goal the rules followed; null without an active goal.</summary>
    public BodyGoalKind? BodyGoal { get; init; }
}

/// <summary>
/// Port of the app's training analysis (<c>TrainingAnalysis.compute</c> in training_analysis.dart); the rules are
/// in contracts/fixtures/training-analysis.json. Sets, effective weights and the estimated one-rep max follow
/// <see cref="TrainingStatistics"/>. Percentages are rounded to two decimals before any threshold comparison, so
/// the decimal and the floating-point port decide identically.
/// </summary>
public static class TrainingAnalysis
{
    private const int MinimumSessions = 3;
    private const int SessionsForChangeStimulus = 4;

    /// <summary>
    /// With the body goals maintain and cut, a regression without fatigue signal deloads only from this e1RM change
    /// (in percent) on; a conservative Gainer heuristic.
    /// </summary>
    private static readonly decimal DeloadDeclinePercent = -10m;
    private const long DefaultStepCents = 250;
    private const long MinimumStepCents = 100;

    private static readonly NumberFormatInfo GermanNumbers = new()
    {
        NumberDecimalSeparator = ",",
        NumberGroupSeparator = ".",
        NumberGroupSizes = [3],
    };

    /// <summary>
    /// Analysis of the counted workouts whose local start day lies in the period ending <paramref name="today"/>.
    /// With a catalog (archived exercises included), stagnating and regressing exercises get their cause chain and
    /// ChangeStimulus recommendations their alternatives. With the body goals maintain and cut the rules hold
    /// performance instead of demanding progress.
    /// </summary>
    public static TrainingAnalysisSnapshot Compute(
        IEnumerable<TrainingWorkoutInput> workouts,
        IReadOnlyCollection<CheckInWeight> checkIns,
        IReadOnlyDictionary<Guid, ExerciseFactorInput> exercises,
        TimeZoneInfo timeZone,
        TrendPeriod period,
        DateOnly today,
        TrainingAnalysisOptions? options = null)
    {
        ExerciseCatalogIndex? catalog = options?.Catalog;
        BodyGoalKind? goal = options?.BodyGoal;
        DateOnly start = TrainingTrends.FixedStart(period, today)
            ?? throw new ArgumentOutOfRangeException(nameof(period), period, "The analysis needs a bounded period.");
        var collectors = new Dictionary<Guid, ExerciseCollector>();
        foreach (TrainingWorkoutInput workout in workouts.Where(TrainingStatistics.IsCounted)
                     .OrderBy(item => item.StartedAtUtc).ThenBy(item => item.WorkoutId))
        {
            DateOnly day = LocalDays.DateOf(workout.StartedAtUtc, timeZone);
            if (day < start || day > today) continue;
            decimal? bodyweightKg = TrainingStatistics.BodyweightFor(workout.StartedAtUtc, checkIns, timeZone);
            Collect(workout, day, bodyweightKg, exercises, collectors);
        }

        int days = today.DayNumber - start.DayNumber + 1;
        ExerciseAnalysis[] analyses = collectors.Values
            .Where(collector => collector.HasAnalysis)
            .Select(collector => collector.Analyze(
                days, goal, PlanTarget.Of(collector.ExerciseId, options?.Plans, options?.PlanId)))
            .OrderByDescending(item => item.Sessions[^1].Day)
            .ThenBy(item => item.Name, StringComparer.Ordinal)
            .ThenBy(item => item.ExerciseId)
            .ToArray();
        AnalysisLoad[] loads = collectors.Values.SelectMany(collector => collector.Loads).ToArray();
        TrainingAnalysisOverall overall = Overall.Of(analyses, loads, start, today);
        if (catalog is not null) analyses = Link(analyses, overall, catalog, AnalysisHalves.Of(loads, catalog.Muscles, start, today));
        return new TrainingAnalysisSnapshot(period, start, today, analyses, overall) { BodyGoal = goal, Loads = loads };
    }

    /// <summary>
    /// The goal the analysis of <paramref name="today"/> follows: of the goals that have not ended and start on or
    /// before today the one with the latest start; null without one.
    /// </summary>
    public static BodyGoalKind? ActiveBodyGoal(IEnumerable<AnalysisBodyGoal> goals, DateOnly today) =>
        goals.Where(goal => goal.EndedAtUtc is null && goal.StartDate <= today)
            .OrderByDescending(goal => goal.StartDate)
            .Select(goal => (BodyGoalKind?)goal.Kind)
            .FirstOrDefault();

    /// <summary>
    /// Brakes of the analysis day, conservative Gainer heuristics: with at most 360 minutes of sleep, or with resting
    /// heart rate and HRV both clearly worse than the own average, an increase of the weight becomes
    /// <see cref="RecommendationKind.KeepWeight"/> with the last top set's logged weight and repetitions. A short night
    /// is named first. Without the values nothing changes; missing is not zero.
    /// </summary>
    public static TrainingAnalysisSnapshot WithBrakes(TrainingAnalysisSnapshot analysis, RecoveryAssessment day)
    {
        ArgumentNullException.ThrowIfNull(analysis);
        ArgumentNullException.ThrowIfNull(day);
        const int shortNightMinutes = 360;
        int? shortSleep = day.Sleep.Value is { } minutes && minutes <= shortNightMinutes ? minutes : null;
        RecoveryBrake? recovery = shortSleep is null ? RecoveryBrakeOf(day) : null;
        if (shortSleep is null && recovery is null) return analysis;
        return analysis with
        {
            Exercises = analysis.Exercises
                .Select(item => item.Recommendation.Kind == RecommendationKind.IncreaseWeight
                    ? item with
                    {
                        Recommendation = item.Recommendation with
                        {
                            Kind = RecommendationKind.KeepWeight,
                            SuggestedWeightKg = item.ProgressionSession.TopLoggedWeightKg,
                            SuggestedRepetitions = item.ProgressionSession.TopSetMinRepetitions,
                            SleepMinutes = shortSleep,
                            Recovery = recovery,
                        },
                    }
                    : item)
                .ToArray(),
        };
    }

    private static RecoveryBrake? RecoveryBrakeOf(RecoveryAssessment day) =>
        day.HeartRateAndHrvWorse
        && day.RestingHeartRate is { Value: { } rate, Average: { } averageRate }
        && day.HrvSdnn is { Value: { } hrv, Average: { } averageHrv }
            ? new RecoveryBrake(rate, averageRate, hrv, averageHrv)
            : null;

    /// <summary>Adds causes and, for ChangeStimulus, alternatives from the catalog.</summary>
    private static ExerciseAnalysis[] Link(
        ExerciseAnalysis[] analyses,
        TrainingAnalysisOverall overall,
        ExerciseCatalogIndex catalog,
        AnalysisHalves halves) =>
        analyses
            .Select(item => item with
            {
                Causes = AnalysisCauses.Of(item, analyses, overall, catalog.Muscles, halves),
                Recommendation = item.Recommendation.Kind == RecommendationKind.ChangeStimulus
                    && catalog.Find(item.ExerciseId) is { } target
                    ? item.Recommendation with
                    {
                        Alternatives = ExerciseAlternatives.Rank(target, catalog, ExerciseAlternatives.ForRecommendation),
                    }
                    : item.Recommendation,
            })
            .ToArray();

    /// <summary>Adds the blocks of one workout to the collectors of their exercises.</summary>
    private static void Collect(
        TrainingWorkoutInput workout,
        DateOnly day,
        decimal? bodyweightKg,
        IReadOnlyDictionary<Guid, ExerciseFactorInput> exercises,
        Dictionary<Guid, ExerciseCollector> collectors)
    {
        var inWorkout = new List<ExerciseCollector>();
        foreach (TrainingBlockInput block in workout.Exercises)
        {
            if (!collectors.TryGetValue(block.SourceExerciseId, out ExerciseCollector? collector))
            {
                collector = new ExerciseCollector(block.SourceExerciseId);
                collectors[block.SourceExerciseId] = collector;
            }
            exercises.TryGetValue(block.SourceExerciseId, out ExerciseFactorInput? factor);
            collector.AddBlock(block, factor, bodyweightKg);
            if (!inWorkout.Contains(collector)) inWorkout.Add(collector);
        }
        foreach (ExerciseCollector collector in inWorkout) collector.EndWorkout(workout.WorkoutId, workout.SourcePlanId, day);
    }

    /// <summary>German reason text of a recommendation; the app words it identically.</summary>
    public static string RecommendationText(TrainingRecommendation recommendation)
    {
        ArgumentNullException.ThrowIfNull(recommendation);
        bool single = recommendation.RepetitionRangeLow == recommendation.RepetitionRangeHigh;
        string range = single
            ? $"{recommendation.RepetitionRangeLow} Wdh."
            : $"{recommendation.RepetitionRangeLow}–{recommendation.RepetitionRangeHigh} Wdh.";
        string? weight = recommendation.SuggestedWeightKg is { } kg ? Kg(kg) : null;
        return recommendation.Kind switch
        {
            RecommendationKind.IncreaseWeight =>
                $"Oberes Ende von {range} in allen Sätzen erreicht: nächstes Mal {weight} mit {recommendation.SuggestedRepetitions} Wdh.",
            RecommendationKind.IncreaseReps => weight is null
                ? $"Im Bereich {range}: auf {recommendation.SuggestedRepetitions} Wdh. je Satz steigern."
                : $"Im Bereich {range}: {weight} halten und auf {recommendation.SuggestedRepetitions} Wdh. je Satz steigern.",
            RecommendationKind.KeepWeight when recommendation.SleepMinutes is { } sleep =>
                $"Gewicht halten: letzte Nacht {SleepDuration(sleep)} Schlaf (6 h oder weniger).",
            RecommendationKind.KeepWeight when recommendation.Recovery is { } recovery =>
                $"Gewicht halten: Ruhepuls {recovery.RestingHeartRateBpm} bpm (Schnitt {recovery.AverageRestingHeartRateBpm}) " +
                $"und HRV {recovery.HrvSdnnMs} ms (Schnitt {recovery.AverageHrvSdnnMs}) deutlich schlechter als dein Schnitt.",
            RecommendationKind.KeepWeight =>
                $"Unter {recommendation.RepetitionRangeLow} Wdh.{(single ? string.Empty : $" im Bereich {range}")}: {weight ?? "Belastung"} halten, " +
                $"bis alle Sätze {recommendation.SuggestedRepetitions} Wdh. schaffen.",
            RecommendationKind.Hold => HoldText(recommendation, weight),
            RecommendationKind.Deload => weight is null
                ? "Ermüdung oder Leistungsabfall: nächstes Mal leichter trainieren oder einen Ruhetag mehr einplanen."
                : $"Ermüdung oder Leistungsabfall: nächstes Mal {weight} ({SignedPercent(recommendation.WeightChangePercent)}) " +
                  "und nicht bis zum Muskelversagen.",
            _ => recommendation.RepetitionRangeHigh is null
                ? $"Seit {recommendation.SessionsSinceBest} Trainings kein neuer Bestwert: Wiederholungsbereich oder Übungsvariante wechseln."
                : $"Oberes Ende von {range} erreicht: schwerere Variante wählen oder Unterstützung verringern.",
        };
    }

    private static string HoldText(TrainingRecommendation recommendation, string? weight)
    {
        string goal = recommendation.BodyGoal == BodyGoalKind.Maintain ? "Im Erhalt" : "Im Cut";
        string target = weight is null
            ? $"{recommendation.SuggestedRepetitions} Wdh."
            : $"{weight} mit {recommendation.SuggestedRepetitions} Wdh.";
        return recommendation.HoldReason == HoldReason.SlightDecline
            ? $"{goal} ist ein leichter Rückgang normal: {target} halten."
            : $"{goal}: {target} halten. Mehr Wdh. sind ein Plus.";
    }

    /// <summary>"5 h 40 min", full hours "6 h", under an hour "45 min".</summary>
    public static string SleepDuration(int minutes)
    {
        int hours = minutes / 60;
        int rest = minutes % 60;
        if (hours == 0) return $"{rest} min";
        return rest == 0 ? $"{hours} h" : $"{hours} h {rest} min";
    }

    /// <summary>Up to two decimals with German comma and thousands dot, e.g. "1.002,5".</summary>
    public static string FormatNumber(decimal value) =>
        decimal.Round(value, 2, MidpointRounding.AwayFromZero).ToString("#,##0.##", GermanNumbers);

    /// <summary>Percentage with sign and Unicode minus, e.g. "−9,26 %".</summary>
    private static string SignedPercent(decimal? value)
    {
        decimal percent = value ?? 0m;
        string sign = percent switch
        {
            < 0m => "−",
            > 0m => "+",
            _ => string.Empty,
        };
        return $"{sign}{FormatNumber(Math.Abs(percent))} %";
    }

    private static string Kg(decimal value) => $"{FormatNumber(value)} kg";

    private static long Cents(decimal value) => (long)decimal.Round(value * 100m, 0, MidpointRounding.AwayFromZero);

    /// <summary>
    /// Change in percent, rounded to two decimals (away from zero) before any comparison. One-rep maxes and means are often
    /// not finite: 113.33… to 102.00566… kg is exactly −9.995 %, but the quotient ends up just below. Rounding to eight
    /// decimals first, as the app does, removes that remainder.
    /// </summary>
    internal static decimal? Percent(decimal? from, decimal? to) =>
        from is { } first && to is { } last && first != 0m
            ? TrainingStatistics.RoundForOutput(
                decimal.Round((last - first) / first * 100m, 8, MidpointRounding.AwayFromZero))
            : null;

    /// <summary>Collects the sessions of one exercise and analyzes them.</summary>
    private sealed class ExerciseCollector(Guid exerciseId)
    {
        private readonly List<AnalysisSession> sessions = [];
        private readonly SortedSet<long> loggedCents = [];
        private readonly List<WorkingSet> current = [];
        private readonly List<AnalysisLoad> loads = [];
        private bool currentBodyweightMissing;
        private int currentTimedSets;
        private bool timed;

        public Guid ExerciseId => exerciseId;

        public string Name { get; private set; } = string.Empty;

        public ExerciseType Type { get; private set; }

        /// <summary>
        /// False without a session in repetitions and when the latest recorded block measures time or carries: its load and
        /// repetitions say nothing about the exercise any more.
        /// </summary>
        public bool HasAnalysis => sessions.Count > 0 && !timed;

        public IReadOnlyList<AnalysisLoad> Loads => loads;

        public void AddBlock(TrainingBlockInput block, ExerciseFactorInput? factor, decimal? bodyweightKg)
        {
            Name = block.Name ?? Name;
            if (ExerciseTypes.MeasureOf(block.ExerciseType) != SetMeasure.Repetitions)
            {
                int count = block.Sets.Count(set =>
                    set.SetType != WorkoutSetType.Warmup && TrainingStatistics.IsRecorded(set, block.ExerciseType));
                currentTimedSets += count;
                timed |= count > 0;
                return;
            }
            Type = block.ExerciseType;
            decimal bodyweightFactor = factor?.BodyweightFactor ?? ExerciseFactors.DefaultBodyweightFactor(block.ExerciseType);
            decimal weightFactor = factor?.WeightFactor ?? 1m;
            int before = current.Count;
            foreach (TrainingSetInput set in block.Sets)
            {
                if (set.SetType == WorkoutSetType.Warmup || !TrainingStatistics.IsRecorded(set, block.ExerciseType)) continue;
                decimal effective = TrainingStatistics.EffectiveWeightKg(
                    block.ExerciseType, set.WeightKg, bodyweightFactor, weightFactor, bodyweightKg);
                current.Add(new WorkingSet(effective, set.Repetitions!.Value, set.WeightKg, set.Rir));
                if (set.WeightKg is { } logged) loggedCents.Add(Cents(logged));
            }
            if (current.Count > before) timed = false;
            // As TrainingStatistics.Block: a body-weight share without check-in leaves the effective weight incomplete.
            if (bodyweightKg is null && bodyweightFactor > 0m && current.Count > before) currentBodyweightMissing = true;
        }

        public void EndWorkout(Guid workoutId, Guid? sourcePlanId, DateOnly day)
        {
            if (currentTimedSets > 0) loads.Add(new AnalysisLoad(exerciseId, day, currentTimedSets, 0m));
            currentTimedSets = 0;
            if (current.Count == 0) return;
            long topCents = current.Max(set => Cents(set.EffectiveWeightKg));
            WorkingSet[] top = current.Where(set => Cents(set.EffectiveWeightKg) == topCents).ToArray();
            sessions.Add(new AnalysisSession(
                workoutId,
                day,
                current.Count,
                current.Sum(set => new RecordedSet(set.EffectiveWeightKg, set.Repetitions).VolumeKg),
                current.Max(set => new RecordedSet(set.EffectiveWeightKg, set.Repetitions).EstimatedOneRepMaxKg),
                current.Max(set => set.EffectiveWeightKg),
                top.Min(set => set.Repetitions),
                top.Max(set => set.Repetitions),
                TrainingStatistics.MaxOrNull(top.Select(set => set.LoggedWeightKg)),
                current.Count(set => set.Rir is not null),
                current.Count(set => set.Rir is <= 0m),
                currentBodyweightMissing)
            {
                SourcePlanId = sourcePlanId,
            });
            loads.Add(new AnalysisLoad(exerciseId, day, current.Count, sessions[^1].VolumeKg));
            current.Clear();
            currentBodyweightMissing = false;
        }

        public ExerciseAnalysis Analyze(int days, BodyGoalKind? goal, PlanTarget? target)
        {
            List<AnalysisSession> trend = sessions.Where(item => !item.BodyweightMissing).ToList();
            Thirds e1rm = Thirds.Of(trend.Select(item => item.EstimatedOneRepMaxKg).ToArray());
            Thirds topWeight = Thirds.Of(trend.Select(item => item.TopWeightKg).ToArray());
            Thirds reps = Thirds.Of(trend.Select(item => (decimal)item.TopSetMaxRepetitions).ToArray());
            Thirds volume = Thirds.Of(trend.Select(item => item.VolumeKg).ToArray());
            int sinceBest = SessionsSinceBest(trend);
            decimal? e1rmChange = Percent(e1rm.First, e1rm.Last);
            bool holds = goal is BodyGoalKind.Maintain or BodyGoalKind.Cut;
            ExerciseProgressStatus status = StatusOf(trend.Count, e1rmChange, sinceBest);
            if (holds && status == ExerciseProgressStatus.Stagnating) status = ExerciseProgressStatus.Holding;
            List<FatigueSignal> fatigue = Fatigue.Of(trend);
            // Another active plan holds the exercise too: a heavy day must not decide the suggestion of the light plan.
            AnalysisSession? compared = target is { OwnSessionsOnly: true }
                ? sessions.FindLast(item => item.SourcePlanId == target.PlanId)
                : sessions[^1];
            var progression = new ProgressionBasis(
                compared ?? sessions[^1], target is null || compared is null ? null : (target.Low, target.High));
            TrainingRecommendation recommendation = Recommendations.Of(
                sessions[^1], Type,
                new RecommendationState(status, fatigue.Count > 0, e1rmChange, holds ? goal : null, progression),
                sinceBest, StepCents());
            return new ExerciseAnalysis(
                exerciseId,
                Name,
                Type,
                sessions,
                trend.Count == 0 ? null : trend.Max(item => item.EstimatedOneRepMaxKg),
                sinceBest,
                e1rm.First,
                e1rm.Last,
                e1rmChange,
                Percent(topWeight.First, topWeight.Last),
                reps.First is { } firstReps && reps.Last is { } lastReps ? lastReps - firstReps : null,
                Percent(volume.First, volume.Last),
                sessions.Sum(item => item.VolumeKg) * 7m / days,
                sessions.Sum(item => item.WorkingSets) * 7m / days,
                status,
                fatigue,
                recommendation)
            {
                TargetPlanId = target?.PlanId,
                PlanTargetWithoutSession = compared is null,
                ProgressionSession = progression.Session,
            };
        }

        /// <summary>Sessions after the first one that reached the best estimated one-rep max.</summary>
        private static int SessionsSinceBest(List<AnalysisSession> trend)
        {
            if (trend.Count == 0) return 0;
            decimal best = trend.Max(item => item.EstimatedOneRepMaxKg);
            return trend.Count - 1 - trend.FindIndex(item => item.EstimatedOneRepMaxKg == best);
        }

        private static ExerciseProgressStatus StatusOf(int count, decimal? e1rmChange, int sinceBest)
        {
            const decimal threshold = 2.5m;
            if (count < MinimumSessions || e1rmChange is not { } change) return ExerciseProgressStatus.InsufficientData;
            if (change <= -threshold) return ExerciseProgressStatus.Regressing;
            return change >= threshold && sinceBest < MinimumSessions
                ? ExerciseProgressStatus.Progressing
                : ExerciseProgressStatus.Stagnating;
        }

        /// <summary>
        /// Smallest difference of at least 1 kg between logged weights in the period (smaller gaps are typos),
        /// at most 2.5 kg; 2.5 kg without one.
        /// </summary>
        private long StepCents()
        {
            long[] weights = loggedCents.ToArray();
            long step = DefaultStepCents;
            for (int i = 0; i < weights.Length; i++)
            {
                // Sorted ascending: the first weight at least 1 kg above gives the smallest valid gap from this one.
                long next = Array.Find(weights, cents => cents - weights[i] >= MinimumStepCents);
                if (next > 0 && next - weights[i] < step) step = next - weights[i];
            }
            return step;
        }
    }

    private sealed record WorkingSet(decimal EffectiveWeightKg, int Repetitions, decimal? LoggedWeightKg, decimal? Rir);

    /// <summary>Mean of the first and of the last third (at least one session each); null for fewer than two values.</summary>
    private sealed record Thirds(decimal? First, decimal? Last)
    {
        public static Thirds Of(decimal[] values)
        {
            if (values.Length < 2) return new Thirds(null, null);
            int size = Math.Max(1, values.Length / 3);
            return new Thirds(values.Take(size).Average(), values.Skip(values.Length - size).Average());
        }
    }

    private static class Fatigue
    {
        public static List<FatigueSignal> Of(List<AnalysisSession> sessions)
        {
            var signals = new List<FatigueSignal>();
            if (DecliningRepetitions(sessions) is { } declining) signals.Add(declining);
            if (FailureOnMostSets(sessions) is { } failure) signals.Add(failure);
            if (VolumeAndStrengthDrop(sessions) is { } drop) signals.Add(drop);
            return signals;
        }

        private static FatigueSignal? DecliningRepetitions(List<AnalysisSession> sessions)
        {
            if (sessions.Count < MinimumSessions) return null;
            AnalysisSession first = sessions[^3];
            AnalysisSession second = sessions[^2];
            AnalysisSession last = sessions[^1];
            bool sameOrLower = Cents(second.TopWeightKg) <= Cents(first.TopWeightKg)
                && Cents(last.TopWeightKg) <= Cents(second.TopWeightKg);
            bool falling = second.TopSetMaxRepetitions < first.TopSetMaxRepetitions
                && last.TopSetMaxRepetitions < second.TopSetMaxRepetitions;
            return sameOrLower && falling
                ? new FatigueSignal(FatigueSignalKind.DecliningRepetitions, MinimumSessions,
                    FromRepetitions: first.TopSetMaxRepetitions, ToRepetitions: last.TopSetMaxRepetitions,
                    WeightKg: last.TopWeightKg)
                : null;
        }

        private static FatigueSignal? FailureOnMostSets(List<AnalysisSession> sessions)
        {
            const int sessionCount = 2;
            if (sessions.Count < sessionCount) return null;
            bool failing = sessions.Skip(sessions.Count - sessionCount)
                .All(item => item.RatedSets >= 2 && item.ZeroRirSets * 2 > item.RatedSets);
            AnalysisSession last = sessions[^1];
            return failing
                ? new FatigueSignal(FatigueSignalKind.FailureOnMostSets, sessionCount,
                    ZeroRirSets: last.ZeroRirSets, RatedSets: last.RatedSets)
                : null;
        }

        /// <summary>Last session against the mean of up to three sessions before it.</summary>
        private static FatigueSignal? VolumeAndStrengthDrop(List<AnalysisSession> sessions)
        {
            const decimal volumeDrop = -20m;
            const decimal strengthDrop = -5m;
            if (sessions.Count < MinimumSessions) return null;
            AnalysisSession last = sessions[^1];
            AnalysisSession[] before = sessions.Take(sessions.Count - 1).TakeLast(MinimumSessions).ToArray();
            decimal? volume = Percent(before.Average(item => item.VolumeKg), last.VolumeKg);
            decimal? e1rm = Percent(before.Average(item => item.EstimatedOneRepMaxKg), last.EstimatedOneRepMaxKg);
            return volume <= volumeDrop && e1rm <= strengthDrop
                ? new FatigueSignal(FatigueSignalKind.VolumeAndStrengthDrop, before.Length + 1,
                    VolumeChangePercent: volume, EstimatedOneRepMaxChangePercent: e1rm)
                : null;
        }
    }

    /// <summary>
    /// The session the double progression and holding start from, and the plan's repetition target; without a target the
    /// range follows from the session.
    /// </summary>
    private sealed record ProgressionBasis(AnalysisSession Session, (int Low, int High)? Target);

    /// <summary>
    /// Inputs of a recommendation besides the last session; <paramref name="HoldingGoal"/> is maintain or cut, else null.
    /// </summary>
    private sealed record RecommendationState(
        ExerciseProgressStatus Status,
        bool Fatigued,
        decimal? EstimatedOneRepMaxChangePercent,
        BodyGoalKind? HoldingGoal,
        ProgressionBasis Progression);

    private static class Recommendations
    {
        public static TrainingRecommendation Of(
            AnalysisSession last,
            ExerciseType type,
            RecommendationState state,
            int sinceBest,
            long stepCents)
        {
            bool weighted = type is ExerciseType.Strength or ExerciseType.BodyweightLoaded;
            decimal? step = weighted ? stepCents / 100m : null;
            AnalysisSession compared = state.Progression.Session;
            decimal? logged = weighted ? compared.TopLoggedWeightKg : null;
            ExerciseProgressStatus status = state.Status;
            if (!state.Fatigued && status == ExerciseProgressStatus.Regressing && state.HoldingGoal is { } goal
                && state.EstimatedOneRepMaxChangePercent > DeloadDeclinePercent)
            {
                TrainingRecommendation progression = DoubleProgression(state.Progression, weighted, logged, step, sinceBest);
                return progression with
                {
                    Kind = RecommendationKind.Hold,
                    SuggestedWeightKg = logged,
                    SuggestedRepetitions = compared.TopSetMinRepetitions,
                    BodyGoal = goal,
                    HoldReason = HoldReason.SlightDecline,
                };
            }
            if (state.Fatigued || status == ExerciseProgressStatus.Regressing)
            {
                decimal? lastLogged = weighted ? last.TopLoggedWeightKg : null;
                decimal? deload = DeloadWeight(lastLogged, stepCents);
                return new TrainingRecommendation(RecommendationKind.Deload, deload,
                    WeightStepKg: step, SessionsSinceBest: sinceBest, WeightChangePercent: Percent(lastLogged, deload));
            }
            if (status == ExerciseProgressStatus.Stagnating && sinceBest >= SessionsForChangeStimulus)
            {
                return new TrainingRecommendation(RecommendationKind.ChangeStimulus, WeightStepKg: step,
                    SessionsSinceBest: sinceBest);
            }
            TrainingRecommendation result = DoubleProgression(state.Progression, weighted, logged, step, sinceBest);
            return state.HoldingGoal == BodyGoalKind.Cut && result.Kind == RecommendationKind.IncreaseReps
                ? result with
                {
                    Kind = RecommendationKind.Hold,
                    SuggestedRepetitions = compared.TopSetMinRepetitions,
                    BodyGoal = BodyGoalKind.Cut,
                    HoldReason = HoldReason.InRange,
                }
                : result;
        }

        /// <summary>Double progression in the plan's target, else in the range of the session's best top set.</summary>
        private static TrainingRecommendation DoubleProgression(
            ProgressionBasis progression,
            bool weighted,
            decimal? logged,
            decimal? step,
            int sinceBest)
        {
            (int low, int high) = progression.Target ?? progression.Session.TopSetMaxRepetitions switch
            {
                <= 5 => (3, 5),
                <= 12 => (6, 12),
                _ => (13, 20),
            };
            int reps = progression.Session.TopSetMinRepetitions;
            RecommendationKind kind;
            decimal? weight = logged;
            int? target;
            if (reps >= high && weighted)
            {
                (kind, weight, target) = (RecommendationKind.IncreaseWeight, (logged ?? 0m) + step, low);
            }
            else if (reps >= high)
            {
                (kind, target) = (RecommendationKind.ChangeStimulus, null);
            }
            else if (reps < low)
            {
                (kind, target) = (RecommendationKind.KeepWeight, low);
            }
            else
            {
                (kind, target) = (RecommendationKind.IncreaseReps, reps + 1);
            }
            return new TrainingRecommendation(kind, weight, target, low, high, step, sinceBest);
        }

        /// <summary>90 % of the logged weight rounded down to a multiple of the step; null without a positive result.</summary>
        private static decimal? DeloadWeight(decimal? logged, long stepCents)
        {
            if (logged is not { } weight) return null;
            long target = Cents(weight) * 9 / (10 * stepCents) * stepCents;
            return target > 0 ? target / 100m : null;
        }
    }

    private static class Overall
    {
        public static TrainingAnalysisOverall Of(
            ExerciseAnalysis[] analyses, AnalysisLoad[] loads, DateOnly start, DateOnly today)
        {
            int days = today.DayNumber - start.DayNumber + 1;
            int count = (days + 6) / 7;
            var volume = new decimal[count];
            var sets = new int[count];
            foreach (AnalysisLoad load in loads)
            {
                int index = (load.Day.DayNumber - start.DayNumber) / 7;
                volume[index] += load.VolumeKg;
                sets[index] += load.WorkingSets;
            }
            AnalysisWeek[] weeks = Enumerable.Range(0, count)
                .Select(index => new AnalysisWeek(
                    start.AddDays(7 * index), start.AddDays(7 * index + 6) <= today, volume[index], sets[index]))
                .ToArray();
            decimal[] complete = weeks.Where(item => item.Complete).Select(item => item.VolumeKg).ToArray();
            Thirds thirds = Thirds.Of(complete);
            ExerciseAnalysis[] eligible = analyses.Where(item => item.TrendSessions >= MinimumSessions).ToArray();
            int fatigued = eligible.Count(item => item.FatigueSignals.Count > 0);
            return new TrainingAnalysisOverall(
                weeks,
                Percent(thirds.First, thirds.Last),
                fatigued,
                eligible.Length,
                eligible.Length > 0 && fatigued > 0 && fatigued * 3 >= eligible.Length);
        }
    }
}
