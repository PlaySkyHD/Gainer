using System.Text.Json;
using Gainer.Core.Training;
using static Gainer.UnitTests.ContractFixture;

namespace Gainer.UnitTests;

/// <summary>Cardio templates follow the app's rules (contracts/fixtures/cardio-templates.json).</summary>
[TestClass]
public sealed class CardioTemplatesFixtureTests
{
    private const string FileName = "cardio-templates.json";
    private static readonly JsonSerializerOptions Web = new(JsonSerializerDefaults.Web);

    public static IEnumerable<object[]> Names => CaseNames(FileName);

    [TestMethod]
    [DynamicData(nameof(Names))]
    public void FixtureCaseMatchesRule(string caseName)
    {
        JsonElement item = Case(FileName, caseName);
        switch (item.GetProperty("kind").GetString())
        {
            case "validate":
                VerifyValidation(caseName, item);
                break;
            case "normalize":
                VerifyNormalization(caseName, item);
                break;
            case "sameContent":
                // Content equality decides only the app's one-time takeover; the server compares exact content.
                break;
            case "builtIn":
                VerifyBuiltIn(caseName, item);
                break;
            default:
                Assert.Fail($"{caseName}: unknown kind");
                break;
        }
    }

    [TestMethod]
    public void BuiltInsAreTheFixtureTemplatesInOrder()
    {
        string[] fixtureIds = Cases(FileName)
            .Where(item => item.GetProperty("kind").GetString() == "builtIn")
            .Select(item => item.GetProperty("templateId").GetString()!)
            .ToArray();
        Assert.AreSequenceEqual(fixtureIds, CardioTemplateBuiltIns.All.Select(template => template.Id).ToArray());
        Assert.IsTrue(CardioTemplateBuiltIns.IsBuiltIn(" BUILTIN-4X4 "));
        Assert.IsFalse(CardioTemplateBuiltIns.IsBuiltIn(Guid.NewGuid().ToString()));
        Assert.IsFalse(CardioTemplateBuiltIns.IsBuiltIn(null));
    }

    [TestMethod]
    public void TargetsWriteOnlyTheirOwnValues()
    {
        Assert.AreEqual("{\"type\":\"none\"}", JsonSerializer.Serialize(CardioTemplateTarget.None, Web));
        Assert.AreEqual("{\"type\":\"zone\",\"zone\":4}", JsonSerializer.Serialize(CardioTemplateTarget.ForZone(4), Web));
        Assert.AreEqual(
            "{\"type\":\"bpm\",\"lowBpm\":120,\"highBpm\":140}",
            JsonSerializer.Serialize(CardioTemplateTarget.ForBpm(120, 140), Web));
    }

    [TestMethod]
    public void MissingPhaseIsAnErrorOfThatPhase()
    {
        Dictionary<string, string> errors = CardioTemplateRules.Validate(
            "4×4", [new CardioTemplatePhase("Belastung", 240, CardioTemplateTarget.ForZone(4)), null]);
        Assert.AreEqual("phases[1]", errors.Keys.Single());
        Assert.IsTrue(CardioTemplateRules.Validate(null, null).ContainsKey("phases"));
    }

    [TestMethod]
    public void DraftComparesTrimmedNameExactly()
    {
        CardioTemplatePhase[] phases = [new("Belastung", 240, CardioTemplateTarget.ForZone(4))];
        CardioTemplateDraft draft = CardioTemplateDraft.Create(" 4×4 ", phases);
        Assert.IsTrue(draft.HasContent("4×4", phases));
        Assert.IsFalse(draft.HasContent("4X4", phases));
        Assert.IsFalse(draft.HasContent("4×4", [phases[0] with { DurationSeconds = 300 }]));
    }

    private static void VerifyValidation(string caseName, JsonElement item)
    {
        (string? name, IReadOnlyList<CardioTemplatePhase?>? phases) = Template(item.GetProperty("template"));
        string[] expected = item.GetProperty("errors").EnumerateArray().Select(value => value.GetString()!).ToArray();
        Dictionary<string, string> errors = CardioTemplateRules.Validate(name, phases);
        Assert.AreSequenceEqual(expected, errors.Keys.Order(StringComparer.Ordinal).ToArray(), SequenceOrder.InAnyOrder, caseName);
        if (expected.Length == 0)
        {
            Assert.IsNotNull(CardioTemplateDraft.Create(name, phases), caseName);
        }
        else
        {
            CardioTemplateValidationException exception = Assert.ThrowsExactly<CardioTemplateValidationException>(
                () => CardioTemplateDraft.Create(name, phases), caseName);
            Assert.AreSequenceEqual(expected, exception.Errors.Keys.ToArray(), SequenceOrder.InAnyOrder, caseName);
        }
    }

    private static void VerifyNormalization(string caseName, JsonElement item)
    {
        (string? name, IReadOnlyList<CardioTemplatePhase?>? phases) = Template(item.GetProperty("template"));
        (string? expectedName, IReadOnlyList<CardioTemplatePhase?>? expectedPhases) = Template(item.GetProperty("expected"));
        CardioTemplateDraft draft = CardioTemplateDraft.Create(name, phases);
        Assert.AreEqual(expectedName, draft.Name, caseName);
        Assert.AreSequenceEqual(expectedPhases!.ToArray(), draft.Phases.ToArray(), caseName);
    }

    private static void VerifyBuiltIn(string caseName, JsonElement item)
    {
        string id = item.GetProperty("templateId").GetString()!;
        (string Id, string Name, IReadOnlyList<CardioTemplatePhase> Phases) builtIn =
            CardioTemplateBuiltIns.All.Single(template => template.Id == id);
        (string? name, IReadOnlyList<CardioTemplatePhase?>? phases) = Template(item);
        Assert.AreEqual(name, builtIn.Name, caseName);
        Assert.AreSequenceEqual(phases!.ToArray(), builtIn.Phases.ToArray(), caseName);
        Assert.IsEmpty(CardioTemplateRules.Validate(builtIn.Name, builtIn.Phases), caseName);
    }

    private static (string? Name, IReadOnlyList<CardioTemplatePhase?>? Phases) Template(JsonElement template) => (
        template.GetProperty("name").GetString(),
        template.GetProperty("phases").Deserialize<CardioTemplatePhase?[]>(Web));
}
