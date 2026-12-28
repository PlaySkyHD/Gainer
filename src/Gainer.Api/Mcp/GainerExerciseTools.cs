using System.ComponentModel;
using Gainer.Core.BodyTracking;
using Gainer.Core.Insights;
using Gainer.Core.Training;
using ModelContextProtocol;
using ModelContextProtocol.Server;

namespace Gainer.Api.Mcp;

/// <summary>Linked views of one exercise: its context in plans, sessions, analysis and muscles, and its alternatives.</summary>
[McpServerToolType]
public sealed class GainerExerciseTools(
    ITrainingAnalysisQueries analysis,
    IMobilityCatalogQueries mobility,
    TimeProvider timeProvider)
{
    private const int DefaultAlternatives = 5;
    private const int MaximumAlternatives = 20;
    private const int MaximumListedCandidates = 10;
    private const int MaximumMobilityQueryLength = 100;
    private const string NotFound = "The exercise was not found.";

    [McpServerTool(Name = "get_exercise_context", Title = "Übungskontext", ReadOnly = true, Idempotent = true,
        OpenWorld = false, UseStructuredContent = true)]
    [Description("Everything about one exercise in one call, as on the app's exercise context tab: the exercise with " +
        "its primary and secondary muscles and equipment; the entries of active (not archived) training plans that " +
        "use it (plan, 1-based position, warm-up and working sets; the repetition range, from the plan's target when " +
        "the exercise is in exactly one active plan, is in the recommendation, the targets are in get_training_plan); the last sessions of the period, newest first (day, working sets, best " +
        "estimated one-rep max, volume); its training analysis of the period exactly as in get_training_analysis " +
        "(status, trend, fatigue, recommendation with alternatives, causes) but without SessionDetails, which " +
        "RecentSessions replaces (null without a session in the period and for exercises measured in time or carries, " +
        "which get no recommendation; get_exercise_progress shows them); BodyGoal, the active body goal the analysis " +
        "considered as in get_training_analysis (null without one); " +
        "and per muscle of the exercise its share of the muscle's weekly working sets over the period (all " +
        "exercises, secondary muscles count half as on the muscle map; SharePercent rounded to two decimals, null " +
        "without sets). Pass exerciseId or name. A name (at most 160 characters) is compared after trimming, ignoring " +
        "case: an exact name among active exercises wins, then an exact name among archived ones if unique, then a " +
        "part of the name among active exercises; when an own exercise shares its exact name with a catalog exercise, " +
        "the own one wins; other multiple matches give an error that lists them with their IDs, own exercises first. " +
        "Values in results are PascalCase; inputs accept any case.")]
    public async Task<ExerciseContextResult> GetExerciseContext(
        [Description("ID of the exercise from search_exercises.")] Guid? exerciseId = null,
        [Description("Name of the exercise when no ID is given; an exact name (any case) wins, otherwise the name " +
            "must match a single exercise.")] string? name = null,
        [Description("fourWeeks (4 weeks from Monday), threeMonths (13 weeks, default) or year (12 months).")]
        string? period = "threeMonths",
        [Description("Number of recent sessions, 1 to 20 (default 5).")] int sessions = ExerciseContext.DefaultSessions,
        CancellationToken cancellationToken = default)
    {
        TrendPeriod parsed = McpPeriods.Parse(period, allowAll: false);
        if (sessions is < 1 or > ExerciseContext.MaximumSessions)
        {
            throw new McpException("sessions must be between 1 and 20.");
        }

        ExerciseContextLookup lookup = await analysis.ExerciseContextAsync(
            Selector(exerciseId, name), parsed, sessions, McpDates.Today(timeProvider), McpDates.TimeZone, cancellationToken);
        ExerciseContextSnapshot context = lookup.Context ?? throw LookupFailed(lookup.Lookup);
        return new ExerciseContextResult(
            context.Period,
            context.Start,
            context.Today,
            ToResult(context.Exercise),
            context.Plans
                .Select(plan => new ExercisePlanUseResult(
                    plan.PlanId, plan.PlanName, plan.Position, plan.EntryCount, plan.WarmupSets, plan.WorkingSets, plan.Notes))
                .ToList(),
            context.RecentSessions
                .Select(session => new ContextSessionResult(
                    session.WorkoutId,
                    session.Day,
                    session.WorkingSets,
                    Round(session.EstimatedOneRepMaxKg),
                    Round(session.VolumeKg),
                    Round(session.TopWeightKg),
                    session.TopSetMaxRepetitions,
                    session.BodyweightMissing))
                .ToList(),
            context.Analysis is { } own ? GainerAnalysisTools.ToResult(own, includeSessions: false) : null,
            context.MuscleShares
                .Select(share => new MuscleShareResult(
                    share.Muscle, share.Role, Round(share.ExerciseSetsPerWeek), Round(share.MuscleSetsPerWeek), share.SharePercent))
                .ToList())
        {
            BodyGoal = context.BodyGoal,
        };
    }

    [McpServerTool(Name = "get_exercise_alternatives", Title = "Übungsalternativen", ReadOnly = true, Idempotent = true,
        OpenWorld = false, UseStructuredContent = true)]
    [Description("Alternatives to one exercise from the catalog and the user's own exercises, ranked by muscle " +
        "overlap exactly as in the app. Known, distinct muscles only (a muscle in both lists counts as primary). A " +
        "candidate needs at least one primary muscle of the exercise as its own primary muscle; the exercise itself " +
        "and archived exercises are excluded. Score = 4 per shared primary muscle + 2 per muscle that is primary in " +
        "one and secondary in the other + 1 per shared secondary muscle. Order: score descending, then fewer " +
        "OtherPrimaryMuscles (primary muscles of the candidate the exercise does not train at all), then the user's own " +
        "exercises before catalog exercises, then name " +
        "(ordinal), then ID. SameEquipment compares the equipment ignoring case and is null when either is unknown; " +
        "it is noted, not scored. Values in results are PascalCase.")]
    public async Task<ExerciseAlternativesResult> GetExerciseAlternatives(
        [Description("ID of the exercise from search_exercises.")] Guid exerciseId,
        [Description("Number of alternatives, 1 to 20 (default 5).")] int limit = DefaultAlternatives,
        CancellationToken cancellationToken = default)
    {
        if (limit is < 1 or > MaximumAlternatives)
        {
            throw new McpException("limit must be between 1 and 20.");
        }

        ExerciseAlternativesSnapshot snapshot = await analysis.ExerciseAlternativesAsync(exerciseId, limit, cancellationToken)
            ?? throw new McpException(NotFound);
        return new ExerciseAlternativesResult(
            ToResult(snapshot.Exercise),
            snapshot.Alternatives.Select(ToResult).ToList());
    }

    [McpServerTool(Name = "search_mobility_exercises", Title = "Dehn- und Mobilitätsübungen suchen", ReadOnly = true,
        Idempotent = true, OpenWorld = false, UseStructuredContent = true)]
    [Description("Searches the separate read-only catalog of stretching, mobility and foam-rolling exercises. It is " +
        "not part of search_exercises: these entries have no sets, volume, statistics or alternatives and cannot be " +
        "used in get_exercise_context. An entry has a German name and English name, short German instructions, a " +
        "Kind (Stretch, Mobility or FoamRoll), the body regions it targets (chest, back, shoulders, arms, legs, " +
        "core), equipment (\"none\" or a German equipment name), PerSide (done once per side) and a default " +
        "duration in seconds. Filters: query (every word must appear in the German or English name; a trailing " +
        "plural s is optional), kind and region. Results are ordered by name.")]
    public async Task<MobilityExerciseListResult> SearchMobilityExercises(
        [Description("Words of the German or English name, e.g. \"Waden\" or \"hamstring\"; empty lists all.")]
        string? query = null,
        [Description("Only this kind: Stretch, Mobility or FoamRoll (any case).")] string? kind = null,
        [Description("Only entries targeting this body region: chest, back, shoulders, arms, legs or core.")]
        string? region = null,
        CancellationToken cancellationToken = default)
    {
        string? search = string.IsNullOrWhiteSpace(query) ? null : query.Trim();
        if (search?.Length > MaximumMobilityQueryLength)
        {
            throw new McpException("query must have at most 100 characters.");
        }

        MobilityExerciseKind? parsedKind = null;
        if (!string.IsNullOrWhiteSpace(kind))
        {
            parsedKind = MobilityExerciseKinds.TryParse(kind, out MobilityExerciseKind found)
                ? found
                : throw new McpException("kind must be Stretch, Mobility or FoamRoll.");
        }

        string? regionKey = null;
        if (!string.IsNullOrWhiteSpace(region))
        {
            regionKey = MuscleRegions.FindIgnoringCase(region.Trim())?.Key
                ?? throw new McpException("region must be chest, back, shoulders, arms, legs or core.");
        }

        IReadOnlyList<MobilityCatalogItem> items = await mobility.ListAsync(
            new MobilityCatalogFilter(search, parsedKind, regionKey), cancellationToken);
        return new MobilityExerciseListResult(
            items.Select(item => new MobilityExerciseResult(
                item.Id,
                item.Name,
                item.EnglishName,
                item.Kind.ToString(),
                item.Regions,
                item.Equipment,
                item.PerSide,
                item.DefaultDurationSeconds,
                item.Instructions)).ToList(),
            MuscleRegions.All.Select(item => new MuscleRegionResult(item.Key, item.Label, item.Muscles)).ToList());
    }

    internal static ExerciseAlternativeResult ToResult(ExerciseAlternative item) => new(
        item.ExerciseId,
        item.Name,
        item.ExerciseType,
        item.Equipment,
        item.SameEquipment,
        item.IsCustom,
        item.Score,
        item.SharedPrimaryMuscles,
        item.SharedOtherMuscles,
        item.OtherPrimaryMuscles);

    private static ContextExerciseResult ToResult(CatalogExerciseInput exercise)
    {
        ExerciseMuscles muscles = ExerciseMuscles.Of(exercise);
        return new ContextExerciseResult(
            exercise.ExerciseId,
            exercise.Name,
            exercise.ExerciseType,
            exercise.Equipment,
            exercise.IsCustom,
            exercise.IsArchived,
            muscles.Primary,
            muscles.Secondary);
    }

    /// <summary>Validates the arguments; the name is resolved against the catalog inside the query.</summary>
    internal static ExerciseSelector Selector(Guid? exerciseId, string? name)
    {
        if (exerciseId is { } id) return new ExerciseSelector(id, null);
        string trimmed = name?.Trim() ?? string.Empty;
        if (trimmed.Length == 0) throw new McpException("Pass exerciseId or name.");
        if (trimmed.Length > ExerciseNameResolver.MaximumNameLength)
        {
            throw new McpException("name must be at most 160 characters.");
        }
        return new ExerciseSelector(null, trimmed);
    }

    internal static McpException LookupFailed(ExerciseLookup lookup)
    {
        if (!lookup.IsAmbiguous) return new McpException(NotFound);
        IEnumerable<string> listed = lookup.Candidates.Take(MaximumListedCandidates).Select(ExerciseNameResolver.Describe);
        int more = lookup.Candidates.Count - MaximumListedCandidates;
        string rest = more > 0 ? $" and {more} more" : string.Empty;
        return new McpException($"Several exercises match: {string.Join("; ", listed)}{rest}. Pass exerciseId.");
    }

    private static decimal Round(decimal value) => TrainingStatistics.RoundForOutput(value);
}

public sealed record MobilityExerciseListResult(
    IReadOnlyList<MobilityExerciseResult> Exercises,
    IReadOnlyList<MuscleRegionResult> Regions);

public sealed record MobilityExerciseResult(
    Guid MobilityExerciseId,
    string Name,
    string? EnglishName,
    string Kind,
    IReadOnlyList<string> Regions,
    string Equipment,
    bool PerSide,
    int DefaultDurationSeconds,
    string Instructions);

public sealed record ExerciseContextResult(
    TrendPeriod Period,
    DateOnly From,
    DateOnly Through,
    ContextExerciseResult Exercise,
    IReadOnlyList<ExercisePlanUseResult> Plans,
    IReadOnlyList<ContextSessionResult> RecentSessions,
    ExerciseAnalysisResult? Analysis,
    IReadOnlyList<MuscleShareResult> MuscleShares)
{
    /// <summary>Active body goal the analysis considered (Maintain, Cut, Bulk); null without an active goal.</summary>
    public BodyGoalKind? BodyGoal { get; init; }
}

public sealed record ContextExerciseResult(
    Guid ExerciseId,
    string Name,
    ExerciseType ExerciseType,
    string? Equipment,
    bool IsCustom,
    bool IsArchived,
    IReadOnlyList<string> PrimaryMuscles,
    IReadOnlyList<string> SecondaryMuscles);

public sealed record ExercisePlanUseResult(
    Guid PlanId,
    string PlanName,
    int Position,
    int EntryCount,
    int WarmupSets,
    int WorkingSets,
    string? Notes);

public sealed record ContextSessionResult(
    Guid WorkoutId,
    DateOnly Day,
    int WorkingSets,
    decimal BestEstimatedOneRepMaxKg,
    decimal VolumeKgRepetitions,
    decimal TopEffectiveWeightKg,
    int TopSetMaxRepetitions,
    bool BodyweightMissing);

public sealed record MuscleShareResult(
    string Muscle,
    MuscleRole Role,
    decimal ExerciseSetsPerWeek,
    decimal MuscleSetsPerWeek,
    decimal? SharePercent);

public sealed record ExerciseAlternativesResult(
    ContextExerciseResult Exercise,
    IReadOnlyList<ExerciseAlternativeResult> Alternatives);

public sealed record ExerciseAlternativeResult(
    Guid ExerciseId,
    string Name,
    ExerciseType ExerciseType,
    string? Equipment,
    bool? SameEquipment,
    bool IsCustom,
    int Score,
    IReadOnlyList<string> SharedPrimaryMuscles,
    IReadOnlyList<string> SharedOtherMuscles,
    IReadOnlyList<string> OtherPrimaryMuscles);
