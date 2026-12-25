using System.Globalization;
using System.Text;
using System.Xml;
using Gainer.Core.Training;

namespace Gainer.Core.Integrations;

/// <summary>A file upload for Strava: TCX with UTC times, so Strava applies the athlete's own time zone.</summary>
public sealed record StravaUpload(
    string ExternalId,
    string Name,
    string? Description,
    bool Trainer,
    byte[] TcxFile,
    string? SportTypeAfterUpload);

/// <summary>
/// A manual Strava activity without a file (<c>POST /activities</c>) for a session logged without a series (#834).
/// <see cref="StartDateLocal"/> is the local wall time without offset (<c>yyyy-MM-ddTHH:mm:ss</c>).
/// </summary>
public sealed record StravaManualActivity(
    string Name,
    string SportType,
    string StartDateLocal,
    int ElapsedSeconds,
    string? Description,
    decimal? DistanceMeters,
    bool Trainer);

public sealed record StravaStrengthExercise(string Name, IReadOnlyList<StravaStrengthSet> Sets);

public sealed record StravaStrengthSet(
    WorkoutSetType SetType,
    decimal? WeightKg,
    int? Repetitions,
    int? DurationSeconds = null,
    int? DistanceMeters = null);

/// <summary>Builds what Gainer sends to Strava. Pure functions; no I/O.</summary>
public static class StravaActivityContent
{
    public const int MaximumDescriptionLength = 2_000;

    /// <summary>Strava <c>sport_type</c> of a strength workout, set after the upload.</summary>
    public const string StrengthSportType = "WeightTraining";

    /// <summary>
    /// Strava <c>sport_type</c> of indoor cycling without a file; an upload leaves it to what Strava derives.
    /// </summary>
    public const string RideSportType = "Ride";
    private const string TcxNamespace = "http://www.garmin.com/xmlschemas/TrainingCenterDatabase/v2";
    private static readonly CultureInfo German = CultureInfo.GetCultureInfo("de-DE");

    public static string ExternalId(StravaExportKind kind, Guid resourceId) =>
        $"gainer-{StravaExportNames.ToWire(kind)}-{resourceId:N}";

    /// <summary>
    /// Builds the upload of a cardio session. With a GPS <paramref name="track"/> every track point carries its
    /// position, altitude, the distance along the track (none between segments) and the heart rate of its interval;
    /// without one the points follow the heart rate series and the distance grows evenly.
    /// </summary>
    public static StravaUpload ForCardio(CardioSession session, CardioTrackValues? track = null)
    {
        ArgumentNullException.ThrowIfNull(session);
        DateTime start = DateTime.SpecifyKind(session.StartedAtUtc, DateTimeKind.Utc);
        DateTime end = DateTime.SpecifyKind(session.EndedAtUtc, DateTimeKind.Utc);
        double totalSeconds = Math.Max(1, (end - start).TotalSeconds);
        double? totalMeters = session.DistanceKm is { } km ? (double)km * 1_000 : null;
        int[] beats = session.HeartRateBpm.Where(value => value > 0).ToArray();

        List<TrackPoint> points = track is { Count: > 0 }
            ? GpsPoints(session, start, track)
            : HeartRatePoints(session, start, end, totalSeconds, totalMeters);

        byte[] file = Tcx(
            TcxSport(session.ActivityType),
            start,
            new TcxLap(
                totalSeconds,
                totalMeters,
                session.EnergyKcal,
                beats.Length == 0 ? null : (int)Math.Round(beats.Average()),
                beats.Length == 0 ? null : beats.Max()),
            points);

        var description = new List<string>();
        if (!string.IsNullOrWhiteSpace(session.Notes)) description.Add(session.Notes.Trim());
        if (session.TargetZoneLowBpm is { } low && session.TargetZoneHighBpm is { } high)
        {
            description.Add($"Zielbereich {low}–{high} bpm");
        }
        if (session.AveragePowerWatts is { } watts)
        {
            description.Add($"Ø {Number(watts)} W");
        }

        return new StravaUpload(
            ExternalId(StravaExportKind.Cardio, session.Id),
            string.IsNullOrWhiteSpace(session.TemplateName) ? ActivityName(session.ActivityType) : session.TemplateName.Trim(),
            Description(description),
            Trainer: CardioActivityTypes.IsIndoor(session.ActivityType),
            file,
            SportTypeAfterUpload: CardioSportType(session.ActivityType));
    }

    private static List<TrackPoint> HeartRatePoints(
        CardioSession session, DateTime start, DateTime end, double totalSeconds, double? totalMeters)
    {
        var points = new List<TrackPoint>();
        for (int index = 0; index < session.HeartRateBpm.Length; index++)
        {
            double offset = (double)index * session.SampleIntervalSeconds;
            if (offset >= totalSeconds) break;
            double? distance = totalMeters is { } meters ? meters * offset / totalSeconds : null;
            points.Add(new TrackPoint(start.AddSeconds(offset), distance, HeartRateAt(session, index)));
        }
        points.Add(new TrackPoint(end, totalMeters, null));
        return points;
    }

    /// <summary>One point per GPS point; the heart rate comes from the interval the point lies in.</summary>
    private static List<TrackPoint> GpsPoints(CardioSession session, DateTime start, CardioTrackValues track)
    {
        double[] meters = GpsTrack.CumulativeMeters(track, session.Pauses);
        IReadOnlyList<int?> altitudes = track.Altitudes();
        long intervalMs = Math.Max(1, session.SampleIntervalSeconds) * 1_000L;
        var points = new List<TrackPoint>(track.Count);
        for (int index = 0; index < track.Count; index++)
        {
            int offsetMs = track.OffsetsMs[index];
            points.Add(new TrackPoint(
                start.AddMilliseconds(offsetMs),
                meters[index],
                HeartRateAt(session, (int)(offsetMs / intervalMs)),
                new TrackPosition(track.LatitudesE6[index], track.LongitudesE6[index], altitudes[index])));
        }
        return points;
    }

    private static int? HeartRateAt(CardioSession session, int index) =>
        index >= 0 && index < session.HeartRateBpm.Length && session.HeartRateBpm[index] > 0
            ? session.HeartRateBpm[index]
            : null;

    /// <summary>
    /// The manual activity of a session logged afterwards: name and type as for an upload (indoor cycling becomes a
    /// trainer ride), the start as local time in <paramref name="timeZone"/>, the wall-clock duration, the distance and
    /// a description with the note and the average heart rate.
    /// </summary>
    public static StravaManualActivity ForManualCardio(CardioSession session, TimeZoneInfo timeZone)
    {
        ArgumentNullException.ThrowIfNull(session);
        ArgumentNullException.ThrowIfNull(timeZone);
        DateTime start = DateTime.SpecifyKind(session.StartedAtUtc, DateTimeKind.Utc);
        DateTime end = DateTime.SpecifyKind(session.EndedAtUtc, DateTimeKind.Utc);
        var description = new List<string>();
        if (!string.IsNullOrWhiteSpace(session.Notes)) description.Add(session.Notes.Trim());
        if (session.AverageHeartRateBpm is { } average) description.Add($"Ø {average} bpm");
        return new StravaManualActivity(
            string.IsNullOrWhiteSpace(session.TemplateName) ? ActivityName(session.ActivityType) : session.TemplateName.Trim(),
            CardioSportType(session.ActivityType) ?? RideSportType,
            TimeZoneInfo.ConvertTimeFromUtc(start, timeZone).ToString("yyyy-MM-dd'T'HH:mm:ss", CultureInfo.InvariantCulture),
            (int)Math.Max(1, Math.Round((end - start).TotalSeconds)),
            Description(description),
            session.DistanceKm is { } km ? km * 1_000 : null,
            Trainer: CardioActivityTypes.IsIndoor(session.ActivityType));
    }

    public static StravaUpload ForStrength(Workout workout, IReadOnlyList<StravaStrengthExercise> exercises)
    {
        ArgumentNullException.ThrowIfNull(workout);
        ArgumentNullException.ThrowIfNull(exercises);
        DateTime start = DateTime.SpecifyKind(workout.StartedAtUtc, DateTimeKind.Utc);
        DateTime end = DateTime.SpecifyKind(
            workout.EndedAtUtc ?? throw new ArgumentException("The workout has not ended.", nameof(workout)),
            DateTimeKind.Utc);
        double totalSeconds = Math.Max(1, (end - start).TotalSeconds);
        byte[] file = Tcx(
            "Other",
            start,
            new TcxLap(totalSeconds, null, null, null, null),
            [new TrackPoint(start, null, null), new TrackPoint(start.AddSeconds(totalSeconds), null, null)]);

        var description = new List<string>();
        foreach (StravaStrengthExercise exercise in exercises)
        {
            string? summary = SetSummary(exercise.Sets);
            if (summary is not null) description.Add($"{exercise.Name}: {summary}");
        }
        if (!string.IsNullOrWhiteSpace(workout.Notes)) description.Add(workout.Notes.Trim());

        return new StravaUpload(
            ExternalId(StravaExportKind.Strength, workout.Id),
            string.IsNullOrWhiteSpace(workout.Title) ? "Krafttraining" : workout.Title.Trim(),
            Description(description),
            Trainer: false,
            file,
            SportTypeAfterUpload: StrengthSportType);
    }

    /// <summary>
    /// Working sets in order, equal neighbours merged: „3 × 8 · 80 kg, 1 × 6 · 85 kg“, in time or distance
    /// „3 × 45 s“ and „2 × 32 kg · 40 m“. Warm-up sets are left out.
    /// </summary>
    public static string? SetSummary(IReadOnlyList<StravaStrengthSet> sets)
    {
        var groups = new List<(StravaStrengthSet Set, int Count)>();
        foreach (StravaStrengthSet set in sets.Where(item => item.SetType != WorkoutSetType.Warmup))
        {
            // The set type does not show in the text, so a drop set merges with an equal normal set.
            StravaStrengthSet values = set with { SetType = WorkoutSetType.Normal };
            if (groups.Count > 0 && groups[^1].Set == values)
            {
                groups[^1] = groups[^1] with { Count = groups[^1].Count + 1 };
            }
            else
            {
                groups.Add((values, 1));
            }
        }
        if (groups.Count == 0) return null;
        return string.Join(", ", groups.Select(group => GroupText(group.Set, group.Count)));
    }

    private static string GroupText(StravaStrengthSet set, int sets)
    {
        string? weight = set.WeightKg is { } kg ? $"{Number(kg)} kg" : null;
        if (TimedSetText.Values(weight, set.DistanceMeters, set.DurationSeconds) is { } timed) return $"{sets} × {timed}";
        string count;
        if (set.Repetitions is { } reps) count = $"{sets} × {reps}";
        else if (sets == 1) count = "1 Satz";
        else count = $"{sets} Sätze";
        return weight is null ? count : $"{count} · {weight}";
    }

    private static string ActivityName(string activityType) =>
        CardioActivityTypes.IsKnown(activityType) ? CardioActivityTypes.Label(activityType) : "Cardio";

    /// <summary>TCX knows only Biking, Running and Other; <see cref="CardioSportType"/> refines the type after the upload.</summary>
    private static string TcxSport(string activityType) => activityType switch
    {
        CardioActivityTypes.IndoorCycling or CardioActivityTypes.OutdoorCycling => "Biking",
        CardioActivityTypes.Running or CardioActivityTypes.Treadmill => "Running",
        _ => "Other",
    };

    /// <summary>Strava <c>sport_type</c> set after the upload; null keeps what Strava derived (indoor cycling).</summary>
    public static string? CardioSportType(string activityType) => activityType switch
    {
        CardioActivityTypes.Running or CardioActivityTypes.Treadmill => "Run",
        CardioActivityTypes.Walking => "Walk",
        CardioActivityTypes.Hiking => "Hike",
        CardioActivityTypes.OutdoorCycling => "Ride",
        CardioActivityTypes.Rowing => "Rowing",
        CardioActivityTypes.Elliptical => "Elliptical",
        CardioActivityTypes.SkiErgometer => "NordicSki",
        CardioActivityTypes.StairStepper => "StairStepper",
        _ => null,
    };

    private static string? Description(List<string> lines)
    {
        if (lines.Count == 0) return null;
        string text = string.Join("\n", lines);
        return text.Length <= MaximumDescriptionLength ? text : text[..(MaximumDescriptionLength - 1)] + "…";
    }

    private static string Number(decimal value) => value.ToString("0.##", German);

    private static string Time(DateTime value) => value.ToString("yyyy-MM-dd'T'HH:mm:ss'Z'", CultureInfo.InvariantCulture);

    private static string Invariant(double value) => value.ToString("0.##", CultureInfo.InvariantCulture);

    private static byte[] Tcx(
        string sport,
        DateTime start,
        TcxLap lap,
        IReadOnlyList<TrackPoint> points)
    {
        var settings = new XmlWriterSettings { Encoding = new UTF8Encoding(false), Indent = false };
        using var stream = new MemoryStream();
        using (var writer = XmlWriter.Create(stream, settings))
        {
            writer.WriteStartDocument();
            writer.WriteStartElement("TrainingCenterDatabase", TcxNamespace);
            writer.WriteStartElement("Activities", TcxNamespace);
            writer.WriteStartElement("Activity", TcxNamespace);
            writer.WriteAttributeString("Sport", sport);
            writer.WriteElementString("Id", TcxNamespace, Time(start));
            writer.WriteStartElement("Lap", TcxNamespace);
            writer.WriteAttributeString("StartTime", Time(start));
            writer.WriteElementString("TotalTimeSeconds", TcxNamespace, Invariant(lap.TotalSeconds));
            writer.WriteElementString("DistanceMeters", TcxNamespace, Invariant(lap.TotalMeters ?? 0));
            int calories = lap.EnergyKcal is { } kcal ? (int)Math.Clamp(Math.Round(kcal), 0, ushort.MaxValue) : 0;
            writer.WriteElementString("Calories", TcxNamespace, calories.ToString(CultureInfo.InvariantCulture));
            if (lap.AverageBpm is { } average) WriteBpm(writer, "AverageHeartRateBpm", average);
            if (lap.MaximumBpm is { } maximum) WriteBpm(writer, "MaximumHeartRateBpm", maximum);
            writer.WriteElementString("Intensity", TcxNamespace, "Active");
            writer.WriteElementString("TriggerMethod", TcxNamespace, "Manual");
            writer.WriteStartElement("Track", TcxNamespace);
            foreach (TrackPoint point in points)
            {
                writer.WriteStartElement("Trackpoint", TcxNamespace);
                writer.WriteElementString("Time", TcxNamespace, Time(point.At));
                if (point.Position is { } position) WritePosition(writer, position);
                if (point.DistanceMeters is { } meters)
                {
                    writer.WriteElementString("DistanceMeters", TcxNamespace, Invariant(meters));
                }
                if (point.Bpm is { } bpm) WriteBpm(writer, "HeartRateBpm", bpm);
                writer.WriteEndElement();
            }
            writer.WriteEndElement();
            writer.WriteEndElement();
            writer.WriteEndElement();
            writer.WriteEndElement();
            writer.WriteEndElement();
            writer.WriteEndDocument();
        }
        return stream.ToArray();
    }

    /// <summary>Garmin XSD order: <c>Position</c> and <c>AltitudeMeters</c> come after <c>Time</c>, before the distance.</summary>
    private static void WritePosition(XmlWriter writer, TrackPosition position)
    {
        writer.WriteStartElement("Position", TcxNamespace);
        writer.WriteElementString("LatitudeDegrees", TcxNamespace, Degrees(position.LatitudeE6));
        writer.WriteElementString("LongitudeDegrees", TcxNamespace, Degrees(position.LongitudeE6));
        writer.WriteEndElement();
        if (position.AltitudeDm is { } altitude)
        {
            writer.WriteElementString(
                "AltitudeMeters", TcxNamespace, (altitude / 10m).ToString("0.0", CultureInfo.InvariantCulture));
        }
    }

    private static string Degrees(int e6) => (e6 / 1_000_000m).ToString("0.000000", CultureInfo.InvariantCulture);

    private static void WriteBpm(XmlWriter writer, string element, int bpm)
    {
        writer.WriteStartElement(element, TcxNamespace);
        writer.WriteElementString("Value", TcxNamespace, Math.Clamp(bpm, 1, 255).ToString(CultureInfo.InvariantCulture));
        writer.WriteEndElement();
    }

    private sealed record TcxLap(
        double TotalSeconds,
        double? TotalMeters,
        decimal? EnergyKcal,
        int? AverageBpm,
        int? MaximumBpm);

    private sealed record TrackPoint(DateTime At, double? DistanceMeters, int? Bpm, TrackPosition? Position = null);

    private sealed record TrackPosition(int LatitudeE6, int LongitudeE6, int? AltitudeDm);
}
