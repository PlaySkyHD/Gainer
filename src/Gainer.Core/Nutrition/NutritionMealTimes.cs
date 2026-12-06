using System.Globalization;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace Gainer.Core.Nutrition;

/// <summary>
/// The local time of a nutrition entry: the default per meal and the wire format "HH:mm". The app mirrors the table.
/// </summary>
public static class NutritionMealTimes
{
    public const string WireFormat = "HH:mm";

    /// <summary>The time an entry gets when nobody chose one: migrated entries, templates, older apps.</summary>
    public static TimeOnly Default(MealType meal) => meal switch
    {
        MealType.Breakfast => new TimeOnly(8, 0),
        MealType.Lunch => new TimeOnly(12, 0),
        MealType.Dinner => new TimeOnly(19, 0),
        MealType.Snacks => new TimeOnly(15, 0),
        _ => throw new ArgumentOutOfRangeException(nameof(meal), meal, "Meal is invalid."),
    };

    /// <summary>True for a time of whole minutes, the only precision an entry stores.</summary>
    public static bool IsWholeMinute(TimeOnly time) => time.Ticks % TimeSpan.TicksPerMinute == 0;

    public static string Format(TimeOnly time) => time.ToString(WireFormat, CultureInfo.InvariantCulture);

    /// <summary>Parses "HH:mm" (also "H:mm"); null for anything else.</summary>
    public static TimeOnly? Parse(string? value) =>
        TimeOnly.TryParseExact(value?.Trim(), ["HH:mm", "H:mm"], CultureInfo.InvariantCulture, DateTimeStyles.None, out TimeOnly time)
            ? time
            : null;
}

/// <summary>Writes and reads an entry time as "HH:mm" in sync snapshots and payloads.</summary>
public sealed class NutritionTimeJsonConverter : JsonConverter<TimeOnly>
{
    public override TimeOnly Read(ref Utf8JsonReader reader, Type typeToConvert, JsonSerializerOptions options) =>
        NutritionMealTimes.Parse(reader.GetString()) ?? throw new JsonException("The time must be HH:mm.");

    public override void Write(Utf8JsonWriter writer, TimeOnly value, JsonSerializerOptions options)
    {
        ArgumentNullException.ThrowIfNull(writer);
        writer.WriteStringValue(NutritionMealTimes.Format(value));
    }
}
