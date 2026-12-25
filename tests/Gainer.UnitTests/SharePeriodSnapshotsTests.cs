using System.Text.Json;
using Gainer.Core.BodyTracking;
using Gainer.Core.Insights;
using Gainer.Core.Nutrition;
using Gainer.Core.Sharing;
using Gainer.Core.Training;

namespace Gainer.UnitTests;

/// <summary>The week and month parts of a share snapshot: days, sentences, records, calendar, lifts, weight and switches.</summary>
[TestClass]
public sealed class SharePeriodSnapshotsTests
{
    private static readonly TimeZoneInfo Berlin = TimeZoneInfo.FindSystemTimeZoneById("Europe/Berlin");
    private static readonly Guid Bench = Guid.NewGuid();
    private static readonly Guid PullUp = Guid.NewGuid();
    private static readonly DateOnly Monday = new(2026, 11, 30);
    private static readonly DateOnly November = new(2026, 11, 1);
    private static readonly ShareLinkInclude Everything = new(Notes: false, BodyWeight: true, Meals: true);
    private static readonly ShareLinkInclude Hidden = new(Notes: false, BodyWeight: false, Meals: false);
    private static readonly DateOnly[] MissedProteinDays = [new(2026, 12, 2), new(2026, 12, 4)];
    private static readonly DateOnly[] MissedVisibleProteinDays = [new(2026, 12, 2)];
    private static readonly string[] PushOnly = ["Push A"];
    private static readonly DateOnly[] CalendarDays = [new(2026, 11, 3), new(2026, 11, 5), new(2026, 11, 10), new(2026, 11, 24)];

    private static readonly Dictionary<Guid, ExerciseFactorInput> Factors = new()
    {
        [Bench] = new(Bench, 0m, 1m),
        [PullUp] = new(PullUp, 1m, 1m),
    };

    private static readonly Dictionary<Guid, MuscleExerciseInput> MuscleExercises = new()
    {
        [Bench] = new(Bench, "Bankdrücken", ["chest"], ["triceps"]),
        [PullUp] = new(PullUp, "Klimmzug", ["lats"], ["biceps"]),
    };

    [TestMethod]
    public void WeekCarriesDaysStatusRecordsVolumeChangeAndExplanation()
    {
        SharedWeek week = ShareWeekSnapshots.Build(WeekInput(Everything));

        Assert.AreEqual(49, week.Number);
        Assert.AreEqual(2, week.StrengthWorkouts);
        Assert.AreEqual(130, week.StrengthMinutes);
        Assert.AreEqual(1800m, week.VolumeKg);
        Assert.AreEqual(1540m, week.PreviousVolumeKg);
        Assert.AreEqual(17, week.VolumeChangePercent);
        Assert.IsFalse(week.VolumeWithoutBodyweight);
        Assert.AreEqual("oneRepMax", week.Records[0].Kind);
        Assert.AreEqual("Bankdrücken", week.Records[0].Exercise);
        Assert.Contains(record => record.Exercise == "Klimmzug" && record.Kind == "oneRepMax", week.Records);

        Assert.HasCount(7, week.Days);
        Assert.AreEqual("within", week.Days[0].Status);
        Assert.AreEqual("above", week.Days[1].Status);
        Assert.AreEqual("below", week.Days[2].Status);
        Assert.IsNull(week.Days[5].Status);
        Assert.IsNull(week.Days[5].Intake);
        Assert.AreEqual(1, week.Days[1].Workouts);
        Assert.AreEqual(40, week.Days[2].CardioMinutes);
        Assert.IsFalse(week.Days[2].ProteinHit);
        Assert.IsTrue(week.Days[3].ProteinHit);

        Assert.IsNotNull(week.Nutrition);
        Assert.AreEqual(5, week.Nutrition.LoggedDays);
        Assert.AreEqual(3, week.Nutrition.ProteinHitDays);
        Assert.AreEqual(5, week.Nutrition.ProteinTargetDays);
        Assert.AreEqual(1.9m, week.Nutrition.ProteinPerKg);
        Assert.AreEqual(new SharedCardioTotals(1, 40, 8.1m, true), week.Cardio);

        SharedWeekExplained explained = week.Explained!;
        Assert.AreEqual(-700m, explained.Calories!.DeviationKcal);
        Assert.AreEqual(90, explained.Calories.BodyFatGrams);
        Assert.AreEqual(170m, explained.Protein!.AverageTargetGrams);
        Assert.AreSequenceEqual(MissedProteinDays, explained.Protein.MissedDays.Select(day => day.Date).ToArray());
        Assert.AreEqual(new SharedDayValue(Monday.AddDays(1), 420m), explained.Carbs!.Peak);
        Assert.AreSequenceEqual(PushOnly, explained.Carbs.PeakWorkouts.ToArray());
        Assert.AreEqual(new SharedLoggedNote(5, 2m, "07:30", "19:00"), explained.Logged);

        Assert.Contains(muscle => muscle.Key == "chest", week.Muscles);
        Assert.AreEqual("Skyr", week.ProteinSources!.Items[0].Name);
        Assert.HasCount(3, week.Units);
        Assert.AreEqual("strength", week.Units[0].Kind);
        Assert.AreEqual("cardio", week.Units[1].Kind);
        Assert.AreEqual(420m, week.Units[1].EnergyKcal);
        Assert.AreEqual("watch", week.Units[1].EnergyMethod);
        Assert.IsNull(week.Units[0].EnergyMethod);
    }

    [TestMethod]
    public void WeekWithoutBodyWeightLeavesOutEstimatedEnergyOfItsUnits()
    {
        // A run measured by the watch and a strength workout estimated from duration and body weight (#930).
        ShareWeekInput input = WeekInput(Hidden);
        SharePeriodWorkout[] workouts = input.Period.Training.Workouts
            .Select((workout, index) => index == 0 ? workout with { EnergyKcal = 310m, EnergyMethod = "met" } : workout)
            .ToArray();
        input = input with { Period = input.Period with { Training = input.Period.Training with { Workouts = workouts } } };

        SharedWeek hidden = ShareWeekSnapshots.Build(input);
        SharedWeek shown = ShareWeekSnapshots.Build(input with { Period = input.Period with { Include = Everything } });

        Assert.IsNull(hidden.Units[0].EnergyKcal);
        Assert.IsNull(hidden.Units[0].EnergyMethod);
        Assert.IsTrue(hidden.Units[0].EnergyHidden);
        Assert.AreEqual(420m, hidden.Units[1].EnergyKcal);
        Assert.AreEqual("watch", hidden.Units[1].EnergyMethod);
        Assert.IsFalse(hidden.Units[1].EnergyHidden);
        Assert.IsFalse(hidden.Units[2].EnergyHidden, "a unit without energy hides nothing");
        Assert.DoesNotContain("310", JsonSerializer.Serialize(hidden.Units));
        Assert.AreEqual(310m, shown.Units[0].EnergyKcal);
        Assert.AreEqual("met", shown.Units[0].EnergyMethod);
        Assert.IsFalse(shown.Units[0].EnergyHidden);
    }

    [TestMethod]
    public void MacroTargetsStayOnlyWithBodyWeight()
    {
        // A fat target of 72 g is 0.8 g per kg at 90 kg and would reveal the body weight, also on a manual target (#931, #935).
        var target = new SharedMacros(2000m, 180m, 158m, 72m);

        Assert.AreEqual(new SharedMacros(2000m, null, null, null), SharedMacros.VisibleTarget(target, withBodyWeight: false));
        Assert.IsTrue(SharedMacros.TargetMacrosHidden(withBodyWeight: false));
        Assert.AreEqual(target, SharedMacros.VisibleTarget(target, withBodyWeight: true));
        Assert.IsFalse(SharedMacros.TargetMacrosHidden(withBodyWeight: true));
    }

    [TestMethod]
    public void WeekWithAHiddenMacroTargetAveragesOnlyKcalAndCountsProteinOnVisibleTargets()
    {
        // The builder follows each day's flag: Monday to Wednesday keep their macro targets, Thursday and Friday not (#931).
        ShareWeekInput input = WeekInput(Hidden);
        SharePeriodNutritionDay[] nutrition = input.Period.Nutrition
            .Select((day, index) => index < 3 ? day : HiddenTarget(day))
            .ToArray();

        SharedWeek week = ShareWeekSnapshots.Build(input with { Period = input.Period with { Nutrition = nutrition } });

        Assert.AreEqual(new SharedMacros(3000m, 170m, 360m, 90m), week.Days[0].Target);
        Assert.AreEqual(new SharedMacros(3000m, null, null, null), week.Days[3].Target);
        Assert.IsNull(week.Days[3].ProteinHit);
        Assert.IsFalse(week.Days[2].ProteinHit);
        SharedPeriodNutrition summary = week.Nutrition!;
        Assert.IsTrue(summary.TargetMacrosHidden);
        Assert.AreEqual(new SharedMacros(3000m, null, null, null), summary.AverageTarget);
        Assert.AreEqual(3, summary.ProteinTargetDays);
        Assert.AreEqual(2, summary.ProteinHitDays);
        SharedWeekExplained explained = week.Explained!;
        Assert.AreEqual(3000m, explained.Calories!.AverageTargetKcal);
        Assert.AreEqual(-700m, explained.Calories.DeviationKcal);
        Assert.IsNull(explained.Protein!.AverageTargetGrams);
        Assert.AreSequenceEqual(MissedVisibleProteinDays, explained.Protein.MissedDays.Select(day => day.Date).ToArray());
        Assert.IsNull(explained.Fat!.AverageTargetGrams);

        SharedWeek shown = ShareWeekSnapshots.Build(input);
        Assert.IsFalse(shown.Nutrition!.TargetMacrosHidden);
        Assert.AreEqual(170m, shown.Nutrition.AverageTarget!.ProteinGrams);
    }

    [TestMethod]
    public void MonthWithHiddenMacroTargetsNamesOnlyTheAverageKcalTarget()
    {
        ShareMonthInput input = MonthInput(Hidden);
        SharePeriodNutritionDay[] nutrition = input.Period.Nutrition.Select(HiddenTarget).ToArray();

        SharedMonth month = ShareMonthSnapshots.Build(input with { Period = input.Period with { Nutrition = nutrition } });

        Assert.AreEqual(new SharedMacros(3000m, null, null, null), month.Nutrition!.AverageTarget);
        Assert.IsTrue(month.Nutrition.TargetMacrosHidden);
        Assert.AreEqual(0, month.Nutrition.ProteinTargetDays);
    }

    [TestMethod]
    public void WeekWithoutBodyWeightLeavesOutBodyweightVolumeOneRepMaxGramsPerKiloAndSources()
    {
        SharedWeek week = ShareWeekSnapshots.Build(WeekInput(Hidden));

        Assert.AreEqual(1000m, week.VolumeKg);
        Assert.AreEqual(900m, week.PreviousVolumeKg);
        Assert.AreEqual(11, week.VolumeChangePercent);
        Assert.IsTrue(week.VolumeWithoutBodyweight);
        Assert.DoesNotContain(record => record.Exercise == "Klimmzug" && record.Kind != "maxRepetitions", week.Records);
        Assert.Contains(record => record.Exercise == "Klimmzug" && record.Kind == "maxRepetitions", week.Records);
        Assert.IsNull(week.Nutrition!.ProteinPerKg);
        Assert.IsNull(week.ProteinSources);
        Assert.IsTrue(week.Units.Single(unit => unit.Name == "Pull A").VolumeWithoutBodyweight);
        Assert.DoesNotContain("Skyr", JsonSerializer.Serialize(week));
    }

    [TestMethod]
    public void KcalStatusIsWithinAtFivePercentAndOutsideJustBeyond()
    {
        SharedMacros target = Macros(3000m, 170m);

        Assert.AreEqual("within", ShareWeekSnapshots.Status(Macros(3150m, 0m), target));
        Assert.AreEqual("above", ShareWeekSnapshots.Status(Macros(3151m, 0m), target));
        Assert.AreEqual("within", ShareWeekSnapshots.Status(Macros(2850m, 0m), target));
        Assert.AreEqual("below", ShareWeekSnapshots.Status(Macros(2849m, 0m), target));
        Assert.IsNull(ShareWeekSnapshots.Status(Macros(2849m, 0m), null));
        Assert.IsNull(ShareWeekSnapshots.Status(null, target));
    }

    [TestMethod]
    public void WeekWithoutNutritionHasNoExplanation()
    {
        ShareWeekInput input = WeekInput(Everything);
        input = input with { Period = input.Period with { Nutrition = [] } };

        SharedWeek week = ShareWeekSnapshots.Build(input);

        Assert.IsNull(week.Explained);
        Assert.IsNull(week.Nutrition);
        Assert.IsNull(week.ProteinSources);
    }

    [TestMethod]
    public void MonthCarriesCalendarWeeksLiftsWeightAndGoal()
    {
        SharedMonth month = ShareMonthSnapshots.Build(MonthInput(Everything));

        Assert.AreEqual(3, month.Workouts);
        Assert.AreEqual(new SharedCardioTotals(1, 40, 8.1m, true), month.Cardio);
        Assert.AreEqual(0.9m, month.UnitsPerWeek);
        Assert.AreSequenceEqual(CalendarDays, month.Calendar.Select(day => day.Date).ToArray());
        SharedCalendarDay run = month.Calendar[1];
        Assert.AreEqual(0, run.Level);
        Assert.IsTrue(run.Cardio);
        Assert.AreEqual(8.1m, run.DistanceKm);
        Assert.AreEqual(1, month.Calendar[0].Level);
        Assert.AreEqual(4, month.Calendar[2].Level);

        Assert.HasCount(6, month.Weeks);
        Assert.AreEqual(new DateOnly(2026, 10, 26), month.Weeks[0].Start);
        Assert.AreEqual(44, month.Weeks[0].Number);
        Assert.AreEqual(new DateOnly(2026, 11, 30), month.Weeks[^1].Start);

        SharedLift bench = month.Lifts[0];
        Assert.AreEqual("Bankdrücken", bench.Exercise);
        Assert.AreEqual(6, bench.WorkingSets);
        Assert.AreEqual(2, bench.Sessions);
        Assert.AreEqual(new SharedDayValue(new DateOnly(2026, 11, 3), 116.67m), bench.First);
        Assert.AreEqual(new SharedDayValue(new DateOnly(2026, 11, 24), 122.5m), bench.Last);
        Assert.AreEqual(5, bench.ChangePercent);
        Assert.IsNull(month.Lifts.Single(lift => lift.Exercise == "Klimmzug").ChangePercent);

        SharedMonthWeight weight = month.Weight!;
        Assert.HasCount(3, weight.Points);
        Assert.AreEqual(81m, weight.Average[0].Value);
        Assert.AreEqual(82m, weight.AverageKg);
        Assert.AreEqual(1m, weight.ChangeKg);
        Assert.AreEqual("bulk", weight.Goal!.Kind);
        Assert.AreEqual(85m, weight.Goal.TargetKg);
        Assert.AreEqual(1.8m, month.Nutrition!.ProteinPerKg);
        Assert.AreEqual(30, month.Nutrition.Days);
        Assert.AreEqual("Skyr", month.ProteinSources!.Items[0].Name);
    }

    [TestMethod]
    public void MonthWithoutBodyWeightHasNoWeightNoBodyweightLiftAndNoGramsPerKilo()
    {
        SharedMonth month = ShareMonthSnapshots.Build(MonthInput(Hidden));

        Assert.IsNull(month.Weight);
        Assert.IsTrue(month.VolumeWithoutBodyweight);
        Assert.DoesNotContain(lift => lift.Exercise == "Klimmzug", month.Lifts);
        Assert.IsNull(month.Nutrition!.ProteinPerKg);
        Assert.IsNull(month.ProteinSources);
        Assert.AreEqual(3075m, month.VolumeKg);
        string json = JsonSerializer.Serialize(month);
        Assert.DoesNotContain("81.5", json);
        Assert.DoesNotContain("Skyr", json);
    }

    [TestMethod]
    public void RulesAcceptOnlyMondaysAndFirstDaysAndTurnNotesAndHeartRateOffForPeriods()
    {
        ShareLinkInclude all = new(true, true, true, HeartRate: true);
        ValidShareLinkRequest week = ShareLinkRules.Validate(new ShareLinkRequest(ShareLinkKind.Week, null, Monday, 7, all, null));
        ValidShareLinkRequest month = ShareLinkRules.Validate(new ShareLinkRequest(ShareLinkKind.Month, null, November, 30, all, null));
        ValidShareLinkRequest day = ShareLinkRules.Validate(new ShareLinkRequest(ShareLinkKind.Day, null, Monday, 7, all, null));

        Assert.AreEqual(new ShareLinkInclude(false, true, true), week.Include);
        Assert.AreEqual(new ShareLinkInclude(false, true, true), month.Include);
        Assert.IsTrue(day.Include.HeartRate);
        Assert.AreEqual(new DateOnly(2026, 12, 6), ShareLinkRules.PeriodEnd(week.Target));
        Assert.AreEqual(new DateOnly(2026, 11, 30), ShareLinkRules.PeriodEnd(month.Target));
        Assert.AreEqual(new DateOnly(2027, 2, 28), ShareLinkRules.PeriodEnd(new ShareLinkTarget(ShareLinkKind.Month, null, new DateOnly(2027, 2, 1))));
        Assert.IsNull(ShareLinkRules.PeriodEnd(new ShareLinkTarget(ShareLinkKind.Day, null, Monday)));
        Assert.AreEqual(DateOnly.MaxValue, ShareLinkRules.PeriodEnd(new ShareLinkTarget(ShareLinkKind.Week, null, new DateOnly(9999, 12, 27))));
        Assert.AreEqual(DateOnly.MaxValue, ShareLinkRules.PeriodEnd(new ShareLinkTarget(ShareLinkKind.Month, null, new DateOnly(9999, 12, 1))));
        Assert.AreEqual(new DateOnly(9999, 12, 26), ShareLinkRules.PeriodEnd(new ShareLinkTarget(ShareLinkKind.Week, null, new DateOnly(9999, 12, 20))));
        Assert.AreEqual(new DateOnly(9999, 11, 30), ShareLinkRules.PeriodEnd(new ShareLinkTarget(ShareLinkKind.Month, null, new DateOnly(9999, 11, 1))));
        ShareLinkException early = Assert.ThrowsExactly<ShareLinkException>(() =>
            ShareLinkRules.Validate(new ShareLinkRequest(ShareLinkKind.Week, null, new DateOnly(1, 12, 31), 7, all, null)));
        Assert.AreEqual(ShareLinkException.Invalid, early.Code);
        Assert.AreEqual(new DateOnly(2, 1, 1), ShareLinkRules.Validate(new ShareLinkRequest(ShareLinkKind.Month, null, new DateOnly(2, 1, 1), 7, all, null)).Target.LocalDate);
        Assert.AreEqual("week", ShareLinkRules.ToWire(ShareLinkKind.Week));
        Assert.IsTrue(ShareLinkRules.TryParseKind("month", out ShareLinkKind parsed));
        Assert.AreEqual(ShareLinkKind.Month, parsed);

        ShareLinkRequest[] invalid =
        [
            new(ShareLinkKind.Week, null, Monday.AddDays(1), 7, all, null),
            new(ShareLinkKind.Month, null, November.AddDays(1), 7, all, null),
            new(ShareLinkKind.Week, Guid.NewGuid(), Monday, 7, all, null),
            new(ShareLinkKind.Month, null, null, 7, all, null),
        ];
        foreach (ShareLinkRequest request in invalid)
        {
            ShareLinkException refused = Assert.ThrowsExactly<ShareLinkException>(() => ShareLinkRules.Validate(request));
            Assert.AreEqual(ShareLinkException.Invalid, refused.Code);
        }
    }

    /// <summary>A month with holds only has no 1RM for them; the link still works and lists the lifts (#1189).</summary>
    [TestMethod]
    public void MonthWithTimedExerciseListsOnlyLiftsInRepetitions()
    {
        ShareMonthInput input = MonthInput(Hidden);
        SharePeriodWorkout hold = Workout("Rumpf", new DateOnly(2026, 11, 12), 17, [Hold(Guid.NewGuid(), 45), Hold(Bench, 30)]);
        input = input with
        {
            Period = input.Period with
            {
                Training = input.Period.Training with { Workouts = [.. input.Period.Training.Workouts, hold] },
            },
        };

        IReadOnlyList<SharedLift> lifts = ShareMonthSnapshots.Lifts(input.Period);

        SharedLift bench = lifts.Single();
        Assert.AreEqual(("Bankdrücken", 6, 2), (bench.Exercise, bench.WorkingSets, bench.Sessions));
        Assert.HasCount(4, input.Period.Training.Workouts);
        Assert.IsNotNull(ShareMonthSnapshots.Build(input));
    }

    /// <summary>
    /// An exercise held for time earlier and done in repetitions with body weight now: its weight records stay hidden
    /// without the body weight switch, whatever block comes first (#1189).
    /// </summary>
    [TestMethod]
    [DataRow(true)]
    [DataRow(false)]
    public void WeekHidesBodyweightRecordsAfterATypeChange(bool timedFirst)
    {
        Guid own = Guid.NewGuid();
        ShareWeekInput input = WeekInput(Hidden);
        TrainingWorkoutInput[] workouts =
        [
            Review(Workout("A", Monday.AddDays(-6), 12, [Hold(own, 45)])),
            Review(Workout("B", Monday, 12, [Block(own, "Eigene", 0m, 10, 1) with { Type = ExerciseType.BodyweightOnly }])),
            Review(Workout("C", Monday.AddDays(2), 12, [Block(own, "Eigene", 0m, 12, 1) with { Type = ExerciseType.BodyweightOnly }])),
        ];
        if (!timedFirst) Array.Reverse(workouts);
        input = input with
        {
            Review = new WeekReviewInput
            {
                WeekStart = Monday,
                TimeZone = Berlin,
                Workouts = [.. workouts, .. input.Review.Workouts],
                ExerciseFactors = Factors,
                CheckIns = input.Review.CheckIns,
            },
        };

        SharedRecord[] records = ShareWeekSnapshots.Build(input).Records.Where(record => record.Exercise == "Eigene").ToArray();

        Assert.AreEqual("maxRepetitions", string.Join(", ", records.Select(record => record.Kind)));
    }

    private static ShareExerciseInput Hold(Guid exercise, int seconds) => new(
        Guid.NewGuid(), exercise, exercise == Bench ? "Bankdrücken" : "Eigene", ExerciseType.Duration, null,
        [new ShareSetInput(WorkoutSetType.Normal, null, null, null, null, DurationSeconds: seconds)]);

    private static ShareWeekInput WeekInput(ShareLinkInclude include)
    {
        SharePeriodWorkout previous = Workout("Push A", Monday.AddDays(-6), 17, [Block(Bench, "Bankdrücken", 90m, 5, 2), Block(PullUp, "Klimmzug", 0m, 8, 1)]);
        SharePeriodWorkout push = Workout("Push A", Monday.AddDays(1), 17, [Block(Bench, "Bankdrücken", 100m, 5, 2)]);
        SharePeriodWorkout pull = Workout("Pull A", Monday.AddDays(3), 17, [Block(PullUp, "Klimmzug", 0m, 10, 1)]);
        SharePeriodData period = Period(include, [push, pull], [Run(Monday.AddDays(2))], WeekNutrition());
        return new ShareWeekInput
        {
            Review = new WeekReviewInput
            {
                WeekStart = Monday,
                TimeZone = Berlin,
                Workouts = [Review(previous), Review(push), Review(pull)],
                ExerciseFactors = Factors,
                CheckIns =
                [
                    new WeekReviewCheckIn(new DateOnly(2026, 11, 20), 80m, null),
                    new WeekReviewCheckIn(Monday.AddDays(2), 80m, 9000),
                ],
            },
            Period = period,
        };
    }

    private static ShareMonthInput MonthInput(ShareLinkInclude include)
    {
        SharePeriodWorkout first = Workout("Push A", new DateOnly(2026, 11, 3), 17, [Block(Bench, "Bankdrücken", 100m, 5, 3)]);
        SharePeriodWorkout pull = Workout("Pull A", new DateOnly(2026, 11, 10), 17, [Block(PullUp, "Klimmzug", 0m, 10, 3)]);
        SharePeriodWorkout last = Workout("Push A", new DateOnly(2026, 11, 24), 17, [Block(Bench, "Bankdrücken", 105m, 5, 3)]);
        SharePeriodNutritionDay[] nutrition = WeekNutrition()
            .Select(day => day with { Date = day.Date.AddDays(-28) })
            .ToArray();
        return new ShareMonthInput
        {
            Start = November,
            Period = Period(include, [first, pull, last], [Run(new DateOnly(2026, 11, 5))], nutrition),
            Weights =
            [
                new WeightPoint(new DateOnly(2026, 10, 20), 80m),
                new WeightPoint(new DateOnly(2026, 11, 2), 81m),
                new WeightPoint(new DateOnly(2026, 11, 15), 81.5m),
                new WeightPoint(new DateOnly(2026, 11, 29), 81.8m),
                new WeightPoint(new DateOnly(2026, 11, 29), 82m),
            ],
            Goal = new BodyGoalSnapshot(
                Guid.NewGuid(), BodyGoalKind.Bulk, 80m, 85m, new DateOnly(2026, 10, 1), new DateOnly(2027, 3, 1),
                new DateTime(2026, 10, 1, 8, 0, 0, DateTimeKind.Utc), null, 1),
        };
    }

    private static SharePeriodData Period(
        ShareLinkInclude include,
        SharePeriodWorkout[] workouts,
        SharePeriodCardio[] cardio,
        SharePeriodNutritionDay[] nutrition) => new()
        {
            Training = new SharePeriodTraining
            {
                Workouts = workouts,
                Factors = Factors,
                CheckIns = [new CheckInWeight(new DateOnly(2026, 10, 20), 80m)],
                MuscleExercises = MuscleExercises,
            },
            Nutrition = nutrition,
            Cardio = cardio,
            Include = include,
            TimeZone = Berlin,
        };

    /// <summary>Monday to Friday logged against 3.000 kcal and 170 g protein; the weekend has no entries.</summary>
    private static SharePeriodNutritionDay[] WeekNutrition()
    {
        (decimal Kcal, decimal Protein, decimal Carbs)[] days =
        [
            (3140m, 180m, 350m),
            (3160m, 160m, 420m),
            (2500m, 140m, 300m),
            (2700m, 170m, 310m),
            (2800m, 100m, 320m),
        ];
        return days.Select((day, offset) => new SharePeriodNutritionDay(
            Monday.AddDays(offset),
            new SharedMacros(day.Kcal, day.Protein, day.Carbs, 80m),
            new SharedMacros(3000m, 170m, 360m, 90m),
            [
                new SharePeriodFood("Skyr", MealType.Breakfast, offset == 4 ? "08:00" : "07:30", day.Protein * 0.6m),
                new SharePeriodFood("Hähnchen", MealType.Dinner, "19:00", day.Protein * 0.4m),
            ]))
            .ToArray();
    }

    private static SharedMacros Macros(decimal kcal, decimal protein) => new(kcal, protein, null, null);

    /// <summary>The day as the share sources hand over a target without body weight (#931, #935).</summary>
    private static SharePeriodNutritionDay HiddenTarget(SharePeriodNutritionDay day) => day with
    {
        Target = SharedMacros.VisibleTarget(day.Target!, withBodyWeight: false),
        TargetMacrosHidden = true,
    };

    private static ShareExerciseInput Block(Guid exercise, string name, decimal weight, int reps, int sets) => new(
        Guid.NewGuid(),
        exercise,
        name,
        ExerciseType.Strength,
        null,
        Enumerable.Range(0, sets).Select(_ => new ShareSetInput(WorkoutSetType.Normal, weight, reps, null, null)).ToArray());

    private static SharePeriodWorkout Workout(string title, DateOnly day, int hourUtc, ShareExerciseInput[] exercises)
    {
        DateTime start = day.ToDateTime(new TimeOnly(hourUtc, 0), DateTimeKind.Utc);
        return new SharePeriodWorkout
        {
            WorkoutId = Guid.NewGuid(),
            Title = title,
            StartedAtUtc = start,
            EndedAtUtc = start.AddMinutes(65),
            Exercises = exercises,
        };
    }

    private static SharePeriodCardio Run(DateOnly day) => new()
    {
        StartedAtUtc = day.ToDateTime(new TimeOnly(6, 0), DateTimeKind.Utc),
        ActivityType = "Running",
        ActivityLabel = "Laufen",
        DurationMinutes = 40,
        DistanceKm = 8.1m,
        EnergyKcal = 420m,
        EnergyMethod = "watch",
    };

    private static TrainingWorkoutInput Review(SharePeriodWorkout workout) => new(
        workout.WorkoutId,
        workout.StartedAtUtc,
        workout.EndedAtUtc,
        null,
        workout.Exercises
            .Select(block => new TrainingBlockInput(
                block.WorkoutExerciseId,
                block.SourceExerciseId,
                block.Type,
                block.Sets.Select(set => set.ToStatistics()).ToArray(),
                block.Name))
            .ToArray());
}
