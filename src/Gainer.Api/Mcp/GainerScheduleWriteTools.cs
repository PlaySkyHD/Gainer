using System.ComponentModel;
using Gainer.Core.Connectors;
using Gainer.Core.Security;
using Gainer.Core.Training;
using ModelContextProtocol;
using ModelContextProtocol.Protocol;
using ModelContextProtocol.Server;

namespace Gainer.Api.Mcp;

/// <summary>
/// Sets, shifts and deletes the training rhythm and moves single planned workouts, with the rules of the app's
/// schedule editor and day actions.
/// </summary>
[McpServerToolType]
public sealed class GainerScheduleWriteTools(
    IConnectorWriter writer,
    ITrainingPlanQueries plans,
    ITrainingScheduleQueries schedules,
    ConnectorConfirmations confirmations,
    ConnectorWriteDeduplicator deduplicator,
    IUserContext userContext,
    TimeProvider timeProvider)
{
    /// <summary>Days before today whose planned workouts may still be caught up, as in the app.</summary>
    private const int CatchUpDays = 7;

    /// <summary>Days ahead a day action may concern; the app's projection looks as far ahead.</summary>
    private const int DaysAhead = TrainingScheduleProjection.DefaultHorizonDays;

    [McpServerTool(Name = "save_training_schedule", Title = "Trainingsrhythmus speichern", ReadOnly = false,
        Destructive = true, Idempotent = false, OpenWorld = false, UseStructuredContent = true)]
    [Description("Creates or replaces the training rhythm, as the app's schedule editor does. Cycle: the slots " +
        "repeat in order (1 to 28 days); Weekly: seven slots, Monday first. A slot is a plan (planId or planName of " +
        "an active plan; an archived one only where the current rhythm already has it) or a rest day (both empty); at " +
        "least one slot needs an active plan. Nothing is planned " +
        "before startDate; in a cycle startSlot is the slot on startDate. A new rhythm drops all shifts and moved or " +
        "skipped workouts of the old one; the same rhythm again changes nothing." + TrainingWrites.ConfirmHint)]
    public async Task<WriteResult<TrainingScheduleWriteResult>> SaveTrainingSchedule(
        RequestContext<CallToolRequestParams> request,
        [Description("Cycle or Weekly.")] string mode,
        [Description("The slots in order: a plan or a rest day.")] IReadOnlyList<ScheduleSlotInput> slots,
        [Description("First day of the rhythm (YYYY-MM-DD), today to 7 days ahead; default today.")] DateOnly? startDate = null,
        [Description("Cycle only: 0-based index of the slot that lies on startDate; default 0.")] int startSlot = 0,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(slots);
        TrainingScheduleMode parsed = Mode(mode);
        DateOnly today = McpDates.Today(timeProvider);
        DateOnly start = startDate ?? today;
        if (start < today || start > today.AddDays(McpWrites.MaximumDaysAhead))
        {
            throw new McpException($"startDate must lie between today and {McpWrites.MaximumDaysAhead} days ahead.");
        }

        IReadOnlyList<TrainingPlanDetail> all = await plans.ListAsync(includeArchived: true, cancellationToken);
        StoredTrainingSchedule? stored = await schedules.GetStoredAsync(cancellationToken);
        TrainingScheduleSnapshot? live = stored is { IsDeleted: false } ? stored.Schedule : null;
        Guid?[] planIds = SlotPlans(parsed, slots, startSlot, all, live);
        if (live is not null && SameRhythm(live, parsed, planIds, start, startSlot, today))
        {
            return new WriteResult<TrainingScheduleWriteResult>(WriteStatus.Unchanged, "Der Rhythmus war schon so festgelegt.");
        }

        var values = new TrainingScheduleValues(
            stored?.Schedule.ScheduleId ?? Guid.NewGuid(),
            TrainingScheduleModes.ToWireValue(parsed),
            parsed == TrainingScheduleMode.Cycle ? start.AddDays(-startSlot) : null,
            start,
            planIds.Select(id => new TrainingScheduleSlotValues(id)).ToArray(),
            [],
            []);
        if (live is not null)
        {
            string question = $"Trainingsrhythmus ersetzen durch {Rhythm(parsed, planIds, all)} ab {McpWrites.Date(start)}" +
                (parsed == TrainingScheduleMode.Cycle ? $", an diesem Tag {SlotName(planIds[startSlot], all)}" : string.Empty) +
                "? Verschiebungen und verlegte oder übersprungene Trainings des bisherigen Rhythmus entfallen.";
            string operation = string.Join('|', live.ScheduleId, live.Version, values.Mode, values.AnchorDate, values.ValidFrom,
                string.Join(',', planIds));
            if (confirmations.Check<TrainingScheduleWriteResult>(request, UserId(), operation, question, confirmationToken) is { } pending)
            {
                return pending;
            }
        }

        return await TrainingWrites.RunAsync(writer, async (session, token) =>
        {
            StoredTrainingSchedule? current = await schedules.GetStoredAsync(token);
            if (current?.Schedule.Version != stored?.Schedule.Version)
            {
                throw new McpException(TrainingWrites.ChangedSinceConfirmation);
            }

            await session.SaveTrainingScheduleAsync(stored?.Schedule.Version ?? 0, values, token);
            return await DoneAsync($"Trainingsrhythmus gespeichert: {Rhythm(parsed, planIds, all)} ab {McpWrites.Date(start)}.",
                start, start, WriteStatus.Done, token);
        }, cancellationToken);
    }

    [McpServerTool(Name = "reschedule_workout", Title = "Training verlegen", ReadOnly = false, Destructive = false,
        Idempotent = true, OpenWorld = false, UseStructuredContent = true)]
    [Description("Moves, skips or restores one workout of the training rhythm, like the day actions in the app; the " +
        "rhythm itself stays. Name the day the workout is shown on in get_training_schedule (and the plan when several " +
        "lie there). Move: to toDate (today or later, at most 31 days from the day the rhythm plans it), for a workout " +
        "planned today or later, a missed one of the last 7 days, or one already moved or skipped. Skip: drops a " +
        "workout planned today or later. Restore: undoes a move or skip that still lies today or later (or a moved-in " +
        "workout not done yet). Done workouts cannot be rescheduled." + TrainingWrites.WriteHint)]
    public async Task<WriteResult<TrainingScheduleWriteResult>> RescheduleWorkout(
        [Description("Move, Skip or Restore.")] string action,
        [Description("Local day the workout is shown on (YYYY-MM-DD), 7 days back to 60 days ahead.")] DateOnly date,
        [Description("Plan of the workout; needed when several workouts lie on that day.")] Guid? planId = null,
        [Description("Plan name instead of planId.")] string? planName = null,
        [Description("Move only: the new day (YYYY-MM-DD).")] DateOnly? toDate = null,
        CancellationToken cancellationToken = default)
    {
        RescheduleAction parsed = action?.Trim().ToLowerInvariant() switch
        {
            "move" => RescheduleAction.Move,
            "skip" => RescheduleAction.Skip,
            "restore" => RescheduleAction.Restore,
            _ => throw new McpException("action must be Move, Skip or Restore."),
        };
        DateOnly today = McpDates.Today(timeProvider);
        EnsureDayAction(date, today, nameof(date));
        if (parsed == RescheduleAction.Move && toDate is null)
        {
            throw new McpException("Move needs toDate.");
        }

        return await TrainingWrites.RunAsync(writer, async (session, token) =>
        {
            TrainingScheduleSnapshot live = await LiveAsync(token);
            TrainingScheduleProjection projection = await schedules.ProjectionAsync(date, date, today, McpDates.TimeZone, token);
            ScheduledTraining training = Training(projection.Day(date), planId, planName);
            TrainingScheduleExceptionValues? exception = Rescheduled(training, parsed, toDate, today);
            bool Concerns(TrainingScheduleExceptionValues item) => item.Date == training.OriginDate && item.PlanId == training.PlanId;
            DateOnly first = Min(date, training.OriginDate, toDate);
            DateOnly last = Max(date, training.OriginDate, toDate);
            if (live.Exceptions.Where(Concerns).SequenceEqual(exception is null ? [] : [exception]))
            {
                return await DoneAsync("Das Training war schon so eingeplant.", first, last, WriteStatus.Unchanged, token);
            }

            // As in the app: the workout's exception is replaced and goes to the end.
            List<TrainingScheduleExceptionValues> exceptions = live.Exceptions.Where(item => !Concerns(item)).ToList();
            if (exception is not null) exceptions.Add(exception);
            await session.SaveTrainingScheduleAsync(live.Version, Values(live) with { Exceptions = exceptions }, token);
            string what = $"„{training.PlanName}“ vom {McpWrites.Date(training.OriginDate)}";
            string summary = exception switch
            {
                null => $"{what} steht wieder an seinem Tag.",
                { MovedToDate: { } target } => $"{what} auf den {McpWrites.Date(target)} verlegt.",
                _ => $"{what} übersprungen.",
            };
            return await DoneAsync(summary, first, last, WriteStatus.Done, token);
        }, cancellationToken);
    }

    [McpServerTool(Name = "shift_training_schedule", Title = "Rhythmus verschieben", ReadOnly = false,
        Destructive = false, Idempotent = false, OpenWorld = false, UseStructuredContent = true)]
    [Description("Shifts a cycle rhythm from a day on by 1 to 31 days, like \"Rhythmus verschieben\" in the app: the " +
        "days in between become pause days and every later workout moves back. A second shift from the same day adds " +
        "up (at most 31 days). Only a Cycle can be shifted. A repeated identical call within 2 minutes returns the first " +
        "result marked AlreadyDone; pass again=true only when the user wants to shift twice." + TrainingWrites.WriteHint)]
    public async Task<WriteResult<TrainingScheduleWriteResult>> ShiftTrainingSchedule(
        RequestContext<CallToolRequestParams> request,
        [Description("First day that moves (YYYY-MM-DD), 7 days back to 60 days ahead.")] DateOnly fromDate,
        [Description("Days, 1 to 31.")] int days,
        [Description("True to shift again although an identical call was saved less than 2 minutes ago.")] bool again = false,
        CancellationToken cancellationToken = default)
    {
        DateOnly today = McpDates.Today(timeProvider);
        EnsureDayAction(fromDate, today, nameof(fromDate));
        if (days is < TrainingScheduleValidation.MinimumShiftDays or > TrainingScheduleValidation.MaximumShiftDays)
        {
            throw new McpException("days must be between 1 and 31.");
        }

        string arguments = string.Join('|', McpWrites.Date(fromDate), days);
        return await deduplicator.RunOnceAsync(request.User, "shift_training_schedule", arguments, again, () =>
            TrainingWrites.RunAsync(writer, async (session, token) =>
            {
                TrainingScheduleSnapshot live = await LiveAsync(token);
                if (live.Mode != TrainingScheduleModes.Cycle)
                {
                    throw new McpException("Only a cycle can be shifted; a weekly rhythm has fixed days.");
                }

                if (fromDate < live.ValidFrom)
                {
                    throw new McpException("fromDate lies before the rhythm starts.");
                }

                int total = days + live.Shifts.Where(shift => shift.FromDate == fromDate).Sum(shift => shift.Days);
                if (total > TrainingScheduleValidation.MaximumShiftDays)
                {
                    throw new McpException("The rhythm can be shifted by at most 31 days from one day.");
                }

                TrainingScheduleShiftValues[] shifts = live.Shifts
                    .Where(shift => shift.FromDate != fromDate)
                    .Append(new TrainingScheduleShiftValues(fromDate, total))
                    .OrderBy(shift => shift.FromDate)
                    .ToArray();
                await session.SaveTrainingScheduleAsync(live.Version, Values(live) with { Shifts = shifts }, token);
                string unit = days == 1 ? "Tag" : "Tage";
                return await DoneAsync($"Rhythmus ab {McpWrites.Date(fromDate)} um {days} {unit} verschoben.",
                    fromDate, fromDate.AddDays(total), WriteStatus.Done, token);
            }, cancellationToken), cancellationToken);
    }

    [McpServerTool(Name = "delete_training_schedule", Title = "Trainingsrhythmus löschen", ReadOnly = false,
        Destructive = true, Idempotent = false, OpenWorld = false, UseStructuredContent = true)]
    [Description("Deletes the training rhythm, as in the app; plans and logged workouts stay." + TrainingWrites.ConfirmHint)]
    public async Task<WriteResult<TrainingScheduleWriteResult>> DeleteTrainingSchedule(
        RequestContext<CallToolRequestParams> request,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        CancellationToken cancellationToken = default)
    {
        StoredTrainingSchedule? stored = await schedules.GetStoredAsync(cancellationToken);
        if (stored is not { IsDeleted: false, Schedule: var live })
        {
            return new WriteResult<TrainingScheduleWriteResult>(WriteStatus.Unchanged, "Es gibt keinen Trainingsrhythmus.");
        }

        if (confirmations.Check<TrainingScheduleWriteResult>(request, UserId(), $"{live.ScheduleId}|{live.Version}",
            "Trainingsrhythmus löschen? Pläne und Trainings bleiben erhalten.", confirmationToken) is { } pending)
        {
            return pending;
        }

        return await TrainingWrites.RunAsync(writer, async (session, token) =>
        {
            StoredTrainingSchedule? current = await schedules.GetStoredAsync(token);
            if (current is not { IsDeleted: false } || current.Schedule.Version != live.Version)
            {
                throw new McpException(TrainingWrites.ChangedSinceConfirmation);
            }

            await session.DeleteTrainingScheduleAsync(live.ScheduleId, live.Version, token);
            return new WriteResult<TrainingScheduleWriteResult>(WriteStatus.Done, "Trainingsrhythmus gelöscht.",
                Result: new TrainingScheduleWriteResult(null, []));
        }, cancellationToken);
    }

    /// <summary>The rhythm and the days from <paramref name="from"/> through <paramref name="through"/> after the write.</summary>
    private async Task<WriteResult<TrainingScheduleWriteResult>> DoneAsync(
        string summary,
        DateOnly from,
        DateOnly through,
        WriteStatus status,
        CancellationToken cancellationToken)
    {
        DateOnly today = McpDates.Today(timeProvider);
        TrainingScheduleProjection projection = await schedules.ProjectionAsync(
            from, through, today, McpDates.TimeZone, cancellationToken);
        return new WriteResult<TrainingScheduleWriteResult>(status, summary, Result: new TrainingScheduleWriteResult(
            projection.Schedule is { } schedule ? GainerScheduleTools.Rhythm(projection, schedule) : null,
            projection.Days(from, through).Select(day => GainerScheduleTools.Day(projection, day)).ToList()));
    }

    private async Task<TrainingScheduleSnapshot> LiveAsync(CancellationToken cancellationToken) =>
        await schedules.GetStoredAsync(cancellationToken) is { IsDeleted: false } stored
            ? stored.Schedule
            : throw new McpException("The user has no training rhythm; save_training_schedule creates one.");

    /// <summary>
    /// The exception after the action, as the app's day actions set it; null removes the exception of the workout.
    /// </summary>
    private static TrainingScheduleExceptionValues? Rescheduled(
        ScheduledTraining training,
        RescheduleAction action,
        DateOnly? toDate,
        DateOnly today)
    {
        if (training.Status is ScheduledTrainingStatus.Done or ScheduledTrainingStatus.InsteadOf)
        {
            throw new McpException("A workout was already done that day; it cannot be rescheduled.");
        }

        return action switch
        {
            RescheduleAction.Move => Moved(training, toDate!.Value, today),
            RescheduleAction.Skip => Skipped(training, today),
            _ => Restored(training, today),
        };
    }

    private static TrainingScheduleExceptionValues? Moved(ScheduledTraining training, DateOnly target, DateOnly today)
    {
        bool movable = training.Status switch
        {
            ScheduledTrainingStatus.Planned => true,
            ScheduledTrainingStatus.Missed => training.Date >= today.AddDays(-CatchUpDays),
            ScheduledTrainingStatus.Skipped => training.Date >= today,
            _ => training.MovedToDate >= today,
        };
        if (!movable)
        {
            throw new McpException("This workout lies too far in the past to move it.");
        }

        if (target < today)
        {
            throw new McpException("toDate must be today or later.");
        }

        if (target == training.OriginDate) return null;
        if (Math.Abs(target.DayNumber - training.OriginDate.DayNumber) > TrainingScheduleValidation.MaximumMoveDays)
        {
            throw new McpException("A workout can be moved at most 31 days from the day the rhythm plans it.");
        }

        return new TrainingScheduleExceptionValues(training.OriginDate, training.PlanId, target);
    }

    private static TrainingScheduleExceptionValues Skipped(ScheduledTraining training, DateOnly today)
    {
        bool skippable = training.Status switch
        {
            ScheduledTrainingStatus.Planned or ScheduledTrainingStatus.Skipped => training.Date >= today,
            ScheduledTrainingStatus.Moved => training.MovedToDate >= today,
            _ => false,
        };
        return skippable
            ? new TrainingScheduleExceptionValues(training.OriginDate, training.PlanId, null)
            : throw new McpException("Only a workout planned today or later can be skipped.");
    }

    private static TrainingScheduleExceptionValues? Restored(ScheduledTraining training, DateOnly today)
    {
        bool restorable = training.Status switch
        {
            ScheduledTrainingStatus.Skipped => training.Date >= today,
            ScheduledTrainingStatus.Moved => training.MovedToDate >= today,
            _ => training.IsMovedIn,
        };
        return restorable
            ? null
            : throw new McpException("This workout is neither moved nor skipped in a way that can still be undone.");
    }

    private static ScheduledTraining Training(ScheduleDay day, Guid? planId, string? planName)
    {
        string name = planName?.Trim() ?? string.Empty;
        ScheduledTraining[] matches = day.Trainings
            .Where(training => planId is { } id
                ? training.PlanId == id
                : name.Length == 0 || string.Equals(training.PlanName.Trim(), name, StringComparison.OrdinalIgnoreCase))
            .ToArray();
        return matches.Length switch
        {
            1 => matches[0],
            0 => throw new McpException("No workout of the rhythm lies on this day" +
                (planId is null && name.Length == 0 ? "." : " for this plan.") + " get_training_schedule shows the days."),
            _ => throw new McpException("Several workouts lie on this day: " +
                string.Join("; ", matches.Select(training => $"{training.PlanName} (planId {training.PlanId})")) + ". Pass planId."),
        };
    }

    private static Guid?[] SlotPlans(
        TrainingScheduleMode mode,
        IReadOnlyList<ScheduleSlotInput> slots,
        int startSlot,
        IReadOnlyList<TrainingPlanDetail> plans,
        TrainingScheduleSnapshot? live)
    {
        if (mode == TrainingScheduleMode.Weekly && slots.Count != TrainingScheduleValidation.WeeklySlots)
        {
            throw new McpException("A weekly rhythm needs exactly seven slots, Monday first.");
        }

        if (slots.Count is < TrainingScheduleValidation.MinimumCycleSlots or > TrainingScheduleValidation.MaximumCycleSlots)
        {
            throw new McpException("A cycle has 1 to 28 slots.");
        }

        if (mode == TrainingScheduleMode.Cycle && (startSlot < 0 || startSlot >= slots.Count))
        {
            throw new McpException("startSlot must be the index of one of the slots.");
        }

        // An archived plan is a rest day; it may only stay where the rhythm already has it, as in the app's editor.
        HashSet<Guid> kept = (live?.Slots ?? []).Select(slot => slot.PlanId).OfType<Guid>().ToHashSet();
        Guid?[] planIds = slots.Select((slot, index) => SlotPlan(slot, $"slots[{index}]", plans, kept)).ToArray();
        HashSet<Guid> active = plans.Where(plan => !plan.Plan.IsArchived).Select(plan => plan.Plan.PlanId).ToHashSet();
        return planIds.Any(id => id is { } value && active.Contains(value))
            ? planIds
            : throw new McpException("At least one slot needs an active plan.");
    }

    /// <summary>The plan of a slot; null for a rest day. Archived plans only where the stored rhythm has them.</summary>
    private static Guid? SlotPlan(ScheduleSlotInput? slot, string field, IReadOnlyList<TrainingPlanDetail> plans, HashSet<Guid> kept)
    {
        if (slot is null || (slot.PlanId is null && string.IsNullOrWhiteSpace(slot.PlanName))) return null;
        TrainingPlanSnapshot plan = TrainingWrites.Plan(plans, slot.PlanId, slot.PlanName, field).Plan;
        return !plan.IsArchived || kept.Contains(plan.PlanId)
            ? plan.PlanId
            : throw new McpException($"{field}: The plan is archived; choose an active plan or a rest day.");
    }

    /// <summary>Same mode and slots, already valid on the start day and in a cycle the same slot on it: nothing to save.</summary>
    private static bool SameRhythm(
        TrainingScheduleSnapshot live,
        TrainingScheduleMode mode,
        Guid?[] planIds,
        DateOnly start,
        int startSlot,
        DateOnly today)
    {
        if (live.Mode != TrainingScheduleModes.ToWireValue(mode) || live.ValidFrom > start ||
            !live.Slots.Select(slot => slot.PlanId).SequenceEqual(planIds))
        {
            return false;
        }

        if (mode == TrainingScheduleMode.Weekly) return true;
        var projection = new TrainingScheduleProjection(Input(live), [], [], today, McpDates.TimeZone);
        return projection.EffectiveCycleIndex(start) == startSlot;
    }

    private static ScheduleProjectionInput Input(TrainingScheduleSnapshot schedule) => new(
        TrainingScheduleModes.Parse(schedule.Mode),
        schedule.AnchorDate,
        schedule.ValidFrom,
        schedule.Slots.Select(slot => slot.PlanId).ToArray(),
        schedule.Shifts.Select(shift => new ScheduleShiftInput(shift.FromDate, shift.Days)).ToArray(),
        schedule.Exceptions.Select(item => new ScheduleExceptionInput(item.Date, item.PlanId, item.MovedToDate)).ToArray());

    private static TrainingScheduleValues Values(TrainingScheduleSnapshot schedule) => new(
        schedule.ScheduleId, schedule.Mode, schedule.AnchorDate, schedule.ValidFrom, schedule.Slots, schedule.Shifts,
        schedule.Exceptions);

    private static TrainingScheduleMode Mode(string? mode) => mode?.Trim().ToLowerInvariant() switch
    {
        TrainingScheduleModes.Cycle => TrainingScheduleMode.Cycle,
        TrainingScheduleModes.Weekly => TrainingScheduleMode.Weekly,
        _ => throw new McpException("mode must be Cycle or Weekly."),
    };

    private static string Rhythm(TrainingScheduleMode mode, Guid?[] planIds, IReadOnlyList<TrainingPlanDetail> plans) =>
        (mode == TrainingScheduleMode.Cycle ? $"Zyklus mit {planIds.Length} Tagen" : "feste Wochentage") +
        " (" + string.Join(", ", planIds.Select(id => SlotName(id, plans))) + ")";

    private static string SlotName(Guid? planId, IReadOnlyList<TrainingPlanDetail> plans) =>
        planId is { } id ? plans.Where(plan => plan.Plan.PlanId == id).Select(plan => plan.Plan.Name).SingleOrDefault() ?? "Plan" : "Ruhetag";

    private static void EnsureDayAction(DateOnly date, DateOnly today, string name)
    {
        if (date < today.AddDays(-CatchUpDays) || date > today.AddDays(DaysAhead))
        {
            throw new McpException($"{name} must lie between {CatchUpDays} days ago and {DaysAhead} days ahead.");
        }
    }

    private static DateOnly Min(DateOnly first, DateOnly second, DateOnly? third) =>
        new[] { first, second, third ?? first }.Min();

    private static DateOnly Max(DateOnly first, DateOnly second, DateOnly? third) =>
        new[] { first, second, third ?? first }.Max();

    private Guid UserId() => userContext.UserId ?? throw new McpException("No user.");

    private enum RescheduleAction
    {
        Move,
        Skip,
        Restore,
    }
}

/// <summary>A slot of the rhythm: a plan, or a rest day when both fields are empty.</summary>
public sealed record ScheduleSlotInput(
    [property: Description("ID of the plan from list_training_plans.")] Guid? PlanId = null,
    [property: Description("Name of an active plan when no ID is given.")] string? PlanName = null);

/// <summary>The rhythm after a write (null when deleted) and the projected days the write concerns.</summary>
public sealed record TrainingScheduleWriteResult(ScheduleRhythmResult? Rhythm, IReadOnlyList<ScheduleDayResult> Days);
