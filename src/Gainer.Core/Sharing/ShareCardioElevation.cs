using Gainer.Core.Training;

namespace Gainer.Core.Sharing;

/// <summary>
/// Elevation profile of a shared cardio session: the altitude per point smoothed like <c>GpsElevation</c> in
/// gps_track.dart (gaps filled linearly, moving median over 5 points) over the distance without pauses.
/// </summary>
public static class ShareCardioElevation
{
    /// <summary>Most points of the shared profile.</summary>
    public const int MaxPoints = 300;

    private const int MedianWindow = 2;

    /// <summary>
    /// Distance and smoothed altitude of at most <see cref="MaxPoints" /> points spread evenly over the track; null when
    /// no point has an altitude.
    /// </summary>
    public static SharedElevationProfile? Profile(CardioTrackValues track, IReadOnlyList<CardioPauseValues>? pauses)
    {
        ArgumentNullException.ThrowIfNull(track);
        if (Smoothed(track) is not { } smoothed)
        {
            return null;
        }

        double[] distances = GpsTrack.CumulativeMeters(track, pauses);
        int[] picks = Picks(track.Count);
        return new SharedElevationProfile(
            picks.Select(index => GpsTrack.Round(distances[index])).ToArray(),
            picks.Select(index => GpsTrack.Round(smoothed[index] * 10)).ToArray());
    }

    /// <summary>Altitude per point in metres after filling and the moving median; null when no point has an altitude.</summary>
    public static double[]? Smoothed(CardioTrackValues track)
    {
        ArgumentNullException.ThrowIfNull(track);
        IReadOnlyList<int?> altitudes = track.Altitudes();
        int[] known = Enumerable.Range(0, altitudes.Count).Where(index => altitudes[index] is not null).ToArray();
        return known.Length == 0 ? null : Median(Filled(altitudes, known));
    }

    private static int[] Picks(int count) => count <= MaxPoints
        ? Enumerable.Range(0, count).ToArray()
        : Enumerable.Range(0, MaxPoints).Select(step => (int)((long)step * (count - 1) / (MaxPoints - 1))).ToArray();

    /// <summary>Missing altitudes linear between the nearest known neighbours, at the edges the nearest value.</summary>
    private static double[] Filled(IReadOnlyList<int?> altitudes, int[] known)
    {
        var values = new double[altitudes.Count];
        int next = 0;
        for (int index = 0; index < altitudes.Count; index++)
        {
            while (next < known.Length && known[next] < index)
            {
                next++;
            }

            values[index] = FilledAt(altitudes, known, next, index);
        }

        return values;
    }

    private static double FilledAt(IReadOnlyList<int?> altitudes, int[] known, int next, int index)
    {
        if (next == known.Length) return Meters(altitudes[known[^1]]);
        int right = known[next];
        if (right == index || next == 0) return Meters(altitudes[right]);
        int left = known[next - 1];
        double leftValue = Meters(altitudes[left]);
        double rightValue = Meters(altitudes[right]);
        return leftValue + (rightValue - leftValue) * (index - left) / (right - left);
    }

    private static double Meters(int? decimetres) => decimetres!.Value / 10.0;

    /// <summary>Moving median over 5 points, shortened at the edges; an even count takes the mean of the middle two.</summary>
    private static double[] Median(double[] values)
    {
        var smoothed = new double[values.Length];
        for (int index = 0; index < values.Length; index++)
        {
            int from = Math.Max(0, index - MedianWindow);
            int to = Math.Min(values.Length, index + MedianWindow + 1);
            double[] window = values[from..to];
            Array.Sort(window);
            int middle = window.Length / 2;
            smoothed[index] = window.Length % 2 == 1 ? window[middle] : (window[middle - 1] + window[middle]) / 2;
        }

        return smoothed;
    }
}
