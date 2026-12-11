using CsCheck;
using Gainer.Core.Training;

namespace Gainer.UnitTests;

/// <summary>
/// Invariants of distance and thinning over made-up random walks (no real location); the exact values are fixed by
/// contracts/fixtures/gps-track.json (<see cref="GpsTrackFixtureTests"/>).
/// </summary>
[TestClass]
public sealed class GpsTrackPropertyTests
{
    private const long Iterations = 200;

    /// <summary>A random walk of up to 80 points with steps of up to about 30 m and rising offsets.</summary>
    private static readonly Gen<CardioTrackValues> Track = Gen.Select(Gen.Int[-300, 300], Gen.Int[-300, 300], Gen.Int[1, 5_000])
        .Array[0, 80]
        .Select(steps =>
        {
            var offsets = new int[steps.Length];
            var latitudes = new int[steps.Length];
            var longitudes = new int[steps.Length];
            for (int index = 0; index < steps.Length; index++)
            {
                (int north, int east, int milliseconds) = steps[index];
                offsets[index] = index == 0 ? 0 : offsets[index - 1] + milliseconds;
                latitudes[index] = (index == 0 ? 50_000_000 : latitudes[index - 1]) + north;
                longitudes[index] = (index == 0 ? 8_000_000 : longitudes[index - 1]) + east;
            }

            return new CardioTrackValues(offsets, latitudes, longitudes, null);
        });

    private static readonly Gen<CardioPauseValues[]> Pauses = Gen.Select(Gen.Int[0, 400], Gen.Int[0, 60])
        .Select((start, length) => new CardioPauseValues(start, start + length))
        .Array[0, 3];

    [TestMethod]
    public void PausesNeverAddDistanceAndTheDistanceNeverShrinks() =>
        Gen.Select(Track, Pauses).Sample(
            (track, pauses) =>
            {
                double[] continuous = GpsTrack.CumulativeMeters(track, null);
                double[] paused = GpsTrack.CumulativeMeters(track, pauses);

                for (int index = 1; index < track.Count; index++)
                {
                    Assert.IsGreaterThanOrEqualTo(paused[index - 1], paused[index]);
                    Assert.IsLessThanOrEqualTo(continuous[index] + 1e-6, paused[index]);
                }
            },
            iter: Iterations);

    /// <summary>
    /// Thinning keeps at most the allowed points (more only when the segment ends alone need more), in their order, and
    /// always the first and last point of every segment between pauses.
    /// </summary>
    [TestMethod]
    public void ThinningKeepsSegmentEndsAndStaysWithinTheLimit() =>
        Gen.Select(Track, Pauses, Gen.Int[2, 40]).Sample(
            (track, pauses, maxPoints) =>
            {
                int[] kept = [.. GpsTrackThinning.KeptIndices(track, pauses, maxPoints)];
                IReadOnlyList<int> starts = GpsTrack.SegmentStarts(track, pauses);
                int[] lastPoint = track.Count > 0 ? [track.Count - 1] : [];
                int[] distinctEnds = [.. starts.Concat(starts.Skip(1).Select(start => start - 1)).Concat(lastPoint).Distinct()];

                Assert.IsTrue(distinctEnds.All(kept.Contains), "Every segment keeps its first and last point");
                Assert.IsTrue(kept.Zip(kept.Skip(1)).All(pair => pair.First < pair.Second), "Ascending without repeats");
                Assert.IsTrue(kept.All(index => index >= 0 && index < track.Count));
                Assert.IsLessThanOrEqualTo(Math.Max(maxPoints, distinctEnds.Length), kept.Length);
                if (track.Count <= maxPoints) Assert.HasCount(track.Count, kept);
            },
            iter: Iterations);
}
