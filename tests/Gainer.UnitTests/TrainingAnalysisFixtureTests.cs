using System.Text.Json;
using System.Text.Json.Nodes;
using Gainer.Core.BodyTracking;
using Gainer.Core.Insights;
using Gainer.Core.Training;
using static Gainer.UnitTests.ContractFixture;

namespace Gainer.UnitTests;

/// <summary>The training analysis computes as in the app (contracts/fixtures/training-analysis.json).</summary>
[TestClass]
public sealed class TrainingAnalysisFixtureTests
{
    private const string FileName = "training-analysis.json";

    public static IEnumerable<object[]> Names => CaseNames(FileName);

    [TestMethod]
    [DynamicData(nameof(Names))]
    public void FixtureCaseMatchesCalculation(string caseName)
    {
        JsonElement fixtureCase = Case(FileName, caseName);
        var ids = new FixtureNames();
        TrainingAnalysisSnapshot analysis = Compute(fixtureCase, ids);

        JsonObject actual = ToJson(analysis, ids);
        AssertJsonMatches("expected", fixtureCase.GetProperty("expected"), actual);
    }

    [TestMethod]
    public void EveryStatusSignalAndRecommendationIsCovered()
    {
        var seen = new HashSet<string>(StringComparer.Ordinal);
        foreach (object[] name in CaseNames(FileName))
        {
            foreach (JsonElement exercise in Case(FileName, (string)name[0]).GetProperty("expected").GetProperty("exercises").EnumerateArray())
            {
                seen.Add(exercise.GetProperty("status").GetString()!);
                JsonElement recommendation = exercise.GetProperty("recommendation");
                seen.Add(recommendation.GetProperty("kind").GetString()!);
                if (recommendation.GetProperty("holdReason").GetString() is { } reason) seen.Add(reason);
                foreach (JsonElement signal in exercise.GetProperty("fatigueSignals").EnumerateArray())
                {
                    seen.Add(signal.GetProperty("kind").GetString()!);
                }
                foreach (JsonElement cause in exercise.GetProperty("causes").EnumerateArray())
                {
                    seen.Add(cause.GetProperty("kind").GetString()!);
                }
            }
        }

        foreach (string value in Enum.GetNames<ExerciseProgressStatus>()
                     .Concat(Enum.GetNames<FatigueSignalKind>())
                     .Concat(Enum.GetNames<RecommendationKind>())
                     .Concat(Enum.GetNames<HoldReason>())
                     .Concat(Enum.GetNames<AnalysisCauseKind>()))
        {
            Assert.Contains(Camel(value), seen);
        }
    }

    [TestMethod]
    public void TheUnboundedPeriodIsRejected()
    {
        Assert.ThrowsExactly<ArgumentOutOfRangeException>(() => TrainingAnalysis.Compute(
            [], [], new Dictionary<Guid, ExerciseFactorInput>(), LocalDays.Default, TrendPeriod.All, new DateOnly(2026, 11, 25)));
    }

    [TestMethod]
    public void NumbersAreFormattedGerman()
    {
        Assert.AreEqual("1.002,5", TrainingAnalysis.FormatNumber(1002.5m));
        Assert.AreEqual("92,5", TrainingAnalysis.FormatNumber(92.50m));
        Assert.AreEqual("81,26", TrainingAnalysis.FormatNumber(81.255m));
        Assert.AreEqual("120", TrainingAnalysis.FormatNumber(120.00m));
    }

    [TestMethod]
    public void SleepDurationIsWrittenInHoursAndMinutes()
    {
        Assert.AreEqual("5 h 40 min", TrainingAnalysis.SleepDuration(340));
        Assert.AreEqual("6 h", TrainingAnalysis.SleepDuration(360));
        Assert.AreEqual("45 min", TrainingAnalysis.SleepDuration(45));
    }

    internal static TrainingAnalysisSnapshot Compute(JsonElement fixtureCase, FixtureNames ids)
    {
        TimeZoneInfo timeZone = TimeZoneInfo.FindSystemTimeZoneById(fixtureCase.GetProperty("timeZone").GetString()!);
        CheckInWeight[] checkIns = fixtureCase.GetProperty("checkIns").EnumerateArray()
            .Select(item => new CheckInWeight(Date(item.GetProperty("localDate")), item.GetProperty("weightKg").GetDecimal()))
            .ToArray();
        Dictionary<Guid, ExerciseFactorInput> factors = fixtureCase.GetProperty("exercises").EnumerateArray()
            .Select(item => new ExerciseFactorInput(
                ids.Of(item.GetProperty("id")), OptionalDecimal(item, "bodyweightFactor"), OptionalDecimal(item, "weightFactor")))
            .ToDictionary(item => item.ExerciseId);
        TrainingWorkoutInput[] workouts = fixtureCase.GetProperty("workouts").EnumerateArray()
            .Select(item => ToWorkout(item, ids))
            .ToArray();
        TrendPeriod period = Enum.Parse<TrendPeriod>(fixtureCase.GetProperty("period").GetString()!, ignoreCase: true);
        DateOnly today = Date(fixtureCase.GetProperty("today"));
        AnalysisBodyGoal[] goals = fixtureCase.TryGetProperty("bodyGoals", out JsonElement bodyGoals)
            ? bodyGoals.EnumerateArray()
                .Select(item => new AnalysisBodyGoal(
                    Enum.Parse<BodyGoalKind>(item.GetProperty("kind").GetString()!, ignoreCase: true),
                    Date(item.GetProperty("startDate")),
                    OptionalUtc(item, "endedAtUtc")))
                .ToArray()
            : [];
        var options = new TrainingAnalysisOptions(
            ExerciseCatalogIndex.Of(Catalog(fixtureCase, ids)), TrainingAnalysis.ActiveBodyGoal(goals, today),
            Plans(fixtureCase, ids), OptionalId(fixtureCase, "planId", ids));
        return TrainingAnalysis.WithBrakes(
            TrainingAnalysis.Compute(workouts, checkIns, factors, timeZone, period, today, options),
            RecoveryBaselineFixtureTests.Assess(fixtureCase));
    }

    private static JsonObject ToJson(TrainingAnalysisSnapshot analysis, FixtureNames ids) => new()
    {
        ["algorithmVersion"] = analysis.AlgorithmVersion,
        ["bodyGoal"] = analysis.BodyGoal is { } goal ? Camel(goal.ToString()) : null,
        ["start"] = Iso(analysis.Start),
        ["exercises"] = new JsonArray(analysis.Exercises.Select(item => (JsonNode)ExerciseJson(item, ids)).ToArray()),
        ["overall"] = new JsonObject
        {
            ["weeks"] = new JsonArray(analysis.Overall.Weeks.Select(week => (JsonNode)new JsonObject
            {
                ["start"] = Iso(week.Start),
                ["complete"] = week.Complete,
                ["volumeKg"] = Round(week.VolumeKg),
                ["workingSets"] = week.WorkingSets,
            }).ToArray()),
            ["weeklyVolumeChangePercent"] = Round(analysis.Overall.WeeklyVolumeChangePercent),
            ["exercisesWithFatigue"] = analysis.Overall.ExercisesWithFatigue,
            ["eligibleExercises"] = analysis.Overall.EligibleExercises,
            ["fatigued"] = analysis.Overall.Fatigued,
        },
    };

    internal static JsonObject SessionJson(AnalysisSession session, FixtureNames ids) => new()
    {
        ["workoutId"] = ids.NameOf(session.WorkoutId),
        ["day"] = Iso(session.Day),
        ["workingSets"] = session.WorkingSets,
        ["volumeKg"] = Round(session.VolumeKg),
        ["estimatedOneRepMaxKg"] = Round(session.EstimatedOneRepMaxKg),
        ["topWeightKg"] = Round(session.TopWeightKg),
        ["topSetMinRepetitions"] = session.TopSetMinRepetitions,
        ["topSetMaxRepetitions"] = session.TopSetMaxRepetitions,
        ["bodyweightMissing"] = session.BodyweightMissing,
    };

    private static JsonObject ExerciseJson(ExerciseAnalysis item, FixtureNames ids) => new()
    {
        ["exerciseId"] = ids.NameOf(item.ExerciseId),
        ["name"] = item.Name,
        ["exerciseType"] = ExerciseTypes.ToStorageValue(item.ExerciseType),
        ["status"] = Camel(item.Status.ToString()),
        ["sessions"] = new JsonArray(item.Sessions.Select(session => (JsonNode)SessionJson(session, ids)).ToArray()),
        ["bestEstimatedOneRepMaxKg"] = Round(item.BestEstimatedOneRepMaxKg),
        ["sessionsSinceBest"] = item.SessionsSinceBest,
        ["estimatedOneRepMaxFirstKg"] = Round(item.EstimatedOneRepMaxFirstKg),
        ["estimatedOneRepMaxLastKg"] = Round(item.EstimatedOneRepMaxLastKg),
        ["estimatedOneRepMaxChangePercent"] = Round(item.EstimatedOneRepMaxChangePercent),
        ["topWeightChangePercent"] = Round(item.TopWeightChangePercent),
        ["topRepetitionsChange"] = Round(item.TopRepetitionsChange),
        ["volumeChangePercent"] = Round(item.VolumeChangePercent),
        ["volumePerWeekKg"] = Round(item.VolumePerWeekKg),
        ["workingSetsPerWeek"] = Round(item.WorkingSetsPerWeek),
        ["fatigueSignals"] = new JsonArray(item.FatigueSignals.Select(signal => (JsonNode)new JsonObject
        {
            ["kind"] = Camel(signal.Kind.ToString()),
            ["sessions"] = signal.Sessions,
            ["fromRepetitions"] = signal.FromRepetitions,
            ["toRepetitions"] = signal.ToRepetitions,
            ["weightKg"] = Round(signal.WeightKg),
            ["zeroRirSets"] = signal.ZeroRirSets,
            ["ratedSets"] = signal.RatedSets,
            ["volumeChangePercent"] = Round(signal.VolumeChangePercent),
            ["estimatedOneRepMaxChangePercent"] = Round(signal.EstimatedOneRepMaxChangePercent),
        }).ToArray()),
        ["recommendation"] = new JsonObject
        {
            ["kind"] = Camel(item.Recommendation.Kind.ToString()),
            ["suggestedWeightKg"] = Round(item.Recommendation.SuggestedWeightKg),
            ["suggestedRepetitions"] = item.Recommendation.SuggestedRepetitions,
            ["repetitionRangeLow"] = item.Recommendation.RepetitionRangeLow,
            ["repetitionRangeHigh"] = item.Recommendation.RepetitionRangeHigh,
            ["weightStepKg"] = Round(item.Recommendation.WeightStepKg),
            ["weightChangePercent"] = Round(item.Recommendation.WeightChangePercent),
            ["sleepMinutes"] = item.Recommendation.SleepMinutes,
            ["recovery"] = item.Recommendation.Recovery is { } recovery
                ? new JsonObject
                {
                    ["restingHeartRateBpm"] = recovery.RestingHeartRateBpm,
                    ["averageRestingHeartRateBpm"] = recovery.AverageRestingHeartRateBpm,
                    ["hrvSdnnMs"] = recovery.HrvSdnnMs,
                    ["averageHrvSdnnMs"] = recovery.AverageHrvSdnnMs,
                }
                : null,
            ["bodyGoal"] = item.Recommendation.BodyGoal is { } goal ? Camel(goal.ToString()) : null,
            ["holdReason"] = item.Recommendation.HoldReason is { } reason ? Camel(reason.ToString()) : null,
            ["text"] = item.Recommendation.Text,
            ["alternatives"] = new JsonArray(
                item.Recommendation.Alternatives.Select(alternative => (JsonNode)AlternativeJson(alternative, ids)).ToArray()),
        },
        ["targetPlanId"] = item.TargetPlanId is { } plan ? ids.NameOf(plan) : null,
        ["planTargetWithoutSession"] = item.PlanTargetWithoutSession,
        ["causes"] = new JsonArray(item.Causes.Select(cause => (JsonNode)new JsonObject
        {
            ["kind"] = Camel(cause.Kind.ToString()),
            ["muscle"] = cause.Muscle,
            ["role"] = cause.Role is { } role ? Camel(role.ToString()) : null,
            ["firstHalfSetsPerWeek"] = Round(cause.FirstHalfSetsPerWeek),
            ["secondHalfSetsPerWeek"] = Round(cause.SecondHalfSetsPerWeek),
            ["changePercent"] = cause.ChangePercent,
            ["otherExerciseId"] = cause.OtherExerciseId is { } other ? ids.NameOf(other) : null,
            ["otherExerciseName"] = cause.OtherExerciseName,
            ["exercisesWithFatigue"] = cause.ExercisesWithFatigue,
            ["eligibleExercises"] = cause.EligibleExercises,
        }).ToArray()),
    };

    /// <summary>The plans of a case; none without the property.</summary>
    internal static ContextPlanInput[] Plans(JsonElement fixtureCase, FixtureNames ids) =>
        fixtureCase.TryGetProperty("plans", out JsonElement plans)
            ? plans.EnumerateArray()
                .Select(plan => new ContextPlanInput(
                    ids.Of(plan.GetProperty("planId")),
                    plan.GetProperty("name").GetString()!,
                    plan.GetProperty("isArchived").GetBoolean(),
                    plan.GetProperty("sortOrder").GetInt32(),
                    plan.GetProperty("entries").EnumerateArray()
                        .Select(entry => new ContextPlanEntryInput(
                            ids.Of(entry.GetProperty("exerciseId")),
                            entry.GetProperty("warmupSets").GetInt32(),
                            entry.GetProperty("workingSets").GetInt32(),
                            entry.GetProperty("notes").GetString(),
                            Target(entry)))
                        .ToArray()))
                .ToArray()
            : [];

    private static RepetitionTarget? Target(JsonElement entry) =>
        entry.TryGetProperty("repetitionTarget", out JsonElement target) && target.ValueKind == JsonValueKind.Object
            ? RepetitionTarget.Range(target.GetProperty("low").GetInt32(), target.GetProperty("high").GetInt32())
            : null;

    private static Guid? OptionalId(JsonElement item, string name, FixtureNames ids) =>
        item.TryGetProperty(name, out JsonElement value) && value.ValueKind == JsonValueKind.String ? ids.Of(value) : null;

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
                block.GetProperty("sets").EnumerateArray()
                    .Select(set => new TrainingSetInput(
                        WorkoutSetTypes.ParseOrNormal(set.GetProperty("setType").GetString()),
                        OptionalDecimal(set, "weightKg"),
                        OptionalInt(set, "repetitions"),
                        OptionalDecimal(set, "rir"),
                        OptionalInt(set, "durationSeconds"),
                        OptionalInt(set, "distanceMeters")))
                    .ToArray(),
                block.GetProperty("exerciseNameSnapshot").GetString()))
            .ToArray(),
        OptionalId(item, "sourcePlanId", ids));
}
