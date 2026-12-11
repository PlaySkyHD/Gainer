using Gainer.Core.Training;

namespace Gainer.Core.Sharing;

/// <summary>
/// Tempo of each point of a track between the slowest tenth (0) and the fastest (1), port of
/// <c>CardioTrackMapData.tempoFractions</c> in cardio_track_map_data.dart with the same order of operations. The page
/// colours the shared route with it like the app colours its map.
/// </summary>
public static class ShareCardioTempo
{
    /// <summary>Points on each side over which the speed of a point is averaged; GPS jitters from point to point.</summary>
    public const int Smoothing = 2;

    /// <summary>When the slowest and the fastest tenth lie closer (m/s), the route counts as evenly paced.</summary>
    public const double MinSpreadMetersPerSecond = 0.1;

    /// <summary>
    /// Per point 0 (slowest tenth or slower) to 1 (fastest tenth or faster): the speed from the predecessor in the same
    /// segment (the first point of a segment takes the one to its successor), averaged over <see cref="Smoothing" />
    /// neighbours per side in the segment. Evenly paced routes and points without a speed lie at 0.5.
    /// </summary>
    public static double[] Fractions(CardioTrackValues track, IReadOnlyList<CardioPauseValues>? pauses)
    {
        ArgumentNullException.ThrowIfNull(track);
        int count = track.Count;
        if (count == 0) return [];
        IReadOnlyList<int> starts = GpsTrack.SegmentStarts(track, pauses);
        double?[] smoothed = Smoothed(RawSpeeds(track, pauses, starts), SegmentIds(count, starts));
        double[] known = smoothed.Where(speed => speed.HasValue).Select(speed => speed!.Value).Order().ToArray();
        if (known.Length == 0) return Enumerable.Repeat(0.5, count).ToArray();
        double slow = Quantile(known, 0.1);
        double fast = Quantile(known, 0.9);
        return smoothed
            .Select(speed => speed is not { } value || fast - slow < MinSpreadMetersPerSecond
                ? 0.5
                : Math.Clamp((value - slow) / (fast - slow), 0.0, 1.0))
            .ToArray();
    }

    /// <summary>Active seconds at <paramref name="offsetMs" />: a pause the point lies in counts up to the point.</summary>
    public static double ActiveSeconds(int offsetMs, IReadOnlyList<CardioPauseValues> sortedPauses)
    {
        ArgumentNullException.ThrowIfNull(sortedPauses);
        long paused = 0;
        foreach (CardioPauseValues pause in sortedPauses)
        {
            long start = (long)pause.StartOffsetSeconds * 1000;
            if (offsetMs <= start) break;
            paused += Math.Min(offsetMs, (long)pause.EndOffsetSeconds * 1000) - start;
        }

        return (offsetMs - paused) / 1000.0;
    }

    /// <summary>Speed in m/s of active time from the predecessor in the same segment; null without measurable time.</summary>
    private static double?[] RawSpeeds(CardioTrackValues track, IReadOnlyList<CardioPauseValues>? pauses, IReadOnlyList<int> starts)
    {
        CardioPauseValues[] sorted = (pauses ?? []).OrderBy(pause => pause.StartOffsetSeconds).ToArray();
        double[] seconds = track.OffsetsMs.Select(offset => ActiveSeconds(offset, sorted)).ToArray();
        double[] meters = GpsTrack.CumulativeMeters(track, pauses);
        var startSet = starts.ToHashSet();
        double? Between(int from, int to)
        {
            double time = seconds[to] - seconds[from];
            return time > 0 ? (meters[to] - meters[from]) / time : null;
        }

        int count = track.Count;
        var raw = new double?[count];
        for (int index = 0; index < count; index++)
        {
            if (!startSet.Contains(index))
            {
                raw[index] = Between(index - 1, index);
            }
            else if (index + 1 < count && !startSet.Contains(index + 1))
            {
                raw[index] = Between(index, index + 1);
            }
        }

        return raw;
    }

    private static int[] SegmentIds(int count, IReadOnlyList<int> starts)
    {
        var startSet = starts.ToHashSet();
        var ids = new int[count];
        int segment = -1;
        for (int index = 0; index < count; index++)
        {
            if (startSet.Contains(index)) segment++;
            ids[index] = segment;
        }

        return ids;
    }

    private static double?[] Smoothed(double?[] raw, int[] segments)
    {
        var smoothed = new double?[raw.Length];
        for (int index = 0; index < raw.Length; index++)
        {
            double sum = 0.0;
            int count = 0;
            for (int other = Math.Max(0, index - Smoothing); other <= Math.Min(raw.Length - 1, index + Smoothing); other++)
            {
                if (raw[other] is not { } value || segments[other] != segments[index]) continue;
                sum += value;
                count++;
            }

            smoothed[index] = count == 0 ? null : sum / count;
        }

        return smoothed;
    }

    /// <summary>Quantile <paramref name="q" /> of a sorted list, linear between the neighbours.</summary>
    private static double Quantile(double[] sorted, double q)
    {
        double position = (sorted.Length - 1) * q;
        int lower = (int)Math.Floor(position);
        int upper = (int)Math.Ceiling(position);
        double share = position - lower;
        return sorted[lower] + (sorted[upper] - sorted[lower]) * share;
    }
}
