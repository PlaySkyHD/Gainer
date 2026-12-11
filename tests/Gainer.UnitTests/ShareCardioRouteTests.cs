using CsCheck;
using Gainer.Core.Sharing;
using Gainer.Core.Training;
using static Gainer.UnitTests.SyntheticTrack;

namespace Gainer.UnitTests;

/// <summary>The shared route of a cardio session hides start and finish and keeps at most 500 points (#844).</summary>
[TestClass]
public sealed class ShareCardioRouteTests
{
    private static readonly int[] KilometresOutsideTheStart = [1, 2, 3, 5, 6, 7];
    private static readonly int[] KilometresBeforeTheFinish = [1, 2, 3, 4];

    [TestMethod]
    public void TwoLapsHideEveryPassNearStartAndFinish()
    {
        // Two laps of a 1 km square from the south-west corner; the finish lies on the west side at 605 m north, so the
        // first lap passes it as well. Both laps pass the start.
        (double, double)[] corners = [(0, 0), (1000, 0), (1000, 1000), (0, 1000), (0, 0)];
        var points = new List<(double East, double North)>();
        for (int corner = 0; corner < 4; corner++)
        {
            points.AddRange(Line(corners[corner], corners[corner + 1], 10));
        }

        for (int corner = 0; corner < 3; corner++)
        {
            points.AddRange(Line(corners[corner], corners[corner + 1], 10));
        }

        points.AddRange(Line((0, 1000), (0, 605), 10));
        points.Add((0, 605));
        CardioTrackValues track = Of(points);

        IReadOnlyList<int[]> pieces = ShareCardioRoute.VisiblePieces(track, null);

        AssertClear(track, pieces);
        Assert.HasCount(3, pieces, "lap 1, the west side between finish and start, lap 2");
        Assert.IsLessThanOrEqualTo(ShareCardioRoute.MaxPoints, pieces.Sum(piece => piece.Length));
        SharedRoute route = ShareCardioRoute.Of(track, null);
        Assert.HasCount(3, route.Pieces);
        Assert.AreSequenceEqual(KilometresOutsideTheStart, route.Markers.Select(marker => marker.Kilometer).ToArray(),
            "kilometre 4 lies on the start");
        Assert.AreEqual(0, route.Pieces.SelectMany(piece => piece.X).Concat(route.Markers.Select(marker => marker.X)).Min());
        Assert.AreEqual(0, route.Pieces.SelectMany(piece => piece.Y).Concat(route.Markers.Select(marker => marker.Y)).Min());
        Assert.IsInRange(995, 1005, route.WidthM);
        Assert.IsInRange(995, 1005, route.HeightM);
    }

    [TestMethod]
    public void TrackWithinTheHiddenAreasHasNoRoute()
    {
        CardioTrackValues track = Of(Line((0, 0), (300, 0), 10).Append((300, 0)).ToArray());

        Assert.IsEmpty(ShareCardioRoute.VisiblePieces(track, null));
        SharedRoute route = ShareCardioRoute.Of(track, null);
        Assert.IsEmpty(route.Pieces);
        Assert.IsEmpty(route.Markers);
        Assert.AreEqual(0, route.WidthM);
        Assert.IsEmpty(ShareCardioRoute.Of(Of([(0, 0)]), null).Pieces);
        Assert.IsEmpty(ShareCardioRoute.Of(new CardioTrackValues([], [], [], null), null).Pieces);
    }

    [TestMethod]
    public void StraightRouteStartsAtTheCornerWithOneTempoAndMarksOutsideTheFinish()
    {
        CardioTrackValues track = Of(Line((0, 0), (5050, 0), 10).Append((5050, 0)).ToArray());

        SharedRoute route = ShareCardioRoute.Of(track, null);

        SharedRoutePiece piece = route.Pieces.Single();
        Assert.AreEqual(0, piece.X[0]);
        Assert.IsInRange(4630, 4650, route.WidthM, "200 m off each end of 5,050 m, up to one point step more");
        Assert.AreEqual(0, route.HeightM);
        Assert.IsTrue(piece.Tempo.All(step => step == 2), "an even pace lies in the middle step");
        Assert.AreSequenceEqual(KilometresBeforeTheFinish, route.Markers.Select(marker => marker.Kilometer).ToArray(),
            "kilometre 5 lies 50 m before the finish");
    }

    [TestMethod]
    public void PauseCutsTheRoute()
    {
        CardioTrackValues moving = Of(Line((0, 0), (3000, 0), 10).Append((3000, 0)).ToArray());
        int[] offsets = moving.OffsetsMs.Select((offset, index) => index > 150 ? offset + 60_000 : offset).ToArray();
        int pauseStart = offsets[150] / 1000 + 1;
        CardioTrackValues track = moving with { OffsetsMs = offsets };
        CardioPauseValues[] pauses = [new(pauseStart, pauseStart + 59)];

        IReadOnlyList<int[]> pieces = ShareCardioRoute.VisiblePieces(track, pauses);

        Assert.HasCount(2, pieces);
        Assert.AreEqual(150, pieces[0][^1]);
        Assert.AreEqual(151, pieces[1][0]);
        Assert.HasCount(1, ShareCardioRoute.VisiblePieces(track, null), "without the pause the line goes on");
    }

    [TestMethod]
    public void JumpPastTheStartCutsTheRoute()
    {
        // A GPS gap leaps from 300 m west to 300 m east of the start, 50 m north of it: both ends are visible, the
        // connection is not.
        var points = new List<(double East, double North)>(Line((0, 0), (0, 600), 10));
        points.AddRange(Line((0, 600), (-300, 600), 10));
        points.AddRange(Line((-300, 600), (-300, 50), 10));
        int jump = points.Count;
        points.AddRange(Line((300, 50), (300, 600), 10));
        points.AddRange(Line((300, 600), (900, 600), 10));
        points.Add((900, 600));
        CardioTrackValues track = Of(points);

        IReadOnlyList<int[]> pieces = ShareCardioRoute.VisiblePieces(track, null);

        AssertClear(track, pieces);
        Assert.HasCount(2, pieces);
        Assert.AreEqual(jump - 1, pieces[0][^1]);
        Assert.AreEqual(jump, pieces[1][0]);
    }

    [TestMethod]
    public void LongTrackKeepsAtMostFiveHundredPoints()
    {
        (double, double)[] points = Enumerable.Range(0, CardioTrackValidation.MaximumPoints)
            .Select(index => (index * 2.0, 60 * Math.Sin(index / 9.0)))
            .ToArray();
        CardioTrackValues track = Of(points);

        IReadOnlyList<int[]> pieces = ShareCardioRoute.VisiblePieces(track, null);

        int kept = pieces.Sum(piece => piece.Length);
        Assert.IsLessThanOrEqualTo(ShareCardioRoute.MaxPoints, kept);
        Assert.IsGreaterThan(ShareCardioRoute.MaxPoints / 2, kept, "the budget is used");
        AssertClear(track, pieces);
    }

    [TestMethod]
    public void SimplifiedConnectionsGoAroundTheStart()
    {
        // From the start east to an arc 205 m around it, then west and on into a zigzag of 600 corners, each at least
        // 300 m off any shortcut. To fit 500 points the simplification has to drop the arc, whose chord runs over the
        // start; the route keeps arc points until no connection comes within 200 m.
        var points = new List<(double East, double North)>(Line((0, 0), (205, 0), 10));
        points.AddRange(Enumerable.Range(0, 73).Select(step => step * 2.5 * Math.PI / 180)
            .Select(angle => (205 * Math.Cos(angle), 205 * Math.Sin(angle))));
        points.AddRange(Line((-215, 0), (-1000, 0), 10));
        points.AddRange(Enumerable.Range(0, 600).Select(corner => (corner % 2 == 0 ? -1400.0 : -600.0, 1000.0 * (corner + 1))));
        CardioTrackValues track = Of(points);

        IReadOnlyList<int[]> pieces = ShareCardioRoute.VisiblePieces(track, null);

        AssertClear(track, pieces);
        Assert.IsLessThanOrEqualTo(ShareCardioRoute.MaxPoints, pieces.Sum(piece => piece.Length));
        IReadOnlyList<int> plain = GpsTrackThinning.KeptIndicesOfSegments(track, [0], ShareCardioRoute.MaxPoints);
        Assert.Contains(
            pair => ConnectionDistance(track, pair.First, pair.Second, 0) < ShareCardioRoute.HiddenMeters,
            plain.Zip(plain.Skip(1)),
            "plain thinning would cut across the start");
        Assert.Contains(
            index => track.LatitudesE6[index] > track.LatitudesE6[0] + 1_000,
            pieces.SelectMany(piece => piece),
            "the route goes around the start in the north");
    }

    /// <summary>
    /// For any route, also loops past the start and jumps over the hidden areas: no kept point and no drawn connection
    /// lies within 200 m of start or finish, no piece spans a pause, and at most 500 points stay.
    /// </summary>
    [TestMethod]
    public void NoRouteRevealsStartOrFinish() =>
        Gen.Select(
                Gen.Select(Gen.Int[-80, 80], Gen.Int[-80, 80]).Array[2, 800],
                Gen.Select(Gen.Int[0, 3_000], Gen.Int[0, 600]).Array[0, 3])
            .Sample(
                (steps, pauseValues) =>
                {
                    var points = new List<(double East, double North)> { (0, 0) };
                    foreach ((int east, int north) in steps.Skip(1))
                    {
                        points.Add((points[^1].East + east, points[^1].North + north));
                    }

                    CardioTrackValues track = Of(points);
                    CardioPauseValues[] pauses = [.. pauseValues.Select(pause => new CardioPauseValues(pause.Item1, pause.Item1 + pause.Item2))];
                    IReadOnlyList<int[]> pieces = ShareCardioRoute.VisiblePieces(track, pauses);
                    IReadOnlyList<int> segmentStarts = GpsTrack.SegmentStarts(track, pauses);

                    AssertClear(track, pieces);
                    Assert.IsLessThanOrEqualTo(ShareCardioRoute.MaxPoints, pieces.Sum(piece => piece.Length));
                    Assert.IsEmpty(
                        pieces.Where(piece => segmentStarts.Any(start => start > piece[0] && start <= piece[^1])),
                        "A piece spans a pause");
                },
                iter: 150);

    [TestMethod]
    public void TempoStepsAndKilometreSteps()
    {
        Assert.AreEqual(0, ShareCardioRoute.Step(-0.1));
        Assert.AreEqual(0, ShareCardioRoute.Step(0.19));
        Assert.AreEqual(1, ShareCardioRoute.Step(0.2));
        Assert.AreEqual(2, ShareCardioRoute.Step(0.5));
        Assert.AreEqual(4, ShareCardioRoute.Step(0.999));
        Assert.AreEqual(4, ShareCardioRoute.Step(1.0));
        Assert.AreEqual(1, ShareCardioRoute.KilometerStep(0));
        Assert.AreEqual(1, ShareCardioRoute.KilometerStep(20));
        Assert.AreEqual(2, ShareCardioRoute.KilometerStep(21));
        Assert.AreEqual(2, ShareCardioRoute.KilometerStep(41), "marks at 2 … 40 km are 20");
        Assert.AreEqual(5, ShareCardioRoute.KilometerStep(42));
        Assert.AreEqual(5, ShareCardioRoute.KilometerStep(104));
        Assert.AreEqual(10, ShareCardioRoute.KilometerStep(105));
        Assert.AreEqual(50, ShareCardioRoute.KilometerStep(1000));
        Assert.AreEqual(200_000_000, ShareCardioRoute.KilometerStep(int.MaxValue), "the largest step still fits an int");
    }

    /// <summary>No kept point and no drawn connection comes within the hidden radius of start or finish.</summary>
    private static void AssertClear(CardioTrackValues track, IReadOnlyList<int[]> pieces)
    {
        int finish = track.Count - 1;
        foreach (int[] piece in pieces)
        {
            Assert.IsGreaterThanOrEqualTo(2, piece.Length);
            foreach (int index in piece)
            {
                Assert.IsGreaterThanOrEqualTo(ShareCardioRoute.HiddenMeters, GpsTrack.DistanceMeters(track, 0, index) + 0.01);
                Assert.IsGreaterThanOrEqualTo(ShareCardioRoute.HiddenMeters, GpsTrack.DistanceMeters(track, finish, index) + 0.01);
            }

            for (int position = 1; position < piece.Length; position++)
            {
                Assert.IsGreaterThan(piece[position - 1], piece[position]);
                Assert.IsGreaterThanOrEqualTo(ShareCardioRoute.HiddenMeters, ConnectionDistance(track, piece[position - 1], piece[position], 0) + 0.01);
                Assert.IsGreaterThanOrEqualTo(ShareCardioRoute.HiddenMeters, ConnectionDistance(track, piece[position - 1], piece[position], finish) + 0.01);
            }
        }
    }
}
