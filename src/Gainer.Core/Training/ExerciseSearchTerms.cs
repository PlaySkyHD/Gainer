namespace Gainer.Core.Training;

/// <summary>
/// Splits an exercise search into words. Each word must appear in the German or English name. A word ending in "s"
/// with at least four letters also matches without it, so "Squats" finds "Squat" and "Curls" finds "Curl".
/// </summary>
public static class ExerciseSearchTerms
{
    private const int MinimumPluralLength = 4;

    /// <summary>
    /// Words of <paramref name="search"/>, split at whitespace, each with its variants: the word itself and, for a
    /// plural, the word without the trailing "s". The last variant is the shortest.
    /// </summary>
    public static IReadOnlyList<IReadOnlyList<string>> Words(string? search)
    {
        if (string.IsNullOrWhiteSpace(search)) return [];
        return search
            .Split((char[]?)null, StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries)
            .Distinct(StringComparer.OrdinalIgnoreCase)
            .Select(Variants)
            .ToList();
    }

    private static IReadOnlyList<string> Variants(string word) =>
        word.Length >= MinimumPluralLength && word[^1] is 's' or 'S' ? [word, word[..^1]] : [word];
}
