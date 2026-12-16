using System.ComponentModel;
using System.Globalization;
using Gainer.Core.Access;
using Gainer.Core.Connectors;
using Gainer.Core.Integrations;
using Gainer.Core.Security;
using Gainer.Core.Sync;
using Gainer.Core.Training;
using ModelContextProtocol;
using ModelContextProtocol.Protocol;
using ModelContextProtocol.Server;

namespace Gainer.Api.Mcp;

/// <summary>
/// Logs a finished cardio session afterwards for connected assistants with write permission (#834), for example one
/// that did not come over from Apple Health. The session gets the source <c>manual</c> with the connected app as source
/// name, no heart rate series and at most an average heart rate. The app does not export it automatically to Apple
/// Health or Strava, and a later import skips a workout that overlaps it.
/// </summary>
[McpServerToolType]
public sealed class GainerCardioLogTools(
    IConnectorWriter writer,
    IStravaIntegrationService strava,
    IDeviceSessionService sessions,
    ConnectorWriteDeduplicator deduplicator,
    IUserContext userContext,
    WorkoutEnergy energy,
    TimeProvider timeProvider)
{
    /// <summary>An active writer below this protocol would treat the session as its own recording and drop the average.</summary>
    internal const int Protocol = SyncResourceProtocol.ProtocolSeventeen;

    private const int MaximumMinutes = 24 * 60;

    /// <summary>Sample interval of a session without series, as for an imported one.</summary>
    private const int SampleIntervalSeconds = 5;

    [McpServerTool(Name = "log_cardio_session", Title = "Cardio-Einheit nachtragen", ReadOnly = false,
        Destructive = false, Idempotent = false, OpenWorld = false, UseStructuredContent = true)]
    [Description("Logs a finished cardio session afterwards that is missing in Gainer, for example because it did not " +
        "come over from Apple Health: activity type (IndoorCycling, Running, Walking, Hiking, OutdoorCycling, Rowing, " +
        "Elliptical, SkiErgometer, StairStepper or Treadmill (Laufband); a logged session has no GPS track), local day " +
        "(today back to 30 days ago), start time and duration (1 to 1440 minutes; the end may " +
        "not lie in the future), optionally distance in km (0 to 1000), average incline in percent (0 to 30, one " +
        "decimal, only for Treadmill), energy in kcal (0 to 20000), average heart rate " +
        "in bpm (25 to 250) and a note (at most 2000 characters). The session gets source manual with the connected app " +
        "as sourceName and no heart rate series. Without energyKcal Gainer estimates the energy as in the app from " +
        "activity, duration, distance, incline and the body weight of that day (from speed for walking, running and the " +
        "treadmill at a valid " +
        "pace, otherwise from duration and weight; none without a body weight); energyKcal counts as entered by hand. " +
        "The app does not send it automatically to Apple Health or Strava; the user can do that on its detail screen. " +
        "A session that shares at least half of the shorter duration with a stored one is refused: correct that one " +
        "with update_cardio_session instead. A repeated identical call within 2 minutes returns the first result " +
        "marked AlreadyDone; again=true skips only that check, for logging it anew after the first one was deleted, " +
        "never the overlap check (a second identical session always overlaps). The result is the " +
        "session as get_cardio_session returns it." + TrainingWrites.WriteHint)]
    public async Task<WriteResult<CardioSessionResult>> LogCardioSession(
        RequestContext<CallToolRequestParams> request,
        [Description("IndoorCycling, Running, Walking, Hiking, OutdoorCycling, Rowing, Elliptical, SkiErgometer, StairStepper or Treadmill (Laufband).")] string activityType,
        [Description("Local start time (HH:mm, Europe/Berlin).")] string startTime,
        [Description("Duration in minutes, 1 to 1440.")] int durationMinutes,
        [Description("Local day (YYYY-MM-DD), default today; at most 30 days ago.")] DateOnly? date = null,
        [Description("Distance in km, 0 to 1000.")] decimal? distanceKm = null,
        [Description("Average incline in percent, 0 to 30 with one decimal; only for Treadmill.")] decimal? inclinePercent = null,
        [Description("Active energy in kcal, 0 to 20000; counts as entered by hand. Omit it to let Gainer estimate.")] decimal? energyKcal = null,
        [Description("Average heart rate in bpm, 25 to 250.")] int? averageHeartRateBpm = null,
        [Description("Note, at most 2000 characters.")] string? notes = null,
        [Description("True to log it anew although an identical call was saved less than 2 minutes ago, for example after deleting that session; the overlap check still applies.")] bool again = false,
        CancellationToken cancellationToken = default)
    {
        string activity = Activity(activityType);
        DateOnly day = McpWrites.Day(timeProvider, date);
        if (durationMinutes is < 1 or > MaximumMinutes)
        {
            throw new McpException($"durationMinutes must be between 1 and {MaximumMinutes}.");
        }

        DateTime started = McpWrites.StartUtc(day, startTime);
        DateTime ended = started.AddMinutes(durationMinutes);
        if (ended > timeProvider.GetUtcNow().UtcDateTime)
        {
            throw new McpException("The session must be over: startTime plus durationMinutes lies in the future.");
        }

        string? sourceName = await ConnectorClientNames.NameAsync(
            sessions, request.User, UserId(), CardioSessionSources.MaximumSourceNameLength, cancellationToken);
        CardioSessionValues values = Values(activity, started, ended, new CardioLogInput(
            Round(distanceKm, 3), Round(inclinePercent, 1), Round(energyKcal, 2), averageHeartRateBpm,
            TrainingWrites.Text(notes, null)), sourceName);
        values = Validate(values);
        UnitEnergyValue resolved = values.EnergyKcal is null
            ? await energy.ResolveCardioAsync(values, cancellationToken)
            : new UnitEnergyValue(values.EnergyKcal, UnitEnergyMethods.Manual, null);
        values = values with { EnergyKcal = resolved.EnergyKcal, EnergyMethod = resolved.Method, EnergyAlgorithm = resolved.Algorithm };

        // The generated ID stays out of the key, so a repeated call matches; the estimate follows from the other values.
        string arguments = string.Join('|', activity, started.ToString("O", CultureInfo.InvariantCulture), durationMinutes,
            values.DistanceKm, energyKcal is null ? null : values.EnergyKcal, values.AverageHeartRateBpm, values.Notes,
            values.InclinePercent);
        return await deduplicator.RunOnceAsync(request.User, "log_cardio_session", arguments, again, async () =>
        {
            CardioSessionSnapshot saved = await McpWrites.RunAsync(() => TranslateAsync(() =>
                writer.WriteAsync(Protocol, (session, token) => session.CreateCardioSessionAsync(values, token),
                    cancellationToken)));
            StravaExportState? export = await strava.GetExportAsync(StravaExportKind.Cardio, saved.SessionId, cancellationToken);
            return new WriteResult<CardioSessionResult>(WriteStatus.Done,
                $"Cardio-Einheit {Describe(saved)} nachgetragen: {Summary(saved)}.",
                Result: GainerCardioTools.Session(saved, export));
        }, cancellationToken);
    }

    /// <summary>The wire name of a known activity type, ignoring case.</summary>
    private static string Activity(string? activityType) =>
        CardioActivityTypes.Known.FirstOrDefault(known =>
            string.Equals(known, activityType?.Trim(), StringComparison.OrdinalIgnoreCase))
        ?? throw new McpException(
            $"activityType must be one of {string.Join(", ", CardioActivityTypes.Known)}.");

    private static CardioSessionValues Values(
        string activity, DateTime started, DateTime ended, CardioLogInput input, string? sourceName) => new(
        Guid.NewGuid(),
        activity,
        started,
        ended,
        TargetZone: null,
        SampleIntervalSeconds,
        HeartRateBpm: [],
        RrIntervalsMs: [],
        SensorName: null,
        input.DistanceKm,
        AveragePowerWatts: null,
        input.EnergyKcal,
        input.Notes,
        Source: CardioSessionSources.Manual,
        SourceName: sourceName,
        Pauses: [],
        EnergyMethod: input.EnergyKcal is null ? null : UnitEnergyMethods.Manual,
        AverageHeartRateBpm: input.AverageHeartRateBpm,
        InclinePercent: input.InclinePercent);

    /// <summary>The server's rules before the write, so the energy estimate starts from valid values.</summary>
    private static CardioSessionValues Validate(CardioSessionValues values)
    {
        try
        {
            return CardioSessionValidation.Normalize(values);
        }
        catch (CardioSessionValidationException exception)
        {
            throw GainerCardioWriteTools.Invalid(exception.Errors);
        }
    }

    private static async Task<T> TranslateAsync<T>(Func<Task<T>> write)
    {
        try
        {
            return await write();
        }
        catch (CardioSessionValidationException exception)
        {
            throw GainerCardioWriteTools.Invalid(exception.Errors);
        }
        catch (CardioSessionOverlapException exception)
        {
            CardioSessionSnapshot existing = exception.Existing;
            int minutes = GainerCardioTools.Minutes(
                CardioPauses.ActiveDuration(existing.StartedAtUtc, existing.EndedAtUtc, existing.Pauses));
            throw new McpException(
                $"Nicht nachgetragen: Es gibt schon die Cardio-Einheit {Describe(existing)} ({minutes} min, " +
                $"{Origin(existing)}, sessionId {existing.SessionId}), die sich mindestens zur Hälfte mit dieser " +
                "überschneidet. Fehlen dort Werte, korrigiere sie mit update_cardio_session, statt eine zweite anzulegen.");
        }
    }

    /// <summary>Activity, local date and start time, e.g. „Laufen vom 09.12.2026 um 18:00“.</summary>
    private static string Describe(CardioSessionSnapshot session)
    {
        DateTime local = TimeZoneInfo.ConvertTimeFromUtc(session.StartedAtUtc, McpDates.TimeZone);
        return $"{CardioActivityTypes.Label(session.ActivityType)} vom {McpWrites.Date(DateOnly.FromDateTime(local))} " +
            $"um {local.ToString("HH:mm", CultureInfo.InvariantCulture)}";
    }

    /// <summary>Where a stored session came from, as the app's detail screen says it.</summary>
    private static string Origin(CardioSessionSnapshot session)
    {
        string from = session.SourceName is { Length: > 0 } name ? $" von {name}" : string.Empty;
        return session.Source switch
        {
            CardioSessionSources.HealthKit => "aus Apple Health importiert" + from,
            CardioSessionSources.Manual => "nachgetragen" + from,
            _ => "in Gainer aufgezeichnet",
        };
    }

    /// <summary>Duration, distance, average heart rate and energy with its origin, e.g. „30 min, 5 km, 315 kcal (aus Tempo geschätzt)“.</summary>
    private static string Summary(CardioSessionSnapshot session)
    {
        var parts = new List<string> { $"{GainerCardioTools.Minutes(session.EndedAtUtc - session.StartedAtUtc)} min" };
        if (session.DistanceKm is { } distance)
        {
            parts.Add($"{McpWrites.Number(distance)} km");
        }

        if (session.InclinePercent is { } incline)
        {
            parts.Add($"Ø-Steigung {GainerCardioTools.Incline(incline)}");
        }

        if (session.AverageHeartRateBpm is { } average)
        {
            parts.Add($"Ø {average} bpm");
        }

        parts.Add(session.EnergyKcal is { } kcal
            ? $"{McpWrites.Number(kcal)} kcal ({EnergyOrigin(session.EnergyMethod)})"
            : "Energie leer (ohne Körpergewicht keine Schätzung)");
        return string.Join(", ", parts);
    }

    /// <summary>
    /// The origin of the energy as the app names it (<c>UnitEnergyText.origin</c>); without series and power only these
    /// three occur.
    /// </summary>
    private static string EnergyOrigin(string? method) => method switch
    {
        UnitEnergyMethods.Manual => "von Hand",
        UnitEnergyMethods.Speed => "aus Tempo geschätzt",
        _ => "aus Dauer und Gewicht geschätzt",
    };

    private static decimal? Round(decimal? value, int decimals) =>
        value is { } number ? Math.Round(number, decimals, MidpointRounding.AwayFromZero) : null;

    private Guid UserId() => userContext.UserId ?? throw new McpException("No user.");

    private sealed record CardioLogInput(
        decimal? DistanceKm, decimal? InclinePercent, decimal? EnergyKcal, int? AverageHeartRateBpm, string? Notes);
}
