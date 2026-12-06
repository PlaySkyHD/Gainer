using System.Globalization;
using Gainer.Core.Nutrition;
using Gainer.Core.Profile;
using ModelContextProtocol;

namespace Gainer.Api.Mcp;

/// <summary>Arguments, confirmation key and German summary of <c>set_profile</c>.</summary>
internal static class ProfileWrites
{
    /// <summary>The caffeine settings of the arguments; the bedtime must be "HH:mm".</summary>
    public static CaffeineSettingsValues? Caffeine(decimal? halfLifeHours, string? bedtime, int? toleranceMilligrams) =>
        CaffeineSettingsValues.From(
            halfLifeHours,
            bedtime is null
                ? null
                : NutritionMealTimes.Parse(bedtime) ?? throw new McpException("caffeineBedtime must be a local time like 23:00."),
            toleranceMilligrams);

    /// <summary>The fields named in <paramref name="clear"/>; a field cannot be given and cleared at once.</summary>
    public static UserProfileFields Cleared(UserProfileValues requested, IReadOnlyList<string>? clear)
    {
        UserProfileFields cleared = UserProfileFields.None;
        foreach (string name in clear ?? [])
        {
            cleared |= UserProfileFieldRules.TryParse(name, out UserProfileFields flag)
                ? flag
                : throw new McpException($"Unknown field to clear: {name}.");
        }

        UserProfileFields given = UserProfileFieldRules.Present(requested);
        if ((given & cleared) != UserProfileFields.None)
        {
            throw new McpException("A field cannot be set and cleared at once.");
        }

        return (given | cleared) != UserProfileFields.None
            ? cleared
            : throw new McpException("Give at least one value or a field to clear.");
    }

    /// <summary>
    /// Fails at once when a requested value is outside its limits, before any confirmation is asked for; the birth
    /// date bound is the one of the save.
    /// </summary>
    public static void RequireValid(UserProfileValues requested, DateTime utcNow)
    {
        var errors = new Dictionary<string, string>(StringComparer.Ordinal);
        UserProfileValidation.Collect(requested, utcNow, errors);
        if (errors.Count > 0)
        {
            throw McpWrites.Invalid(errors);
        }
    }

    /// <summary>
    /// The fields <paramref name="named"/> changes: those with another value and those never set or cleared on purpose.
    /// Clearing an empty field without a marker changes no value, but saving it marks the field, so a later migration
    /// of values stored on a phone leaves it empty.
    /// </summary>
    public static UserProfileFields Changed(UserProfileFields named, UserProfileSnapshot? stored, UserProfileValues requested)
    {
        UserProfileValues current = stored?.Values ?? new UserProfileValues();
        UserProfileFields marked = (stored?.InitializedFields ?? []).Aggregate(UserProfileFields.None, (fields, name) =>
            UserProfileFieldRules.TryParse(name, out UserProfileFields flag) ? fields | flag : fields);
        return named & (UserProfileFieldRules.Differing(current, requested) | (UserProfileLimits.AllFields & ~marked));
    }

    /// <summary>Binds the confirmation to the profile version and to every changed value.</summary>
    public static string Operation(long version, UserProfileFields changed, UserProfileValues requested) =>
        string.Join('|', UserProfileFieldRules.All
            .Where(flag => changed.HasFlag(flag))
            .Select(flag => $"{flag}={Text(flag, UserProfileFieldRules.Value(requested, flag))}")
            .Prepend(version.ToString(CultureInfo.InvariantCulture)));

    public static string Question(UserProfileFields changed, UserProfileValues current, UserProfileValues requested) =>
        "Persönliche Daten ändern: " + string.Join(", ", UserProfileFieldRules.All
            .Where(flag => changed.HasFlag(flag))
            .Select(flag => $"{Label(flag)} {Text(flag, UserProfileFieldRules.Value(current, flag))} → " +
                Text(flag, UserProfileFieldRules.Value(requested, flag)))) + "?";

    private static string Label(UserProfileFields flag) => flag switch
    {
        UserProfileFields.BirthDate => "Geburtsdatum",
        UserProfileFields.HeightCm => "Größe",
        UserProfileFields.Sex => "Geschlecht",
        UserProfileFields.MaxHeartRateBpm => "Maximale Herzfrequenz",
        UserProfileFields.RestingHeartRateBpm => "Ruhepuls",
        UserProfileFields.CaffeineHalfLifeHours => "Koffein-Halbwertszeit",
        UserProfileFields.CaffeineBedtime => "Schlafenszeit",
        UserProfileFields.CaffeineToleranceMilligrams => "Koffein-Toleranz",
        _ => "Gewichtseinheit",
    };

    /// <summary>A value of <paramref name="flag"/> as the app shows it.</summary>
    private static string Text(UserProfileFields flag, object? value) => value switch
    {
        DateOnly date => McpWrites.Date(date),
        decimal hours when flag == UserProfileFields.CaffeineHalfLifeHours => $"{McpWrites.Number(hours)} h",
        decimal height => $"{McpWrites.Number(height)} cm",
        TimeOnly time => NutritionMealTimes.Format(time),
        ProfileSex sex => sex == ProfileSex.Male ? "männlich" : "weiblich",
        ProfileWeightUnit unit => unit == ProfileWeightUnit.Kg ? "kg" : "lb",
        int milligrams when flag == UserProfileFields.CaffeineToleranceMilligrams =>
            $"{milligrams.ToString(CultureInfo.InvariantCulture)} mg",
        int bpm => $"{bpm.ToString(CultureInfo.InvariantCulture)} bpm",
        _ => "leer",
    };
}
