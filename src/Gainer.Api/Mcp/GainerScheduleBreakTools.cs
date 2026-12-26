using System.ComponentModel;
using Gainer.Core.Connectors;
using Gainer.Core.Security;
using Gainer.Core.Training;
using ModelContextProtocol;
using ModelContextProtocol.Protocol;
using ModelContextProtocol.Server;

namespace Gainer.Api.Mcp;

/// <summary>Enters, changes and removes breaks ("Pausen") of the training rhythm, with the rules of the app.</summary>
[McpServerToolType]
public sealed class GainerScheduleBreakTools(
    IConnectorWriter writer,
    ITrainingScheduleQueries schedules,
    ConnectorConfirmations confirmations,
    IUserContext userContext,
    TimeProvider timeProvider)
{
    private const string NoReason = " Never ask for the reason of a break and never store one; Gainer keeps only the days.";

    [McpServerTool(Name = "save_training_break", Title = "Trainingspause speichern", ReadOnly = false,
        Destructive = true, Idempotent = true, OpenWorld = false, UseStructuredContent = true)]
    [Description("Enters a break (\"Pause\" in the app) from one local day through another, both included, in any mode of " +
        "the training rhythm; also for past days or ahead. On its days planned and missed workouts drop out and the phone " +
        "sends no workout reminder; without a finished workout they count as rest days for the nutrition target. The rhythm " +
        "itself does not shift, and a week with a break day does not end the week streak. Overlapping or directly " +
        "following breaks become one. replacesFrom changes the existing break that starts on that day, for example to end " +
        "it earlier. To make a cycle continue where it stopped, use shift_training_schedule instead." + NoReason +
        " A break that touches no existing one is saved at once; otherwise:" + TrainingWrites.ConfirmHint)]
    public async Task<WriteResult<TrainingScheduleWriteResult>> SaveTrainingBreak(
        RequestContext<CallToolRequestParams> request,
        [Description("First day of the break (YYYY-MM-DD), at most 366 days before or after today; to shorten an " +
            "existing break however old, keep its first day.")] DateOnly from,
        [Description("Last day of the break (YYYY-MM-DD), included; at most 366 days in total, except when it shortens an " +
            "existing break.")] DateOnly through,
        [Description("First day of the existing break to change (from in Breaks of get_training_schedule); omit to add one.")] DateOnly? replacesFrom = null,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        CancellationToken cancellationToken = default)
    {
        if (through < from) throw new McpException("through must not lie before from.");
        TrainingScheduleSnapshot live = await LiveAsync(cancellationToken);
        TrainingScheduleBreakValues? replaced = replacesFrom is { } start ? Existing(live, start) : null;
        // Joined and old breaks may lie outside the limits for entering one; shortening them is always possible, as in the app.
        bool shortens = replaced is not null && from == replaced.From && through <= replaced.Through;
        if (!shortens) EnsureLimits(from, through, McpDates.Today(timeProvider));
        TrainingScheduleBreakValues[] kept = live.Breaks.Where(item => item != replaced).ToArray();
        IReadOnlyList<TrainingScheduleBreakValues> breaks = TrainingBreaks.Join([.. kept, new TrainingScheduleBreakValues(from, through)]);
        if (breaks.SequenceEqual(live.Breaks))
        {
            return new WriteResult<TrainingScheduleWriteResult>(WriteStatus.Unchanged, "Die Pause war schon so eingetragen.");
        }

        if (breaks.Count > TrainingBreaks.MaximumBreaks)
        {
            throw new McpException($"At most {TrainingBreaks.MaximumBreaks} breaks can be stored; delete old ones first.");
        }

        TrainingScheduleBreakValues result = TrainingBreaks.On(breaks, from)!;
        bool changesExisting = replaced is not null || breaks.Count <= kept.Length;
        string change = replaced is null
            ? $"Pause mit vorhandenen zusammenfassen: {Period(result)}?"
            : $"Pause {Period(replaced)} ändern auf {Period(result)}?";
        if (changesExisting && confirmations.Check<TrainingScheduleWriteResult>(
                request, UserId(), string.Join('|', live.ScheduleId, live.Version, from, through, replacesFrom), change,
                confirmationToken) is { } pending)
        {
            return pending;
        }

        return await WriteAsync(live, breaks, $"Pause gespeichert: {Period(result)}.", cancellationToken);
    }

    [McpServerTool(Name = "delete_training_break", Title = "Trainingspause löschen", ReadOnly = false,
        Destructive = true, Idempotent = false, OpenWorld = false, UseStructuredContent = true)]
    [Description("Deletes a break (\"Pause\") of the training rhythm: its days follow the rhythm again, so past workouts may " +
        "count as missed and the week streak may change. To end a running break early, change it with save_training_break." +
        TrainingWrites.ConfirmHint)]
    public async Task<WriteResult<TrainingScheduleWriteResult>> DeleteTrainingBreak(
        RequestContext<CallToolRequestParams> request,
        [Description("First day of the break (from in Breaks of get_training_schedule).")] DateOnly from,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        CancellationToken cancellationToken = default)
    {
        TrainingScheduleSnapshot live = await LiveAsync(cancellationToken);
        TrainingScheduleBreakValues removed = Existing(live, from);
        if (confirmations.Check<TrainingScheduleWriteResult>(request, UserId(),
                string.Join('|', live.ScheduleId, live.Version, from), $"Pause {Period(removed)} löschen?", confirmationToken) is { } pending)
        {
            return pending;
        }

        return await WriteAsync(
            live, live.Breaks.Where(item => item != removed).ToArray(), $"Pause {Period(removed)} gelöscht.", cancellationToken);
    }

    private Task<WriteResult<TrainingScheduleWriteResult>> WriteAsync(
        TrainingScheduleSnapshot live,
        IReadOnlyList<TrainingScheduleBreakValues> breaks,
        string summary,
        CancellationToken cancellationToken) =>
        TrainingWrites.RunScheduleAsync(writer, async (session, token) =>
        {
            if ((await LiveAsync(token)).Version != live.Version)
            {
                throw new McpException(TrainingWrites.ChangedSinceConfirmation);
            }

            await session.SaveTrainingScheduleAsync(live.Version, TrainingWrites.Values(live) with { Breaks = breaks }, token);
            DateOnly today = McpDates.Today(timeProvider);
            TrainingScheduleProjection projection = await schedules.ProjectionAsync(today, today, today, McpDates.TimeZone, token);
            ScheduleProjectionInput saved = projection.Schedule!;
            WeekStreakResult streak = await schedules.WeekStreakAsync(
                saved, WeekStreak.MondayOf(today), today, McpDates.TimeZone, token);
            return new WriteResult<TrainingScheduleWriteResult>(WriteStatus.Done, summary, Result: new TrainingScheduleWriteResult(
                GainerScheduleTools.Rhythm(projection, saved, streak), [GainerScheduleTools.Day(projection, projection.Day(today))]));
        }, cancellationToken);

    private async Task<TrainingScheduleSnapshot> LiveAsync(CancellationToken cancellationToken) =>
        await schedules.GetStoredAsync(cancellationToken) is { IsDeleted: false } stored
            ? stored.Schedule
            : throw new McpException("The user has no training rhythm, so there is nothing to pause; save_training_schedule creates one.");

    private static TrainingScheduleBreakValues Existing(TrainingScheduleSnapshot live, DateOnly from) =>
        live.Breaks.FirstOrDefault(item => item.From == from)
        ?? throw new McpException("No break starts on that day; read Breaks in get_training_schedule.");

    /// <summary>Limits for a new, longer or moved break; they catch mistyped days.</summary>
    private static void EnsureLimits(DateOnly from, DateOnly through, DateOnly today)
    {
        if (through.DayNumber - from.DayNumber >= TrainingBreaks.MaximumDays)
        {
            throw new McpException($"A break lasts at most {TrainingBreaks.MaximumDays} days.");
        }

        if (Math.Abs(from.DayNumber - today.DayNumber) > TrainingBreaks.MaximumStartDistanceDays)
        {
            throw new McpException($"from must lie at most {TrainingBreaks.MaximumStartDistanceDays} days before or after today.");
        }
    }

    private static string Period(TrainingScheduleBreakValues item) => item.From == item.Through
        ? $"am {McpWrites.Date(item.From)}"
        : $"vom {McpWrites.Date(item.From)} bis {McpWrites.Date(item.Through)}";

    private Guid UserId() => userContext.UserId ?? throw new McpException("No authenticated user.");
}
