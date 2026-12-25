using System.Text.Json;
using Gainer.Core.Insights;
using Gainer.Core.Sharing;
using Gainer.Core.Training;

namespace Gainer.UnitTests;

/// <summary>The training part of a share snapshot: figures, records, previous values, comparison and the switches.</summary>
[TestClass]
public sealed class ShareWorkoutSnapshotsTests
{
    private static readonly TimeZoneInfo Berlin = TimeZoneInfo.FindSystemTimeZoneById("Europe/Berlin");
    private static readonly Guid Bench = Guid.NewGuid();
    private static readonly Guid PullUp = Guid.NewGuid();
    private static readonly Guid Plan = Guid.NewGuid();
    private static readonly DateTime Start = new(2026, 12, 8, 17, 0, 0, DateTimeKind.Utc);
    private static readonly ShareLinkInclude Hidden = new(Notes: false, BodyWeight: false, Meals: false);
    private static readonly ShareLinkInclude Everything = new(Notes: true, BodyWeight: true, Meals: false);

    [TestMethod]
    public void WorkoutCarriesFiguresPreviousValuesRecordsMusclesAndTheComparisonOfTheSamePlan()
    {
        ShareWorkoutData data = Data();
        NewRecord[] records = [new NewRecord(Bench, RecordKind.EstimatedOneRepMax, 104.5m)];

        SharedWorkout workout = ShareWorkoutSnapshots.Build(data, records, Hidden, Berlin);

        Assert.AreEqual(new DateTime(2026, 12, 8, 18, 0, 0), workout.StartLocal);
        Assert.AreEqual(68, workout.DurationMinutes);
        Assert.AreEqual(2, workout.WorkingSets);
        Assert.AreEqual(1, workout.WarmupSets);
        Assert.AreEqual(1300m, workout.VolumeKg);
        Assert.IsFalse(workout.VolumeWithoutBodyweight);
        SharedExercise bench = workout.Exercises.Single();
        Assert.AreEqual("warmup", bench.Sets[0].Type);
        Assert.IsNull(bench.Sets[0].OneRepMaxKg);
        Assert.AreEqual(new SharedPreviousSet(40m, 10), bench.Sets[0].Previous);
        Assert.AreEqual(new SharedPreviousSet(80m, 8), bench.Sets[1].Previous);
        Assert.AreEqual(new SharedPreviousSet(80m, 8), bench.Sets[2].Previous);
        Assert.IsTrue(bench.Sets[2].Record);
        Assert.IsFalse(bench.Sets[1].Record);
        Assert.AreEqual("oneRepMax", workout.Records.Single().Kind);
        Assert.AreEqual("Push A mit neuem Bestwert in Bankdrücken", ShareWorkoutSnapshots.Headline(workout));

        SharedMuscle chest = workout.Muscles.Single(muscle => muscle.Key == "chest");
        Assert.AreEqual(2m, chest.Sets);
        Assert.AreEqual(1m, workout.Muscles.Single(muscle => muscle.Key == "triceps").Sets);
        Assert.AreEqual("secondary", workout.Muscles.Single(muscle => muscle.Key == "triceps").Exercises.Single().Role);

        Assert.IsNotNull(workout.Comparison);
        Assert.AreEqual(1280m, workout.Comparison.PreviousVolumeKg);
        Assert.AreEqual(1300m, workout.Comparison.VolumeKg);
        Assert.AreEqual(2, ShareWorkoutSnapshots.ChangePercent(1280m, 1300m));
        Assert.IsNull(workout.Notes);
        Assert.IsNull(bench.Notes);
        Assert.IsNull(bench.Sets[1].Notes);
    }

    /// <summary>Holds and carries show their own values and records, also without body weight, and never add volume (#1189).</summary>
    [TestMethod]
    public void TimedExercisesShowTimeAndDistanceWithoutVolume()
    {
        Guid plank = Guid.NewGuid();
        Guid walk = Guid.NewGuid();
        ShareWorkoutData data = Data();
        TrainingBlockInput earlierPlank = new(Guid.NewGuid(), plank, ExerciseType.Duration,
            [new TrainingSetInput(WorkoutSetType.Normal, null, null, DurationSeconds: 50)], "Unterarmstütz");
        data = data with
        {
            Workout = data.Workout with
            {
                Exercises =
                [
                    .. data.Workout.Exercises,
                    new ShareExerciseInput(Guid.NewGuid(), plank, "Unterarmstütz", ExerciseType.Duration, null,
                    [
                        new ShareSetInput(WorkoutSetType.Normal, null, null, null, null, DurationSeconds: 45),
                        new ShareSetInput(WorkoutSetType.Normal, null, null, null, null, DurationSeconds: 60),
                    ]),
                    new ShareExerciseInput(Guid.NewGuid(), walk, "Farmer's Walk", ExerciseType.Carry, null,
                    [
                        new ShareSetInput(WorkoutSetType.Normal, 32m, null, null, null, DistanceMeters: 40),
                    ]),
                ],
            },
            History = [data.History[0] with { Exercises = [.. data.History[0].Exercises, earlierPlank] }],
            Factors = new Dictionary<Guid, ExerciseFactorInput>(data.Factors) { [plank] = new(plank, 0.5m, null) },
        };
        NewRecord[] records =
        [
            new NewRecord(plank, RecordKind.MaxDuration, 60m), new NewRecord(walk, RecordKind.MaxLoad, 32m),
            new NewRecord(walk, RecordKind.MaxDistance, 40m),
        ];

        SharedWorkout workout = ShareWorkoutSnapshots.Build(data, records, Hidden, Berlin);

        Assert.AreEqual(5, workout.WorkingSets);
        Assert.AreEqual(1300m, workout.VolumeKg);
        Assert.IsFalse(workout.VolumeWithoutBodyweight);
        SharedExercise hold = workout.Exercises[1];
        Assert.IsNull(hold.VolumeKg);
        Assert.IsFalse(hold.WithoutBodyweight);
        Assert.AreEqual((45, false), (hold.Sets[0].DurationSeconds, hold.Sets[0].Record));
        Assert.AreEqual((60, true), (hold.Sets[1].DurationSeconds, hold.Sets[1].Record));
        Assert.AreEqual(new SharedPreviousSet(null, null, 50), hold.Sets[0].Previous);
        Assert.IsNull(hold.Sets[1].Previous);
        Assert.IsTrue(hold.Sets.All(set => set.OneRepMaxKg is null));
        SharedSet carry = workout.Exercises[2].Sets.Single();
        Assert.AreEqual((32m, 40, true), (carry.WeightKg, carry.DistanceMeters, carry.Record));
        Assert.AreEqual("maxDuration, maxLoad, maxDistance", string.Join(", ", workout.Records.Select(record => record.Kind)));
        Assert.HasCount(1, workout.Comparison!.Rows);
    }

    /// <summary>
    /// An exercise with blocks in time and in repetitions: weight records contain body weight and stay hidden in either
    /// order, and each record marks the set that reached it (#1189).
    /// </summary>
    [TestMethod]
    [DataRow(true)]
    [DataRow(false)]
    public void MixedMeasuresHideBodyweightAndMarkTheirOwnRecord(bool timedFirst)
    {
        Guid own = Guid.NewGuid();
        ShareExerciseInput hold = new(Guid.NewGuid(), own, "Eigene", ExerciseType.Duration, null,
        [
            new ShareSetInput(WorkoutSetType.Normal, 80m, null, null, null, DurationSeconds: 45),
            new ShareSetInput(WorkoutSetType.Normal, null, null, null, null, DurationSeconds: 60),
        ]);
        ShareExerciseInput carry = new(Guid.NewGuid(), own, "Eigene", ExerciseType.Carry, null,
            [new ShareSetInput(WorkoutSetType.Normal, 32m, null, null, null, DurationSeconds: 20, DistanceMeters: 40)]);
        ShareExerciseInput repetitions = new(Guid.NewGuid(), own, "Eigene", ExerciseType.BodyweightOnly, null,
            [new ShareSetInput(WorkoutSetType.Normal, null, 12, null, null)]);
        ShareWorkoutData data = Data();
        data = data with
        {
            Workout = data.Workout with { Exercises = timedFirst ? [hold, carry, repetitions] : [repetitions, carry, hold] },
        };
        NewRecord[] records =
        [
            new NewRecord(own, RecordKind.MaxWeight, 80m), new NewRecord(own, RecordKind.EstimatedOneRepMax, 112m),
            new NewRecord(own, RecordKind.MaxRepetitions, 12m), new NewRecord(own, RecordKind.MaxLoad, 32m),
            new NewRecord(own, RecordKind.MaxDistance, 40m), new NewRecord(own, RecordKind.MaxDuration, 60m),
        ];

        SharedWorkout hidden = ShareWorkoutSnapshots.Build(data, records, Hidden, Berlin);

        Assert.AreEqual(
            "maxRepetitions, maxLoad, maxDistance, maxDuration", string.Join(", ", hidden.Records.Select(record => record.Kind)));
        SharedExercise sharedHold = hidden.Exercises[timedFirst ? 0 : 2];
        Assert.IsNull(sharedHold.Sets[0].WeightKg, "The type has no weight; the stored value stays invisible.");
        Assert.AreEqual((false, true), (sharedHold.Sets[0].Record, sharedHold.Sets[1].Record));
        Assert.IsTrue(hidden.Exercises[1].Sets.Single().Record);
        SharedWorkout shown = ShareWorkoutSnapshots.Build(data, records, Everything, Berlin);
        Assert.HasCount(6, shown.Records);
    }

    [TestMethod]
    public void NotesAppearOnlyWithTheirSwitch()
    {
        SharedWorkout hidden = ShareWorkoutSnapshots.Build(Data(), [], Hidden, Berlin);
        SharedWorkout shown = ShareWorkoutSnapshots.Build(Data(), [], Everything, Berlin);

        string json = JsonSerializer.Serialize(hidden);
        Assert.DoesNotContain("Schulter", json);
        Assert.DoesNotContain("Griff", json);
        Assert.DoesNotContain("Pause", json);
        Assert.AreEqual("Schulter fühlte sich gut an", shown.Notes);
        Assert.AreEqual("Enger Griff", shown.Exercises[0].Notes);
        Assert.AreEqual("Pause 3 min", shown.Exercises[0].Sets[2].Notes);
    }

    [TestMethod]
    public void HiddenBodyWeightRemovesVolumeAndOneRepMaxOfBodyweightExercisesAndTheirWeightRecords()
    {
        ShareWorkoutData data = Data(withPullUps: true);
        NewRecord[] records =
        [
            new NewRecord(PullUp, RecordKind.EstimatedOneRepMax, 110m),
            new NewRecord(PullUp, RecordKind.MaxRepetitions, 12m),
        ];

        SharedWorkout hidden = ShareWorkoutSnapshots.Build(data, records, Hidden, Berlin);
        SharedWorkout shown = ShareWorkoutSnapshots.Build(data, records, Everything, Berlin);

        SharedExercise pullUps = hidden.Exercises.Single(exercise => exercise.Name == "Klimmzug");
        Assert.IsTrue(pullUps.WithoutBodyweight);
        Assert.IsTrue(pullUps.BodyweightShare);
        Assert.IsNull(pullUps.VolumeKg);
        Assert.IsTrue(pullUps.Sets.All(set => set.OneRepMaxKg is null));
        Assert.AreEqual(12, pullUps.Sets[0].Reps);
        Assert.IsTrue(hidden.VolumeWithoutBodyweight);
        Assert.AreEqual(1300m, hidden.VolumeKg);
        Assert.AreEqual("maxRepetitions", hidden.Records.Single().Kind);

        SharedExercise withWeight = shown.Exercises.Single(exercise => exercise.Name == "Klimmzug");
        Assert.IsFalse(withWeight.WithoutBodyweight);
        Assert.AreEqual(960m, withWeight.VolumeKg);
        Assert.IsFalse(shown.VolumeWithoutBodyweight);
        Assert.HasCount(2, shown.Records);
        Assert.AreEqual("Push A mit neuem Bestwert in Klimmzug", ShareWorkoutSnapshots.Headline(shown));
    }

    [TestMethod]
    public void HeadlineNamesTheVolumeChangeWithoutARecordAndOnlyTheTitleWithoutComparison()
    {
        SharedWorkout compared = ShareWorkoutSnapshots.Build(Data(), [], Hidden, Berlin);
        SharedWorkout alone = ShareWorkoutSnapshots.Build(Data() with { PreviousSamePlan = null }, [], Hidden, Berlin);

        Assert.AreEqual("Push A mit 2 % mehr Volumen", ShareWorkoutSnapshots.Headline(compared));
        Assert.AreEqual("Push A", ShareWorkoutSnapshots.Headline(alone));
        Assert.IsNull(alone.Comparison);
    }

    [TestMethod]
    public void ChangePercentRoundsAwayFromZeroAndNeedsABase()
    {
        Assert.IsNull(ShareWorkoutSnapshots.ChangePercent(null, 100m));
        Assert.IsNull(ShareWorkoutSnapshots.ChangePercent(0m, 100m));
        Assert.AreEqual(10, ShareWorkoutSnapshots.ChangePercent(1000m, 1100m));
        Assert.AreEqual(-3, ShareWorkoutSnapshots.ChangePercent(1000m, 975m));
        Assert.AreEqual(0, ShareWorkoutSnapshots.ChangePercent(1000m, 1004m));
    }

    [TestMethod]
    public void RulesValidateTheRequestAndKeepMealsOffForWorkouts()
    {
        ValidShareLinkRequest workout = ShareLinkRules.Validate(new ShareLinkRequest(
            ShareLinkKind.Workout, Guid.NewGuid(), null, 30, new ShareLinkInclude(true, true, true), "  Alex\u0007 "));
        Assert.IsFalse(workout.Include.Meals);
        Assert.AreEqual("Alex", workout.DisplayName);

        ShareLinkRequest[] invalid =
        [
            new(ShareLinkKind.Workout, null, null, 7, Hidden, null),
            new(ShareLinkKind.Workout, Guid.NewGuid(), new DateOnly(2026, 12, 8), 7, Hidden, null),
            new(ShareLinkKind.Day, null, null, null, Hidden, null),
            new(ShareLinkKind.Day, null, new DateOnly(2026, 12, 8), 14, Hidden, null),
            new(ShareLinkKind.Day, null, new DateOnly(2026, 12, 8), null, Hidden, new string('x', 41)),
        ];
        foreach (ShareLinkRequest request in invalid)
        {
            ShareLinkException refused = Assert.ThrowsExactly<ShareLinkException>(() => ShareLinkRules.Validate(request));
            Assert.AreEqual(ShareLinkException.Invalid, refused.Code);
        }

        Assert.IsNull(ShareLinkRules.Validate(new ShareLinkRequest(
            ShareLinkKind.Day, null, new DateOnly(2026, 12, 8), 7, Hidden, "   ")).DisplayName);
        string token = ShareLinkRules.NewToken();
        Assert.AreEqual(ShareLinkRules.TokenLength, token.Length);
        Assert.IsTrue(ShareLinkRules.IsWellFormedToken(token));
        Assert.IsFalse(ShareLinkRules.IsWellFormedToken(token[..21]));
        Assert.IsFalse(ShareLinkRules.IsWellFormedToken(token[..21] + "."));
        Assert.HasCount(32, ShareLinkRules.HashToken(token));
        Assert.AreEqual("/s/" + token, ShareLinkRules.PathOf(token));
        Assert.AreEqual(new DateTime(2026, 12, 15, 12, 0, 0), ShareLinkRules.ExpiresAt(new DateTime(2026, 12, 8, 12, 0, 0), 7));
        Assert.IsNull(ShareLinkRules.ExpiresAt(DateTime.UtcNow, null));
        Assert.AreEqual(ShareLinkRules.MaxTitleLength, ShareLinkRules.ClipTitle(new string('a', 200)).Length);
    }

    [TestMethod]
    public void ClipTitleKeepsAnEmojiAtTheCutWhole()
    {
        // 118 letters, then an emoji whose surrogate pair straddles the cut after 119 UTF-16 units.
        string title = new string('a', ShareLinkRules.MaxTitleLength - 2) + "💪💪💪";

        string clipped = ShareLinkRules.ClipTitle(title);

        Assert.AreEqual(new string('a', ShareLinkRules.MaxTitleLength - 2) + "…", clipped);
    }

    private static ShareWorkoutData Data(bool withPullUps = false)
    {
        Guid benchBlock = Guid.NewGuid();
        Guid pullUpBlock = Guid.NewGuid();
        List<ShareExerciseInput> exercises =
        [
            new(benchBlock, Bench, "Bankdrücken", ExerciseType.Strength, "Enger Griff",
            [
                new ShareSetInput(WorkoutSetType.Warmup, 40m, 10, null, null),
                new ShareSetInput(WorkoutSetType.Normal, 80m, 8, 2m, "Sauber"),
                new ShareSetInput(WorkoutSetType.Normal, 82.5m, 8, 1m, "Pause 3 min"),
            ]),
        ];
        if (withPullUps)
        {
            exercises.Add(new ShareExerciseInput(pullUpBlock, PullUp, "Klimmzug", ExerciseType.Strength, null,
            [
                new ShareSetInput(WorkoutSetType.Normal, 0m, 12, null, null),
            ]));
        }

        DateTime earlier = Start.AddDays(-3);
        TrainingBlockInput earlierBench = new(Guid.NewGuid(), Bench, ExerciseType.Strength,
        [
            new TrainingSetInput(WorkoutSetType.Warmup, 40m, 10),
            new TrainingSetInput(WorkoutSetType.Normal, 80m, 8),
            new TrainingSetInput(WorkoutSetType.Normal, 80m, 8),
        ], "Bankdrücken");
        return new ShareWorkoutData
        {
            Workout = new ShareWorkoutInput
            {
                WorkoutId = Guid.NewGuid(),
                Title = "Push A",
                Notes = "Schulter fühlte sich gut an",
                StartedAtUtc = Start,
                EndedAtUtc = Start.AddMinutes(68),
                Source = PreviousValueSource.Exercise,
                SourcePlanId = Plan,
                Exercises = exercises,
            },
            History = [new PreviousValuesWorkout(Guid.NewGuid(), earlier, null, PreviousValueSource.Exercise, Plan, null, [earlierBench])],
            PreviousSamePlan = new TrainingWorkoutInput(Guid.NewGuid(), earlier, earlier.AddHours(1), null, [earlierBench]),
            Factors = new Dictionary<Guid, ExerciseFactorInput>
            {
                [Bench] = new(Bench, 0m, 1m),
                [PullUp] = new(PullUp, 1m, 1m),
            },
            CheckIns = [new CheckInWeight(new DateOnly(2026, 12, 7), 80m)],
            MuscleExercises = new Dictionary<Guid, MuscleExerciseInput>
            {
                [Bench] = new(Bench, "Bankdrücken", ["chest"], ["triceps"]),
                [PullUp] = new(PullUp, "Klimmzug", ["lats"], ["biceps"]),
            },
        };
    }
}
