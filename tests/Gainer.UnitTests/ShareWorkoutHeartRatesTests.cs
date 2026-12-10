using System.Text.Json;
using Gainer.Core.Insights;
using Gainer.Core.Sharing;
using Gainer.Core.Training;

namespace Gainer.UnitTests;

/// <summary>Energy, set spacing and heart rate of a shared workout (#843).</summary>
[TestClass]
public sealed class ShareWorkoutHeartRatesTests
{
    private const int Interval = 5;
    private static readonly TimeZoneInfo Berlin = TimeZoneInfo.FindSystemTimeZoneById("Europe/Berlin");
    private static readonly Guid Bench = Guid.NewGuid();
    private static readonly Guid Squat = Guid.NewGuid();
    private static readonly DateTime Start = new(2026, 12, 8, 17, 0, 0, DateTimeKind.Utc);
    private static readonly ShareLinkInclude Off = new(Notes: false, BodyWeight: false, Meals: false);
    private static readonly ShareLinkInclude On = Off with { HeartRate = true };

    [TestMethod]
    public void SetSpacingIsTheMeanGapOfTheWorkingSetsRoundedHalfAwayFromZero()
    {
        // 18:10:00, 18:12:10 and 18:14:35 local: 275 s over two gaps are 137.5 s, rounded 138 s = 2:18.
        Assert.AreEqual(138, ShareWorkoutSnapshots.SetSpacingSeconds([At(600), At(730), At(875)]));
        Assert.AreEqual(130, ShareWorkoutSnapshots.SetSpacingSeconds([At(730), At(600)]));
        Assert.IsNull(ShareWorkoutSnapshots.SetSpacingSeconds([At(600)]));
        Assert.IsNull(ShareWorkoutSnapshots.SetSpacingSeconds([]));

        SharedWorkout workout = ShareWorkoutSnapshots.Build(Data(), [], Off, Berlin);

        Assert.AreEqual(138, workout.Exercises[0].SetSpacingSeconds, "the warm-up at 18:05 does not count");
        Assert.IsNull(workout.Exercises[1].SetSpacingSeconds, "one completion time is not enough");
    }

    [TestMethod]
    public void HeartRateSwitchedOffLeavesNoHeartRateValueButKeepsEnergyAndSpacing()
    {
        SharedWorkout workout = ShareWorkoutSnapshots.Build(Data(), [], Off with { BodyWeight = true }, Berlin);

        Assert.IsNull(workout.HeartRate);
        Assert.IsTrue(workout.Exercises.All(exercise => exercise.HeartRate is null));
        Assert.IsTrue(workout.Exercises.SelectMany(exercise => exercise.Sets).All(set => set.HeartRate is null));
        Assert.AreEqual(new SharedEnergy(295m, "met"), workout.Energy, "an estimate stays with body weight shown");
        Assert.IsFalse(workout.EnergyHidden);
        string json = JsonSerializer.Serialize(workout);
        Assert.DoesNotContain("Polar", json);
        Assert.DoesNotContain("\"Window\"", json);
    }

    [TestMethod]
    public void WorkoutWithoutEnergyHasNone()
    {
        ShareWorkoutData data = Data();
        data = data with { Workout = data.Workout with { EnergyKcal = null, EnergyMethod = null } };

        SharedWorkout workout = ShareWorkoutSnapshots.Build(data, [], Off, Berlin);

        Assert.IsNull(workout.Energy);
        Assert.IsFalse(workout.EnergyHidden, "nothing is hidden without energy");
    }

    [TestMethod]
    [DataRow("met")]
    [DataRow("heartRate")]
    [DataRow("speed")]
    [DataRow("power")]
    public void EstimatedEnergyIsLeftOutWithBodyWeightHidden(string method)
    {
        // An estimate grows linearly with the body weight: 295 kcal over 68 min of strength reveal it (#930).
        ShareWorkoutData data = Data();
        data = data with { Workout = data.Workout with { EnergyMethod = method } };

        SharedWorkout workout = ShareWorkoutSnapshots.Build(data, [], Off, Berlin);

        Assert.IsNull(workout.Energy);
        Assert.IsTrue(workout.EnergyHidden);
        string json = JsonSerializer.Serialize(workout);
        Assert.DoesNotContain("295", json);
        Assert.DoesNotContain(method, json);
    }

    [TestMethod]
    [DataRow("watch")]
    [DataRow("imported")]
    [DataRow("manual")]
    public void MeasuredOrEnteredEnergyStaysWithBodyWeightHidden(string method)
    {
        ShareWorkoutData data = Data();
        data = data with { Workout = data.Workout with { EnergyKcal = 412m, EnergyMethod = method } };

        SharedWorkout workout = ShareWorkoutSnapshots.Build(data, [], Off, Berlin);

        Assert.AreEqual(new SharedEnergy(412m, method), workout.Energy);
        Assert.IsFalse(workout.EnergyHidden);
    }

    [TestMethod]
    public void HeartRateSwitchedOnCarriesTheValuesOfTheAnalysis()
    {
        ShareWorkoutData data = Data();
        WorkoutHeartRateAnalysis analysis = Analysis(data.Workout, out Guid[][] setIds);

        SharedWorkout workout = ShareWorkoutSnapshots.Build(data, [], On, Berlin);

        SharedWorkoutHeartRate heartRate = workout.HeartRate!;
        Assert.AreEqual(analysis.AverageBpm, heartRate.AverageBpm);
        Assert.AreEqual(171, heartRate.MaximumBpm);
        Assert.AreEqual("Polar H10", heartRate.SensorName);
        Assert.AreEqual(Interval, heartRate.SampleIntervalSeconds);
        Assert.AreEqual(new SharedHeartRatePeak(0, 2), heartRate.Peak, "the second working set of bench press peaks at 171");

        SharedExercise bench = workout.Exercises[0];
        Assert.IsNull(bench.Sets[0].HeartRate, "warm-ups get no heart rate");
        for (int index = 1; index < bench.Sets.Count; index++)
        {
            WorkoutSetHeartRate expected = analysis.ForSet(setIds[0][index])!;
            SharedSetHeartRate actual = bench.Sets[index].HeartRate!;
            Assert.AreEqual(expected.StartBpm, actual.StartBpm);
            Assert.AreEqual(expected.PeakBpm, actual.PeakBpm);
            Assert.AreEqual(expected.RiseBpm, actual.RiseBpm);
            Assert.AreEqual(expected.Recovery60Bpm, actual.Recovery60Bpm);
            Assert.AreEqual(expected.Note == WorkoutSetHeartRateNote.ShortRest, actual.ShortRest);
        }

        WorkoutExerciseHeartRate means = analysis.ForExercise(data.Workout.Exercises[0].WorkoutExerciseId)!;
        Assert.AreEqual(new SharedExerciseHeartRate(means.AveragePeakBpm, means.AverageRecovery60Bpm), bench.HeartRate);
        Assert.IsNull(workout.Exercises[1].Sets[1].HeartRate, "a set without completion time has no values");
    }

    [TestMethod]
    public void SetWindowReachesFromFortySecondsBeforeToNinetySecondsAfterTheCompletion()
    {
        SharedWorkout workout = ShareWorkoutSnapshots.Build(Data(), [], On, Berlin);

        SharedSetHeartRate second = workout.Exercises[0].Sets[2].HeartRate!;
        Assert.AreEqual(730, second.CompletedSecond);
        Assert.AreEqual(-40, second.WindowOffsetSeconds);
        Assert.HasCount(27, second.Window);
        Assert.AreEqual(Series()[138], second.Window[0]);
        Assert.AreEqual(Series()[164], second.Window[^1]);

        // A completion between two samples starts the window with the sample that contains t − 40 s.
        ShareWorkoutData data = Data(squatCompletion: 1202);
        SharedSetHeartRate squat = ShareWorkoutSnapshots.Build(data, [], On, Berlin).Exercises[1].Sets[0].HeartRate!;
        Assert.AreEqual(1202, squat.CompletedSecond);
        Assert.AreEqual(-42, squat.WindowOffsetSeconds);
    }

    [TestMethod]
    public void SeriesWithoutSignalCountsAsNoHeartRate()
    {
        ShareWorkoutData data = Data();
        data = data with
        {
            Workout = data.Workout with { HeartRate = new WorkoutHeartRateValues(Interval, new int[816], "Polar H10") },
        };

        SharedWorkout workout = ShareWorkoutSnapshots.Build(data, [], On, Berlin);

        Assert.IsNull(workout.HeartRate);
        Assert.IsTrue(workout.Exercises.SelectMany(exercise => exercise.Sets).All(set => set.HeartRate is null));
        Assert.IsNull(ShareWorkoutHeartRates.Of(data.Workout with { HeartRate = null }));
    }

    [TestMethod]
    public void CurveKeepsTheLargestValueOfEveryGroupAndEndsWithTheWorkout()
    {
        int[] values = Enumerable.Range(0, 1500).Select(index => index % 3 == 1 ? 150 : 0).ToArray();
        values[3] = 0;
        values[4] = 0;
        values[5] = 0;

        SharedHeartRateCurve curve = ShareWorkoutHeartRates.Curve(new WorkoutHeartRateValues(Interval, values, null), 7500);

        Assert.AreEqual(15, curve.IntervalSeconds, "1500 values need groups of three");
        Assert.HasCount(500, curve.Bpm);
        Assert.AreEqual(150, curve.Bpm[0]);
        Assert.AreEqual(0, curve.Bpm[1], "a group without signal stays 0");
        Assert.AreEqual(150, curve.Bpm[2]);

        SharedHeartRateCurve shorter = ShareWorkoutHeartRates.Curve(new WorkoutHeartRateValues(Interval, values, null), 101);
        Assert.AreEqual(Interval, shorter.IntervalSeconds);
        Assert.HasCount(21, shorter.Bpm, "values after the end of the workout are left out");
        Assert.HasCount(ShareWorkoutHeartRates.MaxCurvePoints,
            ShareWorkoutHeartRates.Curve(new WorkoutHeartRateValues(Interval, new int[720], null), 3600).Bpm);
    }

    private static DateTime At(int second) => Start.AddSeconds(second);

    /// <summary>100 bpm, with the 25 s before each completion at the set's peak.</summary>
    private static int[] Series()
    {
        int[] values = Enumerable.Repeat(100, 816).ToArray();
        foreach ((int second, int peak) in new[] { (600, 150), (730, 171), (875, 160), (1200, 140) })
        {
            for (int index = (second - 25) / Interval; index <= second / Interval; index++)
            {
                values[index] = peak;
            }
        }

        return values;
    }

    private static WorkoutHeartRateAnalysis Analysis(ShareWorkoutInput workout, out Guid[][] setIds)
    {
        Guid[][] ids = workout.Exercises.Select(block => block.Sets.Select(_ => Guid.NewGuid()).ToArray()).ToArray();
        setIds = ids;
        WorkoutExerciseValues[] exercises = workout.Exercises
            .Select((block, blockIndex) => new WorkoutExerciseValues(
                block.WorkoutExerciseId, block.SourceExerciseId, block.Name, ExerciseTypes.ToStorageValue(block.Type),
                null, null,
                block.Sets.Select((set, setIndex) => new WorkoutSetValues(
                    ids[blockIndex][setIndex], WorkoutSetTypes.ToStorageValue(set.Type), set.WeightKg, set.Reps, set.Rir,
                    null, set.CompletedAtUtc)).ToArray()))
            .ToArray();
        return WorkoutHeartRate.Analyze(workout.StartedAtUtc, workout.HeartRate, exercises)!;
    }

    private static ShareWorkoutData Data(int squatCompletion = 1200)
    {
        List<ShareExerciseInput> exercises =
        [
            new(Guid.NewGuid(), Bench, "Bankdrücken", ExerciseType.Strength, null,
            [
                new ShareSetInput(WorkoutSetType.Warmup, 40m, 10, null, null, At(300)),
                new ShareSetInput(WorkoutSetType.Normal, 80m, 8, 2m, null, At(600)),
                new ShareSetInput(WorkoutSetType.Normal, 82.5m, 8, 1m, null, At(730)),
                new ShareSetInput(WorkoutSetType.Normal, 82.5m, 7, 0m, null, At(875)),
            ]),
            new(Guid.NewGuid(), Squat, "Kniebeuge", ExerciseType.Strength, null,
            [
                new ShareSetInput(WorkoutSetType.Normal, 100m, 5, 2m, null, At(squatCompletion)),
                new ShareSetInput(WorkoutSetType.Normal, 100m, 5, 2m, null),
            ]),
        ];
        return new ShareWorkoutData
        {
            Workout = new ShareWorkoutInput
            {
                WorkoutId = Guid.NewGuid(),
                Title = "Ganzkörper",
                StartedAtUtc = Start,
                EndedAtUtc = Start.AddMinutes(68),
                Source = PreviousValueSource.Exercise,
                Exercises = exercises,
                HeartRate = new WorkoutHeartRateValues(Interval, Series(), "Polar H10"),
                EnergyKcal = 295m,
                EnergyMethod = "met",
            },
            History = [],
            Factors = new Dictionary<Guid, ExerciseFactorInput>
            {
                [Bench] = new(Bench, 0m, 1m),
                [Squat] = new(Squat, 0m, 1m),
            },
            CheckIns = [],
            MuscleExercises = new Dictionary<Guid, MuscleExerciseInput>(),
        };
    }
}
