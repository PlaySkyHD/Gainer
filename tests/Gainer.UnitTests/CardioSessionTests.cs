using Gainer.Core.Mutations;
using Gainer.Core.Training;

namespace Gainer.UnitTests;

[TestClass]
public sealed class CardioSessionTests
{
    private static readonly DateTime Start = new(2026, 10, 18, 8, 0, 0, DateTimeKind.Utc);
    private static readonly int[] ExpectedHeartRates = new[] { 0, 25, 120, 250 };
    private static readonly int[] ExpectedRrIntervals = new[] { 200, 800, 3000 };
    private static readonly int[] ExpectedActiveHeartRates = new[] { 130, 125 };
    private static readonly string[] GpsActivityTypes = ["Running", "Walking", "Hiking", "OutdoorCycling"];
    private static readonly int[] RunningBestEfforts = [1000, 5000, 10000, 21097, 42195];
    private static readonly int[] CyclingBestEfforts = [10000, 20000, 40000];

    [TestMethod]
    public void ValidSessionIsNormalizedAndKeepsSeries()
    {
        CardioSessionValues values = Valid() with
        {
            SensorName = "  Polar H10  ",
            Notes = "   ",
            HeartRateBpm = [0, 25, 120, 250],
            RrIntervalsMs = [200, 800, 3000],
            StartedAtUtc = DateTime.SpecifyKind(Start, DateTimeKind.Unspecified),
        };

        CardioSessionValues normalized = CardioSessionValidation.Normalize(values);

        Assert.AreEqual("Polar H10", normalized.SensorName);
        Assert.IsNull(normalized.Notes);
        Assert.AreEqual(DateTimeKind.Utc, normalized.StartedAtUtc.Kind);
        Assert.AreSequenceEqual(ExpectedHeartRates, normalized.HeartRateBpm.ToArray());
        Assert.AreSequenceEqual(ExpectedRrIntervals, normalized.RrIntervalsMs.ToArray());
    }

    [TestMethod]
    public void HeartRateFiguresSkipSamplesWithoutSignal()
    {
        Assert.AreEqual(121, CardioHeartRate.Average([0, 120, 0, 121, 122]));
        Assert.AreEqual(122, CardioHeartRate.Maximum([0, 120, 0, 121, 122]));
        Assert.IsNull(CardioHeartRate.Average([0, 0]));
        Assert.IsNull(CardioHeartRate.Maximum([]));
    }

    [TestMethod]
    public void StoredAverageCountsOnlyWithoutSignal()
    {
        Assert.AreEqual(140, CardioHeartRate.AverageOr([], 140));
        Assert.AreEqual(140, CardioHeartRate.AverageOr([0, 0], 140));
        Assert.AreEqual(121, CardioHeartRate.AverageOr([0, 120, 122], 140), "A recorded series wins.");
        Assert.IsNull(CardioHeartRate.AverageOr([], null));
    }

    [TestMethod]
    public void LoggedSessionsKeepTheirSourceAndAverage()
    {
        CardioSessionValues normalized = CardioSessionValidation.Normalize(Valid() with
        {
            HeartRateBpm = [],
            Source = CardioSessionSources.Manual,
            SourceName = " Claude ",
            AverageHeartRateBpm = 140,
            EnergyKcal = 300m,
        });

        Assert.AreEqual(CardioSessionSources.Manual, normalized.Source);
        Assert.AreEqual("Claude", normalized.SourceName);
        Assert.AreEqual(140, normalized.AverageHeartRateBpm);
        Assert.AreEqual(UnitEnergyMethods.Manual, normalized.EnergyMethod, "Energy without method counts as entered by hand.");
        CardioSessionValidation.Normalize(Valid() with { AverageHeartRateBpm = 25 });
        CardioSessionValidation.Normalize(Valid() with { AverageHeartRateBpm = 250 });
        AssertInvalid(Valid() with { AverageHeartRateBpm = 24 }, nameof(CardioSessionValues.AverageHeartRateBpm));
        AssertInvalid(Valid() with { AverageHeartRateBpm = 251 }, nameof(CardioSessionValues.AverageHeartRateBpm));
        AssertInvalid(Valid() with { Source = "garmin" }, nameof(CardioSessionValues.Source));
    }

    [TestMethod]
    public void UnknownActivityAndTimeRangeAreRejected()
    {
        AssertInvalid(Valid() with { ActivityType = "Swimming" }, nameof(CardioSessionValues.ActivityType));
        AssertInvalid(Valid() with { EndedAtUtc = Start }, nameof(CardioSessionValues.EndedAtUtc));
        AssertInvalid(Valid() with { EndedAtUtc = Start.AddHours(24).AddSeconds(1), HeartRateBpm = [] }, nameof(CardioSessionValues.EndedAtUtc));
        CardioSessionValidation.Normalize(Valid() with { EndedAtUtc = Start.AddHours(24), HeartRateBpm = [] });
    }

    [TestMethod]
    public void EveryActivityTypeIsKnownWithLabel()
    {
        string[] expected =
            ["IndoorCycling", "Running", "Walking", "Hiking", "OutdoorCycling", "Rowing", "Elliptical", "SkiErgometer", "StairStepper", "Treadmill"];
        Assert.AreSequenceEqual(expected, CardioActivityTypes.Known.ToArray());
        foreach (string type in expected)
        {
            CardioSessionValidation.Normalize(Valid() with { ActivityType = type });
            Assert.AreNotEqual(type, CardioActivityTypes.Label(type));
        }
        Assert.IsTrue(CardioActivityTypes.IsIndoor(CardioActivityTypes.Elliptical));
        Assert.IsFalse(CardioActivityTypes.IsIndoor(CardioActivityTypes.Walking));
        Assert.IsFalse(CardioActivityTypes.IsIndoor(CardioActivityTypes.Hiking));
        Assert.IsFalse(CardioActivityTypes.IsIndoor(CardioActivityTypes.OutdoorCycling));
    }

    [TestMethod]
    public void OnlyOutdoorActivitiesRecordAGpsTrack()
    {
        string[] gps = CardioActivityTypes.Known.Where(CardioActivityTypes.SupportsGps).ToArray();
        Assert.AreSequenceEqual(GpsActivityTypes, gps);
        Assert.IsFalse(CardioActivityTypes.SupportsGps("Swimming"));
        Assert.AreSequenceEqual(
            RunningBestEfforts, CardioActivityTypes.BestEffortDistances(CardioActivityTypes.Running).ToArray());
        Assert.AreSequenceEqual(
            CyclingBestEfforts, CardioActivityTypes.BestEffortDistances(CardioActivityTypes.OutdoorCycling).ToArray());
        Assert.IsEmpty(CardioActivityTypes.BestEffortDistances(CardioActivityTypes.Hiking));
        Assert.IsEmpty(CardioActivityTypes.BestEffortDistances(CardioActivityTypes.Walking));
    }

    [TestMethod]
    [DataRow(CardioActivityTypes.IndoorCycling, true)]
    [DataRow(CardioActivityTypes.Rowing, true)]
    [DataRow(CardioActivityTypes.SkiErgometer, true)]
    [DataRow(CardioActivityTypes.Running, false)]
    public void PowerIsAcceptedOnlyForActivitiesWithPower(string activityType, bool hasPower)
    {
        CardioSessionValues values = Valid() with { ActivityType = activityType, AveragePowerWatts = 180m };
        if (hasPower)
        {
            Assert.AreEqual(180m, CardioSessionValidation.Normalize(values).AveragePowerWatts);
        }
        else
        {
            AssertInvalid(values, nameof(CardioSessionValues.AveragePowerWatts));
        }
        // Distance and energy stay optional for every type.
        CardioSessionValidation.Normalize(Valid() with { ActivityType = activityType, DistanceKm = 5.2m, EnergyKcal = 300m });
    }

    [TestMethod]
    public void InclineIsAcceptedOnlyOnTheTreadmillWithinBounds()
    {
        CardioSessionValues treadmill = Valid() with { ActivityType = CardioActivityTypes.Treadmill };
        Assert.AreEqual(0m, CardioSessionValidation.Normalize(treadmill with { InclinePercent = 0m }).InclinePercent);
        Assert.AreEqual(2.5m, CardioSessionValidation.Normalize(treadmill with { InclinePercent = 2.5m }).InclinePercent);
        Assert.AreEqual(30m, CardioSessionValidation.Normalize(treadmill with { InclinePercent = 30m }).InclinePercent);
        Assert.IsTrue(CardioActivityTypes.IsIndoor(CardioActivityTypes.Treadmill));
        Assert.IsFalse(CardioActivityTypes.HasPower(CardioActivityTypes.Treadmill));
        Assert.IsEmpty(CardioActivityTypes.BestEffortDistances(CardioActivityTypes.Treadmill));

        AssertInvalid(treadmill with { InclinePercent = -0.1m }, nameof(CardioSessionValues.InclinePercent));
        AssertInvalid(treadmill with { InclinePercent = 30.1m }, nameof(CardioSessionValues.InclinePercent));
        AssertInvalid(treadmill with { InclinePercent = 2.25m }, nameof(CardioSessionValues.InclinePercent));
        AssertInvalid(
            Valid() with { ActivityType = CardioActivityTypes.Running, InclinePercent = 2m },
            nameof(CardioSessionValues.InclinePercent));
        AssertInvalid(treadmill with { AveragePowerWatts = 180m }, nameof(CardioSessionValues.AveragePowerWatts));
    }

    [TestMethod]
    public void TargetZoneBoundariesAreEnforced()
    {
        CardioSessionValidation.Normalize(Valid() with { TargetZone = new CardioTargetZone(40, 230) });
        AssertInvalid(Valid() with { TargetZone = new CardioTargetZone(39, 140) }, nameof(CardioSessionValues.TargetZone));
        AssertInvalid(Valid() with { TargetZone = new CardioTargetZone(120, 231) }, nameof(CardioSessionValues.TargetZone));
        AssertInvalid(Valid() with { TargetZone = new CardioTargetZone(140, 140) }, nameof(CardioSessionValues.TargetZone));
    }

    [TestMethod]
    public void SampleIntervalBoundariesAreEnforced()
    {
        CardioSessionValidation.Normalize(Valid() with { SampleIntervalSeconds = 1, HeartRateBpm = [] });
        CardioSessionValidation.Normalize(Valid() with { SampleIntervalSeconds = 60 });
        AssertInvalid(Valid() with { SampleIntervalSeconds = 0 }, nameof(CardioSessionValues.SampleIntervalSeconds));
        AssertInvalid(Valid() with { SampleIntervalSeconds = 61 }, nameof(CardioSessionValues.SampleIntervalSeconds));
    }

    [TestMethod]
    public void HeartRateValuesAndCountAreBounded()
    {
        AssertInvalid(Valid() with { HeartRateBpm = [400] }, nameof(CardioSessionValues.HeartRateBpm));
        AssertInvalid(Valid() with { HeartRateBpm = [24] }, nameof(CardioSessionValues.HeartRateBpm));
        AssertInvalid(Valid() with { HeartRateBpm = [251] }, nameof(CardioSessionValues.HeartRateBpm));
        AssertInvalid(Valid() with { HeartRateBpm = [-1] }, nameof(CardioSessionValues.HeartRateBpm));

        // 60 s at a 5 s interval allows ceil(12) + 1 = 13 values.
        CardioSessionValues oneMinute = Valid() with { EndedAtUtc = Start.AddMinutes(1) };
        CardioSessionValidation.Normalize(oneMinute with { HeartRateBpm = Enumerable.Repeat(100, 13).ToArray() });
        AssertInvalid(oneMinute with { HeartRateBpm = Enumerable.Repeat(100, 14).ToArray() }, nameof(CardioSessionValues.HeartRateBpm));
    }

    [TestMethod]
    public void RrIntervalsAreBounded()
    {
        AssertInvalid(Valid() with { RrIntervalsMs = [199] }, nameof(CardioSessionValues.RrIntervalsMs));
        AssertInvalid(Valid() with { RrIntervalsMs = [3001] }, nameof(CardioSessionValues.RrIntervalsMs));
        CardioSessionValidation.Normalize(Valid() with { RrIntervalsMs = Enumerable.Repeat(800, 40_000).ToArray() });
        AssertInvalid(Valid() with { RrIntervalsMs = Enumerable.Repeat(800, 40_001).ToArray() }, nameof(CardioSessionValues.RrIntervalsMs));
    }

    [TestMethod]
    public void TextAndManualValuesAreBounded()
    {
        AssertInvalid(Valid() with { SensorName = new string('x', 101) }, nameof(CardioSessionValues.SensorName));
        AssertInvalid(Valid() with { Notes = new string('x', 2_001) }, nameof(CardioSessionValues.Notes));
        AssertInvalid(Valid() with { DistanceKm = -0.1m }, nameof(CardioSessionValues.DistanceKm));
        AssertInvalid(Valid() with { DistanceKm = 1_000.1m }, nameof(CardioSessionValues.DistanceKm));
        AssertInvalid(Valid() with { AveragePowerWatts = -1m }, nameof(CardioSessionValues.AveragePowerWatts));
        AssertInvalid(Valid() with { AveragePowerWatts = 3_001m }, nameof(CardioSessionValues.AveragePowerWatts));
        AssertInvalid(Valid() with { EnergyKcal = -1m }, nameof(CardioSessionValues.EnergyKcal));
        AssertInvalid(Valid() with { EnergyKcal = 20_001m }, nameof(CardioSessionValues.EnergyKcal));
        CardioSessionValidation.Normalize(Valid() with { DistanceKm = 0m, AveragePowerWatts = 3_000m, EnergyKcal = 20_000m });
    }

    [TestMethod]
    public void MutationsCarryTheCardioSessionResourceAndVersionRules()
    {
        MutationMetadata metadata = MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), clientSequence: 1);
        CardioSessionValues values = Valid();

        SaveCardioSessionMutation create = SaveCardioSessionMutation.Create(metadata, 0, values);
        SaveCardioSessionMutation update = SaveCardioSessionMutation.Create(metadata, 3, values);
        DeleteCardioSessionMutation delete = DeleteCardioSessionMutation.Create(metadata, values.SessionId, 3);

        Assert.AreEqual(ResourceKind.CardioSession, create.Scope.Resources[0].Resource.Kind);
        Assert.AreEqual(values.SessionId, create.Scope.Resources[0].Resource.ResourceId);
        Assert.AreEqual(3, update.Scope.Resources[0].BaseVersion);
        Assert.AreEqual(ResourceKind.CardioSession, delete.Scope.Resources[0].Resource.Kind);
        Assert.Throws<ArgumentOutOfRangeException>(() => SaveCardioSessionMutation.Create(metadata, -1, values));
        Assert.Throws<ArgumentOutOfRangeException>(() => DeleteCardioSessionMutation.Create(metadata, values.SessionId, 0));
        Assert.Throws<ArgumentException>(() => SaveCardioSessionMutation.Create(metadata, 0, values with { SessionId = Guid.Empty }));
        Assert.Throws<ArgumentException>(() => DeleteCardioSessionMutation.Create(metadata, Guid.Empty, 1));
    }

    [TestMethod]
    public void RecoveryValuesMustComeTogetherAndBeInRange()
    {
        CardioSessionValidation.Normalize(Valid() with { RecoveryStartBpm = 25, RecoveryEndBpm = 250 });
        AssertInvalid(Valid() with { RecoveryStartBpm = 150 }, nameof(CardioSessionValues.RecoveryStartBpm));
        AssertInvalid(Valid() with { RecoveryEndBpm = 100 }, nameof(CardioSessionValues.RecoveryStartBpm));
        AssertInvalid(Valid() with { RecoveryStartBpm = 24, RecoveryEndBpm = 100 }, nameof(CardioSessionValues.RecoveryStartBpm));
        AssertInvalid(Valid() with { RecoveryStartBpm = 150, RecoveryEndBpm = 251 }, nameof(CardioSessionValues.RecoveryStartBpm));
    }

    [TestMethod]
    public void TemplateNameIsTrimmedAndBounded()
    {
        Assert.AreEqual("Intervals", CardioSessionValidation.Normalize(Valid() with { TemplateName = "  Intervals " }).TemplateName);
        Assert.IsNull(CardioSessionValidation.Normalize(Valid() with { TemplateName = "   " }).TemplateName);
        CardioSessionValidation.Normalize(Valid() with { TemplateName = new string('a', 100) });
        AssertInvalid(Valid() with { TemplateName = new string('a', 101) }, nameof(CardioSessionValues.TemplateName));
    }

    [TestMethod]
    public void ValidPhasesAreKeptAndEmptyBecomesNull()
    {
        CardioSessionValues normalized = CardioSessionValidation.Normalize(Valid() with
        {
            Phases = [new(0, 60, " Warm-up ", 100, 120), new(60, 30, "Push", null, null), new(120, 3_600, "Easy", 40, 230)],
        });
        Assert.HasCount(3, normalized.Phases!);
        Assert.AreEqual("Warm-up", normalized.Phases![0].Name);
        Assert.IsNull(normalized.Phases[1].LowBpm);
        Assert.IsNull(CardioSessionValidation.Normalize(Valid() with { Phases = [] }).Phases);
        Assert.IsNull(CardioSessionValidation.Normalize(Valid()).Phases);
    }

    [TestMethod]
    public void PhaseOrderOverlapAndDurationAreEnforced()
    {
        string key = nameof(CardioSessionValues.Phases);
        AssertInvalid(Valid() with { Phases = [new(0, 60, "A", null, null), new(59, 60, "B", null, null)] }, key);
        AssertInvalid(Valid() with { Phases = [new(100, 60, "A", null, null), new(0, 60, "B", null, null)] }, key);
        AssertInvalid(Valid() with { Phases = [new(-1, 60, "A", null, null)] }, key);
        AssertInvalid(Valid() with { Phases = [new(0, 29, "A", null, null)] }, key);
        AssertInvalid(Valid() with { Phases = [new(0, 3_601, "A", null, null)] }, key);
        CardioSessionValidation.Normalize(Valid() with { Phases = [new(0, 60, "A", null, null), new(60, 60, "B", null, null)] });
    }

    [TestMethod]
    public void PhaseCountNameAndTotalAreBounded()
    {
        string key = nameof(CardioSessionValues.Phases);
        CardioPhaseValues[] thirty = Enumerable.Range(0, 30).Select(i => new CardioPhaseValues(i * 60, 60, "P", null, null)).ToArray();
        CardioSessionValidation.Normalize(Valid() with { Phases = thirty });
        CardioPhaseValues[] thirtyOne = Enumerable.Range(0, 31).Select(i => new CardioPhaseValues(i * 60, 60, "P", null, null)).ToArray();
        AssertInvalid(Valid() with { Phases = thirtyOne }, key);
        AssertInvalid(Valid() with { Phases = [new(0, 60, "  ", null, null)] }, key);
        AssertInvalid(Valid() with { Phases = [new(0, 60, new string('a', 61), null, null)] }, key);
        CardioSessionValidation.Normalize(Valid() with { Phases = [new(0, 60, new string('a', 60), null, null)] });
        CardioSessionValidation.Normalize(Valid() with { Phases = [new(14_400 - 3_600, 3_600, "Last", null, null)] });
        AssertInvalid(Valid() with { Phases = [new(14_400 - 3_600 + 1, 3_600, "Last", null, null)] }, key);
    }

    [TestMethod]
    public void PhaseZoneIsBothOrNoneAndOrdered()
    {
        string key = nameof(CardioSessionValues.Phases);
        AssertInvalid(Valid() with { Phases = [new(0, 60, "A", 120, null)] }, key);
        AssertInvalid(Valid() with { Phases = [new(0, 60, "A", null, 150)] }, key);
        AssertInvalid(Valid() with { Phases = [new(0, 60, "A", 39, 150)] }, key);
        AssertInvalid(Valid() with { Phases = [new(0, 60, "A", 120, 231)] }, key);
        AssertInvalid(Valid() with { Phases = [new(0, 60, "A", 140, 140)] }, key);
    }

    [TestMethod]
    public void SourceIsKnownOrEmptyAndSourceNameIsTrimmedAndBounded()
    {
        CardioSessionValues imported = CardioSessionValidation.Normalize(Valid() with
        {
            Source = CardioSessionSources.HealthKit,
            SourceName = "  Apple Watch  ",
        });
        Assert.AreEqual("healthKit", imported.Source);
        Assert.AreEqual("Apple Watch", imported.SourceName);

        CardioSessionValues recorded = CardioSessionValidation.Normalize(Valid());
        Assert.IsNull(recorded.Source);
        Assert.IsNull(recorded.SourceName);

        AssertInvalid(Valid() with { Source = "strava" }, nameof(CardioSessionValues.Source));
        AssertInvalid(Valid() with { Source = "HealthKit" }, nameof(CardioSessionValues.Source));
        AssertInvalid(Valid() with { Source = string.Empty }, nameof(CardioSessionValues.Source));
        AssertInvalid(
            Valid() with { Source = CardioSessionSources.HealthKit, SourceName = new string('x', 101) },
            nameof(CardioSessionValues.SourceName));
        Assert.AreEqual(100, CardioSessionValidation.Normalize(
            Valid() with { Source = CardioSessionSources.HealthKit, SourceName = new string('x', 100) }).SourceName!.Length);
    }

    [TestMethod]
    public void PausesAreValidatedAgainstTheWallTimeAndNullIsKept()
    {
        const string field = nameof(CardioSessionValues.Pauses);
        CardioSessionValues valid = Valid() with { Pauses = [new(60, 120), new(120, 180), new(300, 600)] };
        Assert.HasCount(3, CardioSessionValidation.Normalize(valid).Pauses!);
        Assert.IsNull(CardioSessionValidation.Normalize(Valid()).Pauses);
        Assert.IsEmpty(CardioSessionValidation.Normalize(Valid() with { Pauses = [] }).Pauses!);

        AssertInvalid(Valid() with { Pauses = [new(60, 120), new(100, 180)] }, field);
        AssertInvalid(Valid() with { Pauses = [new(300, 360), new(60, 120)] }, field);
        AssertInvalid(Valid() with { Pauses = [new(0, 60)] }, field);
        AssertInvalid(Valid() with { Pauses = [new(60, 60)] }, field);
        AssertInvalid(Valid() with { Pauses = [new(60, 601)] }, field);
        Assert.HasCount(1, CardioSessionValidation.Normalize(Valid() with { Pauses = [new(1, 600)] }).Pauses!);
        CardioSessionValues manyPauses = Valid() with
        {
            EndedAtUtc = Start.AddHours(1),
            Pauses = Enumerable.Range(0, 201).Select(i => new CardioPauseValues(1 + i * 2, 2 + i * 2)).ToArray(),
        };
        AssertInvalid(manyPauses, field);
        CardioSessionValidation.Normalize(manyPauses with { Pauses = manyPauses.Pauses!.Take(200).ToArray() });
    }

    [TestMethod]
    public void ActiveTimeAndHeartRateFiguresSkipPauses()
    {
        CardioPauseValues[] pauses = [new(600, 740)];
        Assert.AreEqual(TimeSpan.FromSeconds(1360), CardioPauses.ActiveDuration(Start, Start.AddMinutes(25), pauses));
        Assert.AreEqual(TimeSpan.FromMinutes(25), CardioPauses.ActiveDuration(Start, Start.AddMinutes(25), null));
        Assert.AreEqual(TimeSpan.Zero, CardioPauses.ActiveDuration(Start, Start.AddSeconds(100), pauses));
        Assert.AreEqual(140, CardioPauses.TotalSeconds(pauses));
        Assert.IsTrue(CardioPauses.IsPaused(pauses, 600));
        Assert.IsFalse(CardioPauses.IsPaused(pauses, 740));
        Assert.AreEqual(600, CardioPauses.ActiveSecond(pauses, 740));

        int[] active = CardioHeartRate.Active([130, 170, 125], 5, [new(5, 10)]).ToArray();
        Assert.AreSequenceEqual(ExpectedActiveHeartRates, active);
        Assert.AreEqual(128, CardioHeartRate.Average(active));
        Assert.AreEqual(130, CardioHeartRate.Maximum(active));
    }

    private static CardioSessionValues Valid() => new(
        Guid.NewGuid(),
        CardioActivityTypes.IndoorCycling,
        Start,
        Start.AddMinutes(10),
        new CardioTargetZone(120, 140),
        5,
        [100, 110, 120],
        [800, 810],
        "Polar H10",
        null,
        null,
        null,
        null);

    private static void AssertInvalid(CardioSessionValues values, string field)
    {
        CardioSessionValidationException error = Assert.Throws<CardioSessionValidationException>(
            () => CardioSessionValidation.Normalize(values));
        Assert.IsTrue(error.Errors.ContainsKey(field), $"Expected an error for {field}.");
    }
}
