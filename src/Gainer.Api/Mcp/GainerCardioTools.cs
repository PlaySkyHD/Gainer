using System.ComponentModel;
using System.Globalization;
using Gainer.Core.Insights;
using Gainer.Core.Integrations;
using Gainer.Core.Training;
using ModelContextProtocol;
using ModelContextProtocol.Server;

namespace Gainer.Api.Mcp;

/// <summary>Recorded cardio sessions with their heart rate data and, for one session, its Strava state.</summary>
[McpServerToolType]
public sealed class GainerCardioTools(
    ICardioSessionQueries cardio,
    ICardioTrackStore tracks,
    IStravaIntegrationService strava,
    TimeProvider timeProvider)
{
    private const int MaximumCardioDays = 366;

    /// <summary>Tool error for an unknown session; a session of another user is unknown too.</summary>
    internal const string NotFound = "The cardio session was not found.";

    [McpServerTool(Name = "list_cardio_sessions", Title = "Cardio-Einheiten", ReadOnly = true, Idempotent = true,
        OpenWorld = false, UseStructuredContent = true)]
    [Description("Cardio sessions that started on a range of local days, newest first: activity type (IndoorCycling, " +
        "Running, Walking, Hiking, OutdoorCycling, Rowing, Elliptical, SkiErgometer, StairStepper or Treadmill (Laufband)) " +
        "with its German " +
        "label, name of the guided template (null for free sessions), start and end as clock times, duration in minutes as active time " +
        "without pauses, pausedMinutes (sum of pauses, 0 without pause), average and maximum heart rate in bpm " +
        "(from the recorded series without paused samples, null without signal; a session logged without a series " +
        "shows the average given when logging and no maximum), distance in km, average power in watts, inclinePercent " +
        "(average treadmill incline in percent, null when not given or not a treadmill session), energy in " +
        "kcal, note and source: null when recorded in Gainer, healthKit when imported from Apple Health, manual when " +
        "logged afterwards by an assistant (log_cardio_session), with sourceName naming the recording app or device " +
        "(e.g. Apple Watch, Garmin Connect) or the connected app that logged it, hasTrack (true when Gainer " +
        "recorded a GPS track outdoors on the phone or the Apple Watch; the distance then comes from the track) and elevationGainM (climb of the track in " +
        "metres, null without altitudes or track), cardioBlockId (cardio block of a workout or plan the user started the " +
        "session from, else null) and completedPlanId (plan without exercises it completed, else null). Defaults to the last 30 days; at most 366 days. Use " +
        "get_cardio_session for the series, splits and best efforts. " + GainerMcpTools.WorkoutEnergyDescription)]
    public async Task<CardioSessionListResult> ListCardioSessions(
        [Description("First local day (YYYY-MM-DD); default 30 days before through.")] DateOnly? from = null,
        [Description("Last local day (YYYY-MM-DD); default today.")] DateOnly? through = null,
        CancellationToken cancellationToken = default)
    {
        (DateOnly start, DateOnly end) = McpDates.Range(timeProvider, from, through, 30, MaximumCardioDays);
        IReadOnlyList<CardioSessionSummary> sessions = await cardio.ListAsync(start, end, McpDates.TimeZone, cancellationToken);
        return new CardioSessionListResult(start, end, sessions
            .Select(item => new CardioSessionListItemResult(
                item.SessionId,
                item.ActivityType,
                CardioActivityTypes.Label(item.ActivityType),
                item.TemplateName,
                item.StartedAtUtc,
                item.EndedAtUtc,
                Minutes(CardioPauses.ActiveDuration(item.StartedAtUtc, item.EndedAtUtc, item.Pauses)),
                Minutes(TimeSpan.FromSeconds(CardioPauses.TotalSeconds(item.Pauses))),
                item.AverageHeartRateBpm,
                item.MaxHeartRateBpm,
                item.DistanceKm,
                item.AveragePowerWatts,
                item.EnergyKcal,
                item.Notes,
                item.Source,
                item.SourceName,
                item.EnergyMethod,
                item.TrackRecorded,
                item.ElevationGainM,
                item.InclinePercent,
                item.CardioBlockId,
                item.CompletedPlanId))
            .ToList());
    }

    [McpServerTool(Name = "get_cardio_session", Title = "Cardio-Einheit", ReadOnly = true, Idempotent = true,
        OpenWorld = false, UseStructuredContent = true)]
    [Description("One cardio session in full: the fields of list_cardio_sessions (including source, sourceName, " +
        "cardioBlockId and completedPlanId) " +
        "plus the target heart rate zone, " +
        "the heart rate series in bpm (one value per sampleIntervalSeconds from the start; 0 means no signal), the " +
        "RR intervals in ms as recorded, the sensor name, the planned phases of a guided session (offset and " +
        "duration in seconds in active time, name, zone), the pauses (start and end offset in seconds from the start; " +
        "the heart rate keeps recording during a pause) with pausedSeconds, and the recovery heart rate at the end " +
        "and one minute later. Metrics as on the app's detail screen: active duration in seconds (active time without " +
        "pauses), average heart rate with decimals, time and share (percent of samples with signal) in the target " +
        "zone, all without samples that start in a pause, where with phases the zone of the phase at each sample counts and " +
        "otherwise the session's target zone (omitted without any zone or signal), HRV as RMSSD in ms from the RR " +
        "intervals (values outside 300-2000 ms and jumps above 20 % are artifacts; omitted below 30 valid differences) " +
        "and the recovery change in bpm (end minus start, negative is a drop). Heart rate zones and the weekly cardio " +
        "target are stored only on the phone, so zone progress is not available; maximum and resting heart rate " +
        "come from get_profile. strava is the session's Strava state as on the detail screen: status Pending or " +
        "Processing while it is being sent, Completed with the Strava activityId, Failed when sending failed (the user " +
        "can send it again; errorCode strava_unconfirmed means Strava did not confirm the creation of a logged " +
        "session (no answer, a server error or an unreadable answer), so it may be there already: let the user check " +
        "Strava first); null when Strava is not connected or nothing was sent for this session. " +
        "Outdoor sessions recorded with GPS (hasTrack) also carry elevationGainM and elevationLossM in whole metres " +
        "(null without altitudes), splits per full kilometre plus the rest (index from 1, distanceM, activeSeconds, " +
        "elevation and average heart rate of the split, null when unknown), bestEfforts (running 1, 5, 10 km, half " +
        "and full marathon; outdoor cycling 10, 20, 40 km: fastest stretch in active seconds, its start in active " +
        "seconds, isPersonalBest when faster than every best effort of that distance in earlier sessions of the same " +
        "activity type) and routeSummary (pointCount, isLoop when start and finish lie less than 200 m apart, " +
        "startToFinishMeters, maxDistanceFromStartMeters; null while the phone has not uploaded the track). Request " +
        "coordinates with includeTrack only when the user asks about the route. " +
        GainerMcpTools.WorkoutEnergyDescription)]
    public async Task<CardioSessionResult> GetCardioSession(
        [Description("ID of the session from list_cardio_sessions.")] Guid sessionId,
        [Description("True adds track: at most 1,000 points of the GPS track as [offsetSeconds from the start (clock " +
            "time), latitude, longitude in degrees with 6 decimals, altitudeM to 0.1 m or null], simplified along the " +
            "route. Only when the user asks about the route; default false.")] bool includeTrack = false,
        CancellationToken cancellationToken = default)
    {
        CardioSessionSnapshot session = await cardio.GetAsync(sessionId, cancellationToken)
            ?? throw new McpException(NotFound);
        StravaExportState? export = await strava.GetExportAsync(StravaExportKind.Cardio, sessionId, cancellationToken);
        return await DetailAsync(session, export, (cardio, tracks), includeTrack, cancellationToken);
    }

    /// <summary>
    /// The session as get_cardio_session returns it: <see cref="Session"/> plus the best efforts with their
    /// personal-best flag, the route summary and, on request, the thinned track.
    /// </summary>
    internal static async Task<CardioSessionResult> DetailAsync(
        CardioSessionSnapshot session,
        StravaExportState? export,
        (ICardioSessionQueries Cardio, ICardioTrackStore Tracks) sources,
        bool includeTrack,
        CancellationToken cancellationToken)
    {
        // Only an own session reaches this point; the store reads the track of the current user only.
        CardioTrackValues? track = session.TrackRecorded
            ? await sources.Tracks.GetAsync(session.SessionId, cancellationToken)
            : null;
        return Session(session, export) with
        {
            BestEfforts = await BestEffortsAsync(sources.Cardio, session, cancellationToken),
            RouteSummary = track is null ? null : CardioRouteSummaryResult.From(GpsRouteSummary.Of(track)),
            Track = includeTrack && track is not null ? TrackPoints(track, session.Pauses) : null,
        };
    }

    /// <summary>The session with its Strava state, without the values <see cref="DetailAsync"/> queries.</summary>
    internal static CardioSessionResult Session(CardioSessionSnapshot session, StravaExportState? export)
    {
        CardioAnalysis analysis = CardioAnalysis.Of(session);
        int[] active = CardioHeartRate.Active(session.HeartRateBpm, session.SampleIntervalSeconds, session.Pauses).ToArray();
        return new CardioSessionResult(
            session.SessionId,
            session.ActivityType,
            CardioActivityTypes.Label(session.ActivityType),
            session.TemplateName,
            session.StartedAtUtc,
            session.EndedAtUtc,
            Minutes(analysis.ActiveDuration),
            Minutes(TimeSpan.FromSeconds(CardioPauses.TotalSeconds(session.Pauses))),
            CardioHeartRate.AverageOr(active, session.AverageHeartRateBpm),
            CardioHeartRate.Maximum(active),
            session.DistanceKm,
            session.AveragePowerWatts,
            session.EnergyKcal,
            session.Notes,
            session.TargetZone is { } zone ? new CardioZoneResult(zone.LowBpm, zone.HighBpm) : null,
            session.SampleIntervalSeconds,
            session.HeartRateBpm,
            session.RrIntervalsMs,
            session.SensorName,
            (session.Phases ?? [])
                .Select(phase => new CardioPhaseResult(
                    phase.StartOffsetSeconds, phase.DurationSeconds, phase.Name, phase.LowBpm, phase.HighBpm))
                .ToList(),
            (session.Pauses ?? [])
                .Select(pause => new CardioPauseResult(pause.StartOffsetSeconds, pause.EndOffsetSeconds))
                .ToList(),
            CardioPauses.TotalSeconds(session.Pauses),
            session.RecoveryStartBpm,
            session.RecoveryEndBpm,
            session.Source,
            session.SourceName,
            new CardioMetricsResult(
                (int)analysis.ActiveDuration.TotalSeconds,
                TrainingStatistics.RoundForOutput(analysis.AverageBpm) ?? session.AverageHeartRateBpm,
                analysis.ZoneShare is null ? null : (int)analysis.TimeInZone.TotalSeconds,
                analysis.ZoneShare is { } share ? TrainingStatistics.RoundForOutput(share * 100) : null,
                analysis.RmssdMs,
                analysis.RecoveryDropBpm),
            session.EnergyMethod,
            export is null ? null : CardioStravaResult.From(export))
        {
            HasTrack = session.TrackRecorded,
            ElevationGainM = session.ElevationGainM,
            ElevationLossM = session.ElevationLossM,
            Splits = session.Splits?.Select(CardioSplitResult.From).ToList(),
            InclinePercent = session.InclinePercent,
            CardioBlockId = session.CardioBlockId,
            CompletedPlanId = session.CompletedPlanId,
        };
    }

    private static async Task<IReadOnlyList<CardioBestEffortResult>?> BestEffortsAsync(
        ICardioSessionQueries cardio, CardioSessionSnapshot session, CancellationToken cancellationToken)
    {
        if (session.BestEfforts is not { Count: > 0 } efforts) return null;
        IReadOnlyList<CardioBestEffortValues> earlier = await cardio.EarlierBestEffortsAsync(
            session.ActivityType, session.StartedAtUtc, cancellationToken);
        return efforts
            .Select(effort => new CardioBestEffortResult(
                effort.DistanceM, effort.Seconds, effort.StartOffsetSeconds, CardioPersonalBests.IsPersonalBest(effort, earlier)))
            .ToList();
    }

    /// <summary>Points as [offset in s, latitude, longitude, altitude in m or null], thinned like the app does.</summary>
    private static List<decimal?[]> TrackPoints(CardioTrackValues track, IReadOnlyList<CardioPauseValues>? pauses)
    {
        CardioTrackValues thinned = GpsTrackThinning.Thin(track, pauses, GpsTrack.McpMaximumPoints);
        IReadOnlyList<int?> altitudes = thinned.Altitudes();
        return Enumerable.Range(0, thinned.Count)
            .Select(index => new decimal?[]
            {
                thinned.OffsetsMs[index] / 1_000m,
                thinned.LatitudesE6[index] / 1_000_000m,
                thinned.LongitudesE6[index] / 1_000_000m,
                altitudes[index] is { } altitude ? altitude / 10m : null,
            })
            .ToList();
    }

    /// <summary>The average incline as the app's detail screen shows it, e.g. „2,0 %“.</summary>
    internal static string Incline(decimal inclinePercent) =>
        $"{inclinePercent.ToString("0.0", CultureInfo.GetCultureInfo("de-DE"))} %";

    internal static int Minutes(TimeSpan duration) =>
        (int)Math.Round(duration.TotalMinutes, MidpointRounding.AwayFromZero);
}

public sealed record CardioSessionListResult(
    DateOnly From,
    DateOnly Through,
    IReadOnlyList<CardioSessionListItemResult> Sessions);

public sealed record CardioSessionListItemResult(
    Guid SessionId,
    string ActivityType,
    string ActivityLabel,
    string? TemplateName,
    DateTime StartedAtUtc,
    DateTime EndedAtUtc,
    int DurationMinutes,
    int PausedMinutes,
    int? AverageHeartRateBpm,
    int? MaxHeartRateBpm,
    decimal? DistanceKm,
    decimal? AveragePowerWatts,
    decimal? EnergyKcal,
    string? Notes,
    string? Source,
    string? SourceName,
    string? EnergyMethod = null,
    bool HasTrack = false,
    int? ElevationGainM = null,
    decimal? InclinePercent = null,
    Guid? CardioBlockId = null,
    Guid? CompletedPlanId = null);

public sealed record CardioSessionResult(
    Guid SessionId,
    string ActivityType,
    string ActivityLabel,
    string? TemplateName,
    DateTime StartedAtUtc,
    DateTime EndedAtUtc,
    int DurationMinutes,
    int PausedMinutes,
    int? AverageHeartRateBpm,
    int? MaxHeartRateBpm,
    decimal? DistanceKm,
    decimal? AveragePowerWatts,
    decimal? EnergyKcal,
    string? Notes,
    CardioZoneResult? TargetZone,
    int SampleIntervalSeconds,
    IReadOnlyList<int> HeartRateBpm,
    IReadOnlyList<int> RrIntervalsMs,
    string? SensorName,
    IReadOnlyList<CardioPhaseResult> Phases,
    IReadOnlyList<CardioPauseResult> Pauses,
    int PausedSeconds,
    int? RecoveryStartBpm,
    int? RecoveryEndBpm,
    string? Source,
    string? SourceName,
    CardioMetricsResult Metrics,
    string? EnergyMethod = null,
    CardioStravaResult? Strava = null)
{
    /// <summary>True when Gainer recorded a GPS track on the phone or the Apple Watch; the track may not be uploaded yet.</summary>
    public bool HasTrack { get; init; }
    public int? ElevationGainM { get; init; }
    public int? ElevationLossM { get; init; }

    /// <summary>Average treadmill incline in percent; null when not given.</summary>
    public decimal? InclinePercent { get; init; }

    /// <summary>Cardio block of a workout or plan the session was started from.</summary>
    public Guid? CardioBlockId { get; init; }

    /// <summary>Plan without exercises this session completed.</summary>
    public Guid? CompletedPlanId { get; init; }
    public IReadOnlyList<CardioSplitResult>? Splits { get; init; }
    public IReadOnlyList<CardioBestEffortResult>? BestEfforts { get; init; }

    /// <summary>Null while the track is not on the server.</summary>
    public CardioRouteSummaryResult? RouteSummary { get; init; }

    /// <summary>Only with includeTrack: [offsetSeconds, latitude, longitude, altitudeM].</summary>
    public IReadOnlyList<decimal?[]>? Track { get; init; }
}

public sealed record CardioSplitResult(
    int Index,
    int DistanceM,
    int ActiveSeconds,
    int? ElevationGainM,
    int? ElevationLossM,
    int? AverageHeartRateBpm)
{
    internal static CardioSplitResult From(CardioSplitValues split) => new(
        split.Index, split.DistanceM, split.ActiveSeconds, split.ElevationGainM, split.ElevationLossM, split.AverageHeartRateBpm);
}

public sealed record CardioBestEffortResult(int DistanceM, int Seconds, int StartOffsetSeconds, bool IsPersonalBest);

public sealed record CardioRouteSummaryResult(
    int PointCount,
    bool IsLoop,
    int StartToFinishMeters,
    int MaxDistanceFromStartMeters)
{
    internal static CardioRouteSummaryResult? From(GpsRouteSummary? summary) => summary is null
        ? null
        : new(summary.PointCount, summary.IsLoop, summary.StartToFinishMeters, summary.MaxDistanceFromStartMeters);
}

public sealed record CardioMetricsResult(
    int ActiveDurationSeconds,
    decimal? AverageHeartRateBpm,
    int? TimeInTargetZoneSeconds,
    decimal? TargetZoneSharePercent,
    int? HrvRmssdMs,
    int? RecoveryChangeBpm);

public sealed record CardioZoneResult(int LowBpm, int HighBpm);

public sealed record CardioPhaseResult(int StartOffsetSeconds, int DurationSeconds, string Name, int? LowBpm, int? HighBpm);

public sealed record CardioPauseResult(int StartOffsetSeconds, int EndOffsetSeconds);
