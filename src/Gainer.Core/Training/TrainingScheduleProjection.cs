using Gainer.Core.Insights;
using Gainer.Core.Nutrition;

namespace Gainer.Core.Training;

/// <summary>
/// The stored rhythm as the projection needs it; slots, shifts and exceptions in their stored order. The pointer to
/// the next plan and the weekly goal belong to a sequence only.
/// </summary>
public sealed record ScheduleProjectionInput(
    TrainingScheduleMode Mode,
    DateOnly? AnchorDate,
    DateOnly ValidFrom,
    IReadOnlyList<Guid?> SlotPlanIds,
    IReadOnlyList<ScheduleShiftInput> Shifts,
    IReadOnlyList<ScheduleExceptionInput> Exceptions,
    Guid? NextPlanId = null,
    DateTime? NextSetAtUtc = null,
    int? WeeklyGoal = null)
{
    /// <summary>Breaks of any mode, ascending, neither overlapping nor touching (<see cref="TrainingBreaks"/>).</summary>
    public IReadOnlyList<TrainingScheduleBreakValues> Breaks { get; init; } = [];

    /// <summary>Earlier weekly goals, ascending (<see cref="WeekStreak"/>); kept in every mode.</summary>
    public IReadOnlyList<TrainingScheduleGoalPeriodValues> GoalHistory { get; init; } = [];
}

/// <summary>Training days of the local week (Monday through today) against the weekly goal of a sequence.</summary>
public sealed record ScheduleWeekProgress(int Done, int Goal, DateOnly WeekStart);

/// <summary>From <paramref name="FromDate"/> on the cycle lies <paramref name="Days"/> days later; the freed days are paused.</summary>
public sealed record ScheduleShiftInput(DateOnly FromDate, int Days)
{
    public bool Pauses(DateOnly date) => date >= FromDate && date < FromDate.AddDays(Days);
}

/// <summary>Moves (or, without <paramref name="MovedToDate"/>, skips) the workout of one plan planned on one day.</summary>
public sealed record ScheduleExceptionInput(DateOnly Date, Guid PlanId, DateOnly? MovedToDate)
{
    public bool IsSkip => MovedToDate is null;
}

/// <summary>A plan of the user, archived ones included: a slot with an archived or unknown plan is a rest day.</summary>
public sealed record SchedulePlanInput(Guid PlanId, string Name, bool IsArchived);

/// <summary>A strength workout; only finished, not deleted workouts count for the local day of their start.</summary>
public sealed record ScheduleWorkoutInput(
    Guid WorkoutId,
    DateTime StartedAtUtc,
    DateTime? EndedAtUtc,
    DateTime? DeletedAtUtc,
    Guid? SourcePlanId);

/// <summary>
/// A plan without exercises completed by its cardio sessions alone (#1186), carried by the session that completed it; it
/// counts for the local day of the session's start.
/// </summary>
public sealed record ScheduleCardioCompletion(Guid SessionId, Guid PlanId, DateTime StartedAtUtc, DateTime EndedAtUtc);

/// <summary>What the rhythm itself plans for a day, before exceptions.</summary>
public enum ScheduleBaseKind
{
    /// <summary>No rhythm, before its valid-from day or without usable slots.</summary>
    None,

    /// <summary>Rest day, also for a slot whose plan is archived or unknown.</summary>
    Rest,

    /// <summary>Freed by shifting the cycle; not a break of the user (<see cref="ScheduleDay.IsBreak"/>).</summary>
    Paused,

    /// <summary>An active plan is planned.</summary>
    Training,
}

/// <summary>Status of a planned workout on its day.</summary>
public enum ScheduledTrainingStatus
{
    /// <summary>Today or later and not done yet.</summary>
    Planned,

    /// <summary>A finished workout from this plan was started that day, or its cardio alone completed it.</summary>
    Done,

    /// <summary>In the past, no workout was finished that day.</summary>
    Missed,

    /// <summary>In the past, a workout from another plan was finished that day.</summary>
    InsteadOf,

    /// <summary>Only this workout lies on another day.</summary>
    Moved,

    /// <summary>This workout is dropped.</summary>
    Skipped,

    /// <summary>Would be planned or missed, but its day lies in a break ("Pause").</summary>
    OnBreak,
}

/// <summary>A planned workout on a day.</summary>
/// <param name="Date">Day on which the workout is shown.</param>
/// <param name="OriginDate">Day on which the rhythm plans it; differs from <paramref name="Date"/> for moved-in workouts.</param>
/// <param name="MovedToDate">Target of a move for <see cref="ScheduledTrainingStatus.Moved"/>.</param>
/// <param name="CompletedBy">Finished workouts from this plan started that day.</param>
/// <param name="CompletedByCardio">Cardio sessions that completed this plan without exercises that day.</param>
/// <param name="Instead">For <see cref="ScheduledTrainingStatus.InsteadOf"/>: the workouts finished instead.</param>
public sealed record ScheduledTraining(
    Guid PlanId,
    string PlanName,
    DateOnly Date,
    DateOnly OriginDate,
    ScheduledTrainingStatus Status,
    DateOnly? MovedToDate,
    IReadOnlyList<Guid> CompletedBy,
    IReadOnlyList<Guid> CompletedByCardio,
    IReadOnlyList<Guid> Instead)
{
    /// <summary>Moved here from another day by an exception.</summary>
    public bool IsMovedIn => OriginDate != Date;

    /// <summary>Planned and not done yet.</summary>
    public bool IsOpen => Status == ScheduledTrainingStatus.Planned;
}

/// <summary>A day of the projection with the workout the rhythm plans (moved or skipped included) and the moved-in ones.</summary>
/// <param name="SlotIndex">Slot of the rhythm that day; null without rhythm and on paused days.</param>
/// <param name="ArchivedPlanId">Plan of the slot that is archived or unknown and therefore counts as rest day.</param>
public sealed record ScheduleDay(
    DateOnly Date,
    ScheduleBaseKind BaseKind,
    int? SlotIndex,
    Guid? ArchivedPlanId,
    IReadOnlyList<ScheduledTraining> Trainings)
{
    /// <summary>The day lies in a break of the user; also without a planned workout and in a sequence.</summary>
    public bool IsBreak { get; init; }

    /// <summary>Workouts that are actually due or done that day (not moved away, skipped or dropped by a break).</summary>
    public ScheduledTraining[] EffectiveTrainings() => Trainings.Where(IsDue).ToArray();

    private static bool IsDue(ScheduledTraining training) =>
        training.Status is not
            (ScheduledTrainingStatus.Moved or ScheduledTrainingStatus.Skipped or ScheduledTrainingStatus.OnBreak);

    /// <summary>No workout is due: rest day, paused, on a break, or everything moved away.</summary>
    public bool IsFree => !Trainings.Any(IsDue);
}

/// <summary>
/// Port of the app's training schedule projection (<c>TrainingScheduleProjection</c> in training_schedule.dart); the
/// rules are in contracts/fixtures/training-schedule.json. Pure and deterministic: rhythm, plans, workouts and today are
/// passed in, workouts count for the local day of their start in <c>timeZone</c>.
/// </summary>
public sealed class TrainingScheduleProjection
{
    /// <summary>How far <see cref="NextPlannedAfter"/> looks ahead by default, as in the app.</summary>
    public const int DefaultHorizonDays = 60;

    private readonly Dictionary<Guid, SchedulePlanInput> plans;
    private readonly Dictionary<DateOnly, List<ScheduleWorkoutInput>> finishedByDay;
    private readonly List<ScheduleWorkoutInput> allFinished;
    private readonly ILookup<DateOnly, ScheduleCardioCompletion> cardioByDay;

    public TrainingScheduleProjection(
        ScheduleProjectionInput? schedule,
        IEnumerable<SchedulePlanInput> plans,
        IEnumerable<ScheduleWorkoutInput> workouts,
        DateOnly today,
        TimeZoneInfo timeZone,
        IEnumerable<ScheduleCardioCompletion>? cardioCompletions = null)
    {
        ArgumentNullException.ThrowIfNull(plans);
        ArgumentNullException.ThrowIfNull(workouts);
        ArgumentNullException.ThrowIfNull(timeZone);
        Schedule = schedule;
        Today = today;
        this.plans = [];
        foreach (SchedulePlanInput plan in plans) this.plans[plan.PlanId] = plan;
        cardioByDay = (cardioCompletions ?? []).ToLookup(item => LocalDays.DateOf(item.StartedAtUtc, timeZone));
        finishedByDay = [];
        allFinished = [];
        foreach (ScheduleWorkoutInput workout in workouts)
        {
            if (workout.EndedAtUtc is null || workout.DeletedAtUtc is not null) continue;
            allFinished.Add(workout);
            DateOnly day = LocalDays.DateOf(workout.StartedAtUtc, timeZone);
            if (!finishedByDay.TryGetValue(day, out List<ScheduleWorkoutInput>? list))
            {
                list = [];
                finishedByDay[day] = list;
            }
            list.Add(workout);
        }
    }

    /// <summary>Null without rhythm; then every day is <see cref="ScheduleBaseKind.None"/>.</summary>
    public ScheduleProjectionInput? Schedule { get; }

    public DateOnly Today { get; }

    public bool IsCycle => Schedule?.Mode == TrainingScheduleMode.Cycle;

    public bool IsSequence => Schedule?.Mode == TrainingScheduleMode.Sequence;

    /// <summary>The plan with this ID, archived or not; null when the user has no such plan.</summary>
    public SchedulePlanInput? Plan(Guid planId) => plans.GetValueOrDefault(planId);

    /// <summary>Name of a plan; "Plan" for an unknown one, as in the app.</summary>
    public string PlanName(Guid planId) => plans.GetValueOrDefault(planId)?.Name ?? "Plan";

    /// <summary>Finished, not deleted strength workouts started on <paramref name="date"/>, also without rhythm.</summary>
    public IReadOnlyList<ScheduleWorkoutInput> FinishedOn(DateOnly date) =>
        finishedByDay.TryGetValue(date, out List<ScheduleWorkoutInput>? list) ? list : [];

    public bool HasFinishedOn(DateOnly date) => FinishedOn(date).Count > 0;

    /// <summary>Active plan the rhythm plans on <paramref name="date"/> without exceptions.</summary>
    public Guid? BasePlanOn(DateOnly date)
    {
        if (Schedule is not { } active) return null;
        RawSlot raw = RawSlotOn(active, date);
        if (raw.Kind != RawSlotKind.Slot) return null;
        Guid? planId = active.SlotPlanIds[raw.Index];
        return IsActivePlan(planId) ? planId : null;
    }

    /// <summary>An exception applies only while its day still plans the same plan.</summary>
    public bool IsEffective(ScheduleExceptionInput exception)
    {
        ArgumentNullException.ThrowIfNull(exception);
        return BasePlanOn(exception.Date) == exception.PlanId;
    }

    /// <summary>Cycle slot of <paramref name="date"/>; null for weekly schedules, paused days and before valid-from.</summary>
    public int? CycleSlotIndexOn(DateOnly date)
    {
        if (Schedule is not { } active || !IsCycle) return null;
        RawSlot raw = RawSlotOn(active, date);
        return raw.Kind == RawSlotKind.Slot ? raw.Index : null;
    }

    /// <summary>
    /// Cycle slot that counts for <paramref name="date"/> as the editor's "today is": on a paused day the slot before
    /// the next day that is not paused. Null for weekly schedules or without slots.
    /// </summary>
    public int? EffectiveCycleIndex(DateOnly date)
    {
        if (Schedule is not { } active || !IsCycle || active.SlotPlanIds.Count == 0) return null;
        for (int offset = 0; offset <= TrainingScheduleValidation.MaximumShiftDays * 2; offset++)
        {
            if (CycleSlotIndexOn(date.AddDays(offset)) is { } index) return Modulo(index - offset, active.SlotPlanIds.Count);
        }
        return null;
    }

    /// <summary>The break that contains <paramref name="date"/>; null outside every break or without a rhythm.</summary>
    public TrainingScheduleBreakValues? BreakOn(DateOnly date) =>
        Schedule is { } active ? TrainingBreaks.On(active.Breaks, date) : null;

    public ScheduleDay Day(DateOnly date)
    {
        if (Schedule is not { } active) return new ScheduleDay(date, ScheduleBaseKind.None, null, null, []);
        BaseSlot slot = BaseOf(active, RawSlotOn(active, date));
        IReadOnlyList<ScheduleWorkoutInput> finished = FinishedOn(date);

        var entries = new List<Entry>();
        if (slot.BasePlan is { } basePlan)
        {
            entries.Add(new Entry(basePlan, date,
                active.Exceptions.FirstOrDefault(item => item.Date == date && item.PlanId == basePlan)));
        }
        foreach (ScheduleExceptionInput exception in active.Exceptions)
        {
            if (exception.MovedToDate == date && exception.Date != date && IsEffective(exception))
            {
                entries.Add(new Entry(exception.PlanId, exception.Date, null));
            }
        }

        // Workouts from planned plans do not count as "instead".
        HashSet<Guid> scheduledPlans = entries.Where(item => item.Exception is null).Select(item => item.PlanId).ToHashSet();
        ScheduleWorkoutInput[] others = finished
            .Where(workout => workout.SourcePlanId is not { } planId || !scheduledPlans.Contains(planId))
            .ToArray();
        return new ScheduleDay(
            date,
            slot.Kind,
            slot.SlotIndex,
            slot.ArchivedPlanId,
            entries.Select(entry => Training(entry, date, finished, others)).ToList())
        {
            IsBreak = BreakOn(date) is not null,
        };
    }

    /// <summary>Days from <paramref name="from"/> through <paramref name="through"/>, inclusive.</summary>
    public IReadOnlyList<ScheduleDay> Days(DateOnly from, DateOnly through)
    {
        var days = new List<ScheduleDay>();
        for (DateOnly date = from; date <= through; date = date.AddDays(1)) days.Add(Day(date));
        return days;
    }

    /// <summary>
    /// Next open workout after <paramref name="after"/> within <paramref name="horizonDays"/> days outside breaks; days in
    /// a break have no open workout and do not count.
    /// </summary>
    public ScheduledTraining? NextPlannedAfter(DateOnly after, int horizonDays = DefaultHorizonDays)
    {
        if (Schedule is null) return null;
        DateOnly date = after;
        for (int searched = 0; searched < horizonDays; searched++)
        {
            if (NextDayOutsideBreaks(date) is not { } next) return null;
            date = next;
            ScheduledTraining? open = Day(date).Trainings.FirstOrDefault(item => item.IsOpen);
            if (open is not null) return open;
        }
        return null;
    }

    /// <summary>First day after <paramref name="date"/> outside every break; null when none is left up to 9999-12-31.</summary>
    private DateOnly? NextDayOutsideBreaks(DateOnly date)
    {
        while (date < DateOnly.MaxValue)
        {
            date = date.AddDays(1);
            if (BreakOn(date) is not { } pause) return date;
            date = pause.Through;
        }
        return null;
    }

    /// <summary>
    /// Day kind without a choice of the user: training day when a strength workout was finished that day or the rhythm
    /// has a workout due or done there (also missed or moved in); otherwise rest day, also without rhythm.
    /// </summary>
    public NutritionDayKind AutomaticDayKind(DateOnly date) => AutomaticDayKind(Day(date));

    /// <summary><see cref="AutomaticDayKind(DateOnly)"/> of a day this projection already computed.</summary>
    public NutritionDayKind AutomaticDayKind(ScheduleDay day)
    {
        ArgumentNullException.ThrowIfNull(day);
        return HasFinishedOn(day.Date) || !day.IsFree ? NutritionDayKind.Training : NutritionDayKind.Rest;
    }

    /// <summary>
    /// Plan due next in a sequence; null for other modes or without an active plan in the list. After the last finished
    /// workout or cardio completion <c>W</c> from a plan of the list comes the next active plan (cyclic); a chosen next plan applies while
    /// it is active and was chosen after <c>W</c>; without <c>W</c> the first active plan. Needs the workout <c>W</c>
    /// among the workouts, however old.
    /// </summary>
    public Guid? NextInSequence()
    {
        if (Schedule is not { Mode: TrainingScheduleMode.Sequence } active) return null;
        Completion? last = LastSequenceCompletion(active);
        if (active.NextPlanId is { } chosen && IsActivePlan(chosen) &&
            (last is null || active.NextSetAtUtc > last.EndedAtUtc))
        {
            return chosen;
        }

        int start = 0;
        if (last is not null)
        {
            start = IndexOfSlot(active, last.PlanId) + 1;
        }
        return FirstActiveFrom(active, start);
    }

    /// <summary>
    /// Days from Monday of the week of <see cref="Today"/> through today with a finished strength workout, against the
    /// weekly goal; null for other modes or without a goal.
    /// </summary>
    public ScheduleWeekProgress? WeekProgress()
    {
        if (Schedule is not { Mode: TrainingScheduleMode.Sequence, WeeklyGoal: { } goal }) return null;
        DateOnly weekStart = WeekStreak.MondayOf(Today);
        int done = 0;
        for (DateOnly date = weekStart; date <= Today; date = date.AddDays(1))
        {
            if (HasFinishedOn(date)) done++;
        }
        return new ScheduleWeekProgress(done, goal, weekStart);
    }

    /// <summary>Latest completion of a plan of the list (archived included); ties go to the larger ID.</summary>
    private Completion? LastSequenceCompletion(ScheduleProjectionInput active)
    {
        HashSet<Guid> listed = active.SlotPlanIds.OfType<Guid>().ToHashSet();
        IEnumerable<Completion> workouts = allFinished
            .Where(workout => workout.SourcePlanId is not null)
            .Select(workout => new Completion(workout.WorkoutId, workout.SourcePlanId!.Value, workout.EndedAtUtc!.Value));
        IEnumerable<Completion> cardio = cardioByDay
            .SelectMany(day => day)
            .Select(item => new Completion(item.SessionId, item.PlanId, item.EndedAtUtc));
        // On the same end the larger ID as lower-case text, as in the app.
        return workouts.Concat(cardio)
            .Where(item => listed.Contains(item.PlanId))
            .OrderBy(item => item.EndedAtUtc)
            .ThenBy(item => item.Id.ToString(), StringComparer.Ordinal)
            .LastOrDefault();
    }

    private static int IndexOfSlot(ScheduleProjectionInput active, Guid? planId)
    {
        for (int index = 0; index < active.SlotPlanIds.Count; index++)
        {
            if (active.SlotPlanIds[index] == planId) return index;
        }
        return -1;
    }

    /// <summary>First active plan from slot <paramref name="start"/> on, wrapping around; null without one.</summary>
    private Guid? FirstActiveFrom(ScheduleProjectionInput active, int start)
    {
        int count = active.SlotPlanIds.Count;
        for (int offset = 0; offset < count; offset++)
        {
            Guid? planId = active.SlotPlanIds[(start + offset) % count];
            if (IsActivePlan(planId)) return planId;
        }
        return null;
    }

    private ScheduledTraining Training(
        Entry entry,
        DateOnly date,
        IReadOnlyList<ScheduleWorkoutInput> finished,
        ScheduleWorkoutInput[] others)
    {
        string name = PlanName(entry.PlanId);
        if (entry.Exception is { } exception)
        {
            return new ScheduledTraining(
                entry.PlanId,
                name,
                date,
                entry.Origin,
                exception.IsSkip ? ScheduledTrainingStatus.Skipped : ScheduledTrainingStatus.Moved,
                exception.MovedToDate,
                [],
                [],
                []);
        }

        Guid[] completed = finished.Where(workout => workout.SourcePlanId == entry.PlanId).Select(workout => workout.WorkoutId).ToArray();
        Guid[] completedByCardio = cardioByDay[date].Where(item => item.PlanId == entry.PlanId).Select(item => item.SessionId).ToArray();
        ScheduledTrainingStatus status;
        if (completed.Length + completedByCardio.Length > 0) status = ScheduledTrainingStatus.Done;
        else if (date < Today && others.Length > 0) status = ScheduledTrainingStatus.InsteadOf;
        else if (BreakOn(date) is not null) status = ScheduledTrainingStatus.OnBreak;
        else if (date >= Today) status = ScheduledTrainingStatus.Planned;
        else status = ScheduledTrainingStatus.Missed;
        return new ScheduledTraining(
            entry.PlanId,
            name,
            date,
            entry.Origin,
            status,
            null,
            completed,
            completedByCardio,
            status == ScheduledTrainingStatus.InsteadOf ? others.Select(workout => workout.WorkoutId).ToArray() : []);
    }

    /// <summary>A known plan that is not archived; slots with any other plan are rest days.</summary>
    public bool IsActivePlan(Guid? planId) =>
        planId is { } id && plans.TryGetValue(id, out SchedulePlanInput? plan) && !plan.IsArchived;

    private BaseSlot BaseOf(ScheduleProjectionInput active, RawSlot raw)
    {
        switch (raw.Kind)
        {
            case RawSlotKind.Slot:
                Guid? planId = active.SlotPlanIds[raw.Index];
                return IsActivePlan(planId)
                    ? new BaseSlot(ScheduleBaseKind.Training, raw.Index, null, planId)
                    : new BaseSlot(ScheduleBaseKind.Rest, raw.Index, planId, null);
            case RawSlotKind.Paused:
                return new BaseSlot(ScheduleBaseKind.Paused, null, null, null);
            default:
                return new BaseSlot(ScheduleBaseKind.None, null, null, null);
        }
    }

    private static RawSlot RawSlotOn(ScheduleProjectionInput active, DateOnly date)
    {
        int count = active.SlotPlanIds.Count;
        // A sequence plans no day: every day behaves as without rhythm.
        if (active.Mode == TrainingScheduleMode.Sequence || date < active.ValidFrom || count == 0) return RawSlot.None;
        if (active.Mode == TrainingScheduleMode.Weekly)
        {
            // Position 0 is Monday.
            return count == TrainingScheduleValidation.WeeklySlots ? new RawSlot(RawSlotKind.Slot, ((int)date.DayOfWeek + 6) % 7) : RawSlot.None;
        }

        if (active.AnchorDate is not { } anchor) return RawSlot.None;
        int shifted = 0;
        foreach (ScheduleShiftInput shift in active.Shifts)
        {
            if (shift.FromDate > date) continue;
            if (shift.Pauses(date)) return new RawSlot(RawSlotKind.Paused, 0);
            shifted += shift.Days;
        }
        return new RawSlot(RawSlotKind.Slot, Modulo(date.DayNumber - anchor.DayNumber - shifted, count));
    }

    /// <summary>Never negative for a positive divisor, like Dart's <c>%</c>, also before the anchor.</summary>
    private static int Modulo(int value, int divisor) => ((value % divisor) + divisor) % divisor;

    private enum RawSlotKind
    {
        None,
        Paused,
        Slot,
    }

    private readonly record struct RawSlot(RawSlotKind Kind, int Index)
    {
        public static RawSlot None => new(RawSlotKind.None, 0);
    }

    private readonly record struct BaseSlot(ScheduleBaseKind Kind, int? SlotIndex, Guid? ArchivedPlanId, Guid? BasePlan);

    /// <summary>Completion of a plan of a sequence by a workout or by its cardio alone.</summary>
    private sealed record Completion(Guid Id, Guid PlanId, DateTime EndedAtUtc);

    private readonly record struct Entry(Guid PlanId, DateOnly Origin, ScheduleExceptionInput? Exception);
}
