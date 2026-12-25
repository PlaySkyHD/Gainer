using System.Data;
using Gainer.Core.Insights;
using Gainer.Core.Training;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Storage;

namespace Gainer.Infrastructure.Persistence;

/// <summary>
/// Loads the inputs of the training schedule projection. The global query filter isolates users; the rhythm, its
/// children, plans and workouts are read in one repeatable-read transaction so they fit together.
/// </summary>
public sealed class TrainingScheduleQueries(AppDbContext context) : ITrainingScheduleQueries
{
    public async Task<TrainingScheduleProjection> ProjectionAsync(
        DateOnly from,
        DateOnly through,
        DateOnly today,
        TimeZoneInfo timeZone,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(timeZone);
        DateTime fromUtc = LocalDays.StartOfDayUtc(from, timeZone);
        DateTime beforeUtc = through == DateOnly.MaxValue ? DateTime.MaxValue : LocalDays.StartOfDayUtc(through.AddDays(1), timeZone);
        // A connector write already holds a serializable transaction; reads join it and see the locked state.
        await using IDbContextTransaction? transaction = context.Database.CurrentTransaction is null
            ? await context.Database.BeginTransactionAsync(IsolationLevel.RepeatableRead, cancellationToken)
            : null;
        ScheduleProjectionInput? schedule = await ScheduleAsync(cancellationToken);
        List<SchedulePlanInput> plans = await context.TrainingPlans.AsNoTracking()
            .OrderBy(item => item.SortOrder)
            .ThenBy(item => item.Id)
            .Select(item => new SchedulePlanInput(item.Id, item.Name, item.IsArchived))
            .ToListAsync(cancellationToken);
        List<ScheduleWorkoutInput> workouts = await FinishedWorkoutsAsync(fromUtc, beforeUtc, cancellationToken);
        if (schedule is { Mode: TrainingScheduleMode.Sequence })
        {
            workouts = await WithSequenceWorkoutsAsync(workouts, schedule, today, timeZone, cancellationToken);
        }
        List<ScheduleCardioCompletion> cardio = await CardioCompletionsAsync(schedule, fromUtc, beforeUtc, cancellationToken);
        if (transaction is not null) await transaction.CommitAsync(cancellationToken);
        return new TrainingScheduleProjection(schedule, plans, workouts, today, timeZone, cardio);
    }

    /// <summary>
    /// Plans completed by cardio alone in the range; a sequence also needs the latest one of its list, however old.
    /// </summary>
    private async Task<List<ScheduleCardioCompletion>> CardioCompletionsAsync(
        ScheduleProjectionInput? schedule,
        DateTime fromUtc,
        DateTime beforeUtc,
        CancellationToken cancellationToken)
    {
        IQueryable<CardioSession> completing = context.CardioSessions.AsNoTracking().Where(item => item.CompletedPlanId != null);
        List<ScheduleCardioCompletion> completions = await completing
            .Where(item => item.StartedAtUtc >= fromUtc && item.StartedAtUtc < beforeUtc)
            .OrderBy(item => item.StartedAtUtc)
            .ThenBy(item => item.Id)
            .Select(item => new ScheduleCardioCompletion(item.Id, item.CompletedPlanId!.Value, item.StartedAtUtc, item.EndedAtUtc))
            .ToListAsync(cancellationToken);
        if (schedule is not { Mode: TrainingScheduleMode.Sequence }) return completions;
        Guid[] listed = schedule.SlotPlanIds.OfType<Guid>().Distinct().ToArray();
        ScheduleCardioCompletion? latest = await completing
            .Where(item => listed.Contains(item.CompletedPlanId!.Value))
            .OrderByDescending(item => item.EndedAtUtc)
            .ThenByDescending(item => item.Id)
            .Select(item => new ScheduleCardioCompletion(item.Id, item.CompletedPlanId!.Value, item.StartedAtUtc, item.EndedAtUtc))
            .FirstOrDefaultAsync(cancellationToken);
        if (latest is not null && !completions.Contains(latest)) completions.Add(latest);
        return completions;
    }

    private Task<List<ScheduleWorkoutInput>> FinishedWorkoutsAsync(
        DateTime fromUtc,
        DateTime beforeUtc,
        CancellationToken cancellationToken) =>
        context.Workouts.AsNoTracking()
            .Where(item => item.EndedAtUtc != null && item.DeletedAtUtc == null)
            .Where(item => item.StartedAtUtc >= fromUtc && item.StartedAtUtc < beforeUtc)
            .OrderBy(item => item.StartedAtUtc)
            .ThenBy(item => item.Id)
            .Select(item => new ScheduleWorkoutInput(item.Id, item.StartedAtUtc, item.EndedAtUtc, item.DeletedAtUtc, item.SourcePlanId))
            .ToListAsync(cancellationToken);

    /// <summary>
    /// A sequence also needs the latest finished workout from a plan of its list, however old, for the plan due next,
    /// and the finished workouts of today's week for the weekly goal. Extra workouts do not change the days of the
    /// range, because the projection groups workouts by day.
    /// </summary>
    private async Task<List<ScheduleWorkoutInput>> WithSequenceWorkoutsAsync(
        List<ScheduleWorkoutInput> workouts,
        ScheduleProjectionInput schedule,
        DateOnly today,
        TimeZoneInfo timeZone,
        CancellationToken cancellationToken)
    {
        Guid[] listed = schedule.SlotPlanIds.OfType<Guid>().Distinct().ToArray();
        // Latest end first; on the same end the larger ID, as the projection decides (PostgreSQL orders UUIDs like their text).
        List<ScheduleWorkoutInput> latest = await context.Workouts.AsNoTracking()
            .Where(item => item.EndedAtUtc != null && item.DeletedAtUtc == null)
            .Where(item => item.SourcePlanId != null && listed.Contains(item.SourcePlanId.Value))
            .OrderByDescending(item => item.EndedAtUtc)
            .ThenByDescending(item => item.Id)
            .Take(1)
            .Select(item => new ScheduleWorkoutInput(item.Id, item.StartedAtUtc, item.EndedAtUtc, item.DeletedAtUtc, item.SourcePlanId))
            .ToListAsync(cancellationToken);
        DateOnly weekStart = today.AddDays(-(((int)today.DayOfWeek + 6) % 7));
        List<ScheduleWorkoutInput> week = await FinishedWorkoutsAsync(
            LocalDays.StartOfDayUtc(weekStart, timeZone),
            LocalDays.StartOfDayUtc(today.AddDays(1), timeZone),
            cancellationToken);
        HashSet<Guid> known = workouts.Select(item => item.WorkoutId).ToHashSet();
        List<ScheduleWorkoutInput> merged = [.. workouts];
        merged.AddRange(latest.Concat(week).Where(workout => known.Add(workout.WorkoutId)));
        return merged;
    }

    public async Task<WeekStreakResult> WeekStreakAsync(
        ScheduleProjectionInput? schedule,
        DateOnly week,
        DateOnly today,
        TimeZoneInfo timeZone,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(timeZone);
        // Without any goal every week is neutral: no workouts needed.
        if (schedule is null || (schedule.WeeklyGoal is null && schedule.GoalHistory.All(item => item.Goal is null)))
        {
            return new WeekStreakResult(0, null, false);
        }

        List<DateTime> starts = await context.Workouts.AsNoTracking()
            .Where(item => item.EndedAtUtc != null && item.DeletedAtUtc == null)
            .Select(item => item.StartedAtUtc)
            .ToListAsync(cancellationToken);
        return WeekStreak.Through(
            new WeekStreakInput(
                schedule.WeeklyGoal,
                schedule.GoalHistory,
                schedule.Breaks,
                starts.Select(start => LocalDays.DateOf(start, timeZone)).ToHashSet(),
                today),
            week);
    }

    public async Task<StoredTrainingSchedule?> GetStoredAsync(CancellationToken cancellationToken = default)
    {
        // The live rhythm first; a tombstone only when none lives.
        TrainingSchedule? schedule = await context.TrainingSchedules.AsNoTracking()
            .OrderBy(item => item.DeletedAtUtc != null)
            .ThenByDescending(item => item.UpdatedAtUtc)
            .ThenBy(item => item.Id)
            .FirstOrDefaultAsync(cancellationToken);
        if (schedule is null) return null;
        TrainingScheduleSlotValues[] slots = await context.TrainingScheduleSlots.AsNoTracking()
            .Where(item => item.ScheduleId == schedule.Id)
            .OrderBy(item => item.Position)
            .Select(item => new TrainingScheduleSlotValues(item.PlanId))
            .ToArrayAsync(cancellationToken);
        TrainingScheduleShiftValues[] shifts = await context.TrainingScheduleShifts.AsNoTracking()
            .Where(item => item.ScheduleId == schedule.Id)
            .OrderBy(item => item.Position)
            .Select(item => new TrainingScheduleShiftValues(item.FromDate, item.Days))
            .ToArrayAsync(cancellationToken);
        TrainingScheduleExceptionValues[] exceptions = await context.TrainingScheduleExceptions.AsNoTracking()
            .Where(item => item.ScheduleId == schedule.Id)
            .OrderBy(item => item.Position)
            .Select(item => new TrainingScheduleExceptionValues(item.Date, item.PlanId, item.MovedToDate))
            .ToArrayAsync(cancellationToken);
        return new StoredTrainingSchedule(
            new TrainingScheduleSnapshot(
                schedule.Id,
                TrainingScheduleModes.ToWireValue(schedule.Mode),
                schedule.AnchorDate,
                schedule.ValidFrom,
                slots,
                shifts,
                exceptions,
                schedule.NextPlanId,
                schedule.NextSetAtUtc,
                schedule.WeeklyGoal,
                schedule.UpdatedAtUtc,
                schedule.Version)
            {
                Breaks = await BreaksAsync(schedule.Id, cancellationToken),
                GoalHistory = await GoalHistoryAsync(schedule.Id, cancellationToken),
            },
            schedule.DeletedAtUtc is not null);
    }

    private async Task<ScheduleProjectionInput?> ScheduleAsync(CancellationToken cancellationToken)
    {
        TrainingSchedule? schedule = await context.TrainingSchedules.AsNoTracking()
            .Where(item => item.DeletedAtUtc == null)
            .OrderByDescending(item => item.UpdatedAtUtc)
            .FirstOrDefaultAsync(cancellationToken);
        if (schedule is null) return null;
        Guid?[] slots = await context.TrainingScheduleSlots.AsNoTracking()
            .Where(item => item.ScheduleId == schedule.Id)
            .OrderBy(item => item.Position)
            .Select(item => item.PlanId)
            .ToArrayAsync(cancellationToken);
        ScheduleShiftInput[] shifts = await context.TrainingScheduleShifts.AsNoTracking()
            .Where(item => item.ScheduleId == schedule.Id)
            .OrderBy(item => item.Position)
            .Select(item => new ScheduleShiftInput(item.FromDate, item.Days))
            .ToArrayAsync(cancellationToken);
        ScheduleExceptionInput[] exceptions = await context.TrainingScheduleExceptions.AsNoTracking()
            .Where(item => item.ScheduleId == schedule.Id)
            .OrderBy(item => item.Position)
            .Select(item => new ScheduleExceptionInput(item.Date, item.PlanId, item.MovedToDate))
            .ToArrayAsync(cancellationToken);
        return new ScheduleProjectionInput(
            schedule.Mode,
            schedule.AnchorDate,
            schedule.ValidFrom,
            slots,
            shifts,
            exceptions,
            schedule.NextPlanId,
            schedule.NextSetAtUtc,
            schedule.WeeklyGoal)
        {
            Breaks = await BreaksAsync(schedule.Id, cancellationToken),
            GoalHistory = await GoalHistoryAsync(schedule.Id, cancellationToken),
        };
    }

    private Task<TrainingScheduleBreakValues[]> BreaksAsync(Guid scheduleId, CancellationToken cancellationToken) =>
        context.TrainingScheduleBreaks.AsNoTracking()
            .Where(item => item.ScheduleId == scheduleId)
            .OrderBy(item => item.FromDate)
            .Select(item => new TrainingScheduleBreakValues(item.FromDate, item.ThroughDate))
            .ToArrayAsync(cancellationToken);

    private Task<TrainingScheduleGoalPeriodValues[]> GoalHistoryAsync(Guid scheduleId, CancellationToken cancellationToken) =>
        context.TrainingScheduleGoalPeriods.AsNoTracking()
            .Where(item => item.ScheduleId == scheduleId)
            .OrderBy(item => item.ThroughWeek)
            .Select(item => new TrainingScheduleGoalPeriodValues(item.ThroughWeek, item.Goal))
            .ToArrayAsync(cancellationToken);
}
