using System.Text.Json;
using Gainer.Core.Insights;
using Gainer.Core.Training;
using static Gainer.UnitTests.ContractFixture;

namespace Gainer.UnitTests;

/// <summary>Previous values match the app (contracts/fixtures/previous-values.json).</summary>
[TestClass]
public sealed class PreviousValuesFixtureTests
{
    private const string FileName = "previous-values.json";

    public static IEnumerable<object[]> Names => CaseNames(FileName);

    [TestMethod]
    [DynamicData(nameof(Names))]
    public void FixtureCaseMatchesCalculation(string caseName)
    {
        JsonElement fixtureCase = Case(FileName, caseName);
        var ids = new FixtureNames();
        PreviousValuesWorkout current = ToWorkout(fixtureCase.GetProperty("current"), ids);
        PreviousValuesWorkout[] history = fixtureCase.GetProperty("history").EnumerateArray()
            .Select(item => ToWorkout(item, ids))
            .ToArray();

        IReadOnlyDictionary<Guid, IReadOnlyList<TrainingSetInput?>> previous = PreviousValues.For(current, history);

        JsonProperty[] expected = fixtureCase.GetProperty("expected").EnumerateObject().ToArray();
        Assert.HasCount(expected.Length, previous);
        foreach (JsonProperty block in expected)
        {
            IReadOnlyList<TrainingSetInput?> actual = previous[ids.Of(block.Name)];
            JsonElement[] sets = block.Value.EnumerateArray().ToArray();
            Assert.HasCount(sets.Length, actual, block.Name);
            for (int i = 0; i < sets.Length; i++)
            {
                string label = $"{block.Name}[{i}]";
                if (sets[i].ValueKind == JsonValueKind.Null)
                {
                    Assert.IsNull(actual[i], label);
                    continue;
                }

                Assert.IsNotNull(actual[i], label);
                Assert.AreEqual(WorkoutSetTypes.ParseOrNormal(sets[i].GetProperty("setType").GetString()), actual[i]!.SetType, label);
                Assert.AreEqual(OptionalDecimal(sets[i], "weightKg"), actual[i]!.WeightKg, label);
                Assert.AreEqual(OptionalInt(sets[i], "repetitions"), actual[i]!.Repetitions, label);
                Assert.AreEqual(OptionalInt(sets[i], "durationSeconds"), actual[i]!.DurationSeconds, label);
                Assert.AreEqual(OptionalInt(sets[i], "distanceMeters"), actual[i]!.DistanceMeters, label);
            }
        }
    }

    private static PreviousValuesWorkout ToWorkout(JsonElement item, FixtureNames ids) => new(
        ids.Of(item.GetProperty("workoutId")),
        Utc(item.GetProperty("startedAtUtc")),
        OptionalUtc(item, "deletedAtUtc"),
        Enum.Parse<PreviousValueSource>(item.GetProperty("previousValueSource").GetString()!, ignoreCase: true),
        OptionalId(item, "sourcePlanId", ids),
        OptionalId(item, "sourceWorkoutId", ids),
        item.GetProperty("exercises").EnumerateArray()
            .Select(block => new TrainingBlockInput(
                ids.Of(block.GetProperty("workoutExerciseId")),
                ids.Of(block.GetProperty("sourceExerciseId")),
                ExerciseTypes.Parse(block.GetProperty("exerciseTypeSnapshot").GetString()),
                block.GetProperty("sets").EnumerateArray().Select(TrainingTrendsFixtureTests.ToSet).ToArray()))
            .ToArray());

    private static Guid? OptionalId(JsonElement item, string name, FixtureNames ids) =>
        item.TryGetProperty(name, out JsonElement value) && value.ValueKind == JsonValueKind.String ? ids.Of(value) : null;
}
