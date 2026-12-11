using System.Globalization;
using System.Text.Json;
using Gainer.Core.Sharing;
using Gainer.Core.Training;
using static Gainer.UnitTests.SyntheticTrack;

namespace Gainer.UnitTests;

/// <summary>Snapshot of a shared cardio session: heart rate only with the switch, no coordinates (#844).</summary>
[TestClass]
public sealed class ShareCardioSnapshotsTests
{
    private const int Interval = 5;
    private const string Sensor = "Brustgurt Test";
    private static readonly TimeZoneInfo Berlin = TimeZoneInfo.FindSystemTimeZoneById("Europe/Berlin");
    private static readonly DateTime Start = new(2026, 12, 8, 17, 0, 0, DateTimeKind.Utc);
    private static readonly ShareLinkInclude Off = new(Notes: false, BodyWeight: false, Meals: false);
    private static readonly ShareLinkInclude On = new(Notes: true, BodyWeight: false, Meals: false, HeartRate: true);
    private static readonly bool[] FiveKilometresIsNew = [false, true];
    private static readonly int?[] SplitBpm = [141, 158];

    [TestMethod]
    public void HeartRateSwitchedOffLeavesNoBpmAnywhere()
    {
        SharedCardioSession shared = ShareCardioSnapshots.Session(Input(Session()), Off, Berlin);

        Assert.IsNull(shared.HeartRate);
        Assert.IsTrue(shared.Splits.All(split => split.AverageBpm is null));
        Assert.IsNull(shared.Notes);
        Assert.AreEqual("Laufen", shared.Activity);
        Assert.AreEqual(new DateTime(2026, 12, 8, 18, 0, 0), shared.StartLocal);
        Assert.AreEqual(2900, shared.ActiveSeconds, "50 min minus a pause of 100 s");
        Assert.AreEqual(5.2m, shared.DistanceKm);
        Assert.IsFalse(shared.DistanceFromGps);
        Assert.IsNull(shared.Energy, "a cardio page never shows body weight, so never an estimate (#930)");
        Assert.IsTrue(shared.EnergyHidden);
        Assert.AreSequenceEqual(FiveKilometresIsNew, shared.BestEfforts.Select(effort => effort.IsPersonalBest).ToArray(),
            "1 km was faster before, 5 km is new");
        Assert.IsNull(shared.Route);
        Assert.IsNull(shared.Elevation);
        string json = JsonSerializer.Serialize(shared);
        Assert.DoesNotContain(Sensor, json);
        Assert.DoesNotContain("Locker", json);
    }

    [TestMethod]
    [DataRow("met")]
    [DataRow("speed")]
    [DataRow("power")]
    [DataRow("heartRate")]
    public void EstimatedEnergyIsNeverShared(string method)
    {
        // The app sends body weight as off for cardio; even a request with it on must not reveal the weight.
        foreach (ShareLinkInclude include in new[] { Off, On, On with { BodyWeight = true } })
        {
            SharedCardioSession shared = ShareCardioSnapshots.Session(Input(Session() with { EnergyMethod = method }), include, Berlin);

            Assert.IsNull(shared.Energy);
            Assert.IsTrue(shared.EnergyHidden);
            Assert.DoesNotContain("410", JsonSerializer.Serialize(shared));
        }
    }

    [TestMethod]
    [DataRow("watch")]
    [DataRow("imported")]
    [DataRow("manual")]
    public void MeasuredOrEnteredEnergyIsShared(string method)
    {
        SharedCardioSession shared = ShareCardioSnapshots.Session(Input(Session() with { EnergyMethod = method }), Off, Berlin);

        Assert.AreEqual(new SharedEnergy(410m, method), shared.Energy);
        Assert.IsFalse(shared.EnergyHidden);
    }

    [TestMethod]
    public void HeartRateSwitchedOnCarriesTheAnalysisAndTheActiveCurve()
    {
        CardioSessionSnapshot session = Session();
        CardioAnalysis analysis = CardioAnalysis.Of(session);

        SharedCardioSession shared = ShareCardioSnapshots.Session(Input(session), On, Berlin);

        SharedCardioHeartRate heartRate = shared.HeartRate!;
        Assert.AreEqual((int)Math.Round(analysis.AverageBpm!.Value, MidpointRounding.AwayFromZero), heartRate.AverageBpm);
        Assert.AreEqual(160, heartRate.MaximumBpm);
        Assert.AreEqual(Sensor, heartRate.SensorName);
        Assert.AreEqual(new SharedTargetZone(140, 165), heartRate.TargetZone);
        Assert.IsNull(heartRate.Phases);
        Assert.AreEqual((int)analysis.TimeInZone.TotalSeconds, heartRate.TimeInZoneSeconds);
        Assert.AreEqual(analysis.ZoneShare, heartRate.ZoneShare);
        SharedHeartRateCurve curve = heartRate.Curve!;
        Assert.AreEqual(2 * Interval, curve.IntervalSeconds, "580 active samples become 290 points");
        Assert.HasCount(290, curve.Bpm);
        Assert.DoesNotContain(90, curve.Bpm, "the paused samples are left out");
        Assert.AreSequenceEqual(SplitBpm, shared.Splits.Select(split => split.AverageBpm).ToArray());
        Assert.AreEqual("Locker.", shared.Notes);
    }

    [TestMethod]
    public void PhasesReplaceTheTargetZone()
    {
        CardioPhaseValues[] phases = [new(0, 1500, "Locker", 130, 150), new(1500, 1500, "Zügig", 150, 170)];
        CardioSessionSnapshot session = Session() with { Phases = phases };

        SharedCardioHeartRate heartRate = ShareCardioSnapshots.Session(Input(session), On, Berlin).HeartRate!;

        Assert.IsNull(heartRate.TargetZone);
        Assert.AreSequenceEqual(
            new[] { new SharedPhase(0, 1500, "Locker", 130, 150), new SharedPhase(1500, 1500, "Zügig", 150, 170) },
            heartRate.Phases!.ToArray());
    }

    [TestMethod]
    public void AverageWithoutSeriesHasNoCurveAndNoMaximum()
    {
        CardioSessionSnapshot session = Session() with { HeartRateBpm = [], AverageHeartRateBpm = 148, Splits = [] };

        SharedCardioHeartRate heartRate = ShareCardioSnapshots.Session(Input(session), On, Berlin).HeartRate!;

        Assert.AreEqual(148, heartRate.AverageBpm);
        Assert.IsNull(heartRate.MaximumBpm);
        Assert.IsNull(heartRate.Curve);
        Assert.IsNull(heartRate.TimeInZoneSeconds);
    }

    [TestMethod]
    public void SwitchWithoutHeartRateDataShowsNone()
    {
        CardioSessionSnapshot session = Session() with { HeartRateBpm = new int[600], TargetZone = null };

        Assert.IsFalse(ShareCardioSnapshots.HasHeartRate(session));
        Assert.IsNull(ShareCardioSnapshots.Session(Input(session), On, Berlin).HeartRate);
        Assert.IsTrue(ShareCardioSnapshots.HasHeartRate(session with { AverageHeartRateBpm = 150 }));
    }

    [TestMethod]
    public void OnlyATrackOrADistanceCanBeShared()
    {
        CardioSessionSnapshot session = Session();

        Assert.IsTrue(ShareCardioSnapshots.IsShareable(session));
        Assert.IsFalse(ShareCardioSnapshots.IsShareable(session with { DistanceKm = null }));
        Assert.IsFalse(ShareCardioSnapshots.IsShareable(session with { DistanceKm = 0m }));
        Assert.IsTrue(ShareCardioSnapshots.IsShareable(session with { DistanceKm = null, TrackRecorded = true }));
    }

    [TestMethod]
    public void TrackGivesRouteAndElevationWithoutCoordinates()
    {
        var points = Line((0, 0), (2600, 0), 10).Concat(Line((2600, 0), (2600, 2600), 10)).Append((2600, 2600)).ToArray();
        CardioTrackValues line = Of(points, 2600 * 2 / 2900.0);
        CardioTrackValues track = line with
        {
            OffsetsMs = line.OffsetsMs.Select(offset => offset < 1_000_000 ? offset : offset + 100_000).ToArray(),
            AltitudesDm = Enumerable.Range(0, line.Count).Select(index => (int?)(1200 + index % 7)).ToArray(),
        };
        CardioSessionSnapshot session = Session() with { TrackRecorded = true };

        SharedCardioSession shared = ShareCardioSnapshots.Session(new ShareCardioInput(session, track, []), Off, Berlin);

        Assert.IsTrue(shared.DistanceFromGps);
        Assert.IsNotNull(shared.Elevation);
        SharedRoute route = shared.Route!;
        Assert.IsNotEmpty(route.Pieces);
        Assert.IsTrue(shared.BestEfforts.All(effort => effort.IsPersonalBest), "without earlier efforts every one is new");
        string json = JsonSerializer.Serialize(shared);
        Assert.DoesNotContain("atitude", json);
        Assert.DoesNotContain("ongitude", json);
        foreach (int value in track.LatitudesE6.Concat(track.LongitudesE6).Distinct())
        {
            Assert.DoesNotContain(value.ToString(CultureInfo.InvariantCulture), json);
        }
    }

    [TestMethod]
    public void RulesNeedOnlyTheCardioSessionAndKeepBodyWeightAndMealsOff()
    {
        Guid id = Guid.NewGuid();
        ValidShareLinkRequest valid = ShareLinkRules.Validate(new ShareLinkRequest(
            ShareLinkKind.Cardio, null, null, 7, new ShareLinkInclude(true, true, true, true), null, id));

        Assert.AreEqual(new ShareLinkTarget(ShareLinkKind.Cardio, null, null, id), valid.Target);
        Assert.AreEqual(new ShareLinkInclude(Notes: true, BodyWeight: false, Meals: false, HeartRate: true), valid.Include);
        Assert.AreEqual("cardio", ShareLinkRules.ToWire(ShareLinkKind.Cardio));
        Assert.IsTrue(ShareLinkRules.TryParseKind(" Cardio ", out ShareLinkKind kind));
        Assert.AreEqual(ShareLinkKind.Cardio, kind);
        ShareLinkInclude hidden = new(false, false, false);
        ShareLinkRequest[] invalid =
        [
            new(ShareLinkKind.Cardio, null, null, 7, hidden, null),
            new(ShareLinkKind.Cardio, null, null, 7, hidden, null, Guid.Empty),
            new(ShareLinkKind.Cardio, Guid.NewGuid(), null, 7, hidden, null, id),
            new(ShareLinkKind.Cardio, null, new DateOnly(2026, 12, 8), 7, hidden, null, id),
            new(ShareLinkKind.Workout, Guid.NewGuid(), null, 7, hidden, null, id),
            new(ShareLinkKind.Day, null, new DateOnly(2026, 12, 8), 7, hidden, null, id),
        ];
        foreach (ShareLinkRequest request in invalid)
        {
            ShareLinkException refused = Assert.ThrowsExactly<ShareLinkException>(() => ShareLinkRules.Validate(request));
            Assert.AreEqual(ShareLinkException.Invalid, refused.Code);
        }
    }

    private static ShareCardioInput Input(CardioSessionSnapshot session) => new(
        session,
        null,
        [new CardioBestEffortValues(1_000, 290, 0), new CardioBestEffortValues(5_000, 1_650, 0)]);

    /// <summary>
    /// A 50 min run with a pause from 1,000 to 1,100 s: 600 samples every 5 s, 140 bpm in the first half, 160 in the
    /// second, 90 during the pause.
    /// </summary>
    private static CardioSessionSnapshot Session()
    {
        int[] bpm = Enumerable.Range(0, 600)
            .Select(index => (index * Interval, index) switch
            {
                ( >= 1_000 and < 1_100, _) => 90,
                (_, < 300) => 140,
                _ => 160,
            })
            .ToArray();
        return new CardioSessionSnapshot(
            Guid.NewGuid(),
            CardioActivityTypes.Running,
            Start,
            Start.AddMinutes(50),
            new CardioTargetZone(140, 165),
            Interval,
            bpm,
            [],
            Sensor,
            5.2m,
            null,
            410m,
            " Locker. ",
            Start,
            Start,
            1,
            Pauses: [new CardioPauseValues(1_000, 1_100)],
            EnergyMethod: "met",
            ElevationGainM: 35,
            ElevationLossM: 30,
            Splits:
            [
                new CardioSplitValues(1, 1_000, 330, 10, 5, 141),
                new CardioSplitValues(2, 1_000, 320, 8, 9, 158),
            ],
            BestEfforts: [new CardioBestEffortValues(1_000, 300, 0), new CardioBestEffortValues(5_000, 1_600, 0)]);
    }
}
