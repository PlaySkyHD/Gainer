using Gainer.Core.Sharing;
using Gainer.Core.Training;
using static Gainer.UnitTests.SyntheticTrack;

namespace Gainer.UnitTests;

/// <summary>Tempo colour and elevation profile of a shared cardio route, as the app computes them (#844).</summary>
[TestClass]
public sealed class ShareCardioTempoTests
{
    private static readonly double[] OnlyTheMiddle = [0.5];
    private static readonly int[] SmoothedAltitudes = [110, 115, 120, 130, 135, 140];
    private static readonly int[] TenMetreSteps = [0, 10, 20, 30, 40, 50];

    [TestMethod]
    public void EvenPaceLiesInTheMiddle()
    {
        double[] fractions = ShareCardioTempo.Fractions(Of(Line((0, 0), (1000, 0), 10).Append((1000, 0)).ToArray()), null);

        Assert.HasCount(101, fractions);
        Assert.IsTrue(fractions.All(fraction => Math.Abs(fraction - 0.5) < 1e-12));
        Assert.IsEmpty(ShareCardioTempo.Fractions(new CardioTrackValues([], [], [], null), null));
        Assert.AreSequenceEqual(OnlyTheMiddle, ShareCardioTempo.Fractions(Of([(0, 0)]), null), "one point has no speed");
    }

    [TestMethod]
    public void PauseStartsASegmentThatTakesTheSpeedToItsSuccessor()
    {
        // 10 m steps: 3 m/s up to point 10, then a pause of 60 s while standing, then 5 m/s.
        CardioTrackValues line = Of(Line((0, 0), (200, 0), 10).Append((200, 0)).ToArray());
        int[] offsets = Enumerable.Range(0, line.Count)
            .Select(index => index <= 10 ? index * 10_000 / 3 : 100_000 / 3 + 60_000 + (index - 10) * 2_000)
            .ToArray();
        CardioTrackValues track = line with { OffsetsMs = offsets };
        CardioPauseValues[] pauses = [new(offsets[10] / 1000 + 1, offsets[10] / 1000 + 60)];

        double[] fractions = ShareCardioTempo.Fractions(track, pauses);

        Assert.IsTrue(fractions.Take(11).All(fraction => fraction < 0.05), "the slow part up to the pause");
        Assert.IsTrue(fractions.Skip(11).All(fraction => fraction > 0.95), "the first point after the pause is fast as well");
        double[] withoutPause = ShareCardioTempo.Fractions(track, null);
        Assert.IsLessThan(0.5, withoutPause[11], "without the pause, standing still slows the next point");
    }

    [TestMethod]
    public void ActiveSecondsLeaveOutPausesUpToThePoint()
    {
        CardioPauseValues[] pauses = [new(30, 50)];

        Assert.AreEqual(20.0, ShareCardioTempo.ActiveSeconds(20_000, pauses));
        Assert.AreEqual(30.0, ShareCardioTempo.ActiveSeconds(40_000, pauses));
        Assert.AreEqual(80.0, ShareCardioTempo.ActiveSeconds(100_000, pauses));
    }

    [TestMethod]
    public void ElevationFillsGapsAndTakesTheMovingMedian()
    {
        CardioTrackValues line = Of(Line((0, 0), (50, 0), 10).Append((50, 0)).ToArray());
        CardioTrackValues track = line with { AltitudesDm = [100, null, 120, 500, 130, 140] };

        SharedElevationProfile profile = ShareCardioElevation.Profile(track, null)!;

        Assert.AreSequenceEqual(SmoothedAltitudes, profile.AltitudeDm.ToArray());
        Assert.AreSequenceEqual(TenMetreSteps, profile.DistanceM.ToArray());
        Assert.IsNull(ShareCardioElevation.Profile(line, null));
        Assert.IsNull(ShareCardioElevation.Profile(line with { AltitudesDm = new int?[6] }, null));
        Assert.AreEqual(10.0, ShareCardioElevation.Smoothed(line with { AltitudesDm = [null, 100, 100, null, null, null] })![0], 1e-9,
            "the edge takes the nearest value");
    }

    [TestMethod]
    public void ElevationOfALongTrackKeepsThreeHundredPointsOverTheWholeDistance()
    {
        CardioTrackValues line = Of(Line((0, 0), (9990, 0), 10).Append((9990, 0)).ToArray());
        CardioTrackValues track = line with { AltitudesDm = Enumerable.Range(0, line.Count).Select(index => (int?)(1000 + index)).ToArray() };

        SharedElevationProfile profile = ShareCardioElevation.Profile(track, null)!;

        Assert.HasCount(ShareCardioElevation.MaxPoints, profile.DistanceM);
        Assert.AreEqual(0, profile.DistanceM[0]);
        Assert.IsInRange(9985, 9995, profile.DistanceM[^1]);
        Assert.IsTrue(profile.DistanceM.Zip(profile.DistanceM.Skip(1)).All(pair => pair.Second > pair.First));
    }
}
