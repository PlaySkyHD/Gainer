using System.Text.Json;
using Gainer.Core.Training;
using static Gainer.UnitTests.ContractFixture;

namespace Gainer.UnitTests;

/// <summary>
/// Thinning, segments, distance and route summary of a GPS track compute as in the app
/// (contracts/fixtures/gps-track.json).
/// </summary>
[TestClass]
public sealed class GpsTrackFixtureTests
{
    private const string FileName = "gps-track.json";
    private static readonly int[] StraightLineEnds = [0, 4];
    private static readonly int[] SegmentEnds = [0, 1, 2, 4];
    private static readonly int[] PieceEnds = [0, 2, 3, 4];

    public static IEnumerable<object[]> Names => CaseNames(FileName);

    public static IEnumerable<object[]> ThinNames =>
        ThinCases().Select(item => new object[] { item.GetProperty("name").GetString()! });

    public static IEnumerable<object[]> RouteNames =>
        Section("routes").Select(item => new object[] { item.GetProperty("name").GetString()! });

    [TestMethod]
    [DynamicData(nameof(ThinNames))]
    public void ThinningKeepsTheIndicesOfTheFixture(string caseName)
    {
        JsonElement item = ThinCases().Single(entry => entry.GetProperty("name").GetString() == caseName);
        CardioTrackValues track = Track(item.GetProperty("track"));
        IReadOnlyList<CardioPauseValues> pauses = Pauses(item.GetProperty("pauses"));
        int maxPoints = item.GetProperty("maxPoints").GetInt32();
        int[] expected = Ints(item.GetProperty("expectedIndices"));

        Assert.AreSequenceEqual(expected, GpsTrackThinning.KeptIndices(track, pauses, maxPoints).ToArray(), caseName);
        CardioTrackValues thinned = GpsTrackThinning.Thin(track, pauses, maxPoints);
        Assert.AreSequenceEqual(expected.Select(index => track.OffsetsMs[index]).ToArray(), thinned.OffsetsMs.ToArray());
        Assert.AreSequenceEqual(expected.Select(index => track.LatitudesE6[index]).ToArray(), thinned.LatitudesE6.ToArray());
        Assert.AreSequenceEqual(expected.Select(index => track.LongitudesE6[index]).ToArray(), thinned.LongitudesE6.ToArray());
    }

    [TestMethod]
    [DynamicData(nameof(Names))]
    public void RouteSummaryMatchesTheFixture(string caseName)
    {
        JsonElement item = Case(FileName, caseName);
        AssertRouteSummary(item.GetProperty("track"), item.GetProperty("expected").GetProperty("routeSummary"), caseName);
    }

    [TestMethod]
    [DynamicData(nameof(RouteNames))]
    public void RouteSummaryMatchesTheBoundaryCasesOfTheFixture(string caseName)
    {
        JsonElement item = Section("routes").Single(entry => entry.GetProperty("name").GetString() == caseName);
        AssertRouteSummary(item.GetProperty("track"), item.GetProperty("expected"), caseName);
    }

    private static void AssertRouteSummary(JsonElement trackJson, JsonElement expected, string caseName)
    {
        GpsRouteSummary? summary = GpsRouteSummary.Of(Track(trackJson));

        Assert.IsNotNull(summary, caseName);
        Assert.AreEqual(expected.GetProperty("pointCount").GetInt32(), summary.PointCount, caseName);
        Assert.AreEqual(expected.GetProperty("isLoop").GetBoolean(), summary.IsLoop, caseName);
        Assert.AreEqual(expected.GetProperty("startToFinishMeters").GetInt32(), summary.StartToFinishMeters, caseName);
        Assert.AreEqual(
            expected.GetProperty("maxDistanceFromStartMeters").GetInt32(), summary.MaxDistanceFromStartMeters, caseName);
    }

    [TestMethod]
    [DynamicData(nameof(Names))]
    public void SegmentsAndDistanceMatchTheFixture(string caseName)
    {
        JsonElement item = Case(FileName, caseName);
        CardioTrackValues track = Track(item.GetProperty("track"));
        IReadOnlyList<CardioPauseValues> pauses = Pauses(item.GetProperty("pauses"));
        JsonElement expected = item.GetProperty("expected");

        Assert.AreSequenceEqual(
            Ints(expected.GetProperty("segmentStarts")), GpsTrack.SegmentStarts(track, pauses).ToArray(), caseName);
        double[] meters = GpsTrack.CumulativeMeters(track, pauses);
        Assert.AreEqual(expected.GetProperty("distanceMeters").GetInt32(), GpsTrack.Round(meters[^1]), caseName);
    }

    [TestMethod]
    public void ThinningLeavesAShortTrackUnchangedAndKeepsSegmentEnds()
    {
        var track = new CardioTrackValues(
            [0, 1_000, 2_000, 3_000, 4_000],
            [52_000_000, 52_000_010, 52_000_020, 52_000_030, 52_000_040],
            [13_000_000, 13_000_000, 13_000_000, 13_000_000, 13_000_000],
            null);

        Assert.AreSame(track, GpsTrackThinning.Thin(track, null, 5));
        // A straight line keeps only its two ends.
        Assert.AreSequenceEqual(StraightLineEnds, GpsTrackThinning.KeptIndices(track, null, 2).ToArray());
        // A pause between the second and third point makes both segment ends stay.
        Assert.AreSequenceEqual(
            SegmentEnds, GpsTrackThinning.KeptIndices(track, [new CardioPauseValues(1, 2)], 2).ToArray());
        // Pieces given by their first index (#844) keep their ends like segments between pauses.
        Assert.AreSequenceEqual(PieceEnds, GpsTrackThinning.KeptIndicesOfSegments(track, [0, 3], 2).ToArray());
        Assert.IsNull(GpsRouteSummary.Of(new CardioTrackValues([], [], [], null)));
    }

    private static CardioTrackValues Track(JsonElement track)
    {
        int?[]? altitudes = track.TryGetProperty("altitudesDm", out JsonElement value) && value.ValueKind == JsonValueKind.Array
            ? value.EnumerateArray().Select(entry => entry.ValueKind == JsonValueKind.Null ? (int?)null : entry.GetInt32()).ToArray()
            : null;
        return new CardioTrackValues(
            Ints(track.GetProperty("offsetsMs")),
            Ints(track.GetProperty("latitudesE6")),
            Ints(track.GetProperty("longitudesE6")),
            altitudes);
    }

    private static CardioPauseValues[] Pauses(JsonElement pauses) => pauses.EnumerateArray()
        .Select(item => new CardioPauseValues(
            item.GetProperty("startOffsetSeconds").GetInt32(), item.GetProperty("endOffsetSeconds").GetInt32()))
        .ToArray();

    private static int[] Ints(JsonElement values) => values.EnumerateArray().Select(item => item.GetInt32()).ToArray();

    private static JsonElement[] ThinCases() => Section("thin");

    private static JsonElement[] Section(string name)
    {
        string path = Path.Combine(AppContext.BaseDirectory, "Fixtures", FileName);
        using JsonDocument document = JsonDocument.Parse(File.ReadAllText(path));
        return document.RootElement.GetProperty(name).Clone().EnumerateArray().ToArray();
    }
}
