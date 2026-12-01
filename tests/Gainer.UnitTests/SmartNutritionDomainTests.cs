using System.Text.Encodings.Web;
using System.Text.Json;
using Gainer.Core.Nutrition;

namespace Gainer.UnitTests;

[TestClass]
public sealed class SmartNutritionDomainTests
{
    private static readonly string[] ExpectedPortionErrorFields = ["Name", "StandardPortion"];

    // Sorted ordinally, because the tests compare the sorted error keys.
    private static readonly string[] CalculationMetadataFields = ["AlgorithmVersion", "BodyGoalId", "Derivation", "Reason"];
    private static readonly string[] CalculationTextFields = ["AlgorithmVersion", "Reason"];
    private static readonly JsonSerializerOptions CompactRelaxedJson =
        new() { WriteIndented = false, Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping };
    private static readonly JsonSerializerOptions IndentedRelaxedJson =
        new() { WriteIndented = true, Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping };

    [TestMethod]
    public void ReusableMealDraftNormalizesAndOrdersComponents()
    {
        ReusableMealComponentDraft second = ReusableMealComponentDraft.Create(
            Guid.NewGuid(), 1, " Hähnchen ", 150m,
            new NutritionPer100Grams(165m, 31m, 0m, 3.6m));
        ReusableMealComponentDraft first = ReusableMealComponentDraft.Create(
            Guid.NewGuid(), 0, " Reis ", 200m,
            new NutritionPer100Grams(130m, 2.7m, 28m, 0.3m));

        ReusableMealDraft draft = ReusableMealDraft.Create(" Bowl ", " Meal prep ", 1m, [second, first]);

        Assert.AreEqual("Bowl", draft.Name);
        Assert.AreEqual("Meal prep", draft.Description);
        Assert.AreSequenceEqual(new[] { first.ComponentId, second.ComponentId }, draft.Components.Select(item => item.ComponentId).ToArray());
    }

    [TestMethod]
    public void ReusableMealDraftNormalizesPreparationNotesAndKeepsLineBreaks()
    {
        ReusableMealComponentDraft component = ReusableMealComponentDraft.Create(
            Guid.NewGuid(), 0, "Reis", 100m, new NutritionPer100Grams(130m, 2m, 28m, 0m));

        Assert.AreEqual(
            "190 °C\n26 Min.",
            ReusableMealDraft.Create("Bowl", null, 1m, [component], "  190 °C\n26 Min.  ").PreparationNotes);
        Assert.IsNull(ReusableMealDraft.Create("Bowl", null, 1m, [component], " \n\t ").PreparationNotes);
        Assert.IsNull(ReusableMealDraft.Create("Bowl", null, 1m, [component]).PreparationNotes);
    }

    [TestMethod]
    public void ReusableMealDraftAcceptsPreparationNotesUpToTheLimitAndRejectsMore()
    {
        ReusableMealComponentDraft component = ReusableMealComponentDraft.Create(
            Guid.NewGuid(), 0, "Reis", 100m, new NutritionPer100Grams(130m, 2m, 28m, 0m));
        int limit = NutritionLimits.MaxReusableMealPreparationNotesLength;

        Assert.AreEqual(4000, limit);
        Assert.AreEqual(limit, ReusableMealDraft.Create("Bowl", null, 1m, [component], new string('x', limit)).PreparationNotes!.Length);
        // Surrounding whitespace does not count towards the limit.
        Assert.AreEqual(limit, ReusableMealDraft.Create("Bowl", null, 1m, [component], " " + new string('x', limit) + " ").PreparationNotes!.Length);

        NutritionValidationException invalid = Assert.Throws<NutritionValidationException>(() =>
            ReusableMealDraft.Create("Bowl", null, 1m, [component], new string('x', limit + 1)));
        Assert.IsTrue(invalid.Errors.ContainsKey("PreparationNotes"));
    }

    [TestMethod]
    public void ReusableMealDraftRejectsDuplicatePositionsAndEmptyComponents()
    {
        ReusableMealComponentDraft component = ReusableMealComponentDraft.Create(
            Guid.NewGuid(), 0, "Reis", 100m,
            new NutritionPer100Grams(130m, 2m, 28m, 0m));

        NutritionValidationException empty = Assert.Throws<NutritionValidationException>(() =>
            ReusableMealDraft.Create("Bowl", null, 1m, []));
        Assert.IsTrue(empty.Errors.ContainsKey("Components"));

        NutritionValidationException duplicate = Assert.Throws<NutritionValidationException>(() =>
            ReusableMealDraft.Create("Bowl", null, 1m, [component, component with { ComponentId = Guid.NewGuid() }]));
        Assert.IsTrue(duplicate.Errors.ContainsKey("Components"));
    }

    [TestMethod]
    [DataRow("0.5", "100", "15", "20", "5")]
    [DataRow("2", "400", "60", "80", "20")]
    public void ScaleTotalsUsesDeterministicAwayFromZeroRounding(
        string factorText,
        string kcalText,
        string proteinText,
        string carbsText,
        string fatText)
    {
        decimal factor = decimal.Parse(factorText, System.Globalization.CultureInfo.InvariantCulture);
        NutritionTotals result = NutritionCalculator.Scale(
            new NutritionTotals(200m, 30m, 40m, 10m), factor);

        Assert.AreEqual(decimal.Parse(kcalText, System.Globalization.CultureInfo.InvariantCulture), result.Kilocalories);
        Assert.AreEqual(decimal.Parse(proteinText, System.Globalization.CultureInfo.InvariantCulture), result.ProteinGrams);
        Assert.AreEqual(decimal.Parse(carbsText, System.Globalization.CultureInfo.InvariantCulture), result.CarbohydrateGrams);
        Assert.AreEqual(decimal.Parse(fatText, System.Globalization.CultureInfo.InvariantCulture), result.FatGrams);
    }

    [TestMethod]
    public void MacroEnergyAndMismatchFollowFourFourNineRule()
    {
        decimal energy = NutritionCalculator.CalculateMacroEnergy(180m, 250m, 80m);

        Assert.AreEqual(2440m, energy);
        Assert.IsFalse(NutritionCalculator.HasMacroEnergyMismatch(2500m, 180m, 250m, 80m));
        Assert.IsTrue(NutritionCalculator.HasMacroEnergyMismatch(3000m, 180m, 250m, 80m));
    }

    [TestMethod]
    public void SaltTargetDefaultsToSixGramsAndIsValidated()
    {
        NutritionTargetVersionDraft standard = NutritionTargetVersionDraft.CreateInGrams(new NutritionTargetPhase(Guid.NewGuid(), "Ziel", NutritionGoalCategory.Custom, new DateOnly(2026, 10, 1)), new NutritionMacroTargets(2500m, 180m, 260m, 80m));
        Assert.IsNull(standard.SaltGrams);
        Assert.AreEqual(6m, standard.EffectiveSaltGrams);

        NutritionTargetVersionDraft custom = NutritionTargetVersionDraft.CreateInPercent(new NutritionTargetPhase(Guid.NewGuid(), "Ziel", NutritionGoalCategory.Custom, new DateOnly(2026, 10, 1)), 2000m, 30m, 40m, 30m, new NutritionTargetOptions(SaltGrams: 5m));
        Assert.AreEqual(5m, custom.EffectiveSaltGrams);

        foreach (decimal invalid in new[] { 0m, -1m, 101m })
        {
            NutritionValidationException error = Assert.Throws<NutritionValidationException>(() =>
                NutritionTargetVersionDraft.CreateInGrams(new NutritionTargetPhase(Guid.NewGuid(), "Ziel", NutritionGoalCategory.Custom, new DateOnly(2026, 10, 1)), new NutritionMacroTargets(2500m, 180m, 260m, 80m), new NutritionTargetOptions(SaltGrams: invalid)));
            Assert.IsTrue(error.Errors.ContainsKey("SaltGrams"));
        }
    }

    [TestMethod]
    public void FiberTargetDefaultsToThirtyGramsAndIsValidated()
    {
        NutritionTargetVersionDraft standard = NutritionTargetVersionDraft.CreateInGrams(new NutritionTargetPhase(Guid.NewGuid(), "Ziel", NutritionGoalCategory.Custom, new DateOnly(2026, 10, 1)), new NutritionMacroTargets(2500m, 180m, 260m, 80m));
        Assert.IsNull(standard.FiberGrams);
        Assert.AreEqual(30m, standard.EffectiveFiberGrams);

        NutritionTargetVersionDraft custom = NutritionTargetVersionDraft.CreateInPercent(new NutritionTargetPhase(Guid.NewGuid(), "Ziel", NutritionGoalCategory.Custom, new DateOnly(2026, 10, 1)), 2000m, 30m, 40m, 30m, new NutritionTargetOptions(FiberGrams: 25m));
        Assert.AreEqual(25m, custom.EffectiveFiberGrams);

        foreach (decimal invalid in new[] { 0m, -1m, 101m })
        {
            NutritionValidationException error = Assert.Throws<NutritionValidationException>(() =>
                NutritionTargetVersionDraft.CreateInGrams(new NutritionTargetPhase(Guid.NewGuid(), "Ziel", NutritionGoalCategory.Custom, new DateOnly(2026, 10, 1)), new NutritionMacroTargets(2500m, 180m, 260m, 80m), new NutritionTargetOptions(FiberGrams: invalid)));
            Assert.IsTrue(error.Errors.ContainsKey("FiberGrams"));
        }
    }

    [TestMethod]
    public void ReusableMealComponentsScaleFiberAndRejectInvalidFiber()
    {
        ReusableMealComponentDraft beans = ReusableMealComponentDraft.Create(
            Guid.NewGuid(), 0, "Kidneybohnen", 200m, new NutritionPer100Grams(110m, 7m, 15m, 1m, FiberGrams: 6m));
        Assert.AreEqual(12m, beans.Totals.FiberGrams);

        NutritionValidationException error = Assert.Throws<NutritionValidationException>(() =>
            ReusableMealComponentDraft.Create(
                Guid.NewGuid(), 0, "Kidneybohnen", 200m, new NutritionPer100Grams(110m, 7m, 15m, 1m, FiberGrams: 101m)));
        Assert.IsTrue(error.Errors.ContainsKey("FiberGramsPer100Grams"));
    }

    [TestMethod]
    public void TargetScheduleSortsVersionsAndFindsEffectiveVersion()
    {
        NutritionTargetVersionDraft later = NutritionTargetVersionDraft.CreateInGrams(new NutritionTargetPhase(Guid.NewGuid(), "Maintenance", NutritionGoalCategory.Maintenance, new DateOnly(2026, 9, 1)), new NutritionMacroTargets(2700m, 190m, 300m, 80m));
        NutritionTargetVersionDraft earlier = NutritionTargetVersionDraft.CreateInGrams(new NutritionTargetPhase(Guid.NewGuid(), "Sommer Cut", NutritionGoalCategory.Cut, new DateOnly(2026, 8, 1), new DateOnly(2026, 8, 31)), new NutritionMacroTargets(2500m, 180m, 260m, 80m));

        NutritionTargetScheduleDraft schedule = NutritionTargetScheduleDraft.Create([later, earlier]);

        Assert.AreSequenceEqual(new[] { earlier.TargetVersionId, later.TargetVersionId }, schedule.Versions.Select(item => item.TargetVersionId).ToArray());
        Assert.AreEqual(earlier.TargetVersionId, schedule.GetEffective(new DateOnly(2026, 8, 31))?.TargetVersionId);
        Assert.AreEqual(later.TargetVersionId, schedule.GetEffective(new DateOnly(2026, 9, 2))?.TargetVersionId);
        Assert.IsNull(schedule.GetEffective(new DateOnly(2026, 7, 31)));
    }

    [TestMethod]
    public void PercentageTargetDerivesCanonicalGramValuesWithFourFourNineRounding()
    {
        NutritionTargetVersionDraft target = NutritionTargetVersionDraft.CreateInPercent(new NutritionTargetPhase(Guid.NewGuid(), "Sommer Cut", NutritionGoalCategory.Cut, new DateOnly(2026, 8, 1), new DateOnly(2026, 10, 31)), 2000m, 30m, 40m, 30m);

        Assert.AreEqual(NutritionTargetInputMode.Percent, target.InputMode);
        Assert.AreEqual(150m, target.ProteinGrams);
        Assert.AreEqual(200m, target.CarbohydrateGrams);
        Assert.AreEqual(66.67m, target.FatGrams);
        Assert.AreEqual(30m, target.ProteinPercent);
        Assert.AreEqual(2000.03m, target.MacroEnergyKilocalories);
        Assert.IsFalse(target.RequiresEnergyMismatchConfirmation);
    }

    [TestMethod]
    public void TargetScheduleRejectsOverlapsAndAllowsGaps()
    {
        NutritionTargetVersionDraft august = NutritionTargetVersionDraft.CreateInGrams(new NutritionTargetPhase(Guid.NewGuid(), "Cut", NutritionGoalCategory.Cut, new DateOnly(2026, 8, 1), new DateOnly(2026, 8, 31)), new NutritionMacroTargets(2500m, 180m, 260m, 80m));
        NutritionTargetVersionDraft overlapping = NutritionTargetVersionDraft.CreateInGrams(new NutritionTargetPhase(Guid.NewGuid(), "Maintenance", NutritionGoalCategory.Maintenance, new DateOnly(2026, 8, 31)), new NutritionMacroTargets(2700m, 190m, 300m, 80m));

        NutritionValidationException conflict = Assert.Throws<NutritionValidationException>(() =>
            NutritionTargetScheduleDraft.Create([august, overlapping]));
        Assert.IsTrue(conflict.Errors.ContainsKey("Versions"));

        NutritionTargetVersionDraft september = overlapping with { EffectiveFrom = new DateOnly(2026, 9, 2) };
        NutritionTargetScheduleDraft schedule = NutritionTargetScheduleDraft.Create([august, september]);
        Assert.IsNull(schedule.GetEffective(new DateOnly(2026, 9, 1)));
    }

    [TestMethod]
    public void PercentageTargetsRequirePositiveDistributionThatTotalsOneHundred()
    {
        NutritionValidationException invalid = Assert.Throws<NutritionValidationException>(() =>
            NutritionTargetVersionDraft.CreateInPercent(new NutritionTargetPhase(Guid.NewGuid(), "Cut", NutritionGoalCategory.Cut, new DateOnly(2026, 8, 1)), 2000m, 30m, 35m, 30m));

        Assert.IsTrue(invalid.Errors.ContainsKey("MacroDistribution"));
    }

    [TestMethod]
    public void CalculatedTargetsKeepTheirMetadata()
    {
        Guid goalId = Guid.NewGuid();
        NutritionTargetVersionDraft calculated = CreateTarget(new NutritionTargetOptions(
            NutritionTargetOrigin.Calculated, " kcal-calc-v1 ", " Defizit für Ziel Diät ", BodyGoalId: goalId, Derivation: Derivation()));

        Assert.AreEqual(NutritionTargetOrigin.Calculated, calculated.Origin);
        Assert.AreEqual("kcal-calc-v1", calculated.AlgorithmVersion);
        Assert.AreEqual("Defizit für Ziel Diät", calculated.Reason);
        Assert.AreEqual(goalId, calculated.BodyGoalId);
        Assert.IsTrue(JsonElement.DeepEquals(Derivation(), calculated.Derivation!.Value));

        NutritionTargetVersionDraft withoutGoal = CreateTarget(new NutritionTargetOptions(
            NutritionTargetOrigin.Calculated, "kcal-calc-v1", "Erhaltung", Derivation: Derivation()));
        Assert.IsNull(withoutGoal.BodyGoalId);
    }

    [TestMethod]
    public void CalculatedTargetsRequireAlgorithmVersionReasonAndDerivation()
    {
        NutritionValidationException missing = Assert.Throws<NutritionValidationException>(() =>
            CreateTarget(new NutritionTargetOptions(NutritionTargetOrigin.Calculated, " ", null, BodyGoalId: Guid.Empty)));
        Assert.AreSequenceEqual(CalculationMetadataFields, SortedKeys(missing));

        NutritionValidationException tooLong = Assert.Throws<NutritionValidationException>(() =>
            CreateTarget(new NutritionTargetOptions(
                NutritionTargetOrigin.Calculated, new string('v', 81), new string('r', 501), Derivation: Derivation())));
        Assert.AreSequenceEqual(CalculationTextFields, SortedKeys(tooLong));

        NutritionTargetVersionDraft longest = CreateTarget(new NutritionTargetOptions(
            NutritionTargetOrigin.Calculated, new string('v', 80), new string('r', 500), Derivation: Derivation()));
        Assert.AreEqual(500, longest.Reason!.Length);
    }

    [TestMethod]
    public void ManualTargetsRejectCalculationMetadata()
    {
        NutritionValidationException manual = Assert.Throws<NutritionValidationException>(() =>
            CreateTarget(new NutritionTargetOptions(
                NutritionTargetOrigin.Manual, "kcal-calc-v1", "Begründung", BodyGoalId: Guid.NewGuid(), Derivation: Derivation())));
        Assert.AreSequenceEqual(CalculationMetadataFields, SortedKeys(manual));

        NutritionValidationException unknown = Assert.Throws<NutritionValidationException>(() =>
            CreateTarget(new NutritionTargetOptions((NutritionTargetOrigin)99)));
        Assert.IsTrue(unknown.Errors.ContainsKey("Origin"));

        NutritionTargetVersionDraft plain = CreateTarget(new NutritionTargetOptions());
        Assert.IsNull(plain.BodyGoalId);
        Assert.IsNull(plain.Derivation);
    }

    [TestMethod]
    public void DerivationMustBeAnObjectOfAtMostEightKilobytesAsCompactJson()
    {
        foreach (string json in new[] { "[1,2]", "\"Text\"", "2587" })
        {
            NutritionValidationException notObject = Assert.Throws<NutritionValidationException>(() =>
                CreateTarget(Calculated(JsonSerializer.Deserialize<JsonElement>(json))));
            Assert.IsTrue(notObject.Errors.ContainsKey("Derivation"), json);
        }

        // {"x":"…"} has 8 bytes around the text; whitespace in the raw text does not count.
        Assert.IsNotNull(CreateTarget(Calculated(Text(new string('a', 8184), indented: true))).Derivation);
        Assert.Throws<NutritionValidationException>(() => CreateTarget(Calculated(Text(new string('a', 8185), indented: false))));

        // Umlauts count with their two UTF-8 bytes, not as escaped ä.
        Assert.IsNotNull(CreateTarget(Calculated(Text(new string('ä', 4092), indented: false))).Derivation);
        NutritionValidationException tooLarge = Assert.Throws<NutritionValidationException>(() =>
            CreateTarget(Calculated(Text(new string('ä', 4093), indented: false))));
        Assert.IsTrue(tooLarge.Errors.ContainsKey("Derivation"));
    }

    /// <summary>
    /// The same limits as in the app, which counts utf8.encode(jsonEncode(derivation)); see nutrition_test.dart.
    /// {"x":"…"} has 8 bytes around the text, so the text may take 8184 bytes.
    /// </summary>
    [TestMethod]
    [DataRow("\U0001F600", 2046, DisplayName = "Emoji: 4 bytes")]
    [DataRow("ä", 4092, DisplayName = "Umlaut: 2 bytes")]
    [DataRow("\x2028", 2728, DisplayName = "Line separator: 3 bytes")]
    [DataRow("\x00a0", 4092, DisplayName = "No-break space: 2 bytes")]
    [DataRow("\u007f", 8184, DisplayName = "Delete: 1 byte")]
    [DataRow("\"", 4092, DisplayName = "Quote: 2 bytes")]
    [DataRow("\\", 4092, DisplayName = "Backslash: 2 bytes")]
    [DataRow("\b", 4092, DisplayName = "Backspace: 2 bytes")]
    [DataRow("\t", 4092, DisplayName = "Tab: 2 bytes")]
    [DataRow("\n", 4092, DisplayName = "Line feed: 2 bytes")]
    [DataRow("\f", 4092, DisplayName = "Form feed: 2 bytes")]
    [DataRow("\r", 4092, DisplayName = "Carriage return: 2 bytes")]
    [DataRow("\u0001", 1364, DisplayName = "Other control character: 6 bytes")]
    public void DerivationSizeCountsCharactersLikeDartsJsonEncode(string unit, int fitting)
    {
        string text = string.Concat(Enumerable.Repeat(unit, fitting));

        Assert.IsNotNull(CreateTarget(Calculated(JsonSerializer.SerializeToElement(new { x = text }))).Derivation);
        NutritionValidationException tooLarge = Assert.Throws<NutritionValidationException>(() =>
            CreateTarget(Calculated(JsonSerializer.SerializeToElement(new { x = text + unit }))));
        Assert.IsTrue(tooLarge.Errors.ContainsKey("Derivation"));
    }

    [TestMethod]
    public void DerivationSizeCountsKeysStructureAndTheRawTextOfNumbers()
    {
        // Escaped and literal spelling of the same emoji count the same: the unescaped value counts.
        // Built from parts, so the source cannot silently turn into the literal character.
        const string escapedEmoji = @"\" + "uD83D" + @"\" + "uDE00";
        AssertDerivationLimit(filler => $$"""{"x":"{{string.Concat(Enumerable.Repeat(escapedEmoji, 2045))}}{{filler}}"}""", 4);

        // Nesting, separators and literals: 35 bytes around the filler, whitespace does not count.
        AssertDerivationLimit(filler => $$"""{ "a" : [ 1 , true , false , null , {} ] , "x" : "{{filler}}" }""", 8157);

        // A number counts with the text the client sent.
        AssertDerivationLimit(filler => $$"""{"n":1e-7,"x":"{{filler}}"}""", 8175);
        AssertDerivationLimit(filler => $$"""{"n":0.0000001,"x":"{{filler}}"}""", 8170);

        // Keys count like strings: {"😀…":1} has 6 bytes around the key.
        AssertDerivationLimit(filler => $$"""{"{{string.Concat(Enumerable.Repeat("\U0001F600", 2046))}}{{filler}}":1}""", 2);
    }

    [TestMethod]
    public void RestoreAcceptsAStoredDerivationThatIsLargerThanTheWriteLimit()
    {
        // jsonb rewrites 1e-7 as 0.0000001, so a derivation that fitted when it was written can come back larger.
        JsonElement reformatted = JsonSerializer.Deserialize<JsonElement>($$"""{"n":0.0000001,"x":"{{new string('a', 8175)}}"}""");

        NutritionTargetVersionDraft restored = NutritionTargetVersionDraft.Restore(
            new NutritionTargetPhase(Guid.NewGuid(), "Berechnet", NutritionGoalCategory.Cut, new DateOnly(2026, 8, 1)),
            NutritionTargetInputMode.Grams,
            new NutritionMacroTargets(2500m, 180m, 260m, 80m),
            Calculated(reformatted));

        Assert.IsTrue(JsonElement.DeepEquals(reformatted, restored.Derivation!.Value));
    }

    private static void AssertDerivationLimit(Func<string, string> json, int fillerLength)
    {
        string fitting = json(new string('a', fillerLength));
        Assert.IsNotNull(CreateTarget(Calculated(JsonSerializer.Deserialize<JsonElement>(fitting))).Derivation);
        NutritionValidationException tooLarge = Assert.Throws<NutritionValidationException>(() =>
            CreateTarget(Calculated(JsonSerializer.Deserialize<JsonElement>(json(new string('a', fillerLength + 1))))));
        Assert.IsTrue(tooLarge.Errors.ContainsKey("Derivation"));
    }

    private static NutritionTargetVersionDraft CreateTarget(NutritionTargetOptions options) =>
        NutritionTargetVersionDraft.Create(Guid.NewGuid(), new DateOnly(2026, 8, 1), new NutritionMacroTargets(2500m, 180m, 260m, 80m), options);

    private static NutritionTargetOptions Calculated(JsonElement derivation) =>
        new(NutritionTargetOrigin.Calculated, "kcal-calc-v1", "Erhaltung", Derivation: derivation);

    private static JsonElement Derivation() => JsonSerializer.Deserialize<JsonElement>(
        """{"algorithmVersion":"kcal-calc-v1","inputs":{},"results":{"tdeeKcal":2587}}""");

    private static JsonElement Text(string value, bool indented) =>
        JsonSerializer.Deserialize<JsonElement>(JsonSerializer.Serialize(
            new { x = value },
            indented ? IndentedRelaxedJson : CompactRelaxedJson));

    private static string[] SortedKeys(NutritionValidationException exception) =>
        [.. exception.Errors.Keys.Order(StringComparer.Ordinal)];

    [TestMethod]
    public void TargetScheduleRejectsDuplicateEffectiveDatesAndOutOfRangeValues()
    {
        NutritionTargetVersionDraft version = NutritionTargetVersionDraft.Create(Guid.NewGuid(), new DateOnly(2026, 8, 1), new NutritionMacroTargets(2500m, 180m, 260m, 80m));

        NutritionValidationException duplicate = Assert.Throws<NutritionValidationException>(() =>
            NutritionTargetScheduleDraft.Create([version, version with { TargetVersionId = Guid.NewGuid() }]));
        Assert.IsTrue(duplicate.Errors.ContainsKey("Versions"));

        NutritionValidationException tooHigh = Assert.Throws<NutritionValidationException>(() =>
            NutritionTargetVersionDraft.Create(Guid.NewGuid(), new DateOnly(2026, 8, 1), new NutritionMacroTargets(NutritionLimits.MaxDailyKilocalories + 1m, 180m, 260m, 80m)));
        Assert.IsTrue(tooHigh.Errors.ContainsKey("Kilocalories"));

        NutritionValidationException empty = Assert.Throws<NutritionValidationException>(() =>
            NutritionTargetScheduleDraft.Create([]));
        Assert.IsTrue(empty.Errors.ContainsKey("Versions"));

        NutritionValidationException invalidRange = Assert.Throws<NutritionValidationException>(() =>
            NutritionTargetVersionDraft.CreateInGrams(new NutritionTargetPhase(Guid.NewGuid(), "Cut", NutritionGoalCategory.Cut, new DateOnly(2026, 9, 1), new DateOnly(2026, 8, 31)), new NutritionMacroTargets(2500m, 180m, 260m, 80m)));
        Assert.IsTrue(invalidRange.Errors.ContainsKey("EffectiveUntil"));
    }

    [TestMethod]
    public void MealEstimateDraftPreservesMissingMacrosAndUncertainty()
    {
        MealEstimateComponentDraft component = MealEstimateComponentDraft.Create(
            "Sauce", 50m, new MealEstimateNutrients(120m, CarbohydrateGrams: 8m),
            MealEstimateConfidence.Low, ["fat could not be estimated"]);

        MealEstimateDraft draft = MealEstimateDraft.Create(
            [component], "openai", "schema-v1", DateTime.UnixEpoch);

        Assert.HasCount(1, draft.Components);
        Assert.IsNull(draft.Components[0].ProteinGrams);
        Assert.IsNull(draft.Components[0].FatGrams);
        Assert.AreEqual(MealEstimateConfidence.Low, draft.Components[0].Confidence);
        Assert.Contains("fat could not be estimated", draft.Components[0].DataGaps.ToArray());
    }

    [TestMethod]
    public void MealEstimateDraftRejectsEmptyOrOversizedResults()
    {
        NutritionValidationException empty = Assert.Throws<NutritionValidationException>(() =>
            MealEstimateDraft.Create([], "openai", "schema-v1", DateTime.UnixEpoch));
        Assert.IsTrue(empty.Errors.ContainsKey("Components"));

        MealEstimateComponentDraft component = MealEstimateComponentDraft.Create(
            "Food", 100m, new MealEstimateNutrients(100m), MealEstimateConfidence.Medium, []);
        NutritionValidationException oversized = Assert.Throws<NutritionValidationException>(() =>
            MealEstimateDraft.Create(
                Enumerable.Repeat(component, NutritionLimits.MaxEstimateComponents + 1),
                "openai", "schema-v1", DateTime.UnixEpoch));
        Assert.IsTrue(oversized.Errors.ContainsKey("Components"));
    }

    [TestMethod]
    public void BoundaryLimitsAcceptMaximumsAndRejectValuesBeyondThem()
    {
        string maxName = new('x', NutritionLimits.MaxReusableMealNameLength);
        ReusableMealComponentDraft component = ReusableMealComponentDraft.Create(
            Guid.NewGuid(), 0, "Food", NutritionLimits.MaxAmountGrams,
            new NutritionPer100Grams(NutritionLimits.MaxKilocaloriesPer100Grams, null, null, null));

        ReusableMealDraft valid = ReusableMealDraft.Create(maxName, null, NutritionLimits.MaxPortionFactor, [component]);
        Assert.AreEqual(maxName, valid.Name);

        NutritionValidationException invalid = Assert.Throws<NutritionValidationException>(() =>
            ReusableMealDraft.Create(maxName + "x", null, NutritionLimits.MaxPortionFactor + 0.01m, [component]));
        CollectionAssert.IsSubsetOf(ExpectedPortionErrorFields, invalid.Errors.Keys.ToArray());
    }
}
