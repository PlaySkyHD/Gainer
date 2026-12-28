using System.Data;
using Gainer.Core.BodyTracking;
using Gainer.Core.Insights;
using Gainer.Core.Security;
using Gainer.Core.Training;
using Microsoft.EntityFrameworkCore;

namespace Gainer.Infrastructure.Persistence;

/// <summary>
/// Loads the user's data for the ports of the app's statistics. The global query filter isolates users;
/// exercises are not user-owned and are limited to the base catalog and the user's own ones.
/// </summary>
public sealed class TrainingAnalysisQueries(AppDbContext context, IUserContext userContext) : ITrainingAnalysisQueries
{
    public async Task<TrainingTrendsSnapshot> TrendsAsync(
        TrendPeriod period,
        bool includeWarmups,
        DateOnly today,
        TimeZoneInfo timeZone,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(timeZone);
        Guid userId = CurrentUser();
        // A bounded period needs only workouts that ended from its first day; "all" starts at the earliest data.
        DateTime? fromUtc = TrainingTrends.FixedStart(period, today) is { } start ? LocalDays.StartOfDayUtc(start, timeZone) : null;
        await using var transaction = await context.Database.BeginTransactionAsync(IsolationLevel.RepeatableRead, cancellationToken);
        CheckInWeight[] checkIns = await CheckInsAsync(TrainingTrends.FixedStart(period, today), today, cancellationToken);
        List<TrainingWorkoutInput> workouts = await context.FinishedWorkoutsAsync(fromUtc, null, null, cancellationToken);
        Dictionary<Guid, ExerciseFactorInput> factors = await context.ExerciseFactorsAsync(workouts, userId, cancellationToken);
        await transaction.CommitAsync(cancellationToken);

        IReadOnlyList<WorkoutTrendEntry> entries = TrainingTrends.Entries(
            workouts.OrderBy(item => item.StartedAtUtc).ThenBy(item => item.WorkoutId), checkIns, factors, timeZone, includeWarmups);
        return TrainingTrends.Compute(entries.ToArray(), checkIns, period, today);
    }

    public async Task<TrainingAnalysisSnapshot?> AnalysisAsync(
        TrendPeriod period,
        DateOnly today,
        TimeZoneInfo timeZone,
        Guid? planId = null,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(timeZone);
        await using var transaction = await context.Database.BeginTransactionAsync(IsolationLevel.RepeatableRead, cancellationToken);
        List<ContextPlanInput> plans = await PlansAsync(planId, cancellationToken);
        if (planId is { } chosen && plans.TrueForAll(plan => plan.PlanId != chosen)) return null;
        AnalysisInputs inputs = await AnalysisInputsAsync(period, today, timeZone, cancellationToken);
        ExerciseCatalogIndex catalog = await CatalogAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);
        return inputs.Compute(catalog, plans, planId);
    }

    public async Task<ExerciseContextLookup> ExerciseContextAsync(
        ExerciseSelector exercise,
        TrendPeriod period,
        int sessions,
        DateOnly today,
        TimeZoneInfo timeZone,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(timeZone);
        await using var transaction = await context.Database.BeginTransactionAsync(IsolationLevel.RepeatableRead, cancellationToken);
        ExerciseCatalogIndex catalog = await CatalogAsync(cancellationToken);
        ExerciseLookup lookup = ExerciseNameResolver.Resolve(catalog, exercise);
        if (lookup.Exercise is not { } found) return new ExerciseContextLookup(lookup, null);
        AnalysisInputs inputs = await AnalysisInputsAsync(period, today, timeZone, cancellationToken);
        List<ContextPlanInput> plans = await PlansAsync(null, cancellationToken);
        await transaction.CommitAsync(cancellationToken);
        return new ExerciseContextLookup(
            lookup, ExerciseContext.Build(inputs.Compute(catalog, plans, null), found, catalog, plans, sessions));
    }

    public async Task<ExerciseAlternativesSnapshot?> ExerciseAlternativesAsync(
        Guid exerciseId,
        int limit,
        CancellationToken cancellationToken = default)
    {
        ExerciseCatalogIndex catalog = await CatalogAsync(cancellationToken);
        CatalogExerciseInput? exercise = catalog.Find(exerciseId);
        return exercise is null
            ? null
            : new ExerciseAlternativesSnapshot(exercise, ExerciseAlternatives.Rank(exercise, catalog, limit));
    }

    /// <summary>Check-ins, workouts, factors and the active body goal of a bounded period; the caller owns the transaction.</summary>
    private async Task<AnalysisInputs> AnalysisInputsAsync(
        TrendPeriod period,
        DateOnly today,
        TimeZoneInfo timeZone,
        CancellationToken cancellationToken)
    {
        DateOnly start = TrainingTrends.FixedStart(period, today)
            ?? throw new ArgumentOutOfRangeException(nameof(period), period, "The analysis needs a bounded period.");
        Guid userId = CurrentUser();
        CheckInWeight[] checkIns = await CheckInsAsync(start, today, cancellationToken);
        // Workouts that started in the period end after its first day; the analysis filters by local start day.
        List<TrainingWorkoutInput> workouts = await context.FinishedWorkoutsAsync(
            LocalDays.StartOfDayUtc(start, timeZone), null, null, cancellationToken);
        Dictionary<Guid, ExerciseFactorInput> factors = await context.ExerciseFactorsAsync(workouts, userId, cancellationToken);
        // The values of a day hold the night before it; the brakes read the analysis day.
        RecoveryAssessment recovery = RecoveryBaseline.Assess(
            await RecoveryQueries.ReadDaysAsync(context, today, today, cancellationToken), today);
        List<AnalysisBodyGoal> goals = await context.BodyGoals.AsNoTracking()
            .Where(item => item.EndedAtUtc == null && item.StartDate <= today)
            .Select(item => new AnalysisBodyGoal(item.Kind, item.StartDate, item.EndedAtUtc))
            .ToListAsync(cancellationToken);
        return new AnalysisInputs(
            workouts, checkIns, factors,
            new AnalysisDay(timeZone, period, today, recovery, TrainingAnalysis.ActiveBodyGoal(goals, today)));
    }

    /// <summary>Base catalog and the user's own exercises, archived ones included as in the app.</summary>
    private async Task<ExerciseCatalogIndex> CatalogAsync(CancellationToken cancellationToken)
    {
        Guid userId = CurrentUser();
        List<CatalogExerciseInput> items = await context.Exercises.AsNoTracking()
            .Where(item => item.OwnerUserId == null || item.OwnerUserId == userId)
            .OrderBy(item => item.Id)
            .Select(item => new CatalogExerciseInput(
                item.Id, item.Name, item.ExerciseType, item.Equipment, item.OwnerUserId != null, item.IsArchived,
                item.PrimaryMuscles, item.SecondaryMuscles))
            .ToListAsync(cancellationToken);
        return ExerciseCatalogIndex.Of(items);
    }

    /// <summary>The active plans and, archived or not, the chosen one.</summary>
    private async Task<List<ContextPlanInput>> PlansAsync(Guid? chosenPlanId, CancellationToken cancellationToken)
    {
        List<TrainingPlan> plans = await context.TrainingPlans.AsNoTracking()
            .Where(item => !item.IsArchived || item.Id == chosenPlanId)
            .ToListAsync(cancellationToken);
        Guid[] planIds = plans.Select(item => item.Id).ToArray();
        List<TrainingPlanEntry> entries = await context.TrainingPlanEntries.AsNoTracking()
            .Where(item => planIds.Contains(item.PlanId))
            .OrderBy(item => item.Position)
            .ToListAsync(cancellationToken);
        ILookup<Guid, ContextPlanEntryInput> byPlan = entries.ToLookup(
            item => item.PlanId,
            item => new ContextPlanEntryInput(
                item.ExerciseId, item.WarmupSets, item.WorkingSets, item.Notes, TrainingSnapshots.Target(item)));
        return plans
            .Select(plan => new ContextPlanInput(plan.Id, plan.Name, plan.IsArchived, plan.SortOrder, byPlan[plan.Id].ToList()))
            .ToList();
    }

    private sealed record AnalysisDay(
        TimeZoneInfo TimeZone, TrendPeriod Period, DateOnly Today, RecoveryAssessment Recovery, BodyGoalKind? BodyGoal);

    private sealed record AnalysisInputs(
        List<TrainingWorkoutInput> Workouts,
        CheckInWeight[] CheckIns,
        Dictionary<Guid, ExerciseFactorInput> Factors,
        AnalysisDay Day)
    {
        public TrainingAnalysisSnapshot Compute(
            ExerciseCatalogIndex catalog, IReadOnlyList<ContextPlanInput> plans, Guid? planId) => TrainingAnalysis.WithBrakes(
            TrainingAnalysis.Compute(
                Workouts, CheckIns, Factors, Day.TimeZone, Day.Period, Day.Today,
                new TrainingAnalysisOptions(catalog, Day.BodyGoal, plans, planId)),
            Day.Recovery);
    }

    public async Task<TrainingHeatmapSnapshot> HeatmapAsync(
        DateOnly today,
        TimeZoneInfo timeZone,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(timeZone);
        DateTime fromUtc = LocalDays.StartOfDayUtc(TrainingHeatmap.StartFor(today), timeZone);
        DateTime beforeUtc = LocalDays.StartOfDayUtc(today.AddDays(1), timeZone);
        await using var transaction = await context.Database.BeginTransactionAsync(IsolationLevel.RepeatableRead, cancellationToken);
        List<TrainingInterval> workouts = await context.Workouts.AsNoTracking()
            .Where(item => item.EndedAtUtc != null && item.DeletedAtUtc == null)
            .Where(item => item.StartedAtUtc >= fromUtc && item.StartedAtUtc < beforeUtc)
            .Select(item => new TrainingInterval(item.StartedAtUtc, item.EndedAtUtc!.Value))
            .ToListAsync(cancellationToken);
        List<TrainingInterval> cardio = await context.CardioSessions.AsNoTracking()
            .Where(item => item.StartedAtUtc >= fromUtc && item.StartedAtUtc < beforeUtc)
            .Select(item => new { item.StartedAtUtc, item.EndedAtUtc, item.Pauses })
            .AsAsyncEnumerable()
            .Select(item => new TrainingInterval(
                item.StartedAtUtc, item.EndedAtUtc, CardioPauses.TotalSeconds(item.Pauses)))
            .ToListAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);
        return TrainingHeatmap.Build(workouts.Concat(cardio), today, timeZone);
    }

    public async Task<MuscleVolumeSnapshot?> PlannedMuscleVolumeAsync(Guid? planId, CancellationToken cancellationToken = default)
    {
        await using var transaction = await context.Database.BeginTransactionAsync(IsolationLevel.RepeatableRead, cancellationToken);
        List<TrainingPlan> plans = await context.TrainingPlans.AsNoTracking()
            .Where(item => planId == null ? !item.IsArchived : item.Id == planId)
            .ToListAsync(cancellationToken);
        if (planId is not null && plans.Count == 0) return null;
        Guid[] planIds = plans.Select(item => item.Id).ToArray();
        var entries = await context.TrainingPlanEntries.AsNoTracking()
            .Where(item => planIds.Contains(item.PlanId))
            .OrderBy(item => item.Position)
            .Select(item => new { item.PlanId, item.ExerciseId, item.WorkingSets })
            .ToListAsync(cancellationToken);
        ILookup<Guid, PlannedExerciseSets> byPlan = entries.ToLookup(
            item => item.PlanId, item => new PlannedExerciseSets(item.ExerciseId, item.WorkingSets));
        Dictionary<Guid, MuscleExerciseInput> exercises = await ExercisesAsync(
            entries.Select(item => item.ExerciseId), cancellationToken);
        await transaction.CommitAsync(cancellationToken);
        return MuscleVolume.FromPlans(
            plans.OrderBy(item => item.SortOrder).ThenBy(item => item.Id)
                .Select(plan => new PlannedSetsInput(plan.Id, plan.IsArchived, byPlan[plan.Id].ToArray())),
            exercises);
    }

    public async Task<MuscleVolumeSnapshot> TrainedMuscleVolumeAsync(
        DateTime fromUtc,
        DateTime toUtc,
        int weeks,
        CancellationToken cancellationToken = default)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(weeks, 1);
        await using var transaction = await context.Database.BeginTransactionAsync(IsolationLevel.RepeatableRead, cancellationToken);
        var workouts = await context.Workouts.AsNoTracking()
            .Where(item => item.EndedAtUtc != null && item.DeletedAtUtc == null)
            .Where(item => item.StartedAtUtc >= fromUtc && item.StartedAtUtc < toUtc)
            .OrderBy(item => item.StartedAtUtc)
            .ThenBy(item => item.Id)
            .Select(item => new { item.Id, item.StartedAtUtc, item.EndedAtUtc })
            .ToListAsync(cancellationToken);
        Guid[] workoutIds = workouts.Select(item => item.Id).ToArray();
        var blocks = await context.WorkoutExercises.AsNoTracking()
            .Where(item => workoutIds.Contains(item.WorkoutId))
            .OrderBy(item => item.Position)
            .Select(item => new { item.Id, item.WorkoutId, item.SourceExerciseId, item.ExerciseNameSnapshot, item.ExerciseTypeSnapshot })
            .ToListAsync(cancellationToken);
        Guid[] blockIds = blocks.Select(item => item.Id).ToArray();
        var sets = await context.WorkoutSets.AsNoTracking()
            .Where(item => blockIds.Contains(item.WorkoutExerciseId))
            .OrderBy(item => item.Position)
            .Select(item => new { item.WorkoutExerciseId, item.SetType, item.WeightKg, item.Repetitions, item.DurationSeconds, item.DistanceMeters })
            .ToListAsync(cancellationToken);

        ILookup<Guid, TrainingSetInput> setsByBlock = sets.ToLookup(
            item => item.WorkoutExerciseId, item => new TrainingSetInput(
                item.SetType, item.WeightKg, item.Repetitions, DurationSeconds: item.DurationSeconds, DistanceMeters: item.DistanceMeters));
        ILookup<Guid, MuscleBlockInput> blocksByWorkout = blocks.ToLookup(
            item => item.WorkoutId,
            item => new MuscleBlockInput(item.SourceExerciseId, item.ExerciseNameSnapshot, item.ExerciseTypeSnapshot,
                setsByBlock[item.Id].ToArray()));
        Dictionary<Guid, MuscleExerciseInput> exercises = await ExercisesAsync(
            blocks.Select(item => item.SourceExerciseId), cancellationToken);
        await transaction.CommitAsync(cancellationToken);
        return MuscleVolume.FromWorkouts(
            workouts.Select(item => new MuscleWorkoutInput(item.StartedAtUtc, item.EndedAtUtc, null, blocksByWorkout[item.Id].ToArray())),
            exercises,
            fromUtc,
            toUtc,
            weeks);
    }

    /// <summary>
    /// Check-ins up to today: from <paramref name="firstDay"/> plus the last one before it, which gives the body weight
    /// of the first workouts; all without a first day.
    /// </summary>
    private async Task<CheckInWeight[]> CheckInsAsync(DateOnly? firstDay, DateOnly today, CancellationToken cancellationToken)
    {
        IQueryable<DailyCheckIn> inPeriod = context.DailyCheckIns.AsNoTracking().Where(item => item.LocalDate <= today);
        if (firstDay is { } first)
        {
            DateOnly? before = await context.DailyCheckIns.AsNoTracking()
                .Where(item => item.LocalDate < first)
                .OrderByDescending(item => item.LocalDate)
                .Select(item => (DateOnly?)item.LocalDate)
                .FirstOrDefaultAsync(cancellationToken);
            DateOnly from = before ?? first;
            inPeriod = inPeriod.Where(item => item.LocalDate >= from);
        }

        return await inPeriod
            .OrderBy(item => item.LocalDate)
            .Select(item => new CheckInWeight(item.LocalDate, item.WeightKg))
            .ToArrayAsync(cancellationToken);
    }

    /// <summary>Names and muscles of the referenced exercises, archived ones included as in the app.</summary>
    private async Task<Dictionary<Guid, MuscleExerciseInput>> ExercisesAsync(
        IEnumerable<Guid> exerciseIds,
        CancellationToken cancellationToken)
    {
        Guid[] ids = exerciseIds.Distinct().ToArray();
        if (ids.Length == 0) return [];
        Guid userId = CurrentUser();
        return await context.Exercises.AsNoTracking()
            .Where(item => ids.Contains(item.Id) && (item.OwnerUserId == null || item.OwnerUserId == userId))
            .Select(item => new MuscleExerciseInput(item.Id, item.Name, item.PrimaryMuscles, item.SecondaryMuscles))
            .ToDictionaryAsync(item => item.ExerciseId, cancellationToken);
    }

    private Guid CurrentUser() =>
        userContext.UserId ?? throw new InvalidOperationException("An authenticated user is required.");
}
