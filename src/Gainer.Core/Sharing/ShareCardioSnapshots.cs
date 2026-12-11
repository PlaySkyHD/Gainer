using Gainer.Core.Training;

namespace Gainer.Core.Sharing;

/// <summary>
/// A cardio session of the session's user as the share builder reads it: the session, its stored track (null when none
/// is stored) and the best efforts of earlier sessions of the same activity type.
/// </summary>
public sealed record ShareCardioInput(
    CardioSessionSnapshot Session,
    CardioTrackValues? Track,
    IReadOnlyList<CardioBestEffortValues> EarlierBestEfforts);

/// <summary>
/// The snapshot of a shared cardio session (#844). Splits, ascent and best efforts are the stored values of the session;
/// heart rate figures come from <see cref="CardioAnalysis.Of" /> like the app's detail screen. Without effective heart
/// rate no bpm value is in the result, not even per split.
/// </summary>
public static class ShareCardioSnapshots
{
    /// <summary>The heart rate chart has at most this many points.</summary>
    public const int MaxCurvePoints = 300;

    /// <summary>A session can be shared with a recorded track or a distance.</summary>
    public static bool IsShareable(CardioSessionSnapshot session)
    {
        ArgumentNullException.ThrowIfNull(session);
        return session.TrackRecorded || session.DistanceKm is > 0;
    }

    /// <summary>A series with a value above 0 or an average given without a series (#834).</summary>
    public static bool HasHeartRate(CardioSessionSnapshot session)
    {
        ArgumentNullException.ThrowIfNull(session);
        return session.HeartRateBpm.Any(bpm => bpm > 0) || session.AverageHeartRateBpm is not null;
    }

    /// <summary>The session as the page shows it with the effective <paramref name="include" />.</summary>
    public static SharedCardioSession Session(ShareCardioInput input, ShareLinkInclude include, TimeZoneInfo timeZone)
    {
        ArgumentNullException.ThrowIfNull(input);
        ArgumentNullException.ThrowIfNull(include);
        CardioSessionSnapshot session = input.Session;
        CardioAnalysis analysis = CardioAnalysis.Of(session);
        bool heartRate = include.HeartRate && HasHeartRate(session);
        return new SharedCardioSession
        {
            ActivityType = session.ActivityType,
            Activity = CardioActivityTypes.Label(session.ActivityType),
            StartLocal = Local(session.StartedAtUtc, timeZone),
            EndLocal = Local(session.EndedAtUtc, timeZone),
            ActiveSeconds = (int)analysis.ActiveDuration.TotalSeconds,
            DistanceKm = session.DistanceKm,
            DistanceFromGps = session.TrackRecorded,
            ElevationGainM = session.ElevationGainM,
            ElevationLossM = session.ElevationLossM,
            // A cardio page never shows body weight, so an estimate never appears (#930).
            Energy = SharedEnergy.Visible(session.EnergyKcal, session.EnergyMethod, withBodyWeight: false),
            EnergyHidden = SharedEnergy.IsHidden(session.EnergyKcal, session.EnergyMethod, withBodyWeight: false),
            Splits = (session.Splits ?? [])
                .Select(split => new SharedSplit(
                    split.Index,
                    split.DistanceM,
                    split.ActiveSeconds,
                    split.ElevationGainM,
                    split.ElevationLossM,
                    heartRate ? split.AverageHeartRateBpm : null))
                .ToArray(),
            Elevation = input.Track is { } elevationTrack ? ShareCardioElevation.Profile(elevationTrack, session.Pauses) : null,
            BestEfforts = (session.BestEfforts ?? [])
                .Select(effort => new SharedBestEffort(
                    effort.DistanceM, effort.Seconds, CardioPersonalBests.IsPersonalBest(effort, input.EarlierBestEfforts)))
                .ToArray(),
            Route = input.Track is { } routeTrack ? ShareCardioRoute.Of(routeTrack, session.Pauses) : null,
            HeartRate = heartRate ? HeartRate(session, analysis) : null,
            Notes = include.Notes && !string.IsNullOrWhiteSpace(session.Notes) ? session.Notes.Trim() : null,
        };
    }

    /// <summary>
    /// Heart rate from the analysis; a session with only an average has neither maximum nor curve nor time in the
    /// target.
    /// </summary>
    private static SharedCardioHeartRate HeartRate(CardioSessionSnapshot session, CardioAnalysis analysis)
    {
        if (analysis.AverageBpm is not { } average)
        {
            return new SharedCardioHeartRate { AverageBpm = session.AverageHeartRateBpm, SensorName = session.SensorName };
        }

        IReadOnlyList<CardioPhaseValues> phases = session.Phases ?? [];
        bool targeted = analysis.ZoneShare is not null;
        return new SharedCardioHeartRate
        {
            AverageBpm = (int)Math.Round(average, MidpointRounding.AwayFromZero),
            MaximumBpm = analysis.MaxBpm,
            SensorName = session.SensorName,
            Curve = Curve(session),
            TargetZone = phases.Count == 0 && session.TargetZone is { } zone ? new SharedTargetZone(zone.LowBpm, zone.HighBpm) : null,
            Phases = phases.Count == 0
                ? null
                : phases
                    .Select(phase => new SharedPhase(
                        phase.StartOffsetSeconds, phase.DurationSeconds, phase.Name, phase.LowBpm, phase.HighBpm))
                    .ToArray(),
            TimeInZoneSeconds = targeted ? (int)analysis.TimeInZone.TotalSeconds : null,
            ZoneShare = analysis.ZoneShare,
        };
    }

    /// <summary>The series over the active time: samples whose start lies in a pause are left out, as in the analysis.</summary>
    private static SharedHeartRateCurve Curve(CardioSessionSnapshot session)
    {
        int interval = session.SampleIntervalSeconds;
        int[] active = session.HeartRateBpm
            .Where((_, index) => !CardioPauses.IsPaused(session.Pauses, index * interval))
            .ToArray();
        return ShareHeartRateCurves.Compress(active, active.Length, interval, MaxCurvePoints);
    }

    private static DateTime Local(DateTime utc, TimeZoneInfo timeZone) =>
        TimeZoneInfo.ConvertTimeFromUtc(DateTime.SpecifyKind(utc, DateTimeKind.Utc), timeZone);
}
