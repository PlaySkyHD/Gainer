using System.Text.Json;
using System.Text.Json.Nodes;
using Gainer.Core.BodyTracking;
using Gainer.Core.Insights;
using Gainer.Core.Nutrition;
using Gainer.Core.Profile;
using Gainer.Core.Training;
using static Gainer.UnitTests.ContractFixture;

namespace Gainer.UnitTests;

/// <summary>The week review computes as in the app (contracts/fixtures/week-review.json).</summary>
[TestClass]
public sealed class WeekReviewFixtureTests
{
    private const string FileName = "week-review.json";

    private static readonly string[] UnchangedVolumeAndGain =
        ["2 von 3 Trainingstagen, Volumen wie Vorwoche.", "Gewicht +0,5 kg zur Vorwoche."];

    public static IEnumerable<object[]> Names => CaseNames(FileName);

    [TestMethod]
    [DynamicData(nameof(Names))]
    public void FixtureCaseMatchesCalculation(string caseName)
    {
        JsonElement fixtureCase = Case(FileName, caseName);
        var ids = new FixtureNames();
        WeekReviewInput input = ToInput(fixtureCase, ids);
        ProfileWeightUnit unit = fixtureCase.GetProperty("weightUnit").GetString() == "lb" ? ProfileWeightUnit.Lb : ProfileWeightUnit.Kg;

        WeekReview review = WeekReviewCalculator.Compute(input);

        JsonElement expected = fixtureCase.GetProperty("expected");
        var actual = new JsonObject
        {
            ["weekEnd"] = Iso(review.WeekEnd),
            ["hasData"] = review.HasData,
            ["training"] = Training(review.Training, ids),
            ["nutrition"] = Nutrition(review.Nutrition),
            ["weight"] = Weight(review.Weight),
            ["cardio"] = review.Cardio is { } cardio
                ? new JsonObject
                {
                    ["sessions"] = cardio.Sessions,
                    ["totalMinutes"] = cardio.TotalMinutes,
                    ["targetMinutes"] = cardio.TargetMinutes,
                }
                : null,
            ["steps"] = review.Steps is { } steps ? new JsonObject { ["averageSteps"] = steps.Average, ["days"] = steps.Days } : null,
            ["water"] = review.Water is { } water
                ? new JsonObject { ["averageMilliliters"] = water.Average, ["days"] = water.Days }
                : null,
            ["summary"] = Array(WeekReviewText.Summary(review, unit)),
            ["days"] = new JsonArray(review.Days.Select(day => (JsonNode)Day(day)).ToArray()),
        };
        AssertJsonMatches(caseName, expected, actual);
        AssertDaysMatchTheWeek(review);
    }

    [TestMethod]
    public void FixtureHasTheAlgorithmVersion()
    {
        using JsonDocument fixture = JsonDocument.Parse(File.ReadAllText(Path.Combine(AppContext.BaseDirectory, "Fixtures", FileName)));
        Assert.AreEqual(WeekReviewCalculator.AlgorithmVersion, fixture.RootElement.GetProperty("algorithmVersion").GetString());
    }

    /// <summary>The days add up to the week: training days, target days, step days and logged days.</summary>
    private static void AssertDaysMatchTheWeek(WeekReview review)
    {
        IReadOnlyList<WeekReviewDay> days = review.Days;
        Assert.HasCount(7, days);
        Assert.AreSequenceEqual(
            Enumerable.Range(0, 7).Select(review.WeekStart.AddDays).ToArray(),
            days.Select(day => day.Date).ToArray());
        Assert.AreEqual(review.Training?.TrainingDays ?? 0, days.Count(day => day.Workouts > 0));
        Assert.AreEqual(review.Training?.Workouts ?? 0, days.Sum(day => day.Workouts));
        Assert.AreEqual(review.Nutrition?.LoggedDays ?? 0, days.Count(day => day.Kilocalories is not null));
        Assert.AreEqual(review.Nutrition?.CaloriesHitDays ?? 0, days.Count(day => day.Calories == WeekReviewTargetStatus.Hit));
        Assert.AreEqual(review.Nutrition?.CaloriesTargetDays ?? 0, days.Count(day => day.Calories is WeekReviewTargetStatus.Hit or WeekReviewTargetStatus.Missed));
        Assert.AreEqual(review.Nutrition?.ProteinHitDays ?? 0, days.Count(day => day.Protein == WeekReviewTargetStatus.Hit));
        Assert.AreEqual(review.Nutrition?.ProteinTargetDays ?? 0, days.Count(day => day.Protein is WeekReviewTargetStatus.Hit or WeekReviewTargetStatus.Missed));
        Assert.AreEqual(review.Steps?.Days ?? 0, days.Count(day => day.Steps is not null));
        Assert.AreEqual(review.Cardio is not null, days.Any(day => day.CardioMinutes is not null));
    }

    private static JsonObject Day(WeekReviewDay day) => new()
    {
        ["date"] = Iso(day.Date),
        ["workouts"] = day.Workouts,
        ["kilocalories"] = day.Kilocalories,
        ["proteinGrams"] = day.ProteinGrams,
        ["calories"] = day.Calories is { } calories ? Camel(calories.ToString()) : null,
        ["protein"] = day.Protein is { } protein ? Camel(protein.ToString()) : null,
        ["steps"] = day.Steps,
        ["cardioMinutes"] = day.CardioMinutes,
    };

    [TestMethod]
    public void WeekMustStartOnMonday()
    {
        var input = new WeekReviewInput
        {
            WeekStart = new DateOnly(2026, 11, 25),
            TimeZone = TimeZoneInfo.FindSystemTimeZoneById(TrainingStatistics.DefaultTimeZoneId),
        };

        Assert.ThrowsExactly<ArgumentException>(() => WeekReviewCalculator.Compute(input));
    }

    [TestMethod]
    public void StatusWordsFollowTheGoalDisplay()
    {
        Assert.AreEqual("zu langsam", WeekReviewText.StatusWord(new WeekReviewGoalStatus(BodyGoalPace.TooSlow, false, true, 1m, null)));
        Assert.AreEqual("kaum Bewegung", WeekReviewText.StatusWord(new WeekReviewGoalStatus(BodyGoalPace.TooSlow, false, false, 1m, null)));
        Assert.AreEqual("falsche Richtung", WeekReviewText.StatusWord(new WeekReviewGoalStatus(BodyGoalPace.WrongDirection, false, false, 1m, null)));
        Assert.AreEqual("entfernt sich", WeekReviewText.StatusWord(new WeekReviewGoalStatus(BodyGoalPace.WrongDirection, true, false, null, 1m)));
        Assert.AreEqual("Ziel erreicht", WeekReviewText.StatusWord(new WeekReviewGoalStatus(BodyGoalPace.Reached, false, false, 0m, null)));
    }

    [TestMethod]
    public void SentencesCoverUnchangedVolumeAndGains()
    {
        var review = new WeekReview
        {
            WeekStart = new DateOnly(2026, 11, 23),
            Training = new WeekReviewTraining(2, 3, 2, 6, 1000m, 1000m, 0, []),
            Weight = new WeekReviewWeight(80m, 0.5m, 2, null),
        };

        Assert.AreSequenceEqual(
            UnchangedVolumeAndGain,
            WeekReviewText.Summary(review, ProfileWeightUnit.Kg).ToArray());
    }

    internal static WeekReviewInput ToInput(JsonElement fixtureCase, FixtureNames ids)
    {
        Dictionary<Guid, string> names = fixtureCase.GetProperty("exercises").EnumerateArray()
            .ToDictionary(item => ids.Of(item.GetProperty("id")), item => item.GetProperty("name").GetString()!);
        return new WeekReviewInput
        {
            WeekStart = Date(fixtureCase.GetProperty("weekStart")),
            TimeZone = TimeZoneInfo.FindSystemTimeZoneById(fixtureCase.GetProperty("timeZone").GetString()!),
            Workouts = fixtureCase.GetProperty("workouts").EnumerateArray().Select(item => ToWorkout(item, ids)).ToArray(),
            ExerciseNames = names,
            WeeklyGoal = OptionalInt(fixtureCase, "weeklyGoal"),
            NutritionDays = fixtureCase.GetProperty("nutritionDays").EnumerateArray().Select(ToDay).ToArray(),
            NutritionTargets = fixtureCase.GetProperty("nutritionTargets").EnumerateArray()
                .Select(item => new NutritionAverageTargetInput(
                    Date(item.GetProperty("effectiveFrom")),
                    item.GetProperty("effectiveUntil").ValueKind == JsonValueKind.Null ? null : Date(item.GetProperty("effectiveUntil")),
                    item.GetProperty("kilocalories").GetDecimal(),
                    OptionalDecimal(item, "restDayKilocalories"),
                    OptionalDecimal(item, "proteinGrams"),
                    OptionalDecimal(item, "restDayProteinGrams"))
                {
                    ActivityAdjustment = item.TryGetProperty("activityAdjustment", out JsonElement adjustment) && adjustment.GetBoolean(),
                })
                .ToArray(),
            AutomaticDayKind = date => throw new InvalidOperationException($"The fixture sets the day kind of {date}."),
            CheckIns = fixtureCase.GetProperty("checkIns").EnumerateArray()
                .Select(item => new WeekReviewCheckIn(
                    Date(item.GetProperty("localDate")), OptionalDecimal(item, "weightKg"), OptionalInt(item, "steps")))
                .ToArray(),
            BodyGoals = fixtureCase.GetProperty("bodyGoals").EnumerateArray().Select(ToGoal).ToArray(),
            CardioSessions = fixtureCase.GetProperty("cardioSessions").EnumerateArray()
                .Select(item => new WeekReviewCardioSession(
                    Utc(item.GetProperty("startedAtUtc")),
                    Utc(item.GetProperty("endedAtUtc")),
                    TimeSpan.FromSeconds(item.GetProperty("timeInZoneSeconds").GetInt32()),
                    item.TryGetProperty("deleted", out JsonElement deleted) && deleted.GetBoolean(),
                    OptionalInt(item, "pausedSeconds") ?? 0))
                .ToArray(),
            DailySteps = DayValues(fixtureCase.GetProperty("dailyActivity"), "steps"),
            Water = DayValues(fixtureCase.GetProperty("water"), "milliliters"),
            ActiveEnergyKcal = DayValues(fixtureCase.GetProperty("dailyActivity"), "activeEnergyKcal")
                .ToDictionary(item => item.Date, item => item.Value),
        };
    }

    private static WeekReviewDayValue[] DayValues(JsonElement items, string name) => items.EnumerateArray()
        .Where(item => item.TryGetProperty(name, out _))
        .Select(item => new WeekReviewDayValue(Date(item.GetProperty("localDate")), item.GetProperty(name).GetInt32()))
        .ToArray();

    private static WeekReviewGoal ToGoal(JsonElement item)
    {
        BodyGoalKind kind = item.GetProperty("kind").GetString() switch
        {
            "bulk" => BodyGoalKind.Bulk,
            "maintain" => BodyGoalKind.Maintain,
            _ => BodyGoalKind.Cut,
        };
        DateOnly? targetDate = item.GetProperty("targetDate").ValueKind == JsonValueKind.Null ? null : Date(item.GetProperty("targetDate"));
        DateOnly? ended = item.GetProperty("endedDate").ValueKind == JsonValueKind.Null ? null : Date(item.GetProperty("endedDate"));
        var goal = new BodyGoalSnapshot(
            Guid.NewGuid(),
            kind,
            item.GetProperty("startWeightKg").GetDecimal(),
            item.GetProperty("targetWeightKg").GetDecimal(),
            Date(item.GetProperty("startDate")),
            targetDate,
            DateTime.UnixEpoch,
            null,
            1);
        return new WeekReviewGoal(goal, ended);
    }

    private static NutritionAverageDayInput ToDay(JsonElement day)
    {
        NutritionDayKind? kind = day.TryGetProperty("dayKind", out JsonElement value)
            ? value.GetString() == "rest" ? NutritionDayKind.Rest : NutritionDayKind.Training
            : null;
        NutritionTotals? totals = day.TryGetProperty("totals", out JsonElement sums)
            ? new NutritionTotals(sums.GetProperty("kilocalories").GetDecimal(), OptionalDecimal(sums, "proteinGrams"), null, null)
            : null;
        return new NutritionAverageDayInput(Date(day.GetProperty("localDate")), totals, kind);
    }

    private static TrainingWorkoutInput ToWorkout(JsonElement item, FixtureNames ids) => new(
        ids.Of(item.GetProperty("workoutId")),
        Utc(item.GetProperty("startedAtUtc")),
        OptionalUtc(item, "endedAtUtc"),
        OptionalUtc(item, "deletedAtUtc"),
        item.GetProperty("exercises").EnumerateArray()
            .Select(block => new TrainingBlockInput(
                ids.Of(block.GetProperty("workoutExerciseId")),
                ids.Of(block.GetProperty("sourceExerciseId")),
                ExerciseTypes.Parse(block.GetProperty("exerciseTypeSnapshot").GetString()),
                block.GetProperty("sets").EnumerateArray().Select(TrainingTrendsFixtureTests.ToSet).ToArray(),
                block.GetProperty("exerciseNameSnapshot").GetString()))
            .ToArray());

    private static JsonObject? Training(WeekReviewTraining? training, FixtureNames ids) => training is null
        ? null
        : new JsonObject
        {
            ["trainingDays"] = training.TrainingDays,
            ["weeklyGoal"] = training.WeeklyGoal,
            ["workouts"] = training.Workouts,
            ["sets"] = training.Sets,
            ["volumeKg"] = Round(training.VolumeKg),
            ["previousVolumeKg"] = Round(training.PreviousVolumeKg),
            ["volumeChangePercent"] = training.VolumeChangePercent,
            ["records"] = new JsonArray(training.Records
                .Select(record => (JsonNode)new JsonObject
                {
                    ["exercise"] = ids.NameOf(record.ExerciseId),
                    ["exerciseName"] = record.ExerciseName,
                    ["kind"] = Camel(record.Kind.ToString()),
                    ["value"] = Round(record.Value),
                })
                .ToArray()),
        };

    private static JsonObject? Nutrition(WeekReviewNutrition? nutrition) => nutrition is null
        ? null
        : new JsonObject
        {
            ["loggedDays"] = nutrition.LoggedDays,
            ["averageKilocalories"] = nutrition.AverageKilocalories,
            ["averageProteinGrams"] = nutrition.AverageProteinGrams,
            ["caloriesHitDays"] = nutrition.CaloriesHitDays,
            ["caloriesTargetDays"] = nutrition.CaloriesTargetDays,
            ["proteinHitDays"] = nutrition.ProteinHitDays,
            ["proteinTargetDays"] = nutrition.ProteinTargetDays,
        };

    private static JsonObject? Weight(WeekReviewWeight? weight) => weight is null
        ? null
        : new JsonObject
        {
            ["averageWeightKg"] = Round(weight.AverageWeightKg),
            ["changeKg"] = Round(weight.ChangeKg),
            ["weighInDays"] = weight.WeighInDays,
            ["goal"] = weight.Goal is { } goal
                ? new JsonObject
                {
                    ["status"] = goal.Status.ToString(),
                    ["maintain"] = goal.Maintain,
                    ["hasTargetDate"] = goal.HasTargetDate,
                    ["remainingKg"] = Round(goal.RemainingKg),
                    ["offsetFromTargetKg"] = Round(goal.OffsetFromTargetKg),
                }
                : null,
        };
}
