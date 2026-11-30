namespace Gainer.Core.Insights;

/// <summary>Selects an exercise by ID or by name; exactly one of both is expected.</summary>
public sealed record ExerciseSelector(Guid? ExerciseId, string? Name);

/// <summary>
/// Outcome of a lookup: the exercise, or none with the <paramref name="Candidates"/> that made the name ambiguous
/// (empty when nothing matched).
/// </summary>
public sealed record ExerciseLookup(CatalogExerciseInput? Exercise, IReadOnlyList<CatalogExerciseInput> Candidates)
{
    public static ExerciseLookup NotFound { get; } = new(null, []);

    public bool IsAmbiguous => Exercise is null && Candidates.Count > 1;
}

/// <summary>
/// Finds an exercise in the user's catalog (base and own exercises, archived included). Names compare after
/// trimming, ignoring case. Order: an exact name among active exercises; else an exact name among archived ones,
/// only when unique; else a part of the name among active exercises. Several exact matches resolve to the user's own
/// exercise when exactly one of them is custom (a base exercise may share its name); otherwise several matches at one
/// step are ambiguous. Ambiguous candidates list own exercises first, then by name.
/// </summary>
public static class ExerciseNameResolver
{
    /// <summary>Longest accepted name; exercise names are limited to the same length.</summary>
    public const int MaximumNameLength = 160;

    public static ExerciseLookup Resolve(ExerciseCatalogIndex catalog, ExerciseSelector selector)
    {
        ArgumentNullException.ThrowIfNull(catalog);
        ArgumentNullException.ThrowIfNull(selector);
        if (selector.ExerciseId is { } id)
        {
            return catalog.Find(id) is { } exercise ? new ExerciseLookup(exercise, []) : ExerciseLookup.NotFound;
        }

        string name = (selector.Name ?? string.Empty).Trim();
        if (name.Length == 0) return ExerciseLookup.NotFound;
        CatalogExerciseInput[] exact = catalog.Items
            .Where(item => string.Equals(item.Name.Trim(), name, StringComparison.OrdinalIgnoreCase))
            .ToArray();
        CatalogExerciseInput[] active = exact.Where(item => !item.IsArchived).ToArray();
        if (active.Length > 0) return PickExact(active);
        if (exact.Length > 0) return PickExact(exact);
        return Pick(catalog.Items
            .Where(item => !item.IsArchived && item.Name.Contains(name, StringComparison.OrdinalIgnoreCase))
            .ToArray());
    }

    /// <summary>Name with origin and ID for an ambiguity message, e.g. "Latzug (eigene, archiviert, ID …)".</summary>
    public static string Describe(CatalogExerciseInput exercise)
    {
        ArgumentNullException.ThrowIfNull(exercise);
        string origin = exercise.IsCustom ? "eigene" : "Katalog";
        string archived = exercise.IsArchived ? ", archiviert" : string.Empty;
        return $"{exercise.Name} ({origin}{archived}, ID {exercise.ExerciseId})";
    }

    private static ExerciseLookup PickExact(CatalogExerciseInput[] matches)
    {
        CatalogExerciseInput[] own = matches.Where(item => item.IsCustom).ToArray();
        return matches.Length > 1 && own.Length == 1 ? new ExerciseLookup(own[0], []) : Pick(matches);
    }

    private static ExerciseLookup Pick(CatalogExerciseInput[] matches) => matches.Length == 1
        ? new ExerciseLookup(matches[0], [])
        : new ExerciseLookup(null, matches.OrderByDescending(item => item.IsCustom)
            .ThenBy(item => item.Name, StringComparer.Ordinal)
            .ThenBy(item => item.ExerciseId.ToString(), StringComparer.Ordinal)
            .ToList());
}
