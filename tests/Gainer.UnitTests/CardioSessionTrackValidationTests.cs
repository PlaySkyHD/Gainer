using Gainer.Core.Training;

namespace Gainer.UnitTests;

/// <summary>The GPS fields of a cardio session (#823) are checked before saving and fixed afterwards.</summary>
[TestClass]
public sealed class CardioSessionTrackValidationTests
{
    private static readonly DateTime Start = new(2026, 11, 3, 7, 0, 0, DateTimeKind.Utc);

    [TestMethod]
    public void ValidOutdoorRunKeepsItsTrackFields()
    {
        CardioSessionValues normalized = CardioSessionValidation.Normalize(Run());

        Assert.IsTrue(normalized.TrackRecorded);
        Assert.AreEqual(12, normalized.ElevationGainM);
        Assert.AreEqual(9, normalized.ElevationLossM);
        Assert.HasCount(3, normalized.Splits!);
        Assert.AreEqual(new CardioBestEffortValues(1_000, 290, 300), normalized.BestEfforts!.Single());
    }

    [TestMethod]
    public void EmptyListsAreStoredAsNoList()
    {
        CardioSessionValues normalized = CardioSessionValidation.Normalize(Run() with { Splits = [], BestEfforts = [] });

        Assert.IsNull(normalized.Splits);
        Assert.IsNull(normalized.BestEfforts);
    }

    [TestMethod]
    [DataRow(CardioActivityTypes.IndoorCycling)]
    [DataRow(CardioActivityTypes.Rowing)]
    [DataRow(CardioActivityTypes.StairStepper)]
    [DataRow(CardioActivityTypes.Treadmill)]
    public void IndoorTypesCannotRecordATrack(string activityType) =>
        AssertInvalid(
            Run() with { ActivityType = activityType, Splits = null, BestEfforts = null },
            nameof(CardioSessionValues.TrackRecorded));

    [TestMethod]
    [DataRow(CardioActivityTypes.Walking)]
    [DataRow(CardioActivityTypes.Hiking)]
    [DataRow(CardioActivityTypes.OutdoorCycling)]
    public void OutdoorTypesRecordATrack(string activityType) =>
        Assert.IsTrue(CardioSessionValidation.Normalize(Run() with { ActivityType = activityType, BestEfforts = null }).TrackRecorded);

    [TestMethod]
    public void ImportedSessionsHaveNoTrack() =>
        AssertInvalid(
            Run() with { Source = CardioSessionSources.HealthKit, Splits = null, BestEfforts = null },
            nameof(CardioSessionValues.TrackRecorded));

    [TestMethod]
    public void ElevationIsBounded()
    {
        CardioSessionValidation.Normalize(Run() with { ElevationGainM = 0, ElevationLossM = 20_000 });
        AssertInvalid(Run() with { ElevationGainM = -1 }, nameof(CardioSessionValues.ElevationGainM));
        AssertInvalid(Run() with { ElevationLossM = 20_001 }, nameof(CardioSessionValues.ElevationLossM));
    }

    [TestMethod]
    public void SplitsNeedARecordedTrack()
    {
        AssertInvalid(Run() with { TrackRecorded = null }, nameof(CardioSessionValues.Splits));
        AssertInvalid(Run() with { TrackRecorded = false }, nameof(CardioSessionValues.Splits));
    }

    [TestMethod]
    [DataRow(null)]
    [DataRow(false)]
    public void ElevationAndBestEffortsNeedARecordedTrack(bool? trackRecorded)
    {
        CardioSessionValues withoutTrack = Run() with { TrackRecorded = trackRecorded, Splits = null };
        AssertInvalid(withoutTrack with { BestEfforts = null }, nameof(CardioSessionValues.ElevationGainM));
        AssertInvalid(
            withoutTrack with { ElevationGainM = null, BestEfforts = null },
            nameof(CardioSessionValues.ElevationLossM));
        AssertInvalid(
            withoutTrack with { ElevationGainM = null, ElevationLossM = null },
            nameof(CardioSessionValues.BestEfforts));
        // Without any track field the session is an ordinary one.
        CardioSessionValidation.Normalize(
            withoutTrack with { ElevationGainM = null, ElevationLossM = null, BestEfforts = null });
    }

    [TestMethod]
    public void SplitsAreNumberedFullKilometresThatAddUpToTheDistance()
    {
        AssertSplitsInvalid([Split(1, 1_000, 300), Split(3, 1_000, 300), Split(2, 500, 150)]);
        AssertSplitsInvalid([Split(1, 999, 300), Split(2, 1_000, 300), Split(3, 501, 150)]);
        AssertSplitsInvalid([Split(1, 1_000, 300), Split(2, 1_000, 300), Split(3, 0, 0)]);
        AssertSplitsInvalid([Split(1, 1_000, 300), Split(2, 1_000, 300), Split(3, 1_001, 150)]);
        // 2.5 km = 2,500 m; a sum off by 2 m is rejected, by 1 m accepted.
        AssertSplitsInvalid([Split(1, 1_000, 300), Split(2, 1_000, 300), Split(3, 498, 150)]);
        CardioSessionValidation.Normalize(Run() with { Splits = [Split(1, 1_000, 300), Split(2, 1_000, 300), Split(3, 499, 150)] });
        AssertInvalid(Run() with { DistanceKm = null, BestEfforts = null }, nameof(CardioSessionValues.Splits));
    }

    [TestMethod]
    public void SplitTimesAndValuesAreBounded()
    {
        // The session lasts 15 min = 900 s; the splits may take 901 s at most.
        CardioSessionValidation.Normalize(Run() with { Splits = [Split(1, 1_000, 300), Split(2, 1_000, 300), Split(3, 500, 301)] });
        AssertSplitsInvalid([Split(1, 1_000, 300), Split(2, 1_000, 300), Split(3, 500, 302)]);
        AssertSplitsInvalid([Split(1, 1_000, -1), Split(2, 1_000, 300), Split(3, 500, 150)]);
        AssertSplitsInvalid([Split(1, 1_000, 300) with { AverageHeartRateBpm = 251 }, Split(2, 1_000, 300), Split(3, 500, 150)]);
        AssertSplitsInvalid([Split(1, 1_000, 300) with { ElevationGainM = 10_001 }, Split(2, 1_000, 300), Split(3, 500, 150)]);
        AssertSplitsInvalid([Split(1, 1_000, 300) with { ElevationLossM = -1 }, Split(2, 1_000, 300), Split(3, 500, 150)]);
        // A pause shortens the active duration the splits must fit into.
        AssertInvalid(Run() with { Pauses = [new CardioPauseValues(60, 300)] }, nameof(CardioSessionValues.Splits));
    }

    [TestMethod]
    public void BestEffortsUseTheDistancesOfTheActivityType()
    {
        AssertEffortsInvalid([new CardioBestEffortValues(2_000, 600, 0)]);
        AssertEffortsInvalid([new CardioBestEffortValues(1_000, 290, 0), new CardioBestEffortValues(1_000, 295, 300)]);
        AssertEffortsInvalid([new CardioBestEffortValues(5_000, 1_500, 0)]);
        AssertEffortsInvalid([new CardioBestEffortValues(1_000, 0, 0)]);
        AssertEffortsInvalid([new CardioBestEffortValues(1_000, 290, -1)]);
        AssertEffortsInvalid([new CardioBestEffortValues(1_000, 290, 612)]);
        CardioSessionValidation.Normalize(Run() with { BestEfforts = [new CardioBestEffortValues(1_000, 290, 611)] });
        AssertInvalid(
            Run() with { ActivityType = CardioActivityTypes.Hiking },
            nameof(CardioSessionValues.BestEfforts));
    }

    [TestMethod]
    public void TrackFieldsAndDistanceAreFixedAfterTheFirstSave()
    {
        CardioSession stored = Stored(CardioSessionValidation.Normalize(Run()));

        CardioSessionTrackValidation.EnsureUnchanged(stored, Run());
        // An older outbox entry without the fields keeps them.
        CardioSessionTrackValidation.EnsureUnchanged(stored, Run() with
        {
            TrackRecorded = null,
            ElevationGainM = null,
            ElevationLossM = null,
            Splits = null,
            BestEfforts = null,
        });
        AssertUnchangedFails(stored, Run() with { DistanceKm = 2.6m }, nameof(CardioSessionValues.DistanceKm));
        AssertUnchangedFails(stored, Run() with { TrackRecorded = false }, nameof(CardioSessionValues.TrackRecorded));
        AssertUnchangedFails(stored, Run() with { ElevationGainM = 13 }, nameof(CardioSessionValues.TrackRecorded));
        AssertUnchangedFails(stored, Run() with { BestEfforts = [] }, nameof(CardioSessionValues.TrackRecorded));
        AssertUnchangedFails(
            stored,
            Run() with { Splits = [Split(1, 1_000, 301), Split(2, 1_000, 300), Split(3, 500, 150)] },
            nameof(CardioSessionValues.TrackRecorded));

        // Without a track the distance stays editable.
        CardioSession withoutTrack = Stored(CardioSessionValidation.Normalize(
            Run() with { TrackRecorded = false, ElevationGainM = null, ElevationLossM = null, Splits = null, BestEfforts = null }));
        CardioSessionTrackValidation.EnsureUnchanged(withoutTrack, Run() with
        {
            TrackRecorded = null,
            DistanceKm = 3m,
            ElevationGainM = null,
            ElevationLossM = null,
            Splits = null,
            BestEfforts = null,
        });
        AssertUnchangedFails(withoutTrack, Run(), nameof(CardioSessionValues.TrackRecorded));
    }

    private static CardioSessionValues Run() => new(
        Guid.Parse("8d3f2b8e-5a51-4a3a-9d55-6a7c0f1e2b10"),
        CardioActivityTypes.Running,
        Start,
        Start.AddMinutes(15),
        null,
        5,
        [140, 150],
        [],
        null,
        2.5m,
        null,
        null,
        null,
        TrackRecorded: true,
        ElevationGainM: 12,
        ElevationLossM: 9,
        Splits: [Split(1, 1_000, 300), Split(2, 1_000, 300), Split(3, 500, 150)],
        BestEfforts: [new CardioBestEffortValues(1_000, 290, 300)]);

    private static CardioSplitValues Split(int index, int meters, int seconds) =>
        new(index, meters, seconds, 4, 3, 150);

    private static CardioSession Stored(CardioSessionValues values) => new()
    {
        Id = values.SessionId,
        ActivityType = values.ActivityType,
        StartedAtUtc = values.StartedAtUtc,
        EndedAtUtc = values.EndedAtUtc,
        DistanceKm = values.DistanceKm,
        TrackRecorded = values.TrackRecorded == true,
        ElevationGainM = values.ElevationGainM,
        ElevationLossM = values.ElevationLossM,
        Splits = values.Splits,
        BestEfforts = values.BestEfforts,
    };

    private static void AssertSplitsInvalid(CardioSplitValues[] splits) =>
        AssertInvalid(Run() with { Splits = splits }, nameof(CardioSessionValues.Splits));

    private static void AssertEffortsInvalid(CardioBestEffortValues[] efforts) =>
        AssertInvalid(Run() with { BestEfforts = efforts }, nameof(CardioSessionValues.BestEfforts));

    private static void AssertInvalid(CardioSessionValues values, string field)
    {
        CardioSessionValidationException error = Assert.Throws<CardioSessionValidationException>(
            () => CardioSessionValidation.Normalize(values));
        Assert.IsTrue(error.Errors.ContainsKey(field), $"Expected an error for {field}: {string.Join(", ", error.Errors.Keys)}");
    }

    private static void AssertUnchangedFails(CardioSession stored, CardioSessionValues incoming, string field)
    {
        CardioSessionValidationException error = Assert.Throws<CardioSessionValidationException>(
            () => CardioSessionTrackValidation.EnsureUnchanged(stored, incoming));
        Assert.IsTrue(error.Errors.ContainsKey(field), $"Expected an error for {field}: {string.Join(", ", error.Errors.Keys)}");
    }
}
