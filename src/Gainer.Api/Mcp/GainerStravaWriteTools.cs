using System.ComponentModel;
using System.Globalization;
using Gainer.Core.Integrations;
using Gainer.Core.Security;
using Gainer.Core.Training;
using ModelContextProtocol;
using ModelContextProtocol.Protocol;
using ModelContextProtocol.Server;

namespace Gainer.Api.Mcp;

/// <summary>
/// Sends one cardio session to Strava, like „An Strava senden“ on the session's detail screen, for assistants with
/// write permission. Connecting and disconnecting Strava stay in the app.
/// </summary>
[McpServerToolType]
public sealed class GainerStravaWriteTools(
    IStravaIntegrationService strava,
    ICardioSessionQueries cardio,
    ConnectorConfirmations confirmations,
    IUserContext userContext)
{
    public const string SendCardioSessionTool = "send_cardio_session_to_strava";

    private const string NotConnected = "Strava is not connected; the user connects it in the Gainer app.";
    private const string NeedsReconnect = "Strava has to be connected again; the user reconnects it in the Gainer app.";
    private const string NotAvailable =
        "Strava is not available on this server right now; the user can check it in the Gainer app.";
    private const string NotFound = "The cardio session was not found.";
    private const string Imported =
        "This session was imported from Apple Health; its recording device sends it to Strava itself.";

    [McpServerTool(Name = SendCardioSessionTool, Title = "Cardio-Einheit an Strava senden", ReadOnly = false,
        Destructive = true, Idempotent = true, OpenWorld = true, UseStructuredContent = true)]
    [Description("Sends one cardio session recorded in Gainer or logged afterwards to Strava now, like „An Strava " +
        "senden“ on the session's detail screen in the app, also when the automatic cardio export is off or an earlier " +
        "upload failed. Strava must be connected in the app. Sessions imported from Apple Health (source healthKit) are " +
        "refused: their recording device sends them itself. A logged session (source manual) is never sent " +
        "automatically; sent here it becomes a manual Strava activity without a heart rate series. A session already on Strava or still being sent returns Unchanged with its " +
        "state (activityId once on Strava); only a session without export or with a failed one can be sent. After " +
        "errorCode strava_unconfirmed the activity may already be on Strava: the summary asks the user to check " +
        "Strava first, so a confirmed resend does not create it twice. The " +
        "upload runs in the background; read its state afterwards with get_cardio_session (strava.status). Sending " +
        "passes the user's workout to Strava, a third party, so it needs the user's confirmation: the first call sends " +
        "nothing and returns a summary and a confirmationToken (unless the client asks the user itself); show the " +
        "summary, and only after the user agrees call again with the same sessionId and the token. Only on the user's " +
        "explicit request.")]
    public async Task<WriteResult<CardioStravaResult>> SendCardioSessionToStrava(
        RequestContext<CallToolRequestParams> request,
        [Description("ID of the session from list_cardio_sessions.")] Guid sessionId,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        CancellationToken cancellationToken = default)
    {
        // Without Strava on the server the user cannot connect it either, so that comes first.
        StravaStatus status = await strava.GetStatusAsync(cancellationToken);
        if (!status.Configured)
        {
            throw new McpException(NotAvailable);
        }

        if (!status.Connected)
        {
            throw new McpException(NotConnected);
        }

        if (status.NeedsReconnect)
        {
            throw new McpException(NeedsReconnect);
        }

        CardioSessionSnapshot session = await cardio.GetAsync(sessionId, cancellationToken)
            ?? throw new McpException(NotFound);
        if (session.Source == CardioSessionSources.HealthKit)
        {
            throw new McpException(Imported);
        }

        // Like the app: only a session without export or with a failed one can be sent; one on its way or on Strava
        // keeps its state, so a repeated call neither asks again nor resets the retries of the export.
        StravaExportState? current = await strava.GetExportAsync(StravaExportKind.Cardio, sessionId, cancellationToken);
        if (current is { Status: not StravaExportStatus.Failed })
        {
            return new WriteResult<CardioStravaResult>(WriteStatus.Unchanged, Summary(current),
                Result: CardioStravaResult.From(current));
        }

        if (confirmations.Check<CardioStravaResult>(request, UserId(), $"{session.SessionId}|{session.Version}",
                Question(session, current), confirmationToken) is { } pending)
        {
            return pending;
        }

        // The service checks connection and session again; a rare change in between, such as disconnecting in the
        // app, becomes the general Strava tool error without the service's own message.
        StravaExportState requested = await McpWrites.RunAsync(
            () => strava.RequestExportAsync(StravaExportKind.Cardio, sessionId, cancellationToken));
        string summary = requested.Status == StravaExportStatus.Pending
            ? "An Strava übergeben, wird gesendet."
            : Summary(requested);
        return new WriteResult<CardioStravaResult>(WriteStatus.Done, summary, Result: CardioStravaResult.From(requested));
    }

    /// <summary>
    /// „Rad-Ergometer vom 08.12.2026 um 07:30 (30 min) an Strava senden? …“ in local time; after an unconfirmed
    /// attempt it asks the user to check Strava first, as the app does next to its button.
    /// </summary>
    private static string Question(CardioSessionSnapshot session, StravaExportState? current)
    {
        DateTime start = TimeZoneInfo.ConvertTimeFromUtc(
            DateTime.SpecifyKind(session.StartedAtUtc, DateTimeKind.Utc), McpDates.TimeZone);
        int minutes = GainerCardioTools.Minutes(
            CardioPauses.ActiveDuration(session.StartedAtUtc, session.EndedAtUtc, session.Pauses));
        return $"{CardioActivityTypes.Label(session.ActivityType)} vom {McpWrites.Date(DateOnly.FromDateTime(start))} " +
            $"um {start.ToString("HH:mm", CultureInfo.InvariantCulture)} ({minutes} min) an Strava senden? " +
            "Strava ist ein Drittanbieter." +
            (current?.LastErrorCode == StravaExportNames.UnconfirmedCode
                ? " Strava hat das letzte Anlegen nicht bestätigt: Prüfe zuerst in Strava, ob die Aktivität schon da ist."
                : "");
    }

    /// <summary>The state of an export that was already requested before this call.</summary>
    private static string Summary(StravaExportState state) => state.Status == StravaExportStatus.Completed
        ? $"Schon an Strava gesendet (Aktivität {state.ActivityId})."
        : "Wird schon an Strava gesendet.";

    private Guid UserId() => userContext.UserId ?? throw new McpException("No user.");
}

/// <summary>The Strava state of a cardio session as the app's detail screen shows it.</summary>
public sealed record CardioStravaResult(StravaExportStatus Status, long? ActivityId, string? ErrorCode = null)
{
    /// <summary>The error code only for a failed export, as the app shows only that one.</summary>
    public static CardioStravaResult From(StravaExportState state) => new(
        state.Status,
        state.ActivityId,
        state.Status == StravaExportStatus.Failed ? state.LastErrorCode : null);
}
