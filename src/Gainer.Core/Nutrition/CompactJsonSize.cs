using System.Text;
using System.Text.Json;

namespace Gainer.Core.Nutrition;

/// <summary>
/// UTF-8 bytes of a parsed JSON value as compact JSON, counted like the app counts
/// <c>utf8.encode(jsonEncode(value))</c>. No <c>JavaScriptEncoder</c> matches Dart: even the relaxed one
/// escapes emoji and some other characters. Strings count with their unescaped value, numbers with their raw text.
/// </summary>
internal static class CompactJsonSize
{
    public static long Of(JsonElement element) => element.ValueKind switch
    {
        JsonValueKind.Object => OfObject(element),
        JsonValueKind.Array => OfArray(element),
        JsonValueKind.String => OfString(element.GetString()!),
        // Numbers, true, false and null have no whitespace inside their raw text.
        _ => Encoding.UTF8.GetByteCount(element.GetRawText()),
    };

    private static long OfObject(JsonElement element)
    {
        long members = 0;
        int count = 0;
        foreach (JsonProperty property in element.EnumerateObject())
        {
            members += OfString(property.Name) + 1 + Of(property.Value); // 1 for the colon
            count++;
        }
        return Enclosed(members, count);
    }

    private static long OfArray(JsonElement element)
    {
        long items = 0;
        int count = 0;
        foreach (JsonElement item in element.EnumerateArray())
        {
            items += Of(item);
            count++;
        }
        return Enclosed(items, count);
    }

    /// <summary>Adds the two brackets or braces and the commas between the entries.</summary>
    private static long Enclosed(long content, int count) => content + 2 + Math.Max(0, count - 1);

    private static long OfString(string value)
    {
        long size = 2 + Encoding.UTF8.GetByteCount(value); // 2 for the quotes
        foreach (char character in value) size += EscapeOverhead(character);
        return size;
    }

    /// <summary>
    /// Extra bytes of the characters Dart escapes: the quote, the backslash and \b \t \n \f \r take two bytes,
    /// every other control character takes six (\u00XX). Everything else stays as it is.
    /// </summary>
    private static int EscapeOverhead(char character) => character switch
    {
        '"' or '\\' or '\b' or '\t' or '\n' or '\f' or '\r' => 1,
        < ' ' => 5,
        _ => 0,
    };
}
