using Gainer.Core.Training;

namespace Gainer.Core.Sharing;

/// <summary>
/// The route of a shared cardio session (#844). Points closer than <see cref="HiddenMeters" /> to start or finish are
/// left out in every part of the route, and no drawn connection comes closer. The rest is simplified with
/// Ramer-Douglas-Peucker to at most <see cref="MaxPoints" /> points and projected to whole metres relative to its
/// bounding box, so no coordinate leaves the server.
/// </summary>
public static class ShareCardioRoute
{
    /// <summary>Radius around start and finish that the shared route never shows.</summary>
    public const double HiddenMeters = 200.0;

    /// <summary>Most points of the shared route.</summary>
    public const int MaxPoints = 500;

    /// <summary>Number of tempo steps of the line colour.</summary>
    public const int TempoSteps = 5;

    /// <summary>Most kilometre marks, as on the app's map; above, every 2nd, 5th, 10th … kilometre gets one.</summary>
    public const int MaxKilometerMarkers = 20;

    private static readonly SharedRoute Empty = new() { WidthM = 0, HeightM = 0, Pieces = [], Markers = [] };
    private static readonly int[] StepFactors = [1, 2, 5];

    /// <summary>The shared route of a track; without a visible piece it has no pieces and no marks.</summary>
    public static SharedRoute Of(CardioTrackValues track, IReadOnlyList<CardioPauseValues>? pauses)
    {
        ArgumentNullException.ThrowIfNull(track);
        IReadOnlyList<int[]> pieces = VisiblePieces(track, pauses);
        if (pieces.Count == 0) return Empty;
        return Project(track, pieces, ShareCardioTempo.Fractions(track, pauses), Markers(track, pauses, new HiddenAreas(track)));
    }

    /// <summary>
    /// Indices of the track points the shared route keeps, per connected piece in route order: no point and no
    /// connection within <see cref="HiddenMeters" /> of start or finish, at most <see cref="MaxPoints" /> together.
    /// </summary>
    public static IReadOnlyList<int[]> VisiblePieces(CardioTrackValues track, IReadOnlyList<CardioPauseValues>? pauses)
    {
        ArgumentNullException.ThrowIfNull(track);
        if (track.Count == 0) return [];
        var hidden = new HiddenAreas(track);
        return Simplify(track, Pieces(track, pauses, hidden), hidden);
    }

    /// <summary>The tempo step of a fraction from <see cref="ShareCardioTempo.Fractions" />: 0 (slow) to 4 (fast).</summary>
    public static int Step(double fraction) => Math.Clamp((int)Math.Floor(fraction * TempoSteps), 0, TempoSteps - 1);

    /// <summary>Distance between kilometre marks: 1, 2, 5, 10, 20, 50 … km, so that at most 20 marks exist.</summary>
    public static int KilometerStep(int kilometers)
    {
        int magnitude = 1;
        int factor = 0;
        while (kilometers / (StepFactors[factor] * magnitude) > MaxKilometerMarkers)
        {
            factor++;
            if (factor < StepFactors.Length) continue;
            factor = 0;
            magnitude *= 10;
        }

        return StepFactors[factor] * magnitude;
    }

    /// <summary>
    /// Connected runs of visible points: a hidden point, a pause or a connection through a hidden area ends a run.
    /// Runs of a single point are dropped.
    /// </summary>
    private static List<List<int>> Pieces(CardioTrackValues track, IReadOnlyList<CardioPauseValues>? pauses, HiddenAreas hidden)
    {
        var segmentStarts = GpsTrack.SegmentStarts(track, pauses).ToHashSet();
        var pieces = new List<List<int>>();
        List<int>? current = null;
        for (int index = 0; index < track.Count; index++)
        {
            if (hidden.Contains(track, index))
            {
                current = null;
                continue;
            }

            if (current is null || segmentStarts.Contains(index) || hidden.Crosses(track, index - 1, index))
            {
                current = [];
                pieces.Add(current);
            }

            current.Add(index);
        }

        pieces.RemoveAll(piece => piece.Count < 2);
        return pieces;
    }

    /// <summary>
    /// The pieces with at most <see cref="MaxPoints" /> points together. When two points per piece do not fit, the
    /// longest pieces stay; when the clearance around the hidden areas needs more points than fit, the shortest piece
    /// goes until they do.
    /// </summary>
    private static int[][] Simplify(CardioTrackValues track, List<List<int>> pieces, HiddenAreas hidden)
    {
        List<List<int>> candidates = Longest(track, pieces, MaxPoints / 2);
        while (true)
        {
            if (SimplifyWithin(track, candidates, hidden) is { } simplified) return simplified;
            candidates = Longest(track, candidates, candidates.Count - 1);
        }
    }

    private static int[][]? SimplifyWithin(CardioTrackValues track, List<List<int>> pieces, HiddenAreas hidden)
    {
        int[] original = pieces.SelectMany(piece => piece).ToArray();
        if (original.Length <= MaxPoints) return pieces.Select(piece => piece.ToArray()).ToArray();
        var joined = new CardioTrackValues(
            original.Select(index => track.OffsetsMs[index]).ToArray(),
            original.Select(index => track.LatitudesE6[index]).ToArray(),
            original.Select(index => track.LongitudesE6[index]).ToArray(),
            null);
        int[] starts = Starts(pieces);
        int budget = MaxPoints;
        while (budget >= 2 * pieces.Count)
        {
            List<int> clear = KeepClear(joined, starts, GpsTrackThinning.KeptIndicesOfSegments(joined, starts, budget), hidden);
            if (clear.Count <= MaxPoints) return Split(clear, starts, original);
            budget -= clear.Count - MaxPoints;
        }

        return null;
    }

    /// <summary>The <paramref name="count" /> longest pieces in their order on the route.</summary>
    private static List<List<int>> Longest(CardioTrackValues track, List<List<int>> pieces, int count)
    {
        if (pieces.Count <= count) return pieces;
        HashSet<List<int>> longest = pieces
            .OrderByDescending(piece => Enumerable.Range(1, piece.Count - 1)
                .Sum(position => GpsTrack.DistanceMeters(track, piece[position - 1], piece[position])))
            .Take(count)
            .ToHashSet();
        return pieces.Where(longest.Contains).ToList();
    }

    private static int[] Starts(List<List<int>> pieces)
    {
        var starts = new int[pieces.Count];
        for (int piece = 1; piece < pieces.Count; piece++)
        {
            starts[piece] = starts[piece - 1] + pieces[piece - 1].Count;
        }

        return starts;
    }

    /// <summary>The kept points plus, for every connection through a hidden area, points between until none crosses.</summary>
    private static List<int> KeepClear(CardioTrackValues track, int[] starts, IReadOnlyList<int> kept, HiddenAreas hidden)
    {
        var startSet = starts.ToHashSet();
        var result = new List<int>(kept.Count);
        for (int position = 0; position < kept.Count; position++)
        {
            if (position > 0 && !startSet.Contains(kept[position]))
            {
                result.AddRange(Between(track, kept[position - 1], kept[position], hidden));
            }

            result.Add(kept[position]);
        }

        return result;
    }

    /// <summary>
    /// Points between <paramref name="from" /> and <paramref name="to" /> that keep every connection clear of the hidden
    /// areas: the point nearest to a hidden centre splits a crossing connection. Neighbouring points never cross, as
    /// the pieces are cut there.
    /// </summary>
    private static List<int> Between(CardioTrackValues track, int from, int to, HiddenAreas hidden)
    {
        var added = new List<int>();
        var pending = new Stack<(int From, int To)>();
        pending.Push((from, to));
        while (pending.Count > 0)
        {
            (int a, int b) = pending.Pop();
            if (b - a < 2 || !hidden.Crosses(track, a, b)) continue;
            int nearest = a + 1;
            for (int index = a + 2; index < b; index++)
            {
                if (hidden.Distance(track, index) < hidden.Distance(track, nearest)) nearest = index;
            }

            added.Add(nearest);
            pending.Push((a, nearest));
            pending.Push((nearest, b));
        }

        added.Sort();
        return added;
    }

    private static int[][] Split(List<int> kept, int[] starts, int[] original)
    {
        var pieces = new int[starts.Length][];
        for (int piece = 0; piece < starts.Length; piece++)
        {
            int from = starts[piece];
            int to = piece + 1 < starts.Length ? starts[piece + 1] : original.Length;
            pieces[piece] = kept.Where(index => index >= from && index < to).Select(index => original[index]).ToArray();
        }

        return pieces;
    }

    /// <summary>
    /// Full kilometres on the line outside the hidden areas, linear between the two points between which the distance
    /// reaches the kilometre (port of <c>CardioTrackMapData.markersOf</c>).
    /// </summary>
    private static List<(int Kilometer, int LatitudeE6, int LongitudeE6)> Markers(
        CardioTrackValues track, IReadOnlyList<CardioPauseValues>? pauses, HiddenAreas hidden)
    {
        double[] distances = GpsTrack.CumulativeMeters(track, pauses);
        int kilometers = (int)(distances[^1] / 1000);
        int step = KilometerStep(kilometers);
        var markers = new List<(int Kilometer, int LatitudeE6, int LongitudeE6)>();
        int index = 1;
        for (int kilometer = step; kilometer <= kilometers; kilometer += step)
        {
            double meters = kilometer * 1000.0;
            while (index < distances.Length && distances[index] < meters)
            {
                index++;
            }

            if (index >= distances.Length) break;
            double before = distances[index - 1];
            double share = distances[index] <= before ? 1.0 : (meters - before) / (distances[index] - before);
            int latitude = Interpolate(track.LatitudesE6[index - 1], track.LatitudesE6[index], share);
            int longitude = Interpolate(track.LongitudesE6[index - 1], track.LongitudesE6[index], share);
            if (!hidden.Contains(latitude, longitude)) markers.Add((kilometer, latitude, longitude));
        }

        return markers;
    }

    private static int Interpolate(int a, int b, double share) => GpsTrack.Round(a + (b - a) * share);

    /// <summary>Equidistant projection around the middle latitude of the bounding box, in whole metres from its corner.</summary>
    private static SharedRoute Project(
        CardioTrackValues track,
        IReadOnlyList<int[]> pieces,
        double[] tempo,
        List<(int Kilometer, int LatitudeE6, int LongitudeE6)> markers)
    {
        int[] points = pieces.SelectMany(piece => piece).ToArray();
        int[] latitudes = points.Select(index => track.LatitudesE6[index]).Concat(markers.Select(marker => marker.LatitudeE6)).ToArray();
        int[] longitudes = points.Select(index => track.LongitudesE6[index]).Concat(markers.Select(marker => marker.LongitudeE6)).ToArray();
        int minLatitude = latitudes.Min();
        int minLongitude = longitudes.Min();
        double scale = Math.Cos(GpsTrack.Radians((int)(((long)minLatitude + latitudes.Max()) / 2))) * GpsTrack.EarthRadiusMeters;
        int X(int longitude) => GpsTrack.Round((GpsTrack.Radians(longitude) - GpsTrack.Radians(minLongitude)) * scale);
        int Y(int latitude) => GpsTrack.Round((GpsTrack.Radians(latitude) - GpsTrack.Radians(minLatitude)) * GpsTrack.EarthRadiusMeters);
        return new SharedRoute
        {
            WidthM = X(longitudes.Max()),
            HeightM = Y(latitudes.Max()),
            Pieces = pieces
                .Select(piece => new SharedRoutePiece(
                    piece.Select(index => X(track.LongitudesE6[index])).ToArray(),
                    piece.Select(index => Y(track.LatitudesE6[index])).ToArray(),
                    piece.Select(index => Step(tempo[index])).ToArray()))
                .ToArray(),
            Markers = markers
                .Select(marker => new SharedRouteMarker(marker.Kilometer, X(marker.LongitudeE6), Y(marker.LatitudeE6)))
                .ToArray(),
        };
    }

    /// <summary>The circles around the first and the last point of the track.</summary>
    private sealed class HiddenAreas(CardioTrackValues track)
    {
        private readonly Circle start = Circle.At(track.LatitudesE6[0], track.LongitudesE6[0]);
        private readonly Circle finish = Circle.At(track.LatitudesE6[^1], track.LongitudesE6[^1]);

        public bool Contains(int latitudeE6, int longitudeE6) =>
            start.Distance(latitudeE6, longitudeE6) < HiddenMeters || finish.Distance(latitudeE6, longitudeE6) < HiddenMeters;

        public bool Contains(CardioTrackValues values, int index) => Contains(values.LatitudesE6[index], values.LongitudesE6[index]);

        public double Distance(CardioTrackValues values, int index) => Math.Min(
            start.Distance(values.LatitudesE6[index], values.LongitudesE6[index]),
            finish.Distance(values.LatitudesE6[index], values.LongitudesE6[index]));

        /// <summary>True when the straight connection of two points comes closer than the radius to start or finish.</summary>
        public bool Crosses(CardioTrackValues values, int a, int b) =>
            start.Crosses(values, a, b) || finish.Crosses(values, a, b);
    }

    /// <summary>A centre with a local plane in metres; accurate to millimetres within the radius.</summary>
    private readonly record struct Circle(double LatitudeRadians, double LongitudeRadians, double Scale)
    {
        public static Circle At(int latitudeE6, int longitudeE6)
        {
            double latitude = GpsTrack.Radians(latitudeE6);
            return new Circle(latitude, GpsTrack.Radians(longitudeE6), Math.Cos(latitude) * GpsTrack.EarthRadiusMeters);
        }

        public double Distance(int latitudeE6, int longitudeE6)
        {
            (double x, double y) = Local(latitudeE6, longitudeE6);
            return Math.Sqrt(x * x + y * y);
        }

        public bool Crosses(CardioTrackValues values, int a, int b)
        {
            (double ax, double ay) = Local(values.LatitudesE6[a], values.LongitudesE6[a]);
            (double bx, double by) = Local(values.LatitudesE6[b], values.LongitudesE6[b]);
            double dx = bx - ax;
            double dy = by - ay;
            double lengthSquared = dx * dx + dy * dy;
            double t = lengthSquared > 0 ? Math.Clamp(-(ax * dx + ay * dy) / lengthSquared, 0.0, 1.0) : 0.0;
            double qx = ax + t * dx;
            double qy = ay + t * dy;
            return Math.Sqrt(qx * qx + qy * qy) < HiddenMeters;
        }

        private (double X, double Y) Local(int latitudeE6, int longitudeE6) => (
            (GpsTrack.Radians(longitudeE6) - LongitudeRadians) * Scale,
            (GpsTrack.Radians(latitudeE6) - LatitudeRadians) * GpsTrack.EarthRadiusMeters);
    }
}
