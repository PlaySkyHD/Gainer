using Gainer.Core.Training;

namespace Gainer.Core.Insights;

/// <summary>
/// An exercise of the catalog or of the user, with its muscles. Unknown muscle keys and repetitions are dropped by
/// <see cref="ExerciseMuscles"/> as on the muscle map.
/// </summary>
public sealed record CatalogExerciseInput(
    Guid ExerciseId,
    string Name,
    ExerciseType ExerciseType,
    string? Equipment,
    bool IsCustom,
    bool IsArchived,
    IReadOnlyList<string> PrimaryMuscles,
    IReadOnlyList<string> SecondaryMuscles);

/// <summary>Known, distinct primary and secondary muscles of an exercise; a key in both lists counts as primary.</summary>
public sealed record ExerciseMuscles(IReadOnlyList<string> Primary, IReadOnlyList<string> Secondary)
{
    public static ExerciseMuscles Of(CatalogExerciseInput exercise)
    {
        ArgumentNullException.ThrowIfNull(exercise);
        string[] primary = exercise.PrimaryMuscles.Where(MuscleKeys.IsKnown).Distinct(StringComparer.Ordinal).ToArray();
        string[] secondary = exercise.SecondaryMuscles
            .Where(MuscleKeys.IsKnown)
            .Distinct(StringComparer.Ordinal)
            .Where(key => !primary.Contains(key, StringComparer.Ordinal))
            .ToArray();
        return new ExerciseMuscles(primary, secondary);
    }

    /// <summary>Primary muscles first, then secondary ones, each in the order of the exercise.</summary>
    public IEnumerable<(string Muscle, MuscleRole Role)> All =>
        Primary.Select(key => (key, MuscleRole.Primary)).Concat(Secondary.Select(key => (key, MuscleRole.Secondary)));
}

/// <summary>
/// A ranked alternative. <paramref name="SameEquipment"/> is null when the equipment of either exercise is unknown.
/// Muscle lists follow the order of <see cref="MuscleKeys.Known"/>.
/// </summary>
public sealed record ExerciseAlternative(
    Guid ExerciseId,
    string Name,
    ExerciseType ExerciseType,
    string? Equipment,
    bool? SameEquipment,
    bool IsCustom,
    int Score,
    IReadOnlyList<string> SharedPrimaryMuscles,
    IReadOnlyList<string> SharedOtherMuscles,
    IReadOnlyList<string> OtherPrimaryMuscles);

/// <summary>
/// A catalog with each exercise and its muscles derived once; the first entry of an ID wins. Pass it to every
/// ranking, cause and share calculation of one request instead of the raw list.
/// </summary>
public sealed class ExerciseCatalogIndex
{
    private readonly Dictionary<Guid, CatalogExerciseInput> byId;
    private readonly Dictionary<Guid, ExerciseMuscles> muscles;

    private ExerciseCatalogIndex(List<CatalogExerciseInput> items)
    {
        Items = items;
        byId = items.ToDictionary(item => item.ExerciseId);
        muscles = items.ToDictionary(item => item.ExerciseId, ExerciseMuscles.Of);
    }

    public IReadOnlyList<CatalogExerciseInput> Items { get; }

    public IReadOnlyDictionary<Guid, ExerciseMuscles> Muscles => muscles;

    public static ExerciseCatalogIndex Of(IEnumerable<CatalogExerciseInput> catalog)
    {
        ArgumentNullException.ThrowIfNull(catalog);
        var seen = new HashSet<Guid>();
        return new ExerciseCatalogIndex(catalog.Where(item => seen.Add(item.ExerciseId)).ToList());
    }

    public CatalogExerciseInput? Find(Guid exerciseId) => byId.GetValueOrDefault(exerciseId);

    /// <summary>Muscles of a catalog entry, derived for exercises outside the catalog.</summary>
    public ExerciseMuscles MusclesOf(CatalogExerciseInput exercise)
    {
        ArgumentNullException.ThrowIfNull(exercise);
        return muscles.TryGetValue(exercise.ExerciseId, out ExerciseMuscles? known) ? known : ExerciseMuscles.Of(exercise);
    }
}

/// <summary>The exercise and its ranked alternatives.</summary>
public sealed record ExerciseAlternativesSnapshot(CatalogExerciseInput Exercise, IReadOnlyList<ExerciseAlternative> Alternatives);

/// <summary>
/// Ranks exercises by muscle overlap with a target; the rules are in contracts/fixtures/exercise-alternatives.json
/// and the app ranks identically (exercise_alternatives.dart).
/// </summary>
public static class ExerciseAlternatives
{
    /// <summary>Points for a primary muscle of the target that is a primary muscle of the candidate.</summary>
    public const int PrimaryPoints = 4;

    /// <summary>Points for a primary muscle of one that is a secondary muscle of the other.</summary>
    public const int CrossPoints = 2;

    /// <summary>Points for a secondary muscle of both.</summary>
    public const int SecondaryPoints = 1;

    /// <summary>Alternatives listed with a ChangeStimulus recommendation.</summary>
    public const int ForRecommendation = 3;

    /// <summary>Ranks against a list; builds the index once.</summary>
    public static IReadOnlyList<ExerciseAlternative> Rank(
        CatalogExerciseInput target,
        IEnumerable<CatalogExerciseInput> catalog,
        int limit) => Rank(target, ExerciseCatalogIndex.Of(catalog), limit);

    /// <summary>
    /// Up to <paramref name="limit"/> exercises of <paramref name="catalog"/> that share at least one primary muscle
    /// with <paramref name="target"/> as primary muscle; the target itself and archived exercises are excluded.
    /// Order: score descending, fewer other primary muscles, own exercises before catalog exercises, name (ordinal), ID.
    /// </summary>
    public static IReadOnlyList<ExerciseAlternative> Rank(
        CatalogExerciseInput target,
        ExerciseCatalogIndex catalog,
        int limit)
    {
        ArgumentNullException.ThrowIfNull(target);
        ArgumentNullException.ThrowIfNull(catalog);
        ArgumentOutOfRangeException.ThrowIfLessThan(limit, 0);
        ExerciseMuscles muscles = catalog.MusclesOf(target);
        return catalog.Items
            .Where(item => item.ExerciseId != target.ExerciseId && !item.IsArchived)
            .Select(item => Score(target, muscles, item, catalog.Muscles[item.ExerciseId]))
            .OfType<ExerciseAlternative>()
            .OrderByDescending(item => item.Score)
            .ThenBy(item => item.OtherPrimaryMuscles.Count)
            .ThenByDescending(item => item.IsCustom)
            .ThenBy(item => item.Name, StringComparer.Ordinal)
            .ThenBy(item => item.ExerciseId.ToString(), StringComparer.Ordinal)
            .Take(limit)
            .ToList();
    }

    private static ExerciseAlternative? Score(
        CatalogExerciseInput target,
        ExerciseMuscles muscles,
        CatalogExerciseInput candidate,
        ExerciseMuscles other)
    {
        string[] sharedPrimary = InOrder(muscles.Primary.Intersect(other.Primary, StringComparer.Ordinal));
        if (sharedPrimary.Length == 0) return null;
        string[] cross = InOrder(muscles.Primary.Intersect(other.Secondary, StringComparer.Ordinal)
            .Concat(muscles.Secondary.Intersect(other.Primary, StringComparer.Ordinal)));
        string[] secondary = InOrder(muscles.Secondary.Intersect(other.Secondary, StringComparer.Ordinal));
        string[] targetMuscles = [.. muscles.Primary, .. muscles.Secondary];
        string[] otherPrimary = InOrder(other.Primary.Except(targetMuscles, StringComparer.Ordinal));
        int score = sharedPrimary.Length * PrimaryPoints + cross.Length * CrossPoints + secondary.Length * SecondaryPoints;
        return new ExerciseAlternative(
            candidate.ExerciseId,
            candidate.Name,
            candidate.ExerciseType,
            candidate.Equipment,
            SameEquipment(target.Equipment, candidate.Equipment),
            candidate.IsCustom,
            score,
            sharedPrimary,
            InOrder(cross.Concat(secondary)),
            otherPrimary);
    }

    /// <summary>Equal after trimming, ignoring case; null when either is blank.</summary>
    private static bool? SameEquipment(string? left, string? right) =>
        string.IsNullOrWhiteSpace(left) || string.IsNullOrWhiteSpace(right)
            ? null
            : string.Equals(left.Trim().ToLowerInvariant(), right.Trim().ToLowerInvariant(), StringComparison.Ordinal);

    private static string[] InOrder(IEnumerable<string> keys)
    {
        HashSet<string> set = keys.ToHashSet(StringComparer.Ordinal);
        return MuscleKeys.Known.Where(set.Contains).ToArray();
    }
}
