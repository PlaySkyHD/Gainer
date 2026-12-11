using System.Globalization;
using System.Text;
using System.Text.Json;
using CsCheck;
using Gainer.Core.Sync;

namespace Gainer.UnitTests;

[TestClass]
public sealed class CanonicalMutationHasherTests
{
    private const string KeyCharacters = "aAbz_9äé\"\\";
    private const string TextCharacters = "ab Zä€\"\\/\n";
    private static readonly Guid ClientId = Guid.Parse("11111111-1111-4111-8111-111111111111");
    private static readonly Guid ResourceId = Guid.Parse("22222222-2222-4222-8222-222222222222");

    /// <summary>A JSON payload: objects with unique keys, arrays and leaves, at most three levels deep.</summary>
    private static readonly Gen<ObjectValue> Payload = ObjectOf(Value(depth: 2));

    [TestMethod]
    public void GoldenVectorSortsKeysNormalizesDecimalsAndProducesStableSha256()
    {
        CanonicalMutationContent mutation = Mutation("{\"z\":\"last\",\"nested\":{\"b\":2.00,\"a\":-0.0},\"a\":1.2300}");
        string canonical = Encoding.UTF8.GetString(CanonicalMutationHasher.Serialize(mutation));
        Assert.AreEqual(
            "{\"clientId\":\"11111111-1111-4111-8111-111111111111\",\"clientSequence\":42,\"dependsOnMutationId\":null,\"operation\":\"updateCheckIn\",\"payload\":{\"a\":1.23,\"nested\":{\"a\":0,\"b\":2},\"z\":\"last\"},\"protocolVersion\":2,\"resources\":[{\"baseVersion\":3,\"resourceId\":\"22222222-2222-4222-8222-222222222222\",\"resourceType\":\"DailyCheckIn\"}]}",
            canonical);
        Assert.AreEqual("8b3af8545c8321d5ea39801942b572d1e47b911e0630e8026d9dc5bb51cb5cb3", CanonicalMutationHasher.HashHex(mutation));
    }

    [TestMethod]
    public void ArrayOrderChangesHashAndUnsafeNumbersAreRejected()
    {
        Assert.AreNotEqual(
            CanonicalMutationHasher.HashHex(Mutation("{\"values\":[1,2]}")),
            CanonicalMutationHasher.HashHex(Mutation("{\"values\":[2,1]}")));
        Assert.ThrowsExactly<InvalidOperationException>(() =>
            CanonicalMutationHasher.Hash(Mutation("{\"unsafe\":1e100}")));
    }

    /// <summary>
    /// Key order, number spelling (trailing zeros, exponent, -0) and string escapes do not change the canonical form,
    /// so a retried mutation from the app hashes the same however its JSON was written.
    /// </summary>
    [TestMethod]
    public void EquivalentSpellingsOfAPayloadHaveTheSameCanonicalForm() =>
        Gen.Select(Payload, Gen.Int, Gen.Int).Sample(
            (payload, firstSpelling, secondSpelling) =>
            {
                string first = Render(payload, new Random(firstSpelling));
                string second = Render(payload, new Random(secondSpelling));

                Assert.AreEqual(Canonical(first), Canonical(second), $"{first} / {second}");
            },
            iter: 200);

    [TestMethod]
    public void TheCanonicalFormIsAFixedPoint() =>
        Gen.Select(Payload, Gen.Int).Sample(
            (payload, spelling) =>
            {
                string canonical = Canonical(Render(payload, new Random(spelling)));
                using JsonDocument document = JsonDocument.Parse(canonical);

                Assert.AreEqual(canonical, Canonical(document.RootElement.GetProperty("payload").GetRawText()));
            },
            iter: 200);

    private static string Canonical(string payload) =>
        Encoding.UTF8.GetString(CanonicalMutationHasher.Serialize(Mutation(payload)));

    private static CanonicalMutationContent Mutation(string payload) => new(
        ProtocolVersion: 2,
        ClientId,
        ClientSequence: 42,
        Operation: "updateCheckIn",
        Resources: [new CanonicalResourceVersion("DailyCheckIn", ResourceId, 3)],
        DependsOnMutationId: null,
        Payload: JsonDocument.Parse(payload).RootElement.Clone());

    private static Gen<JsonValue> Value(int depth)
    {
        Gen<JsonValue> number = Gen.Select(
            Gen.Long[-10_000_000_000, 10_000_000_000], Gen.Int[0, 6], (units, scale) => (JsonValue)new NumberValue(units, scale));
        Gen<JsonValue> text = Text(TextCharacters, 0, 6).Select(value => (JsonValue)new TextValue(value));
        Gen<JsonValue> literal = Gen.OneOf("true", "false", "null").Select(value => (JsonValue)new LiteralValue(value));
        Gen<JsonValue> inner = depth == 0 ? number : Value(depth - 1);
        return Gen.Int[0, 7].SelectMany(choice => choice switch
        {
            < 3 => number,
            < 5 => text,
            5 => literal,
            6 when depth > 0 => ObjectOf(inner).Select(value => (JsonValue)value),
            7 when depth > 0 => inner.Array[0, 4].Select(items => (JsonValue)new ArrayValue(items)),
            _ => number,
        });
    }

    private static Gen<ObjectValue> ObjectOf(Gen<JsonValue> values) =>
        Text(KeyCharacters, 1, 3).Array[0, 5]
            .Select(keys => keys.Distinct(StringComparer.Ordinal).ToArray())
            .SelectMany(keys => values.Array[keys.Length].Select(items => new ObjectValue(keys, items)));

    private static Gen<string> Text(string characters, int minLength, int maxLength) =>
        Gen.Char[characters].Array[minLength, maxLength].Select(value => new string(value));

    /// <summary>One of many equivalent JSON spellings, chosen by <paramref name="choices"/>.</summary>
    private static string Render(JsonValue value, Random choices) => value switch
    {
        NumberValue number => Spell(number, choices),
        TextValue text => Quote(text.Text, choices),
        LiteralValue literal => literal.Literal,
        ObjectValue item => "{" + string.Join(",", Enumerable.Range(0, item.Keys.Length)
            .OrderBy(_ => choices.Next())
            .Select(index => Quote(item.Keys[index], choices) + ":" + Render(item.Values[index], choices))) + "}",
        ArrayValue array => "[" + string.Join(",", array.Items.Select(item => Render(item, choices))) + "]",
        _ => throw new ArgumentOutOfRangeException(nameof(value)),
    };

    private static string Spell(NumberValue number, Random choices)
    {
        decimal exact = number.Units / (decimal)Math.Pow(10, number.Scale);
        return choices.Next(4) switch
        {
            0 => exact.ToString(CultureInfo.InvariantCulture),
            1 => exact.ToString("F" + (number.Scale + 2), CultureInfo.InvariantCulture),
            2 => $"{number.Units}E-{number.Scale}",
            _ => number.Units == 0 ? "-0.0" : $"{number.Units}0E{-(number.Scale + 1)}",
        };
    }

    private static string Quote(string text, Random choices) => choices.Next(2) == 0
        ? JsonSerializer.Serialize(text)
        : "\"" + string.Concat(text.Select(character => $"\\u{(int)character:X4}")) + "\"";

    private abstract record JsonValue;

    private sealed record NumberValue(long Units, int Scale) : JsonValue;

    private sealed record TextValue(string Text) : JsonValue;

    private sealed record LiteralValue(string Literal) : JsonValue;

    private sealed record ObjectValue(string[] Keys, JsonValue[] Values) : JsonValue;

    private sealed record ArrayValue(JsonValue[] Items) : JsonValue;
}
