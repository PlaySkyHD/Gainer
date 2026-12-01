namespace Gainer.Core.Training;

/// <summary>
/// Read-only catalog entry for stretching, mobility and foam rolling. The catalog is static and shipped with
/// the server; it is separate from the strength catalog, so volume, statistics and alternatives never see it.
/// </summary>
public sealed class MobilityExercise
{
    public Guid Id { get; init; }

    public string Name { get; init; } = string.Empty;

    /// <summary>English name of the dataset entry, used for search.</summary>
    public string? EnglishName { get; init; }

    public string Instructions { get; init; } = string.Empty;

    public MobilityExerciseKind Kind { get; init; }

    /// <summary>Body region keys from <see cref="MuscleRegions"/> that the entry targets; used for filtering only.</summary>
    public string[] Regions { get; init; } = [];

    /// <summary>German equipment name as in the strength catalog, or "none".</summary>
    public string Equipment { get; init; } = MobilityExerciseKinds.NoEquipment;

    /// <summary>Whether the entry is done once per side, e.g. a one-sided stretch.</summary>
    public bool PerSide { get; init; }

    public int DefaultDurationSeconds { get; init; }

    public string CatalogVersion { get; init; } = string.Empty;
}

/// <summary>The kind of a <see cref="MobilityExercise"/>.</summary>
public enum MobilityExerciseKind
{
    Stretch,
    Mobility,
    FoamRoll,
}

/// <summary>Maps mobility kinds to their persisted, case-insensitive storage values.</summary>
public static class MobilityExerciseKinds
{
    public const string NoEquipment = "none";

    public static string ToStorageValue(MobilityExerciseKind value) => value switch
    {
        MobilityExerciseKind.Stretch => "stretch",
        MobilityExerciseKind.Mobility => "mobility",
        MobilityExerciseKind.FoamRoll => "foamRoll",
        _ => throw new ArgumentOutOfRangeException(nameof(value), value, "Unknown mobility kind."),
    };

    /// <summary>Parses a storage value; unknown values are rejected instead of falling back to a default.</summary>
    public static MobilityExerciseKind Parse(string? value) =>
        TryParse(value, out MobilityExerciseKind kind)
            ? kind
            : throw new ArgumentException("The mobility kind is unknown.", nameof(value));

    public static bool TryParse(string? value, out MobilityExerciseKind kind)
    {
        foreach (MobilityExerciseKind candidate in Enum.GetValues<MobilityExerciseKind>())
        {
            if (string.Equals(value?.Trim(), ToStorageValue(candidate), StringComparison.OrdinalIgnoreCase))
            {
                kind = candidate;
                return true;
            }
        }

        kind = default;
        return false;
    }
}
