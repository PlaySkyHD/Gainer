using System.ComponentModel;
using System.Globalization;
using Gainer.Core.BodyTracking;
using Gainer.Core.Connectors;
using Gainer.Core.Security;
using Gainer.Core.Sync;
using ModelContextProtocol;
using ModelContextProtocol.Protocol;
using ModelContextProtocol.Server;

namespace Gainer.Api.Mcp;

/// <summary>Circumferences per day with the changes the app shows on its page "Körpermaße".</summary>
[McpServerToolType]
public sealed class GainerBodyMeasurementTools(IBodyMeasurementQueries measurements, TimeProvider timeProvider)
{
    internal const int MaximumDays = 3660;
    private const int DefaultDays = 366;

    [McpServerTool(Name = "list_body_measurements", Title = "Körpermaße", ReadOnly = true, Idempotent = true,
        OpenWorld = false, UseStructuredContent = true)]
    [Description("Body measurements (circumferences in cm) the user took with a tape: waist, hip, chest, upper arms and " +
        "thighs left and right. The waist can also come from Apple Health; one the user entered stays. days lists the " +
        "measured local days, oldest first; a null measure was not measured that day, never zero. measures holds per " +
        "measure, within the range, the latest value, the one measured before it, the first one and both changes in cm " +
        "as in the app; the changes are null with a single value. People measure every few weeks, and 1 cm can be the " +
        "tape's position, so judge the direction over several measurements. No medical assessment. Defaults to the last " +
        "366 days; at most 3660 days.")]
    public async Task<BodyMeasurementListResult> ListBodyMeasurements(
        [Description("First local day (YYYY-MM-DD); default 365 days before through.")] DateOnly? from = null,
        [Description("Last local day (YYYY-MM-DD); default today.")] DateOnly? through = null,
        CancellationToken cancellationToken = default)
    {
        (DateOnly start, DateOnly end) = McpDates.Range(timeProvider, from, through, DefaultDays, MaximumDays);
        List<BodyMeasurementDayResult> days =
        [
            .. (await measurements.GetDaysAsync(start, end, cancellationToken))
                .Select(day => new BodyMeasurementDayResult(day.LocalDate, day.Values()))
                .Where(day => !day.Values.IsEmpty),
        ];
        return new BodyMeasurementListResult(
            start, end, days, BodyMeasurementSummaries.Of(days.Select(day => (day.Date, day.Values))));
    }
}

/// <summary>Sets and clears circumferences for assistants with write permission.</summary>
[McpServerToolType]
public sealed class GainerBodyMeasurementWriteTools(
    IConnectorWriter writer,
    IBodyMeasurementQueries measurements,
    ConnectorConfirmations confirmations,
    IUserContext userContext,
    TimeProvider timeProvider)
{
    [McpServerTool(Name = "save_body_measurements", Title = "Körpermaße speichern", ReadOnly = false, Destructive = true,
        Idempotent = false, OpenWorld = false, UseStructuredContent = true)]
    [Description("Saves body measurements (circumferences in cm, at most one decimal place) of a local day up to today, " +
        "independent of a check-in. Changes and deletes nothing in Apple Health. Only the given measures change; clear " +
        "empties measures, and clearing all of a day deletes its measurement. New values need no confirmation. Changing " +
        "or clearing stored values needs the user's confirmation: the first call changes nothing and returns a summary " +
        "and a confirmationToken (unless the client asks the user itself); show the summary, and only after the user " +
        "agrees call again with the same arguments and the token. Only on the user's explicit request; never estimate a " +
        "measure.")]
    public async Task<WriteResult<BodyMeasurementDayResult>> SaveBodyMeasurements(
        RequestContext<CallToolRequestParams> request,
        [Description("Local day (YYYY-MM-DD), default today.")] DateOnly? date = null,
        [Description("Waist in cm (40 to 250).")] decimal? waistCm = null,
        [Description("Hip in cm (40 to 250).")] decimal? hipCm = null,
        [Description("Chest in cm (40 to 250).")] decimal? chestCm = null,
        [Description("Left upper arm in cm (10 to 100).")] decimal? upperArmLeftCm = null,
        [Description("Right upper arm in cm (10 to 100).")] decimal? upperArmRightCm = null,
        [Description("Left thigh in cm (20 to 150).")] decimal? thighLeftCm = null,
        [Description("Right thigh in cm (20 to 150).")] decimal? thighRightCm = null,
        [Description("Measures to empty on that day.")] IReadOnlyList<BodyMeasure>? clear = null,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        CancellationToken cancellationToken = default)
    {
        DateOnly day = Day(date);
        var given = new BodyMeasurementValues(
            waistCm, hipCm, chestCm, upperArmLeftCm, upperArmRightCm, thighLeftCm, thighRightCm);
        BodyMeasure[] cleared = [.. (clear ?? []).Distinct()];
        Check(given, cleared);

        IReadOnlyList<BodyMeasurementDaySnapshot> days = await measurements.GetDaysAsync(day, day, cancellationToken);
        BodyMeasurementDaySnapshot? stored = days.Count > 0 ? days[0] : null;
        BodyMeasurementValues before = stored?.Values() ?? new BodyMeasurementValues();
        BodyMeasurementValues after = Enum.GetValues<BodyMeasure>().Aggregate(before, (values, measure) =>
            cleared.Contains(measure) ? values.With(measure, null) : values.With(measure, given[measure] ?? values[measure]));
        if (after == before)
        {
            return new WriteResult<BodyMeasurementDayResult>(
                WriteStatus.Unchanged, "Die Maße waren schon so gespeichert.", Result: new BodyMeasurementDayResult(day, before));
        }

        string[] replaced =
        [
            .. Enum.GetValues<BodyMeasure>()
                .Where(measure => before[measure] is not null && before[measure] != after[measure])
                .Select(measure => $"{Label(measure)} {Centimeters(before[measure])} → {Centimeters(after[measure])}"),
        ];
        if (replaced.Length > 0)
        {
            string question = $"Körpermaße vom {McpWrites.Date(day)} ändern ({string.Join(", ", replaced)})?";
            string operation = string.Create(
                CultureInfo.InvariantCulture, $"{day:yyyy-MM-dd}|{stored?.Version ?? 0}|{after}");
            if (confirmations.Check<BodyMeasurementDayResult>(request, UserId(), operation, question, confirmationToken) is { } pending)
            {
                return pending;
            }
        }

        return await McpWrites.RunAsync(() => writer.WriteAsync(SyncResourceProtocol.ProtocolTwentyFour, async (session, token) =>
        {
            BodyMeasurementDaySnapshot saved = await session.SetBodyMeasurementsAsync(
                stored?.BodyMeasurementDayId ?? Guid.NewGuid(), day, stored?.Version ?? 0, after, token);
            return new WriteResult<BodyMeasurementDayResult>(
                WriteStatus.Done,
                after.IsEmpty
                    ? $"Körpermaße vom {McpWrites.Date(day)} gelöscht."
                    : $"Körpermaße vom {McpWrites.Date(day)} gespeichert.",
                Result: new BodyMeasurementDayResult(saved.LocalDate, saved.Values()));
        }, cancellationToken));
    }

    private DateOnly Day(DateOnly? date)
    {
        DateOnly today = McpDates.Today(timeProvider);
        DateOnly day = date ?? today;
        return day <= today && day > today.AddDays(-GainerBodyMeasurementTools.MaximumDays)
            ? day
            : throw new McpException(
                $"date must not lie in the future or more than {GainerBodyMeasurementTools.MaximumDays} days ago (Europe/Berlin).");
    }

    private static void Check(BodyMeasurementValues given, BodyMeasure[] cleared)
    {
        if (given.IsEmpty && cleared.Length == 0)
        {
            throw new McpException("Give at least one measure or clear one.");
        }

        if (cleared.Any(measure => given[measure] is not null))
        {
            throw new McpException("A measure cannot be set and cleared in the same call.");
        }

        IReadOnlyDictionary<string, string> errors = BodyMeasurementLimits.Validate(given);
        if (errors.Count > 0) throw McpWrites.Invalid(errors);
    }

    private static string Centimeters(decimal? value) => value is { } cm ? $"{McpWrites.Number(cm)} cm" : "leer";

    private static string Label(BodyMeasure measure) => measure switch
    {
        BodyMeasure.Waist => "Taille",
        BodyMeasure.Hip => "Hüfte",
        BodyMeasure.Chest => "Brust",
        BodyMeasure.UpperArmLeft => "Oberarm links",
        BodyMeasure.UpperArmRight => "Oberarm rechts",
        BodyMeasure.ThighLeft => "Oberschenkel links",
        _ => "Oberschenkel rechts",
    };

    private Guid UserId() => userContext.UserId ?? throw new McpException("No user.");
}

/// <summary>Circumferences of one local day in cm; null means not measured.</summary>
public sealed record BodyMeasurementDayResult(
    DateOnly Date,
    decimal? WaistCm,
    decimal? HipCm,
    decimal? ChestCm,
    decimal? UpperArmLeftCm,
    decimal? UpperArmRightCm,
    decimal? ThighLeftCm,
    decimal? ThighRightCm)
{
    public BodyMeasurementDayResult(DateOnly date, BodyMeasurementValues values)
        : this(date, values.WaistCm, values.HipCm, values.ChestCm, values.UpperArmLeftCm, values.UpperArmRightCm,
            values.ThighLeftCm, values.ThighRightCm)
    {
    }

    internal BodyMeasurementValues Values =>
        new(WaistCm, HipCm, ChestCm, UpperArmLeftCm, UpperArmRightCm, ThighLeftCm, ThighRightCm);
}

public sealed record BodyMeasurementListResult(
    DateOnly From,
    DateOnly Through,
    IReadOnlyList<BodyMeasurementDayResult> Days,
    IReadOnlyList<BodyMeasureSummary> Measures);
