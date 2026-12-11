namespace Gainer.Core.Training;

/// <summary>
/// Distance and segments of a GPS track, port of <c>GpsTrack</c> and <c>GpsTrackTimeline</c> in gps_track.dart with
/// the same order of floating point operations; the rules are in contracts/fixtures/gps-track.json.
/// </summary>
public static class GpsTrack
{
    /// <summary>Mean earth radius (IUGG) in metres for distance and projection.</summary>
    public const double EarthRadiusMeters = 6371008.8;

    /// <summary>Most points get_cardio_session returns with includeTrack.</summary>
    public const int McpMaximumPoints = 1_000;

    /// <summary>Great-circle distance (haversine) between two points in metres.</summary>
    public static double DistanceMeters(int latitudeE6A, int longitudeE6A, int latitudeE6B, int longitudeE6B)
    {
        double lat1 = Radians(latitudeE6A);
        double lat2 = Radians(latitudeE6B);
        double dLat = lat2 - lat1;
        double dLon = Radians(longitudeE6B) - Radians(longitudeE6A);
        double sinLat = Math.Sin(dLat / 2);
        double sinLon = Math.Sin(dLon / 2);
        double h = sinLat * sinLat + Math.Cos(lat1) * Math.Cos(lat2) * sinLon * sinLon;
        return 2 * EarthRadiusMeters * Math.Asin(Math.Min(1.0, Math.Sqrt(h)));
    }

    /// <summary>Distance between the points at <paramref name="a"/> and <paramref name="b"/> of the track.</summary>
    public static double DistanceMeters(CardioTrackValues track, int a, int b)
    {
        ArgumentNullException.ThrowIfNull(track);
        return DistanceMeters(track.LatitudesE6[a], track.LongitudesE6[a], track.LatitudesE6[b], track.LongitudesE6[b]);
    }

    /// <summary>
    /// Index of the first point of each segment. A pause that lies fully or partly between two consecutive points
    /// (pause start · 1000 &lt; offset of the second and pause end · 1000 &gt; offset of the first) starts a new segment.
    /// </summary>
    public static IReadOnlyList<int> SegmentStarts(CardioTrackValues track, IReadOnlyList<CardioPauseValues>? pauses)
    {
        ArgumentNullException.ThrowIfNull(track);
        var starts = new List<int>();
        for (int index = 0; index < track.Count; index++)
        {
            if (index == 0 || PauseBetween(pauses, track.OffsetsMs[index - 1], track.OffsetsMs[index]))
            {
                starts.Add(index);
            }
        }
        return starts;
    }

    /// <summary>Distance up to each point in metres; nothing is added between segments.</summary>
    public static double[] CumulativeMeters(CardioTrackValues track, IReadOnlyList<CardioPauseValues>? pauses)
    {
        ArgumentNullException.ThrowIfNull(track);
        var meters = new double[track.Count];
        for (int index = 1; index < track.Count; index++)
        {
            meters[index] = PauseBetween(pauses, track.OffsetsMs[index - 1], track.OffsetsMs[index])
                ? meters[index - 1]
                : meters[index - 1] + DistanceMeters(track, index - 1, index);
        }
        return meters;
    }

    /// <summary>Half away from zero, like Dart's <c>round()</c>.</summary>
    public static int Round(double value) => (int)Math.Round(value, MidpointRounding.AwayFromZero);

    internal static double Radians(int e6) => e6 / 1e6 * Math.PI / 180;

    private static bool PauseBetween(IReadOnlyList<CardioPauseValues>? pauses, int previousMs, int currentMs) =>
        pauses?.Any(pause =>
            (long)pause.StartOffsetSeconds * 1000 < currentMs && (long)pause.EndOffsetSeconds * 1000 > previousMs) ?? false;
}

/// <summary>Rough shape of a track for MCP, without coordinates.</summary>
/// <param name="IsLoop">Start and finish lie closer than <see cref="LoopMeters"/> (unrounded distance).</param>
public sealed record GpsRouteSummary(int PointCount, bool IsLoop, int StartToFinishMeters, int MaxDistanceFromStartMeters)
{
    public const double LoopMeters = 200.0;

    /// <summary>Port of <c>GpsRouteSummary.of</c>; null without a point.</summary>
    public static GpsRouteSummary? Of(CardioTrackValues track)
    {
        ArgumentNullException.ThrowIfNull(track);
        if (track.Count == 0) return null;
        double maxDistance = 0.0;
        for (int index = 0; index < track.Count; index++)
        {
            maxDistance = Math.Max(maxDistance, GpsTrack.DistanceMeters(track, 0, index));
        }
        double startToFinish = GpsTrack.DistanceMeters(track, 0, track.Count - 1);
        return new GpsRouteSummary(
            track.Count,
            startToFinish < LoopMeters,
            GpsTrack.Round(startToFinish),
            GpsTrack.Round(maxDistance));
    }
}

/// <summary>
/// Thinning of a track: Ramer-Douglas-Peucker per segment with the smallest whole tolerance (1 m, 2 m …) that keeps
/// at most the given number of points; port of <c>GpsTrackThinning</c> in gps_track.dart.
/// </summary>
public static class GpsTrackThinning
{
    /// <summary>
    /// Indices of the points that stay: all while there are at most <paramref name="maxPoints"/>; otherwise the start and
    /// end of every segment plus the points whose RDP distance exceeds the tolerance.
    /// </summary>
    public static IReadOnlyList<int> KeptIndices(
        CardioTrackValues track, IReadOnlyList<CardioPauseValues>? pauses, int maxPoints)
    {
        ArgumentNullException.ThrowIfNull(track);
        return track.Count <= maxPoints
            ? Enumerable.Range(0, track.Count).ToArray()
            : KeptIndicesOfSegments(track, GpsTrack.SegmentStarts(track, pauses), maxPoints);
    }

    /// <summary>
    /// Like <see cref="KeptIndices(CardioTrackValues, IReadOnlyList{CardioPauseValues}, int)" />, with the segments
    /// given by the index of their first point (ascending, starting with 0) instead of the pauses.
    /// </summary>
    public static IReadOnlyList<int> KeptIndicesOfSegments(CardioTrackValues track, IReadOnlyList<int> starts, int maxPoints)
    {
        ArgumentNullException.ThrowIfNull(track);
        ArgumentNullException.ThrowIfNull(starts);
        int length = track.Count;
        if (length <= maxPoints) return Enumerable.Range(0, length).ToArray();
        var ends = new HashSet<int>();
        for (int segment = 0; segment < starts.Count; segment++)
        {
            ends.Add(starts[segment]);
            ends.Add(SegmentEnd(starts, segment, length));
        }
        double[] importance = Importance(track, starts, length);
        double tolerance = Tolerance(importance, maxPoints - ends.Count);
        return Enumerable.Range(0, length)
            .Where(index => ends.Contains(index) || importance[index] > tolerance)
            .ToArray();
    }

    /// <summary>The track itself while it has at most <paramref name="maxPoints"/> points, else the kept points.</summary>
    public static CardioTrackValues Thin(CardioTrackValues track, IReadOnlyList<CardioPauseValues>? pauses, int maxPoints)
    {
        ArgumentNullException.ThrowIfNull(track);
        if (track.Count <= maxPoints) return track;
        IReadOnlyList<int> kept = KeptIndices(track, pauses, maxPoints);
        IReadOnlyList<int?>? altitudes = track.AltitudesDm;
        return new CardioTrackValues(
            kept.Select(index => track.OffsetsMs[index]).ToArray(),
            kept.Select(index => track.LatitudesE6[index]).ToArray(),
            kept.Select(index => track.LongitudesE6[index]).ToArray(),
            altitudes is null ? null : kept.Select(index => altitudes[index]).ToArray());
    }

    private static int SegmentEnd(IReadOnlyList<int> starts, int segment, int length) =>
        segment + 1 < starts.Count ? starts[segment + 1] - 1 : length - 1;

    /// <summary>
    /// Tolerance up to which a point stays: its distance in the RDP tree, at most that of its ancestors (a point stays
    /// only when every split above it stays). Segment ends and points never split stay at 0.
    /// </summary>
    private static double[] Importance(CardioTrackValues track, IReadOnlyList<int> starts, int length)
    {
        (double X, double Y)[] projected = Project(track);
        var importance = new double[length];
        var stack = new Stack<(int From, int To, double Limit)>();
        for (int segment = 0; segment < starts.Count; segment++)
        {
            stack.Push((starts[segment], SegmentEnd(starts, segment, length), double.PositiveInfinity));
        }
        while (stack.Count > 0)
        {
            (int from, int to, double limit) = stack.Pop();
            if (to - from < 2) continue;
            (int index, double distance) = Farthest(projected, from, to);
            if (distance <= 0) continue;
            double value = Math.Min(distance, limit);
            importance[index] = value;
            stack.Push((from, index, value));
            stack.Push((index, to, value));
        }
        return importance;
    }

    /// <summary>Smallest whole tolerance ≥ 1 m at which at most <paramref name="room"/> points besides the segment ends stay.</summary>
    private static double Tolerance(double[] importance, int room)
    {
        double[] values = importance.Where(value => value > 1).OrderByDescending(value => value).ToArray();
        if (values.Length <= Math.Max(0, room)) return 1;
        if (room <= 0) return double.PositiveInfinity;
        return Math.Max(1, Math.Ceiling(values[room]));
    }

    /// <summary>The point farthest from the line between <paramref name="from"/> and <paramref name="to"/> (first on ties).</summary>
    private static (int Index, double Distance) Farthest((double X, double Y)[] points, int from, int to)
    {
        int best = from + 1;
        double bestDistance = -1.0;
        for (int index = from + 1; index < to; index++)
        {
            double distance = SegmentDistance(points[index], points[from], points[to]);
            if (distance > bestDistance)
            {
                best = index;
                bestDistance = distance;
            }
        }
        return (best, bestDistance);
    }

    /// <summary>Distance of <paramref name="p"/> to the segment <paramref name="a"/>–<paramref name="b"/> in metres.</summary>
    private static double SegmentDistance((double X, double Y) p, (double X, double Y) a, (double X, double Y) b)
    {
        double dx = b.X - a.X;
        double dy = b.Y - a.Y;
        double lengthSquared = dx * dx + dy * dy;
        double t = 0.0;
        if (lengthSquared > 0)
        {
            t = ((p.X - a.X) * dx + (p.Y - a.Y) * dy) / lengthSquared;
            t = Math.Min(1.0, Math.Max(0.0, t));
        }
        double qx = a.X + t * dx;
        double qy = a.Y + t * dy;
        return Math.Sqrt((p.X - qx) * (p.X - qx) + (p.Y - qy) * (p.Y - qy));
    }

    /// <summary>Local equidistant projection around the first point in metres.</summary>
    private static (double X, double Y)[] Project(CardioTrackValues track)
    {
        double originLat = GpsTrack.Radians(track.LatitudesE6[0]);
        double originLon = GpsTrack.Radians(track.LongitudesE6[0]);
        double scale = Math.Cos(originLat) * GpsTrack.EarthRadiusMeters;
        var points = new (double X, double Y)[track.Count];
        for (int index = 0; index < track.Count; index++)
        {
            points[index] = (
                (GpsTrack.Radians(track.LongitudesE6[index]) - originLon) * scale,
                (GpsTrack.Radians(track.LatitudesE6[index]) - originLat) * GpsTrack.EarthRadiusMeters);
        }
        return points;
    }
}
