using System.Globalization;
using Gainer.Core.Profile;
using ModelContextProtocol;

namespace Gainer.Api.Mcp;

/// <summary>Arguments, confirmation key and German summary of <c>set_profile</c>.</summary>
internal static class ProfileWrites
{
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

    /// <summary>Binds the confirmation to the profile version and to every changed value.</summary>
    public static string Operation(long version, UserProfileFields changed, UserProfileValues requested) =>
        string.Join('|', UserProfileFieldRules.All
            .Where(flag => changed.HasFlag(flag))
            .Select(flag => $"{flag}={Text(UserProfileFieldRules.Value(requested, flag))}")
            .Prepend(version.ToString(CultureInfo.InvariantCulture)));

    public static string Question(UserProfileFields changed, UserProfileValues current, UserProfileValues requested) =>
        "Persönliche Daten ändern: " + string.Join(", ", UserProfileFieldRules.All
            .Where(flag => changed.HasFlag(flag))
            .Select(flag => $"{Label(flag)} {Text(UserProfileFieldRules.Value(current, flag))} → " +
                Text(UserProfileFieldRules.Value(requested, flag)))) + "?";

    private static string Label(UserProfileFields flag) => flag switch
    {
        UserProfileFields.BirthDate => "Geburtsdatum",
        UserProfileFields.HeightCm => "Größe",
        UserProfileFields.Sex => "Geschlecht",
        UserProfileFields.MaxHeartRateBpm => "Maximale Herzfrequenz",
        UserProfileFields.RestingHeartRateBpm => "Ruhepuls",
        _ => "Gewichtseinheit",
    };

    /// <summary>A value as the app shows it; heart rates are the only whole numbers of the profile.</summary>
    private static string Text(object? value) => value switch
    {
        DateOnly date => McpWrites.Date(date),
        decimal height => $"{McpWrites.Number(height)} cm",
        ProfileSex sex => sex == ProfileSex.Male ? "männlich" : "weiblich",
        ProfileWeightUnit unit => unit == ProfileWeightUnit.Kg ? "kg" : "lb",
        int bpm => $"{bpm.ToString(CultureInfo.InvariantCulture)} bpm",
        _ => "leer",
    };
}
