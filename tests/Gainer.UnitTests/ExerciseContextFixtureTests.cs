using System.Text.Json;
using System.Text.Json.Nodes;
using Gainer.Core.Insights;
using Gainer.Core.Training;
using static Gainer.UnitTests.ContractFixture;

namespace Gainer.UnitTests;

/// <summary>
/// Context and alternatives of an exercise compute as in the app (contracts/fixtures/exercise-context.json and
/// exercise-alternatives.json).
/// </summary>
[TestClass]
public sealed class ExerciseContextFixtureTests
{
    private const string ContextFile = "exercise-context.json";
    private const string AlternativesFile = "exercise-alternatives.json";

    public static IEnumerable<object[]> ContextNames => CaseNames(ContextFile);

    public static IEnumerable<object[]> AlternativeNames => CaseNames(AlternativesFile);

    [TestMethod]
    [DynamicData(nameof(ContextNames))]
    public void ContextCaseMatchesCalculation(string caseName)
    {
        JsonElement fixtureCase = Case(ContextFile, caseName);
        var ids = new FixtureNames();
        TrainingAnalysisSnapshot analysis = TrainingAnalysisFixtureTests.Compute(fixtureCase, ids);
        ExerciseCatalogIndex catalog = ExerciseCatalogIndex.Of(Catalog(fixtureCase, ids));
        Guid exerciseId = ids.Of(fixtureCase.GetProperty("exerciseId"));
        ExerciseContextSnapshot context = ExerciseContext.Build(
            analysis,
            catalog.Find(exerciseId)!,
            catalog,
            Plans(fixtureCase, ids),
            fixtureCase.GetProperty("sessions").GetInt32());

        AssertJsonMatches("expected", fixtureCase.GetProperty("expected"), ToJson(context, ids));
    }

    [TestMethod]
    [DynamicData(nameof(AlternativeNames))]
    public void AlternativesCaseMatchesCalculation(string caseName)
    {
        JsonElement fixtureCase = Case(AlternativesFile, caseName);
        var ids = new FixtureNames();
        CatalogExerciseInput[] catalog = Catalog(fixtureCase, ids);
        Guid target = ids.Of(fixtureCase.GetProperty("target"));
        IReadOnlyList<ExerciseAlternative> ranked = ExerciseAlternatives.Rank(
            catalog.Single(item => item.ExerciseId == target), catalog, fixtureCase.GetProperty("limit").GetInt32());

        AssertJsonMatches(
            "expected",
            fixtureCase.GetProperty("expected"),
            new JsonArray(ranked.Select(item => (JsonNode)AlternativeJson(item, ids)).ToArray()));
    }

    [TestMethod]
    public void EqualScoresAndNamesFallBackToTheId()
    {
        Guid first = Guid.Parse("00000000-0000-0000-0000-00000000000a");
        Guid second = Guid.Parse("00000000-0000-0000-0000-00000000000b");
        CatalogExerciseInput target = Exercise(Guid.NewGuid(), "Bankdrücken");
        IReadOnlyList<ExerciseAlternative> ranked = ExerciseAlternatives.Rank(
            target, [Exercise(second, "Drücken"), Exercise(first, "Drücken"), target], 5);

        Assert.AreSequenceEqual(new[] { first, second }, ranked.Select(item => item.ExerciseId).ToArray());
        Assert.IsNull(ranked[0].SameEquipment);
    }

    [TestMethod]
    public void InvalidArgumentsAreRejected()
    {
        CatalogExerciseInput target = Exercise(Guid.NewGuid(), "Bankdrücken");
        Assert.ThrowsExactly<ArgumentOutOfRangeException>(() => ExerciseAlternatives.Rank(target, [], -1));
        TrainingAnalysisSnapshot empty = TrainingAnalysis.Compute(
            [], [], new Dictionary<Guid, ExerciseFactorInput>(), LocalDays.Default, TrendPeriod.FourWeeks,
            new DateOnly(2026, 11, 25), new TrainingAnalysisOptions(ExerciseCatalogIndex.Of([target])));
        ExerciseCatalogIndex catalog = ExerciseCatalogIndex.Of([target]);
        Assert.ThrowsExactly<ArgumentOutOfRangeException>(() => ExerciseContext.Build(empty, target, catalog, [], -1));
        ExerciseContextSnapshot context = ExerciseContext.Build(empty, target, catalog, [], ExerciseContext.DefaultSessions);
        Assert.IsNull(context.Analysis);
        Assert.IsNull(context.MuscleShares.Single().SharePercent);
    }

    private static CatalogExerciseInput Exercise(Guid id, string name) =>
        new(id, name, ExerciseType.Strength, null, false, false, ["chest"], []);

    private static ContextPlanInput[] Plans(JsonElement fixtureCase, FixtureNames ids) =>
        fixtureCase.GetProperty("plans").EnumerateArray()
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
                        entry.GetProperty("notes").GetString()))
                    .ToArray()))
            .ToArray();

    private static JsonObject ToJson(ExerciseContextSnapshot context, FixtureNames ids)
    {
        ExerciseMuscles muscles = ExerciseMuscles.Of(context.Exercise);
        return new JsonObject
        {
            ["start"] = Iso(context.Start),
            ["primaryMuscles"] = Array(muscles.Primary),
            ["secondaryMuscles"] = Array(muscles.Secondary),
            ["plans"] = new JsonArray(context.Plans.Select(plan => (JsonNode)new JsonObject
            {
                ["planId"] = ids.NameOf(plan.PlanId),
                ["planName"] = plan.PlanName,
                ["position"] = plan.Position,
                ["entryCount"] = plan.EntryCount,
                ["warmupSets"] = plan.WarmupSets,
                ["workingSets"] = plan.WorkingSets,
                ["notes"] = plan.Notes,
            }).ToArray()),
            ["recentSessions"] = new JsonArray(context.RecentSessions
                .Select(session => (JsonNode)TrainingAnalysisFixtureTests.SessionJson(session, ids)).ToArray()),
            ["analysis"] = context.Analysis is { } analysis
                ? new JsonObject
                {
                    ["status"] = Camel(analysis.Status.ToString()),
                    ["recommendationKind"] = Camel(analysis.Recommendation.Kind.ToString()),
                    ["alternatives"] = Array(analysis.Recommendation.Alternatives.Select(item => ids.NameOf(item.ExerciseId))),
                    ["causeKinds"] = Array(analysis.Causes.Select(cause => Camel(cause.Kind.ToString()))),
                }
                : null,
            ["muscleShares"] = new JsonArray(context.MuscleShares.Select(share => (JsonNode)new JsonObject
            {
                ["muscle"] = share.Muscle,
                ["role"] = Camel(share.Role.ToString()),
                ["exerciseSetsPerWeek"] = Round(share.ExerciseSetsPerWeek),
                ["muscleSetsPerWeek"] = Round(share.MuscleSetsPerWeek),
                ["sharePercent"] = share.SharePercent,
            }).ToArray()),
        };
    }
}
