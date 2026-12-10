namespace Gainer.Core.Sharing;

/// <summary>Cuts a heart rate series for the charts of shared pages.</summary>
public static class ShareHeartRateCurves
{
    /// <summary>
    /// The first <paramref name="count" /> values of <paramref name="bpm" /> as at most <paramref name="maxPoints" />
    /// values: k = ⌈count / maxPoints⌉ recorded values become one, the largest above 0 or 0 without signal.
    /// </summary>
    public static SharedHeartRateCurve Compress(IReadOnlyList<int> bpm, int count, int intervalSeconds, int maxPoints)
    {
        ArgumentNullException.ThrowIfNull(bpm);
        count = Math.Clamp(count, 0, bpm.Count);
        int factor = Math.Max(1, (count + maxPoints - 1) / maxPoints);
        var points = new List<int>((count + factor - 1) / factor);
        for (int start = 0; start < count; start += factor)
        {
            int peak = 0;
            for (int index = start; index < Math.Min(start + factor, count); index++)
            {
                peak = Math.Max(peak, bpm[index]);
            }

            points.Add(peak);
        }

        return new SharedHeartRateCurve(intervalSeconds * factor, points);
    }
}
