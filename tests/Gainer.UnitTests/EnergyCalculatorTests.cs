using System.Text.Json;
using System.Text.Json.Nodes;
using Gainer.Core.Nutrition;
using static Gainer.UnitTests.ContractFixture;

namespace Gainer.UnitTests;

/// <summary>The energy calculator computes as in the app (contracts/fixtures/energy-calculator.json).</summary>
[TestClass]
public sealed class EnergyCalculatorTests
{
    private const string FileName = "energy-calculator.json";

    private static readonly string[] BirthDateField = ["birthDate"];
    private static readonly string[] SessionsField = ["sessions"];
    private static readonly string[] ObservedField = ["observed"];
    private static readonly string[] NumberFields = ["heightCm", "weightKg", "bodyFatPercent", "sessions", "proteinGPerKg"];

    public static IEnumerable<object[]> Names => CaseNames(FileName);

    [TestMethod]
    [DynamicData(nameof(Names))]
    public void FixtureCaseMatchesCalculation(string caseName)
    {
        JsonElement item = Case(FileName, caseName);
        EnergyCalculatorInput input = ToInput(item.GetProperty("input"));
        EnergyObservedInput? observed = ToObserved(item);

        if (item.TryGetProperty("expectedError", out JsonElement error))
        {
            EnergyCalculationException exception =
                Assert.ThrowsExactly<EnergyCalculationException>(() => EnergyCalculator.Calculate(input, observed));
            Assert.AreEqual(error.GetProperty("code").GetString(), exception.Code);
            Assert.AreSequenceEqual(
                error.GetProperty("fields").EnumerateArray().Select(field => field.GetString()!).ToArray(),
                exception.Fields.ToArray());
            int? maxCustomRatePercent = error.TryGetProperty("maxCustomRatePercent", out JsonElement max)
                ? max.GetInt32()
                : null;
            Assert.AreEqual(maxCustomRatePercent, exception.MaxCustomRatePercent);
            return;
        }

        EnergyDerivation derivation = EnergyCalculator.Calculate(input, observed);
        JsonElement expected = item.GetProperty("expected");
        JsonNode actual = JsonSerializer.SerializeToNode(derivation, EnergyCalculator.JsonOptions)!;
        AssertJsonMatches(caseName, expected, actual);
        AssertSameFieldOrder(caseName, expected, actual);
        string reason = EnergyCalculator.ReasonText(derivation);
        Assert.AreEqual(item.GetProperty("reasonText").GetString(), reason);
        Assert.IsLessThan(500, reason.Length);
    }

    [TestMethod]
    public void SerializedDerivationHasTheFieldsInTheAgreedOrder()
    {
        EnergyDerivation derivation = EnergyCalculator.Calculate(
            ToInput(Case(FileName, "genau-kraft-aufbau").GetProperty("input")));

        string json = JsonSerializer.Serialize(derivation, EnergyCalculator.JsonOptions);
        using JsonDocument document = JsonDocument.Parse(json);

        Assert.AreEqual("algorithmVersion,inputs,results,warnings,sources", FieldNames(document.RootElement));
        Assert.AreEqual(
            "sex,ageYears,heightCm,weightKg,bodyFatPercent,mode,dailyActivityLevel,palLevel,sessions,goal,rate,proteinGPerKg",
            FieldNames(document.RootElement.GetProperty("inputs")));
        Assert.AreEqual(
            "bmrKcal,comparisons,factor,restTdeeKcal,sportKcalPerDay,sessionNetKcal,tdeeKcal,formulaTdeeKcal,tdeeSource,"
            + "ratePercent,adjustmentKcal,restDayKcal,trainingDayKcal,proteinG,fatG,restDayCarbsG,trainingDayCarbsG",
            FieldNames(document.RootElement.GetProperty("results")));
    }

    [TestMethod]
    public void StoredDerivationCanBeReadAgain()
    {
        EnergyDerivation derivation = EnergyCalculator.Calculate(
            ToInput(Case(FileName, "genau-gemischt-diaet").GetProperty("input")));
        string json = JsonSerializer.Serialize(derivation, EnergyCalculator.JsonOptions);

        EnergyDerivation restored = JsonSerializer.Deserialize<EnergyDerivation>(json, EnergyCalculator.JsonOptions)!;

        Assert.AreEqual(json, JsonSerializer.Serialize(restored, EnergyCalculator.JsonOptions));
    }

    [TestMethod]
    public void BlendedDerivationHasTheFieldsInTheAgreedOrderAndCanBeReadAgain()
    {
        JsonElement item = Case(FileName, "gemischt-genau-aufbau");
        EnergyDerivation derivation = EnergyCalculator.Calculate(ToInput(item.GetProperty("input")), ToObserved(item));
        string json = JsonSerializer.Serialize(derivation, EnergyCalculator.JsonOptions);
        using JsonDocument document = JsonDocument.Parse(json);

        Assert.AreEqual(
            "algorithmVersion,inputs,formulaResults,results,warnings,sources,observed", FieldNames(document.RootElement));
        Assert.AreEqual(
            "algorithmVersion,windowFrom,windowThrough,completeDays,weighIns,observedTdeeKcal,observedWeight,"
            + "formulaTdeeKcal,blendedTdeeKcal",
            FieldNames(document.RootElement.GetProperty("observed")));
        EnergyDerivation restored = JsonSerializer.Deserialize<EnergyDerivation>(json, EnergyCalculator.JsonOptions)!;
        Assert.AreEqual(json, JsonSerializer.Serialize(restored, EnergyCalculator.JsonOptions));
    }

    [TestMethod]
    [DataRow(double.NaN, 0.5)]
    [DataRow(double.PositiveInfinity, 0.5)]
    [DataRow(-1.0, 0.5)]
    [DataRow(20000.5, 0.5)]
    [DataRow(2500.0, double.NaN)]
    [DataRow(2500.0, -0.01)]
    [DataRow(2500.0, double.PositiveInfinity)]
    public void InvalidObservedValuesAreNamed(double kilocalories, double weight)
    {
        EnergyObservedInput observed = Observed(kilocalories, weight);

        EnergyCalculationException exception =
            Assert.ThrowsExactly<EnergyCalculationException>(() => EnergyCalculator.Calculate(ValidInput(), observed));

        Assert.AreEqual(EnergyCalculationErrors.InvalidInput, exception.Code);
        Assert.AreSequenceEqual(ObservedField, exception.Fields.ToArray());
    }

    [TestMethod]
    public void TheInputIsCheckedBeforeTheObservedValue()
    {
        EnergyCalculationException exception = Assert.ThrowsExactly<EnergyCalculationException>(
            () => EnergyCalculator.Calculate(ValidInput() with { BirthDate = null }, Observed(0, 2)));

        Assert.AreSequenceEqual(BirthDateField, exception.Fields.ToArray());
    }

    [TestMethod]
    public void TheLimitsOfTheObservedValueAreValid()
    {
        EnergyDerivation derivation = EnergyCalculator.Calculate(ValidInput(), Observed(20000, 0));

        Assert.AreEqual("blended", derivation.Results.TdeeSource);
        Assert.AreEqual(derivation.FormulaResults!.TdeeKcal, derivation.Results.TdeeKcal);
    }

    [TestMethod]
    [DataRow(0, 0.0)]
    [DataRow(14, 0.0)]
    [DataRow(21, 0.4)]
    [DataRow(28, 0.8)]
    [DataRow(40, 0.8)]
    public void ObservedWeightFollowsTheCompleteDays(int completeDays, double weight) =>
        Assert.AreEqual(weight, Gainer.Core.Insights.EnergyExpenditure.ObservedWeightFor(completeDays), 1e-15);

    [TestMethod]
    public void MetTableMatchesTheFixture()
    {
        using JsonDocument fixture = JsonDocument.Parse(
            File.ReadAllText(Path.Combine(AppContext.BaseDirectory, "Fixtures", FileName)));
        JsonProperty[] expected = fixture.RootElement.GetProperty("met").EnumerateObject().ToArray();

        Assert.HasCount(expected.Length, EnergyActivityKinds.Met);
        foreach (JsonProperty kind in expected)
        {
            double[] values = kind.Value.EnumerateArray().Select(value => value.GetDouble()).ToArray();
            EnergyMet met = EnergyActivityKinds.Met[kind.Name];
            double[] actual =
            [
                met.For(EnergyIntensity.Light), met.For(EnergyIntensity.Moderate), met.For(EnergyIntensity.High),
            ];
            Assert.AreSequenceEqual(values, actual);
        }
    }

    [TestMethod]
    [DataRow("2026-11-29", false)]
    [DataRow("2026-11-30", true)]
    public void AgeCountsFromTheBirthdayOn(string onDate, bool adult)
    {
        EnergyCalculatorInput input = ValidInput() with
        {
            BirthDate = new DateOnly(2008, 11, 30),
            OnDate = DateOnly.Parse(onDate, System.Globalization.CultureInfo.InvariantCulture),
        };

        if (adult)
        {
            Assert.AreEqual(18, EnergyCalculator.Calculate(input).Inputs.AgeYears);
            return;
        }

        Assert.AreEqual(
            EnergyCalculationErrors.AgeBelow18,
            Assert.ThrowsExactly<EnergyCalculationException>(() => EnergyCalculator.Calculate(input)).Code);
    }

    [TestMethod]
    public void MissingBirthDateIsNamed()
    {
        EnergyCalculationException exception = Assert.ThrowsExactly<EnergyCalculationException>(
            () => EnergyCalculator.Calculate(ValidInput() with { BirthDate = null }));

        Assert.AreEqual(EnergyCalculationErrors.MissingInput, exception.Code);
        Assert.AreSequenceEqual(BirthDateField, exception.Fields.ToArray());
    }

    [TestMethod]
    [DataRow(double.NaN)]
    [DataRow(double.PositiveInfinity)]
    [DataRow(double.NegativeInfinity)]
    public void NonFiniteNumbersAreInvalid(double value)
    {
        EnergyCalculatorInput input = DetailedInput(Strength(value)) with
        {
            HeightCm = value,
            WeightKg = value,
            BodyFatPercent = value,
            ProteinGPerKg = value,
        };

        EnergyCalculationException exception =
            Assert.ThrowsExactly<EnergyCalculationException>(() => EnergyCalculator.Calculate(input));

        Assert.AreEqual(EnergyCalculationErrors.InvalidInput, exception.Code);
        Assert.AreSequenceEqual(NumberFields, exception.Fields.ToArray());
    }

    [TestMethod]
    [DataRow(1e-12, EnergyIntensity.High)]
    [DataRow(1.0, (EnergyIntensity)42)]
    public void AlmostZeroFrequencyAndUndefinedIntensityAreInvalid(double perWeek, EnergyIntensity intensity)
    {
        EnergyCalculatorInput input = DetailedInput(Strength(perWeek) with { Intensity = intensity });

        EnergyCalculationException exception =
            Assert.ThrowsExactly<EnergyCalculationException>(() => EnergyCalculator.Calculate(input));

        Assert.AreEqual(EnergyCalculationErrors.InvalidInput, exception.Code);
        Assert.AreSequenceEqual(SessionsField, exception.Fields.ToArray());
    }

    [TestMethod]
    public void EveryFrequencyWithTwoDecimalsIsValid()
    {
        for (int hundredths = 0; hundredths <= 2100; hundredths++)
        {
            EnergyDerivation derivation = EnergyCalculator.Calculate(DetailedInput(Strength(hundredths / 100.0)));

            Assert.HasCount(hundredths == 0 ? 0 : 1, derivation.Inputs.Sessions);
        }
    }

    [TestMethod]
    public void SessionsWithoutFrequencyAddNothing()
    {
        EnergyDerivation derivation = EnergyCalculator.Calculate(
            DetailedInput(new EnergySession(EnergyActivityKinds.Walking, 0, 60, EnergyIntensity.Light)));

        Assert.AreEqual(0, derivation.Results.SportKcalPerDay);
        Assert.AreEqual(0, derivation.Results.SessionNetKcal);
        Assert.AreEqual(derivation.Results.RestDayKcal, derivation.Results.TrainingDayKcal);
    }

    [TestMethod]
    public void QuickModeIgnoresSessions()
    {
        EnergyDerivation derivation = EnergyCalculator.Calculate(
            ValidInput() with { Sessions = [new EnergySession("unknown", 1, 60, EnergyIntensity.High)] });

        Assert.IsEmpty(derivation.Inputs.Sessions);
    }

    [TestMethod]
    public void UnknownIntensityIsRejected() =>
        Assert.ThrowsExactly<ArgumentOutOfRangeException>(
            () => EnergyActivityKinds.Met[EnergyActivityKinds.Running].For((EnergyIntensity)42));

    [TestMethod]
    public void NullSessionsAreInvalidNotACrash()
    {
        // A JSON caller (MCP) can send a null list, a null entry or a session without a kind.
        EnergyCalculatorInput detailed = DetailedInput(Strength(1));
        EnergyCalculatorInput[] inputs =
        [
            detailed with { Sessions = null! },
            detailed with { Sessions = [null!] },
            DetailedInput(Strength(1) with { Kind = null! }),
        ];

        foreach (EnergyCalculatorInput input in inputs)
        {
            EnergyCalculationException exception =
                Assert.ThrowsExactly<EnergyCalculationException>(() => EnergyCalculator.Calculate(input));

            Assert.AreEqual(EnergyCalculationErrors.InvalidInput, exception.Code);
            Assert.AreSequenceEqual(SessionsField, exception.Fields.ToArray());
        }
    }

    [TestMethod]
    public void UndefinedEnumValuesAreInvalid()
    {
        (EnergyCalculatorInput Input, string Field)[] cases =
        [
            (ValidInput() with { Sex = (EnergySex)7 }, "sex"),
            (ValidInput() with { Mode = (EnergyMode)7 }, "mode"),
            (ValidInput() with { PalLevel = (EnergyPalLevel)7 }, "palLevel"),
            (DetailedInput(Strength(1)) with { DailyActivityLevel = (EnergyDailyActivityLevel)7 }, "dailyActivityLevel"),
            (ValidInput() with { Goal = (EnergyGoal)7 }, "goal"),
            (ValidInput() with { Goal = EnergyGoal.Gain, Rate = (EnergyRate)7 }, "rate"),
        ];

        foreach ((EnergyCalculatorInput input, string field) in cases)
        {
            EnergyCalculationException exception =
                Assert.ThrowsExactly<EnergyCalculationException>(() => EnergyCalculator.Calculate(input));

            Assert.AreEqual(EnergyCalculationErrors.InvalidInput, exception.Code);
            Assert.AreSequenceEqual(new[] { field }, exception.Fields.ToArray());
        }
    }

    [TestMethod]
    public void UnusedUndefinedEnumValuesAreIgnored()
    {
        // Like missing values, a value the mode or goal does not use is not checked.
        EnergyDerivation derivation = EnergyCalculator.Calculate(ValidInput() with { Rate = (EnergyRate)7 });

        Assert.IsNull(derivation.Inputs.Rate);
    }

    private static EnergyCalculatorInput ValidInput() => new()
    {
        Sex = EnergySex.Male,
        BirthDate = new DateOnly(1996, 1, 15),
        OnDate = new DateOnly(2026, 11, 30),
        HeightCm = 180,
        WeightKg = 80,
        Mode = EnergyMode.Quick,
        PalLevel = EnergyPalLevel.Moderate,
        Goal = EnergyGoal.Maintain,
    };

    private static EnergyObservedInput Observed(double kilocalories, double weight) => new()
    {
        WindowFrom = "2026-11-02",
        WindowThrough = "2026-11-29",
        CompleteDays = 26,
        WeighIns = 24,
        ObservedTdeeKcal = kilocalories,
        ObservedWeight = weight,
    };

    private static EnergySession Strength(double perWeek) =>
        new(EnergyActivityKinds.Strength, perWeek, 60, EnergyIntensity.High);

    private static EnergyCalculatorInput DetailedInput(EnergySession session) => ValidInput() with
    {
        Mode = EnergyMode.Detailed,
        DailyActivityLevel = EnergyDailyActivityLevel.Light,
        Sessions = [session],
    };

    /// <summary>A calculator input of a fixture, also used by <see cref="EnergyDerivationRecordTests"/>.</summary>
    internal static EnergyCalculatorInput ToInput(JsonElement input) => new()
    {
        Sex = OptionalEnum<EnergySex>(input, "sex"),
        BirthDate = input.TryGetProperty("birthDate", out JsonElement birthDate) ? Date(birthDate) : null,
        OnDate = input.TryGetProperty("onDate", out JsonElement onDate) ? Date(onDate) : null,
        HeightCm = OptionalNumber(input, "heightCm"),
        WeightKg = OptionalNumber(input, "weightKg"),
        BodyFatPercent = OptionalNumber(input, "bodyFatPercent"),
        Mode = OptionalEnum<EnergyMode>(input, "mode"),
        PalLevel = OptionalEnum<EnergyPalLevel>(input, "palLevel"),
        DailyActivityLevel = OptionalEnum<EnergyDailyActivityLevel>(input, "dailyActivityLevel"),
        Sessions = input.TryGetProperty("sessions", out JsonElement sessions)
            ? sessions.Deserialize<EnergySession[]>(EnergyCalculator.JsonOptions)!
            : [],
        Goal = OptionalEnum<EnergyGoal>(input, "goal"),
        Rate = OptionalEnum<EnergyRate>(input, "rate"),
        CustomRatePercent = input.TryGetProperty("customRatePercent", out JsonElement custom) ? custom.GetInt32() : null,
        ProteinGPerKg = OptionalNumber(input, "proteinGPerKg") ?? new EnergyCalculatorInput().ProteinGPerKg,
    };

    /// <summary>The observed total expenditure of a fixture case (<c>observed</c>), otherwise null.</summary>
    internal static EnergyObservedInput? ToObserved(JsonElement item) =>
        item.TryGetProperty("observed", out JsonElement observed)
            ? new EnergyObservedInput
            {
                AlgorithmVersion = observed.GetProperty("algorithmVersion").GetString()!,
                WindowFrom = observed.GetProperty("windowFrom").GetString()!,
                WindowThrough = observed.GetProperty("windowThrough").GetString()!,
                CompleteDays = observed.GetProperty("completeDays").GetInt32(),
                WeighIns = observed.GetProperty("weighIns").GetInt32(),
                ObservedTdeeKcal = observed.GetProperty("observedTdeeKcal").GetDouble(),
                ObservedWeight = observed.GetProperty("observedWeight").GetDouble(),
            }
            : null;

    private static TEnum? OptionalEnum<TEnum>(JsonElement item, string name)
        where TEnum : struct, Enum =>
        item.TryGetProperty(name, out JsonElement value) ? value.Deserialize<TEnum>() : null;

    private static double? OptionalNumber(JsonElement item, string name) =>
        item.TryGetProperty(name, out JsonElement value) ? value.GetDouble() : null;

    private static string FieldNames(JsonElement item) => string.Join(',', item.EnumerateObject().Select(property => property.Name));

    /// <summary><see cref="ContractFixture.AssertJsonMatches"/> ignores the order, so it is checked apart.</summary>
    internal static void AssertSameFieldOrder(string path, JsonElement expected, JsonNode? actual)
    {
        if (expected.ValueKind == JsonValueKind.Array)
        {
            JsonElement[] items = expected.EnumerateArray().ToArray();
            for (int i = 0; i < items.Length; i++) AssertSameFieldOrder($"{path}[{i}]", items[i], actual![i]);
            return;
        }

        if (expected.ValueKind != JsonValueKind.Object) return;

        Assert.AreEqual(FieldNames(expected), string.Join(',', actual!.AsObject().Select(property => property.Key)), path);
        foreach (JsonProperty property in expected.EnumerateObject())
        {
            AssertSameFieldOrder($"{path}.{property.Name}", property.Value, actual[property.Name]);
        }
    }
}
