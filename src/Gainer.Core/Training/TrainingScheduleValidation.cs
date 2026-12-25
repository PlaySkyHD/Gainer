namespace Gainer.Core.Training;

/// <summary>Checks the shape of a training schedule against the sync contract; plan ownership is checked by the handler.</summary>
public static class TrainingScheduleValidation
{
    public const int MinimumCycleSlots = 1;
    public const int MaximumCycleSlots = 28;
    public const int WeeklySlots = 7;
    public const int MinimumSequencePlans = 1;
    public const int MaximumSequencePlans = 28;
    public const int MinimumWeeklyGoal = 1;
    public const int MaximumWeeklyGoal = 7;
    public const int MinimumShiftDays = 1;
    public const int MaximumShiftDays = 31;
    public const int MaximumShiftsAndExceptions = 1_000;

    /// <summary>Moves go a few days forward or catch up from at most a week back; 31 days in either direction is ample.</summary>
    public const int MaximumMoveDays = 31;

    public static TrainingScheduleValues Normalize(TrainingScheduleValues schedule)
    {
        ArgumentNullException.ThrowIfNull(schedule);
        var errors = new Dictionary<string, string>(StringComparer.Ordinal);
        IReadOnlyList<TrainingScheduleSlotValues> slots = schedule.Slots ?? [];
        IReadOnlyList<TrainingScheduleShiftValues> shifts = schedule.Shifts ?? [];
        IReadOnlyList<TrainingScheduleExceptionValues> exceptions = schedule.Exceptions ?? [];
        if (schedule.Slots is null) errors[nameof(TrainingScheduleValues.Slots)] = "The slots are missing.";
        if (schedule.Shifts is null) errors[nameof(TrainingScheduleValues.Shifts)] = "The shifts are missing.";
        if (schedule.Exceptions is null) errors[nameof(TrainingScheduleValues.Exceptions)] = "The exceptions are missing.";

        if (!TrainingScheduleModes.TryParse(schedule.Mode, out TrainingScheduleMode mode))
        {
            errors[nameof(TrainingScheduleValues.Mode)] = "The mode must be 'cycle', 'weekly' or 'sequence'.";
        }
        else if (mode == TrainingScheduleMode.Cycle)
        {
            ValidateCycle(schedule, slots, errors);
            ValidateNoSequenceFields(schedule, errors);
        }
        else if (mode == TrainingScheduleMode.Weekly)
        {
            ValidateWeekly(schedule, slots, shifts, errors);
            ValidateNoSequenceFields(schedule, errors);
        }
        else
        {
            ValidateSequence(schedule, slots, shifts, exceptions, errors);
        }

        ValidateSlots(slots, errors);
        ValidateShifts(shifts, errors);
        ValidateExceptions(exceptions, errors);
        if (shifts.Count + exceptions.Count > MaximumShiftsAndExceptions)
        {
            errors[nameof(TrainingScheduleValues.Exceptions)] =
                $"Shifts and exceptions together cannot exceed {MaximumShiftsAndExceptions} entries.";
        }

        ValidateBreaks(schedule.Breaks, errors);
        ValidateGoalHistory(schedule.GoalHistory, errors);
        if (errors.Count > 0)
        {
            throw new TrainingScheduleValidationException(errors);
        }
        return schedule with
        {
            Breaks = schedule.Breaks.ToArray(),
            GoalHistory = schedule.GoalHistory.ToArray(),
            Slots = slots.ToArray(),
            Shifts = shifts.ToArray(),
            Exceptions = exceptions.ToArray(),
            NextSetAtUtc = schedule.NextSetAtUtc is { } setAt ? WorkoutValidation.ToUtc(setAt) : null,
        };
    }

    private static void ValidateCycle(
        TrainingScheduleValues schedule,
        IReadOnlyList<TrainingScheduleSlotValues> slots,
        Dictionary<string, string> errors)
    {
        if (slots.Count is < MinimumCycleSlots or > MaximumCycleSlots)
        {
            errors[nameof(TrainingScheduleValues.Slots)] =
                $"A cycle must contain between {MinimumCycleSlots} and {MaximumCycleSlots} slots.";
        }
        if (schedule.AnchorDate is null)
        {
            errors[nameof(TrainingScheduleValues.AnchorDate)] = "A cycle requires an anchor date.";
        }
    }

    private static void ValidateWeekly(
        TrainingScheduleValues schedule,
        IReadOnlyList<TrainingScheduleSlotValues> slots,
        IReadOnlyList<TrainingScheduleShiftValues> shifts,
        Dictionary<string, string> errors)
    {
        if (slots.Count != WeeklySlots)
        {
            errors[nameof(TrainingScheduleValues.Slots)] = "A weekly schedule must contain exactly seven slots, Monday first.";
        }
        if (schedule.AnchorDate is not null)
        {
            errors[nameof(TrainingScheduleValues.AnchorDate)] = "A weekly schedule has no anchor date.";
        }
        if (shifts.Count > 0)
        {
            errors[nameof(TrainingScheduleValues.Shifts)] = "Only a cycle can be shifted.";
        }
    }

    /// <summary>
    /// A sequence orders 1 to 28 distinct plans without rest days, anchor, shifts or exceptions; the pointer to the next
    /// plan names one of them and comes with its time; the weekly goal is 1 to 7 days.
    /// </summary>
    private static void ValidateSequence(
        TrainingScheduleValues schedule,
        IReadOnlyList<TrainingScheduleSlotValues> slots,
        IReadOnlyList<TrainingScheduleShiftValues> shifts,
        IReadOnlyList<TrainingScheduleExceptionValues> exceptions,
        Dictionary<string, string> errors)
    {
        if (slots.Count is < MinimumSequencePlans or > MaximumSequencePlans)
        {
            errors[nameof(TrainingScheduleValues.Slots)] =
                $"A sequence must contain between {MinimumSequencePlans} and {MaximumSequencePlans} plans.";
        }
        else if (slots.Any(item => item?.PlanId is null))
        {
            errors[nameof(TrainingScheduleValues.Slots)] = "Every slot of a sequence must reference a plan.";
        }
        else if (slots.Select(item => item.PlanId).Distinct().Count() != slots.Count)
        {
            errors[nameof(TrainingScheduleValues.Slots)] = "A sequence can contain each plan only once.";
        }
        if (schedule.AnchorDate is not null)
        {
            errors[nameof(TrainingScheduleValues.AnchorDate)] = "A sequence has no anchor date.";
        }
        if (shifts.Count > 0)
        {
            errors[nameof(TrainingScheduleValues.Shifts)] = "Only a cycle can be shifted.";
        }
        if (exceptions.Count > 0)
        {
            errors[nameof(TrainingScheduleValues.Exceptions)] = "A sequence has no dates to move or skip.";
        }
        if ((schedule.NextPlanId is null) != (schedule.NextSetAtUtc is null))
        {
            errors[nameof(TrainingScheduleValues.NextPlanId)] = "The next plan and the time it was set go together.";
        }
        else if (schedule.NextPlanId is { } next && slots.All(item => item?.PlanId != next))
        {
            errors[nameof(TrainingScheduleValues.NextPlanId)] = "The next plan must be one of the sequence.";
        }
        if (schedule.WeeklyGoal is < MinimumWeeklyGoal or > MaximumWeeklyGoal)
        {
            errors[nameof(TrainingScheduleValues.WeeklyGoal)] =
                $"The weekly goal must be between {MinimumWeeklyGoal} and {MaximumWeeklyGoal} days.";
        }
    }

    private static void ValidateNoSequenceFields(TrainingScheduleValues schedule, Dictionary<string, string> errors)
    {
        if (schedule.NextPlanId is not null || schedule.NextSetAtUtc is not null)
        {
            errors[nameof(TrainingScheduleValues.NextPlanId)] = "Only a sequence has a next plan.";
        }
        if (schedule.WeeklyGoal is not null)
        {
            errors[nameof(TrainingScheduleValues.WeeklyGoal)] = "Only a sequence has a weekly goal.";
        }
    }

    /// <summary>Clients join breaks before sending them; stored ones are ascending with at least a day between them.</summary>
    private static void ValidateBreaks(IReadOnlyList<TrainingScheduleBreakValues> breaks, Dictionary<string, string> errors)
    {
        if (breaks.Count > TrainingBreaks.MaximumBreaks)
        {
            errors[nameof(TrainingScheduleValues.Breaks)] = $"At most {TrainingBreaks.MaximumBreaks} breaks can be stored.";
        }
        else if (breaks.Any(item => item is null || item.Through < item.From))
        {
            errors[nameof(TrainingScheduleValues.Breaks)] = "A break must not end before it starts.";
        }
        else if (breaks.Zip(breaks.Skip(1)).Any(pair => pair.Second.From.DayNumber <= pair.First.Through.DayNumber + 1))
        {
            errors[nameof(TrainingScheduleValues.Breaks)] = "Breaks must be ascending and must not overlap or touch.";
        }
    }

    private static void ValidateGoalHistory(
        IReadOnlyList<TrainingScheduleGoalPeriodValues> history,
        Dictionary<string, string> errors)
    {
        if (history.Count > WeekStreak.MaximumGoalHistory)
        {
            errors[nameof(TrainingScheduleValues.GoalHistory)] =
                $"At most {WeekStreak.MaximumGoalHistory} earlier weekly goals can be stored.";
        }
        else if (history.Any(item => item is null || item.ThroughWeek.DayOfWeek != DayOfWeek.Monday ||
                     item.Goal is < MinimumWeeklyGoal or > MaximumWeeklyGoal))
        {
            errors[nameof(TrainingScheduleValues.GoalHistory)] =
                $"An earlier weekly goal needs a Monday and {MinimumWeeklyGoal} to {MaximumWeeklyGoal} days or none.";
        }
        else if (history.Zip(history.Skip(1)).Any(pair => pair.Second.ThroughWeek <= pair.First.ThroughWeek))
        {
            errors[nameof(TrainingScheduleValues.GoalHistory)] = "Earlier weekly goals must be ascending, one per week.";
        }
    }

    private static void ValidateSlots(IReadOnlyList<TrainingScheduleSlotValues> slots, Dictionary<string, string> errors)
    {
        if (errors.ContainsKey(nameof(TrainingScheduleValues.Slots)))
        {
            return;
        }
        if (slots.Any(item => item is null || item.PlanId == Guid.Empty))
        {
            errors[nameof(TrainingScheduleValues.Slots)] = "A slot plan identifier must not be empty.";
        }
        else if (slots.All(item => item.PlanId is null))
        {
            errors[nameof(TrainingScheduleValues.Slots)] = "At least one slot must reference a plan.";
        }
    }

    private static void ValidateShifts(IReadOnlyList<TrainingScheduleShiftValues> shifts, Dictionary<string, string> errors)
    {
        if (errors.ContainsKey(nameof(TrainingScheduleValues.Shifts)))
        {
            return;
        }
        if (shifts.Any(item => item is null || item.Days is < MinimumShiftDays or > MaximumShiftDays))
        {
            errors[nameof(TrainingScheduleValues.Shifts)] =
                $"A shift must move the schedule by {MinimumShiftDays} to {MaximumShiftDays} days.";
        }
        else if (shifts.Select(item => item.FromDate).Distinct().Count() != shifts.Count)
        {
            errors[nameof(TrainingScheduleValues.Shifts)] = "At most one shift can start on each day.";
        }
    }

    private static void ValidateExceptions(
        IReadOnlyList<TrainingScheduleExceptionValues> exceptions,
        Dictionary<string, string> errors)
    {
        if (errors.ContainsKey(nameof(TrainingScheduleValues.Exceptions)))
        {
            return;
        }
        if (exceptions.Any(item => item is null || item.PlanId == Guid.Empty))
        {
            errors[nameof(TrainingScheduleValues.Exceptions)] = "An exception plan identifier must not be empty.";
        }
        else if (exceptions.Select(item => (item.Date, item.PlanId)).Distinct().Count() != exceptions.Count)
        {
            errors[nameof(TrainingScheduleValues.Exceptions)] = "Each plan can have at most one exception per day.";
        }
        else if (exceptions.Any(item => item.MovedToDate is { } target &&
                     (target == item.Date || Math.Abs(target.DayNumber - item.Date.DayNumber) > MaximumMoveDays)))
        {
            errors[nameof(TrainingScheduleValues.Exceptions)] =
                $"A moved workout must land on another day at most {MaximumMoveDays} days away.";
        }
    }
}
