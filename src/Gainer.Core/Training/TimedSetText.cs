using System.Globalization;

namespace Gainer.Core.Training;

/// <summary>German texts of sets measured in time or distance: „32 kg · 40 m · 45 s“, from one minute „1:30 min“.</summary>
public static class TimedSetText
{
    private const int SecondsPerMinute = 60;

    public static string Duration(int seconds) => seconds < SecondsPerMinute
        ? string.Create(CultureInfo.InvariantCulture, $"{seconds} s")
        : string.Create(CultureInfo.InvariantCulture, $"{seconds / SecondsPerMinute}:{seconds % SecondsPerMinute:00} min");

    public static string Distance(int meters) => string.Create(CultureInfo.InvariantCulture, $"{meters} m");

    /// <summary>The values a set has, weight first; null without duration and distance.</summary>
    public static string? Values(string? weight, int? distanceMeters, int? durationSeconds)
    {
        if (distanceMeters is null && durationSeconds is null) return null;
        string?[] parts =
        [
            weight,
            distanceMeters is { } meters ? Distance(meters) : null,
            durationSeconds is { } seconds ? Duration(seconds) : null,
        ];
        return string.Join(" · ", parts.OfType<string>());
    }
}
