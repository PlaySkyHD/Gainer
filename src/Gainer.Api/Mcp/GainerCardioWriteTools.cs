using System.ComponentModel;
using System.Globalization;
using System.Text.Json;
using Gainer.Core.Connectors;
using Gainer.Core.Integrations;
using Gainer.Core.Security;
using Gainer.Core.Training;
using ModelContextProtocol;
using ModelContextProtocol.Protocol;
using ModelContextProtocol.Server;

namespace Gainer.Api.Mcp;

/// <summary>
/// Corrects and deletes cardio sessions for connected assistants with write permission, like the app's detail screen
/// (#833): distance, average power, energy and note change; activity, times, heart rate, phases, pauses and source stay.
/// The app does not merge foreign cardio changes, so a waiting change of the same session on the phone becomes the usual
/// visible conflict; hence no minimum sync protocol beyond the connector's own.
/// </summary>
[McpServerToolType]
public sealed class GainerCardioWriteTools(
    IConnectorWriter writer,
    ICardioSessionQueries cardio,
    ICardioTrackStore tracks,
    IStravaIntegrationService strava,
    ConnectorConfirmations confirmations,
    IUserContext userContext,
    WorkoutEnergy energy)
{
    private const string DistanceField = "distanceKm";
    private const string PowerField = "averagePowerWatts";
    private const string InclineField = "inclinePercent";
    private const string EnergyField = "energyKcal";
    private const string NotesField = "notes";
    private const int MaximumNoteInQuestion = 80;
    private const string StravaStays = " Eine schon an Strava gesendete Aktivität bleibt dort bestehen.";

    private static readonly string[] Fields = [DistanceField, PowerField, InclineField, EnergyField, NotesField];

    [McpServerTool(Name = "update_cardio_session", Title = "Cardio-Einheit korrigieren", ReadOnly = false,
        Destructive = true, Idempotent = false, OpenWorld = false, UseStructuredContent = true)]
    [Description("Corrects a cardio session recorded in Gainer, imported from Apple Health or logged afterwards (sessionId from " +
        "list_cardio_sessions), like the app's detail screen: distance in km (0 to 1000), average power in watts (0 to " +
        "3000; only IndoorCycling, Rowing and SkiErgometer have power), average incline in percent (0 to 30 with one " +
        "decimal; only Treadmill (Laufband)), energy in kcal (0 to 20000) and the note (at " +
        "most 2000 characters). Omitted values stay; clear lists the values to empty (distanceKm, averagePowerWatts, " +
        "inclinePercent, energyKcal, notes), and an empty note clears it too. Energy given here counts as entered by hand (energyMethod " +
        "manual), except a value equal to the stored one, which keeps its method; clearing energyKcal restores " +
        "Gainer's estimate, which stays empty without a body weight. After every " +
        "change an estimated energy is calculated anew from the new values, as in the app; energy entered by hand, from " +
        "the watch or imported stays. Activity, times, heart rate (also the average of a logged session), phases and " +
        "pauses cannot be changed, nor the distance of a session with a GPS track (hasTrack), which comes from the " +
        "track. The result is " +
        "the session as get_cardio_session returns it." + TrainingWrites.ConfirmHint)]
    public async Task<WriteResult<CardioSessionResult>> UpdateCardioSession(
        RequestContext<CallToolRequestParams> request,
        [Description("ID of the session from list_cardio_sessions or get_cardio_session.")] Guid sessionId,
        [Description("Distance in km, 0 to 1000.")] decimal? distanceKm = null,
        [Description("Average power in watts, 0 to 3000; only for activities with power.")] decimal? averagePowerWatts = null,
        [Description("Average incline in percent, 0 to 30 with one decimal; only for Treadmill (Laufband).")] decimal? inclinePercent = null,
        [Description("Active energy in kcal, 0 to 20000; counts as entered by hand unless equal to the stored value.")] decimal? energyKcal = null,
        [Description("The note, at most 2000 characters; an empty string clears it.")] string? notes = null,
        [Description("Values to empty: distanceKm, averagePowerWatts, inclinePercent, energyKcal, notes.")] IReadOnlyList<string>? clear = null,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        CancellationToken cancellationToken = default)
    {
        CardioSessionSnapshot current = await SessionAsync(sessionId, cancellationToken);
        var stored = CardioEdit.Of(current);
        CardioEdit requested = Requested(current, stored, new CardioEditInput(distanceKm, averagePowerWatts, energyKcal, notes)
        {
            InclinePercent = inclinePercent,
        }, clear);
        // Clearing the energy always resolves it: once the day has a weight, a missing energy gets its estimate, as when
        // the app saves.
        bool energyCleared = clear?.Any(name => string.Equals(name?.Trim(), EnergyField, StringComparison.OrdinalIgnoreCase)) == true;
        if (requested == stored && !energyCleared)
        {
            return await UnchangedAsync(current, cancellationToken);
        }

        // Like the app, the energy is resolved after every change: an estimate or none is calculated anew.
        CardioSessionValues values = Values(current, requested);
        UnitEnergyValue resolved = await energy.ResolveCardioAsync(values, cancellationToken);
        CardioEdit after = requested with { EnergyValue = resolved };
        string changes = Changes(stored, after);
        if (changes.Length == 0)
        {
            // Nothing the user would see changes, not even when only the estimate's algorithm version differs.
            return await UnchangedAsync(current, cancellationToken);
        }

        values = Values(current, after);
        Validate(values);
        string question = $"Cardio-Einheit {Describe(current)} ändern: {changes}?";

        // Bound to the values after resolving the energy: a new check-in weight before the confirmation changes the
        // estimate the question showed, so the old token no longer fits and the user sees the new figure.
        string operation = $"{sessionId}|{current.Version}|{JsonSerializer.Serialize(after)}";
        if (confirmations.Check<CardioSessionResult>(request, UserId(), operation, question, confirmationToken) is { } pending)
        {
            return pending;
        }

        CardioSessionSnapshot saved = await RunAsync(async (session, token) =>
        {
            await CurrentAsync(sessionId, current.Version, token);
            return await session.UpdateCardioSessionAsync(current.Version, values, token);
        }, cancellationToken);
        return new WriteResult<CardioSessionResult>(WriteStatus.Done, $"Cardio-Einheit {Describe(saved)} korrigiert.",
            Result: await ResultAsync(saved, cancellationToken));
    }

    [McpServerTool(Name = "delete_cardio_session", Title = "Cardio-Einheit löschen", ReadOnly = false,
        Destructive = true, Idempotent = false, OpenWorld = false, UseStructuredContent = true)]
    [Description("Deletes a cardio session (sessionId from list_cardio_sessions), as in the app, also one imported " +
        "from Apple Health. The app then removes it from Apple Health if Gainer exported it there; an activity already " +
        "sent to Strava stays on Strava. An imported session is not imported again, and its workout in Apple Health " +
        "stays." + TrainingWrites.ConfirmHint)]
    public async Task<WriteResult<CardioSessionResult>> DeleteCardioSession(
        RequestContext<CallToolRequestParams> request,
        [Description("ID of the session from list_cardio_sessions or get_cardio_session.")] Guid sessionId,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        CancellationToken cancellationToken = default)
    {
        CardioSessionSnapshot current = await SessionAsync(sessionId, cancellationToken);
        int minutes = GainerCardioTools.Minutes(
            CardioPauses.ActiveDuration(current.StartedAtUtc, current.EndedAtUtc, current.Pauses));
        string question = $"Cardio-Einheit {Describe(current)} ({minutes} min) löschen? {Consequences(current)}";
        if (confirmations.Check<CardioSessionResult>(request, UserId(), $"{sessionId}|{current.Version}", question,
            confirmationToken) is { } pending)
        {
            return pending;
        }

        _ = await RunAsync(async (session, token) =>
        {
            await CurrentAsync(sessionId, current.Version, token);
            await session.DeleteCardioSessionAsync(sessionId, current.Version, token);
            return current;
        }, cancellationToken);
        return new WriteResult<CardioSessionResult>(WriteStatus.Done, $"Cardio-Einheit {Describe(current)} gelöscht.");
    }

    /// <summary>The user's session; an unknown one and one of another user are the same tool error.</summary>
    private async Task<CardioSessionSnapshot> SessionAsync(Guid sessionId, CancellationToken cancellationToken) =>
        await cardio.GetAsync(sessionId, cancellationToken) ?? throw new McpException(GainerCardioTools.NotFound);

    /// <summary>The session inside the write; a version other than the confirmed one needs a new confirmation.</summary>
    private async Task CurrentAsync(Guid sessionId, long confirmedVersion, CancellationToken cancellationToken)
    {
        CardioSessionSnapshot? current = await cardio.GetAsync(sessionId, cancellationToken);
        if (current?.Version != confirmedVersion)
        {
            throw new McpException(TrainingWrites.ChangedSinceConfirmation);
        }
    }

    private async Task<WriteResult<CardioSessionResult>> UnchangedAsync(
        CardioSessionSnapshot current, CancellationToken cancellationToken) =>
        new(WriteStatus.Unchanged, "Die Cardio-Einheit hatte schon diese Werte.",
            Result: await ResultAsync(current, cancellationToken));

    private async Task<CardioSessionResult> ResultAsync(CardioSessionSnapshot session, CancellationToken cancellationToken) =>
        await GainerCardioTools.DetailAsync(
            session,
            await strava.GetExportAsync(StravaExportKind.Cardio, session.SessionId, cancellationToken),
            (cardio, tracks),
            includeTrack: false,
            cancellationToken);

    /// <summary>Runs a cardio write and turns rejections into tool errors without echoing stored values.</summary>
    private Task<T> RunAsync<T>(
        Func<IConnectorWriteSession, CancellationToken, Task<T>> write,
        CancellationToken cancellationToken) =>
        McpWrites.RunAsync(() => TranslateAsync(() => writer.WriteAsync(write, cancellationToken)));

    private static async Task<T> TranslateAsync<T>(Func<Task<T>> write)
    {
        try
        {
            return await write();
        }
        catch (CardioSessionValidationException exception)
        {
            throw Invalid(exception.Errors);
        }
        catch (CardioSessionConflictException)
        {
            throw new McpException(TrainingWrites.Changed);
        }
        catch (CardioSessionNotFoundException)
        {
            throw new McpException(GainerCardioTools.NotFound);
        }
    }

    /// <summary>The server's errors with the argument names of the tool (distanceKm instead of DistanceKm).</summary>
    internal static McpException Invalid(IReadOnlyDictionary<string, string> errors) =>
        McpWrites.Invalid(errors.ToDictionary(
            error => JsonNamingPolicy.CamelCase.ConvertName(error.Key), error => error.Value, StringComparer.Ordinal));

    /// <summary>
    /// The values after the call, before the energy is resolved. Like the app's <c>updateDetails</c>: energy equal to the
    /// stored one keeps it with its method, another value counts as entered by hand, clearing removes it.
    /// </summary>
    private static CardioEdit Requested(
        CardioSessionSnapshot current, CardioEdit stored, CardioEditInput input, IReadOnlyList<string>? clear)
    {
        HashSet<string> cleared = Cleared(input, clear);
        if (input.AveragePowerWatts is not null && !CardioActivityTypes.HasPower(current.ActivityType))
        {
            throw new McpException("Diese Sportart hat keine Ø-Leistung.");
        }

        if (input.InclinePercent is not null && !CardioActivityTypes.HasIncline(current.ActivityType))
        {
            throw new McpException("Nur eine Einheit auf dem Laufband hat eine Ø-Steigung.");
        }

        // Rounded like the database columns, so the preview, the unchanged check and the result show what is saved.
        decimal? distance = cleared.Contains(DistanceField) ? null : Round(input.DistanceKm, 3) ?? stored.Distance;
        if (current.TrackRecorded && distance != stored.Distance)
        {
            // As in the app and the server's validation: the track sets the distance of a GPS session (#823).
            throw new McpException("Die Distanz einer Einheit mit GPS-Strecke ergibt sich aus der Strecke und bleibt.");
        }

        decimal? power = cleared.Contains(PowerField) ? null : Round(input.AveragePowerWatts, 2) ?? stored.Power;
        string? note = cleared.Contains(NotesField) ? null : input.Notes?.Trim() ?? stored.Note;
        return new CardioEdit(distance, power, RequestedEnergy(stored.EnergyValue, cleared.Contains(EnergyField),
            Round(input.EnergyKcal, 2)), note)
        {
            Incline = cleared.Contains(InclineField) ? null : Round(input.InclinePercent, 1) ?? stored.Incline,
        };
    }

    private static UnitEnergyValue RequestedEnergy(UnitEnergyValue stored, bool cleared, decimal? kcal)
    {
        if (cleared)
        {
            return UnitEnergyValue.None;
        }

        return kcal is null || kcal == stored.EnergyKcal ? stored : new UnitEnergyValue(kcal, UnitEnergyMethods.Manual, null);
    }

    /// <summary>The fields to empty; an empty note counts as one. A field cannot be given and cleared at once.</summary>
    private static HashSet<string> Cleared(CardioEditInput input, IReadOnlyList<string>? clear)
    {
        var cleared = new HashSet<string>(StringComparer.Ordinal);
        foreach (string? name in clear ?? [])
        {
            cleared.Add(Fields.FirstOrDefault(field => string.Equals(field, name?.Trim(), StringComparison.OrdinalIgnoreCase))
                ?? throw new McpException($"Unknown field to clear: {name}. Fields: {string.Join(", ", Fields)}."));
        }

        string[] given = input.Given();
        if (given.Any(cleared.Contains))
        {
            throw new McpException("A field cannot be set and cleared at once.");
        }

        if (input.Notes is not null && string.IsNullOrWhiteSpace(input.Notes))
        {
            cleared.Add(NotesField);
        }

        return given.Length > 0 || cleared.Count > 0
            ? cleared
            : throw new McpException("Give at least one value or a field to clear.");
    }

    private static decimal? Round(decimal? value, int decimals) =>
        value is { } number ? Math.Round(number, decimals, MidpointRounding.AwayFromZero) : null;

    /// <summary>The stored session with the edited values; everything else goes along unchanged.</summary>
    private static CardioSessionValues Values(CardioSessionSnapshot session, CardioEdit edit) => new(
        session.SessionId,
        session.ActivityType,
        session.StartedAtUtc,
        session.EndedAtUtc,
        session.TargetZone,
        session.SampleIntervalSeconds,
        session.HeartRateBpm,
        session.RrIntervalsMs,
        session.SensorName,
        edit.Distance,
        edit.Power,
        edit.EnergyValue.EnergyKcal,
        edit.Note,
        session.RecoveryStartBpm,
        session.RecoveryEndBpm,
        session.TemplateName,
        session.Phases,
        session.Source,
        session.SourceName,
        session.Pauses,
        edit.EnergyValue.Method,
        edit.EnergyValue.Algorithm,
        session.AverageHeartRateBpm,
        InclinePercent: edit.Incline);

    /// <summary>The server's rules before the question, so no token is issued for values the write would refuse.</summary>
    private static void Validate(CardioSessionValues values)
    {
        try
        {
            _ = CardioSessionValidation.Normalize(values);
        }
        catch (CardioSessionValidationException exception)
        {
            throw Invalid(exception.Errors);
        }
    }

    /// <summary>Activity, local date and start time, e.g. „Laufen vom 09.12.2026 um 08:00“.</summary>
    private static string Describe(CardioSessionSnapshot session)
    {
        DateTime local = TimeZoneInfo.ConvertTimeFromUtc(session.StartedAtUtc, McpDates.TimeZone);
        return $"{CardioActivityTypes.Label(session.ActivityType)} vom {McpWrites.Date(DateOnly.FromDateTime(local))} " +
            $"um {local.ToString("HH:mm", CultureInfo.InvariantCulture)}";
    }

    /// <summary>What deleting means for Apple Health, Strava and the next import.</summary>
    private static string Consequences(CardioSessionSnapshot session) =>
        session.Source == CardioSessionSources.HealthKit
            ? "Sie verschwindet aus Gainer und wird nicht erneut aus Apple Health importiert; das Workout in Apple Health " +
                "bleibt bestehen." + StravaStays
            : "Sie verschwindet aus Gainer; die App löscht sie auch aus Apple Health, falls sie dorthin exportiert wurde." +
                StravaStays;

    /// <summary>Every changed value old → new, in German, for the confirmation question.</summary>
    private static string Changes(CardioEdit before, CardioEdit after)
    {
        var changes = new List<string>();
        if (after.Distance != before.Distance)
        {
            changes.Add($"Distanz {Amount(before.Distance, "km")} → {Amount(after.Distance, "km")}");
        }

        if (after.Power != before.Power)
        {
            changes.Add($"Ø-Leistung {Amount(before.Power, "W")} → {Amount(after.Power, "W")}");
        }

        if (after.Incline != before.Incline)
        {
            changes.Add($"Ø-Steigung {InclineText(before.Incline)} → {InclineText(after.Incline)}");
        }

        // A new algorithm version alone is no change the user would see.
        if (after.EnergyValue.EnergyKcal != before.EnergyValue.EnergyKcal || after.EnergyValue.Method != before.EnergyValue.Method)
        {
            changes.Add($"Energie {EnergyText(before.EnergyValue)} → {EnergyText(after.EnergyValue)}");
        }

        if (after.Note != before.Note)
        {
            changes.Add($"Notiz {NoteText(before.Note)} → {NoteText(after.Note)}");
        }

        return string.Join("; ", changes);
    }

    private static string Amount(decimal? value, string unit) =>
        value is { } number ? $"{McpWrites.Number(number)} {unit}" : "leer";

    private static string InclineText(decimal? value) =>
        value is { } percent ? GainerCardioTools.Incline(percent) : "leer";

    private static string EnergyText(UnitEnergyValue value) =>
        value.EnergyKcal is { } kcal ? $"{McpWrites.Number(kcal)} kcal ({MethodText(value.Method)})" : "leer";

    private static string MethodText(string? method) => method switch
    {
        UnitEnergyMethods.Manual => "von Hand",
        UnitEnergyMethods.Watch => "von der Uhr",
        UnitEnergyMethods.Imported => "aus Apple Health",
        _ => "geschätzt",
    };

    private static string NoteText(string? note)
    {
        if (note is null)
        {
            return "leer";
        }

        return note.Length > MaximumNoteInQuestion ? $"„{note[..MaximumNoteInQuestion]}…“" : $"„{note}“";
    }

    private Guid UserId() => userContext.UserId ?? throw new McpException("No user.");
}

/// <summary>The values of a cardio session the detail screen can change; equal values mean nothing to save.</summary>
internal sealed record CardioEdit(decimal? Distance, decimal? Power, UnitEnergyValue EnergyValue, string? Note)
{
    /// <summary>Average treadmill incline in percent.</summary>
    public decimal? Incline { get; init; }

    public static CardioEdit Of(CardioSessionSnapshot session) => new(
        session.DistanceKm,
        session.AveragePowerWatts,
        session.EnergyKcal is null
            ? UnitEnergyValue.None
            : new UnitEnergyValue(session.EnergyKcal, session.EnergyMethod, session.EnergyAlgorithm),
        session.Notes)
    {
        Incline = session.InclinePercent,
    };
}

/// <summary>The values of an update_cardio_session call; null means not given.</summary>
internal sealed record CardioEditInput(decimal? DistanceKm, decimal? AveragePowerWatts, decimal? EnergyKcal, string? Notes)
{
    public decimal? InclinePercent { get; init; }

    /// <summary>The argument names given with a value; an empty note is a clear, not a value.</summary>
    public string[] Given() =>
    [
        .. DistanceKm is null ? [] : new[] { "distanceKm" },
        .. AveragePowerWatts is null ? [] : new[] { "averagePowerWatts" },
        .. InclinePercent is null ? [] : new[] { "inclinePercent" },
        .. EnergyKcal is null ? [] : new[] { "energyKcal" },
        .. string.IsNullOrWhiteSpace(Notes) ? [] : new[] { "notes" },
    ];
}
