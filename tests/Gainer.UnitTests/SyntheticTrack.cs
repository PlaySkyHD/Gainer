using Gainer.Core.Training;

namespace Gainer.UnitTests;

/// <summary>
/// Made-up GPS tracks for the shared route: points in metres east and north of a fixed origin, converted to degrees · 10⁶
/// with a local plane. No real location.
/// </summary>
internal static class SyntheticTrack
{
    private const int OriginLatitudeE6 = 50_000_000;
    private const int OriginLongitudeE6 = 8_000_000;
    private const double MetersPerDegree = GpsTrack.EarthRadiusMeters * Math.PI / 180;
    private static readonly double MetersPerLongitudeDegree = MetersPerDegree * Math.Cos(50.0 * Math.PI / 180);

    /// <summary>A track through the points at a steady speed; offsets grow by at least 1 ms.</summary>
    public static CardioTrackValues Of(IReadOnlyList<(double East, double North)> points, double metersPerSecond = 3.0)
    {
        var offsets = new int[points.Count];
        double meters = 0;
        for (int index = 1; index < points.Count; index++)
        {
            double east = points[index].East - points[index - 1].East;
            double north = points[index].North - points[index - 1].North;
            meters += Math.Sqrt(east * east + north * north);
            offsets[index] = Math.Max(offsets[index - 1] + 1, (int)Math.Round(meters / metersPerSecond * 1000));
        }

        return new CardioTrackValues(
            offsets,
            points.Select(point => OriginLatitudeE6 + (int)Math.Round(point.North / MetersPerDegree * 1e6)).ToArray(),
            points.Select(point => OriginLongitudeE6 + (int)Math.Round(point.East / MetersPerLongitudeDegree * 1e6)).ToArray(),
            null);
    }

    /// <summary>Points from <paramref name="from" /> towards <paramref name="to" /> every <paramref name="step" /> metres, without <paramref name="to" />.</summary>
    public static IEnumerable<(double East, double North)> Line((double East, double North) from, (double East, double North) to, double step)
    {
        double east = to.East - from.East;
        double north = to.North - from.North;
        int count = (int)Math.Ceiling(Math.Sqrt(east * east + north * north) / step);
        for (int index = 0; index < count; index++)
        {
            double share = (double)index / count;
            yield return (from.East + east * share, from.North + north * share);
        }
    }

    /// <summary>The distance of the connection between two points of the track from a third, in the local plane of the third.</summary>
    public static double ConnectionDistance(CardioTrackValues track, int a, int b, int centre)
    {
        double latitude = track.LatitudesE6[centre] / 1e6 * Math.PI / 180;
        double scale = Math.Cos(latitude) * GpsTrack.EarthRadiusMeters;
        (double X, double Y) Local(int index) => (
            (track.LongitudesE6[index] - track.LongitudesE6[centre]) / 1e6 * Math.PI / 180 * scale,
            (track.LatitudesE6[index] - track.LatitudesE6[centre]) / 1e6 * Math.PI / 180 * GpsTrack.EarthRadiusMeters);
        (double ax, double ay) = Local(a);
        (double bx, double by) = Local(b);
        double dx = bx - ax;
        double dy = by - ay;
        double lengthSquared = dx * dx + dy * dy;
        double t = lengthSquared > 0 ? Math.Clamp(-(ax * dx + ay * dy) / lengthSquared, 0.0, 1.0) : 0.0;
        double qx = ax + t * dx;
        double qy = ay + t * dy;
        return Math.Sqrt(qx * qx + qy * qy);
    }
}
