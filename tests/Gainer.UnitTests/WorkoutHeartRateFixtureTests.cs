using System.Text.Json;
using Gainer.Core.Training;
using static Gainer.UnitTests.ContractFixture;

namespace Gainer.UnitTests;

/// <summary>The heart rate per set of a strength workout computes as in the app (contracts/fixtures/workout-heart-rate.json).</summary>
[TestClass]
public sealed class WorkoutHeartRateFixtureTests
{
    private const string FileName = "workout-heart-rate.json";
    private static readonly int[] ValidSeries = [0, 90, 250, 25];

    public static IEnumerable<object[]> Names => CaseNames(FileName);

    [TestMethod]
    [DynamicData(nameof(Names))]
    public void FixtureCaseMatchesCalculation(string caseName)
    {
        JsonElement item = Case(FileName, caseName);
        WorkoutExerciseValues[] exercises = item.GetProperty("exercises").EnumerateArray()
            .Select(exercise => new WorkoutExerciseValues(
                exercise.GetProperty("workoutExerciseId").GetGuid(),
                Guid.NewGuid(),
                "Übung",
                "strength",
                null,
                null,
                exercise.GetProperty("sets").EnumerateArray()
                    .Select(set => new WorkoutSetValues(
                        set.GetProperty("setId").GetGuid(),
                        "normal",
                        80,
                        8,
                        null,
                        null,
                        OptionalUtc(set, "completedAtUtc")))
                    .ToArray()))
            .ToArray();
        var heartRate = new WorkoutHeartRateValues(
            item.GetProperty("sampleIntervalSeconds").GetInt32(),
            Ints(item.GetProperty("heartRateBpm")),
            null);

        WorkoutHeartRateAnalysis? analysis = WorkoutHeartRate.Analyze(Utc(item.GetProperty("startedAtUtc")), heartRate, exercises);

        JsonElement expected = item.GetProperty("expected");
        if (expected.ValueKind == JsonValueKind.Null)
        {
            Assert.IsNull(analysis);
            return;
        }
        Assert.IsNotNull(analysis);
        AssertOptionalInt("averageBpm", expected.GetProperty("averageBpm"), analysis.AverageBpm);
        AssertOptionalInt("maxBpm", expected.GetProperty("maxBpm"), analysis.MaximumBpm);
        AssertOptionalInt("averageRecovery60Bpm", expected.GetProperty("averageRecovery60Bpm"), analysis.AverageRecovery60Bpm);
        JsonElement[] sets = expected.GetProperty("sets").EnumerateArray().ToArray();
        Assert.HasCount(sets.Length, analysis.Sets);
        for (int index = 0; index < sets.Length; index++)
        {
            JsonElement set = sets[index];
            WorkoutSetHeartRate actual = analysis.Sets[index];
            string label = $"sets[{index}]";
            Assert.AreEqual(set.GetProperty("setId").GetGuid(), actual.SetId, label);
            AssertOptionalInt($"{label}.startBpm", set.GetProperty("startBpm"), actual.StartBpm);
            AssertOptionalInt($"{label}.peakBpm", set.GetProperty("peakBpm"), actual.PeakBpm);
            AssertOptionalInt($"{label}.riseBpm", set.GetProperty("riseBpm"), actual.RiseBpm);
            AssertOptionalInt($"{label}.recovery60Bpm", set.GetProperty("recovery60Bpm"), actual.Recovery60Bpm);
            Assert.AreEqual(set.GetProperty("note").GetString(), Note(actual.Note), $"{label}.note");
        }
        JsonElement[] perExercise = expected.GetProperty("exercises").EnumerateArray().ToArray();
        Assert.HasCount(perExercise.Length, analysis.Exercises);
        for (int index = 0; index < perExercise.Length; index++)
        {
            JsonElement exercise = perExercise[index];
            WorkoutExerciseHeartRate actual = analysis.Exercises[index];
            string label = $"exercises[{index}]";
            Assert.AreEqual(exercise.GetProperty("workoutExerciseId").GetGuid(), actual.WorkoutExerciseId, label);
            AssertOptionalInt($"{label}.averageStartBpm", exercise.GetProperty("averageStartBpm"), actual.AverageStartBpm);
            AssertOptionalInt($"{label}.averagePeakBpm", exercise.GetProperty("averagePeakBpm"), actual.AveragePeakBpm);
            AssertOptionalInt($"{label}.averageRiseBpm", exercise.GetProperty("averageRiseBpm"), actual.AverageRiseBpm);
            AssertOptionalInt(
                $"{label}.averageRecovery60Bpm", exercise.GetProperty("averageRecovery60Bpm"), actual.AverageRecovery60Bpm);
        }
    }

    [TestMethod]
    public void ValidationAcceptsAndTrimsAValidSeriesAndRejectsOutOfBoundSeries()
    {
        WorkoutValues valid = WorkoutValidation.Normalize(Workout(new WorkoutHeartRateValues(5, ValidSeries, "  Polar H10 ")));
        Assert.AreEqual("Polar H10", valid.HeartRate!.SensorName);
        Assert.AreSequenceEqual(ValidSeries, valid.HeartRate.HeartRateBpm.ToArray());
        Assert.IsNull(WorkoutValidation.Normalize(Workout(null)).HeartRate);
        int[] longest = new int[WorkoutHeartRateSeries.MaximumValues(5)];
        Assert.HasCount(17_281, WorkoutValidation.Normalize(Workout(new WorkoutHeartRateValues(5, longest, null))).HeartRate!.HeartRateBpm);

        AssertInvalid(new WorkoutHeartRateValues(0, [100], null), "HeartRate.SampleIntervalSeconds");
        AssertInvalid(new WorkoutHeartRateValues(61, [100], null), "HeartRate.SampleIntervalSeconds");
        AssertInvalid(new WorkoutHeartRateValues(5, [24], null), "HeartRate.HeartRateBpm");
        AssertInvalid(new WorkoutHeartRateValues(5, [300], null), "HeartRate.HeartRateBpm");
        AssertInvalid(new WorkoutHeartRateValues(5, new int[longest.Length + 1], null), "HeartRate.HeartRateBpm");
        AssertInvalid(new WorkoutHeartRateValues(5, [100], new string('x', 101)), "HeartRate.SensorName");
    }

    [TestMethod]
    public void SetTimesAtTheEndsOfTheDateRangeHaveNoDataInsteadOfFailing()
    {
        var startedAt = new DateTime(2026, 12, 10, 18, 0, 0, DateTimeKind.Utc);
        DateTime[] completions =
        [
            new(DateTime.MinValue.Ticks + TimeSpan.TicksPerSecond, DateTimeKind.Utc),
            startedAt.AddSeconds(5),
            new(DateTime.MaxValue.Ticks - TimeSpan.TicksPerSecond, DateTimeKind.Utc),
        ];
        WorkoutExerciseValues[] exercises =
        [
            new(Guid.NewGuid(), Guid.NewGuid(), "Übung", "strength", null, null,
                completions.Select(time => new WorkoutSetValues(Guid.NewGuid(), "normal", 80, 8, null, null, time)).ToArray()),
        ];

        WorkoutHeartRateAnalysis? analysis = WorkoutHeartRate.Analyze(
            startedAt, new WorkoutHeartRateValues(5, [100, 120, 110], null), exercises);

        Assert.IsNotNull(analysis);
        Assert.AreEqual(WorkoutSetHeartRateNote.NoData, analysis.Sets[0].Note);
        Assert.AreEqual(120, analysis.Sets[1].PeakBpm);
        Assert.AreEqual(WorkoutSetHeartRateNote.NoData, analysis.Sets[2].Note);
    }

    [TestMethod]
    public void MeanRoundsHalfAwayFromZero()
    {
        Assert.AreEqual(50, WorkoutHeartRate.Mean([49, 50]));
        Assert.AreEqual(-2, WorkoutHeartRate.Mean([-1, -2]));
        Assert.AreEqual(1, WorkoutHeartRate.Mean([1, null, 1, 2]));
        Assert.IsNull(WorkoutHeartRate.Mean([null]));
    }

    private static string? Note(WorkoutSetHeartRateNote? note) => note switch
    {
        WorkoutSetHeartRateNote.ShortRest => "shortRest",
        WorkoutSetHeartRateNote.NoData => "noData",
        _ => null,
    };

    private static int[] Ints(JsonElement array) => array.EnumerateArray().Select(value => value.GetInt32()).ToArray();

    private static void AssertInvalid(WorkoutHeartRateValues heartRate, string key)
    {
        WorkoutValidationException error = Assert.ThrowsExactly<WorkoutValidationException>(
            () => WorkoutValidation.Normalize(Workout(heartRate)));
        Assert.IsTrue(error.Errors.ContainsKey(key), string.Join(", ", error.Errors.Keys));
    }

    private static WorkoutValues Workout(WorkoutHeartRateValues? heartRate) => new(
        Guid.NewGuid(),
        "Push",
        null,
        new DateTime(2026, 12, 1, 17, 0, 0, DateTimeKind.Utc),
        new DateTime(2026, 12, 1, 18, 0, 0, DateTimeKind.Utc),
        "exercise",
        null,
        null,
        [],
        HeartRate: heartRate);
}
