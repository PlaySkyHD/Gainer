using System.ComponentModel;
using Gainer.Core.Nutrition;
using Gainer.Core.Training;
using ModelContextProtocol;
using ModelContextProtocol.Server;

namespace Gainer.Api.Mcp;

/// <summary>The training rhythm as the app projects it: today's card, calendar markers and the coming days.</summary>
[McpServerToolType]
public sealed class GainerScheduleTools(ITrainingScheduleQueries schedules, TimeProvider timeProvider)
{
    private const int DefaultScheduleDays = 15;
    private const int MaximumScheduleDays = 62;
    private const int MaximumYearsFromToday = 10;

    [McpServerTool(Name = "get_training_schedule", Title = "Trainingsrhythmus", ReadOnly = true, Idempotent = true,
        OpenWorld = false, UseStructuredContent = true)]
    [Description("The training rhythm and its projection per local day (Europe/Berlin), computed as in the app's " +
        "calendar and \"Nächste 14 Tage\" list. The rhythm is a Cycle (ordered slots of plans and rest days repeating " +
        "from AnchorDate, shiftable), Weekly (seven slots, position 0 = Monday) or Sequence (\"Reihenfolge\": ordered " +
        "plans without dates; nothing is planned or missed on any day, NextPlan is the plan due next after the last " +
        "finished workout (or cardio-only plan done) from the list or the plan the user chose as next, WeeklyGoal the training days per " +
        "week and WeekProgress the days Monday through today with a finished strength workout); nothing is planned before ValidFrom; " +
        "TodayCycleSlot is the cycle slot that counts for today. A slot without plan is a rest day; PlanArchived marks " +
        "a slot whose plan is archived or no longer found (then PlanName is omitted); such a slot also counts as rest day. " +
        "Per day: BaseKind (None without rhythm or before ValidFrom, Rest also for a slot whose plan is archived or not found, " +
        "Paused for days freed by shifting the cycle, not a break, Training), IsBreak for a day in a break of the user, the slot index, the finished strength workouts started " +
        "that day, the AutomaticDayKind that selects the rest-day nutrition target (Training when a strength workout " +
        "was finished or a workout of the rhythm is due, done, missed or moved in; otherwise Rest) and the workouts: " +
        "the one the rhythm plans there plus those moved in from another day (MovedInFrom). Status: Planned (today or " +
        "later, not done), Done (a finished workout from this plan was started that day, or, for a plan without exercises, all its cardio " +
        "blocks were started from the plan and finished that day: then CompletedByCardioSessionIds names the session), Missed (past, no workout " +
        "finished), InsteadOf (past, a workout from another plan was finished instead), Moved (only this workout lies " +
        "on MovedToDate), Skipped or OnBreak (dropped because the day lies in a break). Rhythm.Breaks lists every break " +
        "(\"Pause\", a neutral period without a reason; never ask for one), Rhythm.WeekStreak with a weekly goal the weeks " +
        "in a row that reached the goal valid at their end: weeks with a break day or without a goal neither count nor end " +
        "it, the running week counts once reached. Do not use the streak to pressure the user. The range is from and the days after it (days in total, not an end date); it " +
        "defaults to today and the next 14 days, covers at most 62 days, and from may lie in the past, at most 10 years " +
        "from today.")]
    public async Task<TrainingScheduleResult> GetTrainingSchedule(
        [Description("First local day (YYYY-MM-DD, Europe/Berlin), at most 10 years from today; default today.")] DateOnly? from = null,
        [Description("Number of days from the first day, 1 to 62; default 15 (today and the next 14 days).")] int days = DefaultScheduleDays,
        CancellationToken cancellationToken = default)
    {
        if (days is < 1 or > MaximumScheduleDays)
        {
            throw new McpException($"days must be between 1 and {MaximumScheduleDays}.");
        }

        DateOnly today = McpDates.Today(timeProvider);
        DateOnly start = from ?? today;
        if (start < today.AddYears(-MaximumYearsFromToday) || start > today.AddYears(MaximumYearsFromToday))
        {
            throw new McpException($"from must be within {MaximumYearsFromToday} years of today.");
        }

        DateOnly through = start.AddDays(days - 1);
        TrainingScheduleProjection projection = await schedules.ProjectionAsync(
            start, through, today, McpDates.TimeZone, cancellationToken);
        ScheduleProjectionInput? schedule = projection.Schedule;
        return new TrainingScheduleResult(
            today,
            start,
            through,
            schedule is null ? null : Rhythm(projection, schedule, await StreakAsync(schedule, today, cancellationToken)),
            projection.Days(start, through).Select(day => Day(projection, day)).ToList());
    }

    [McpServerTool(Name = "get_training_today", Title = "Heute", ReadOnly = true, Idempotent = true,
        OpenWorld = false, UseStructuredContent = true)]
    [Description("What the app's \"Heute\" card shows for today (local day, Europe/Berlin): whether a training rhythm " +
        "exists, today's projected day with the same fields as get_training_schedule (open, done, moved and skipped " +
        "workouts, finished workouts, AutomaticDayKind), and the next open (Planned) workout after today within 60 days, " +
        "not counting days in a break, which the card names on a rest day. Rhythm is the rhythm as in get_training_schedule; in the mode Sequence " +
        "nothing is planned and the card names Rhythm.NextPlan (\"Als Nächstes\"), Rhythm.WeekProgress and from 2 weeks on " +
        "Rhythm.WeekStreak. On a day in a break (Day.IsBreak) the card shows \"Pause\" instead of a workout.")]
    public async Task<TrainingTodayResult> GetTrainingToday(CancellationToken cancellationToken = default)
    {
        DateOnly today = McpDates.Today(timeProvider);
        // Future days are Planned unless a workout started on them, which cannot have happened yet: today's workouts suffice.
        TrainingScheduleProjection projection = await schedules.ProjectionAsync(
            today, today, today, McpDates.TimeZone, cancellationToken);
        ScheduledTraining? next = projection.NextPlannedAfter(today);
        return new TrainingTodayResult(
            today,
            projection.Schedule is not null,
            Day(projection, projection.Day(today)),
            next is null ? null : Training(next),
            projection.Schedule is { } schedule
                ? Rhythm(projection, schedule, await StreakAsync(schedule, today, cancellationToken))
                : null);
    }

    private Task<WeekStreakResult> StreakAsync(ScheduleProjectionInput schedule, DateOnly today, CancellationToken cancellationToken) =>
        schedules.WeekStreakAsync(schedule, WeekStreak.MondayOf(today), today, McpDates.TimeZone, cancellationToken);

    internal static ScheduleRhythmResult Rhythm(
        TrainingScheduleProjection projection,
        ScheduleProjectionInput schedule,
        WeekStreakResult streak) => new(
        schedule.Mode,
        schedule.Mode == TrainingScheduleMode.Cycle ? schedule.AnchorDate : null,
        schedule.ValidFrom,
        projection.EffectiveCycleIndex(projection.Today),
        schedule.SlotPlanIds
            .Select((planId, index) => new ScheduleSlotResult(
                index,
                planId,
                planId is { } id ? projection.Plan(id)?.Name : null,
                planId is not null && !projection.IsActivePlan(planId)))
            .ToList(),
            projection.NextInSequence() is { } next ? new ScheduleNextPlanResult(next, projection.PlanName(next)) : null,
            schedule.Mode == TrainingScheduleMode.Sequence ? schedule.WeeklyGoal : null,
            projection.WeekProgress() is { } progress
                ? new ScheduleWeekProgressResult(progress.Done, progress.Goal, progress.WeekStart)
                : null,
            schedule.WeeklyGoal is null ? null : streak.Weeks,
            schedule.Breaks.Select(item => new ScheduleBreakResult(item.From, item.Through)).ToList());

    internal static ScheduleDayResult Day(TrainingScheduleProjection projection, ScheduleDay day) => new(
        day.Date,
        day.BaseKind,
        day.SlotIndex,
        day.ArchivedPlanId,
        day.IsFree,
        projection.AutomaticDayKind(day),
        projection.FinishedOn(day.Date).Select(workout => workout.WorkoutId).ToList(),
        day.Trainings.Select(Training).ToList(),
        day.IsBreak);

    private static ScheduledTrainingResult Training(ScheduledTraining training) => new(
        training.PlanId,
        training.PlanName,
        training.Date,
        training.Status,
        training.IsMovedIn ? training.OriginDate : null,
        training.MovedToDate,
        training.CompletedBy,
        training.Instead,
        training.CompletedByCardio);
}

public sealed record TrainingScheduleResult(
    DateOnly Today,
    DateOnly From,
    DateOnly Through,
    ScheduleRhythmResult? Rhythm,
    IReadOnlyList<ScheduleDayResult> Days);

public sealed record ScheduleRhythmResult(
    TrainingScheduleMode Mode,
    DateOnly? AnchorDate,
    DateOnly ValidFrom,
    int? TodayCycleSlot,
    IReadOnlyList<ScheduleSlotResult> Slots,
    ScheduleNextPlanResult? NextPlan = null,
    int? WeeklyGoal = null,
    ScheduleWeekProgressResult? WeekProgress = null,
    int? WeekStreak = null,
    IReadOnlyList<ScheduleBreakResult>? Breaks = null);

/// <summary>A break of the user, both days included.</summary>
public sealed record ScheduleBreakResult(DateOnly From, DateOnly Through);

/// <summary>Sequence only: the plan due next.</summary>
public sealed record ScheduleNextPlanResult(Guid PlanId, string PlanName);

/// <summary>Sequence with a weekly goal: training days from WeekStart (Monday) through today against the goal.</summary>
public sealed record ScheduleWeekProgressResult(int Done, int Goal, DateOnly WeekStart);

public sealed record ScheduleSlotResult(int Position, Guid? PlanId, string? PlanName, bool PlanArchived);

public sealed record ScheduleDayResult(
    DateOnly Date,
    ScheduleBaseKind BaseKind,
    int? SlotIndex,
    Guid? ArchivedPlanId,
    bool IsFree,
    NutritionDayKind AutomaticDayKind,
    IReadOnlyList<Guid> FinishedWorkoutIds,
    IReadOnlyList<ScheduledTrainingResult> Trainings,
    bool IsBreak = false);

public sealed record ScheduledTrainingResult(
    Guid PlanId,
    string PlanName,
    DateOnly Date,
    ScheduledTrainingStatus Status,
    DateOnly? MovedInFrom,
    DateOnly? MovedToDate,
    IReadOnlyList<Guid> CompletedByWorkoutIds,
    IReadOnlyList<Guid> InsteadWorkoutIds,
    IReadOnlyList<Guid> CompletedByCardioSessionIds);

public sealed record TrainingTodayResult(
    DateOnly Today,
    bool HasSchedule,
    ScheduleDayResult Day,
    ScheduledTrainingResult? NextPlanned,
    ScheduleRhythmResult? Rhythm = null);
