using System.Text.Json;
using System.Text.Json.Nodes;
using Gainer.Core.Nutrition;
using static Gainer.UnitTests.ContractFixture;

namespace Gainer.UnitTests;

/// <summary>The activity suggestions are computed as in the app (contracts/fixtures/activity-suggestions.json).</summary>
[TestClass]
public sealed class ActivitySuggestionTests
{
    private const string FileName = "activity-suggestions.json";

    public static IEnumerable<object[]> Names => CaseNames(FileName);

    [TestMethod]
    [DynamicData(nameof(Names))]
    public void FixtureCaseMatchesSuggestion(string caseName)
    {
        JsonElement item = Case(FileName, caseName);

        ActivitySuggestion suggestion = Suggest(item);

        JsonElement expected = item.GetProperty("expected");
        JsonNode actual = JsonSerializer.SerializeToNode(suggestion, EnergyCalculator.JsonOptions)!;
        AssertJsonMatches(caseName, expected, actual);
        Assert.AreEqual(item.GetProperty("stepText").GetString(), ActivitySuggestions.StepText(suggestion));
        Assert.AreSequenceEqual(
            item.GetProperty("sessionTexts").EnumerateArray().Select(text => text.GetString()!).ToArray(),
            suggestion.Sessions.Select(session => ActivitySuggestions.SessionText(suggestion, session)).ToArray());
    }

    [TestMethod]
    [DynamicData(nameof(Names))]
    public void SuggestionsAreValidCalculatorInput(string caseName)
    {
        ActivitySuggestion suggestion = Suggest(Case(FileName, caseName));

        EnergyDerivation derivation = EnergyCalculator.Calculate(new EnergyCalculatorInput
        {
            Sex = EnergySex.Male,
            BirthDate = new DateOnly(1996, 1, 15),
            OnDate = new DateOnly(2026, 11, 29),
            HeightCm = 180,
            WeightKg = 80,
            Mode = EnergyMode.Detailed,
            DailyActivityLevel = suggestion.DailyActivityLevel ?? EnergyDailyActivityLevel.Light,
            Sessions = suggestion.Sessions,
            Goal = EnergyGoal.Maintain,
        });

        Assert.AreSequenceEqual(suggestion.Sessions.ToArray(), derivation.Inputs.Sessions.ToArray());
    }

    [TestMethod]
    public void OrderOfTheInputDoesNotMatter()
    {
        JsonElement item = Case(FileName, "alle-arten-in-fester-reihenfolge");

        ActivitySuggestion reversed = ActivitySuggestions.Suggest(
            StepDays(item).Reverse(),
            Activities(item).Reverse(),
            Date(item.GetProperty("onDate")));

        Assert.AreSequenceEqual(Suggest(item).Sessions.ToArray(), reversed.Sessions.ToArray());
    }

    private static ActivitySuggestion Suggest(JsonElement item) =>
        ActivitySuggestions.Suggest(StepDays(item), Activities(item), Date(item.GetProperty("onDate")));

    private static ActivityStepDay[] StepDays(JsonElement item) =>
        item.GetProperty("stepDays").EnumerateArray().SelectMany(block =>
        {
            DateOnly from = Date(block.GetProperty("from"));
            int? steps = OptionalInt(block, "steps");
            return Enumerable.Range(0, block.GetProperty("count").GetInt32())
                .Select(offset => new ActivityStepDay(from.AddDays(offset), steps));
        }).ToArray();

    private static RecordedActivity[] Activities(JsonElement item) =>
        item.GetProperty("activities").EnumerateArray().SelectMany(entry =>
        {
            RecordedActivity activity = new(
                entry.GetProperty("kind").GetString()!,
                Utc(entry.GetProperty("startedAtUtc")),
                OptionalUtc(entry, "endedAtUtc"),
                Date(entry.GetProperty("localDate")),
                OptionalInt(entry, "pausedSeconds") ?? 0);
            return Enumerable.Repeat(activity, OptionalInt(entry, "repeat") ?? 1);
        }).ToArray();
}
