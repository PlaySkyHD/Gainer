namespace Gainer.Core.Training;

/// <summary>
/// Body regions derived from an exercise's primary muscles. The app keeps the same mapping
/// (contracts/fixtures/muscle-regions.json); every known muscle belongs to exactly one region.
/// </summary>
public static class MuscleRegions
{
    public static IReadOnlyList<MuscleRegion> All { get; } =
    [
        new("chest", "Brust", ["chest"]),
        new("back", "Rücken", ["lats", "traps", "lowerBack"]),
        new("shoulders", "Schultern", ["frontDelts", "sideDelts", "rearDelts", "rotatorCuff"]),
        new("arms", "Arme", ["biceps", "triceps", "forearms"]),
        new("legs", "Beine", ["glutes", "quads", "hamstrings", "adductors", "calves"]),
        new("core", "Rumpf", ["abs", "obliques"]),
    ];

    private static readonly Dictionary<string, MuscleRegion> ByKey =
        All.ToDictionary(region => region.Key, StringComparer.Ordinal);

    private static readonly Dictionary<string, MuscleRegion> ByMuscle = All
        .SelectMany(region => region.Muscles.Select(muscle => (muscle, region)))
        .ToDictionary(item => item.muscle, item => item.region, StringComparer.Ordinal);

    /// <summary>The region with this key, or null when the key is unknown.</summary>
    public static MuscleRegion? Find(string? key) =>
        key is not null && ByKey.TryGetValue(key, out MuscleRegion? region) ? region : null;

    /// <summary>The region whose key matches ignoring case, e.g. "Arms" for arms; null when unknown.</summary>
    public static MuscleRegion? FindIgnoringCase(string? key) =>
        key is null ? null : All.FirstOrDefault(region => string.Equals(region.Key, key, StringComparison.OrdinalIgnoreCase));

    /// <summary>
    /// Region keys of the primary muscles, each once, in display order. Unknown muscle keys are ignored; an empty
    /// result means the exercise has no muscle assignment.
    /// </summary>
    public static IReadOnlyList<string> OfPrimary(IEnumerable<string> primaryMuscles)
    {
        ArgumentNullException.ThrowIfNull(primaryMuscles);
        HashSet<MuscleRegion> regions = primaryMuscles
            .Select(muscle => ByMuscle.GetValueOrDefault(muscle))
            .OfType<MuscleRegion>()
            .ToHashSet();
        return All.Where(regions.Contains).Select(region => region.Key).ToList();
    }
}

/// <summary>A body region with its German label and the muscle keys it covers.</summary>
public sealed record MuscleRegion(string Key, string Label, IReadOnlyList<string> Muscles);
