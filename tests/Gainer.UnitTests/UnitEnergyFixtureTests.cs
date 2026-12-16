using System.Text.Json;
using Gainer.Core.Profile;
using Gainer.Core.Training;
using static Gainer.UnitTests.ContractFixture;

namespace Gainer.UnitTests;

/// <summary>The energy of a training unit computes as in the app (contracts/fixtures/unit-energy.json).</summary>
[TestClass]
public sealed class UnitEnergyFixtureTests
{
    private const string FileName = "unit-energy.json";

    public static IEnumerable<object[]> Names => CaseNames(FileName);

    [TestMethod]
    [DynamicData(nameof(Names))]
    public void FixtureCaseMatchesCalculation(string caseName)
    {
        JsonElement item = Case(FileName, caseName);
        UnitEnergyValue result = UnitEnergy.Resolve(Input(item.GetProperty("input")));

        JsonElement expected = item.GetProperty("expected");
        AssertOptionalDecimal(expected.GetProperty("energyKcal"), result.EnergyKcal, caseName);
        Assert.AreEqual(OptionalText(expected.GetProperty("energyMethod")), result.Method, caseName);
        Assert.AreEqual(OptionalText(expected.GetProperty("energyAlgorithm")), result.Algorithm, caseName);
    }

    [TestMethod]
    public void UnknownCardioKindFallsBackToStrengthMet()
    {
        UnitEnergyValue result = UnitEnergy.Resolve(new UnitEnergyInput(
            "Swimming", 3600, new UnitEnergyPerson(80, null, null, null), new UnitEnergyCardio(null, null, 5, [], null)));

        Assert.AreEqual(200m, result.EnergyKcal);
        Assert.AreEqual(UnitEnergyMethods.Met, result.Method);
    }

    [TestMethod]
    public void UnknownStoredMethodIsEstimatedAgain()
    {
        UnitEnergyValue result = UnitEnergy.Resolve(new UnitEnergyInput(
            UnitEnergy.StrengthKind, 3600, new UnitEnergyPerson(80, null, null, null),
            Current: new UnitEnergyValue(500, "guess", null)));

        Assert.AreEqual(200m, result.EnergyKcal);
        Assert.AreEqual(UnitEnergyMethods.Met, result.Method);
    }

    [TestMethod]
    public void MethodListKnowsEstimatesAndMeasuredValues()
    {
        Assert.IsTrue(UnitEnergyMethods.IsKnown(UnitEnergyMethods.Watch));
        Assert.IsFalse(UnitEnergyMethods.IsKnown("guess"));
        Assert.IsFalse(UnitEnergyMethods.IsKnown(null));
        Assert.IsTrue(UnitEnergyMethods.IsEstimate(UnitEnergyMethods.Speed));
        Assert.IsFalse(UnitEnergyMethods.IsEstimate(UnitEnergyMethods.Imported));
    }

    [TestMethod]
    public void EveryKnownMethodIsEitherMeasuredOrAnEstimate()
    {
        foreach (string method in UnitEnergyMethods.Known)
        {
            Assert.AreNotEqual(
                UnitEnergyMethods.IsMeasured(method), UnitEnergyMethods.IsEstimate(method), method);
        }
    }

    private static UnitEnergyInput Input(JsonElement input)
    {
        string kind = input.GetProperty("kind").GetString()!;
        var person = new UnitEnergyPerson(
            OptionalDouble(input, "weightKg"),
            OptionalText(input.GetProperty("sex")) switch
            {
                "male" => ProfileSex.Male,
                "female" => ProfileSex.Female,
                _ => null,
            },
            OptionalInt(input, "ageYears"),
            OptionalDouble(input, "heightCm"));
        UnitEnergyCardio? cardio = kind == UnitEnergy.StrengthKind && input.GetProperty("heartRate").ValueKind == JsonValueKind.Null
            ? null
            : Cardio(input);
        JsonElement current = input.GetProperty("current");
        UnitEnergyValue? stored = current.ValueKind == JsonValueKind.Null
            ? null
            : new UnitEnergyValue(
                OptionalDecimal(current, "energyKcal"), OptionalText(current.GetProperty("energyMethod")), null);
        return new UnitEnergyInput(kind, input.GetProperty("activeSeconds").GetDouble(), person, cardio, stored);
    }

    private static UnitEnergyCardio Cardio(JsonElement input)
    {
        JsonElement heartRate = input.GetProperty("heartRate");
        int interval = 5;
        var series = new List<int>();
        if (heartRate.ValueKind == JsonValueKind.Object)
        {
            interval = heartRate.GetProperty("sampleIntervalSeconds").GetInt32();
            foreach (JsonElement run in heartRate.GetProperty("runs").EnumerateArray())
            {
                series.AddRange(Enumerable.Repeat(run[0].GetInt32(), run[1].GetInt32()));
            }
        }
        CardioPauseValues[] pauses = input.GetProperty("pauses").EnumerateArray()
            .Select(pause => new CardioPauseValues(
                pause.GetProperty("startOffsetSeconds").GetInt32(), pause.GetProperty("endOffsetSeconds").GetInt32()))
            .ToArray();
        return new UnitEnergyCardio(
            OptionalDouble(input, "averagePowerWatts"), OptionalDouble(input, "distanceKm"), interval, series, pauses,
            OptionalDouble(input, "inclinePercent"));
    }

    private static double? OptionalDouble(JsonElement item, string name) =>
        item.TryGetProperty(name, out JsonElement value) && value.ValueKind == JsonValueKind.Number ? value.GetDouble() : null;

    private static string? OptionalText(JsonElement value) =>
        value.ValueKind == JsonValueKind.String ? value.GetString() : null;

    private static void AssertOptionalDecimal(JsonElement expected, decimal? actual, string label) =>
        Assert.AreEqual(expected.ValueKind == JsonValueKind.Null ? null : expected.GetDecimal(), actual, label);
}
