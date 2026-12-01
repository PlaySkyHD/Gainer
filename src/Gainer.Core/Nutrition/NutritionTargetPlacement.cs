namespace Gainer.Core.Nutrition;

/// <summary>
/// Places a new version in a target schedule so that the schedule handler accepts it: the handler keeps every version
/// that has begun, which includes one dated tomorrow in UTC.
/// </summary>
public static class NutritionTargetPlacement
{
    /// <summary>
    /// Earlier versions stay and the running one ends the day before; versions from that day on are replaced. A version
    /// that starts the same day keeps its ID, so a begun one is changed instead of removed.
    /// </summary>
    public static IReadOnlyList<NutritionTargetVersionDraft> Place(
        IReadOnlyList<NutritionTargetVersionDraft> stored,
        NutritionTargetVersionDraft version)
    {
        ArgumentNullException.ThrowIfNull(stored);
        ArgumentNullException.ThrowIfNull(version);
        DateOnly from = version.EffectiveFrom;
        Guid id = stored.FirstOrDefault(item => item.EffectiveFrom == from)?.TargetVersionId ?? version.TargetVersionId;
        return
        [
            .. stored
                .Where(item => item.EffectiveFrom < from)
                .Select(item => item.EffectiveUntil is null || item.EffectiveUntil >= from
                    ? item with { EffectiveUntil = from.AddDays(-1) }
                    : item),
            version with { TargetVersionId = id },
        ];
    }

    /// <summary>
    /// The start of the first later version that a new one from <paramref name="from"/> would have to remove although
    /// the handler keeps it; null when the new version can be placed.
    /// </summary>
    public static DateOnly? BlockingStart(
        IReadOnlyList<NutritionTargetVersionDraft> stored,
        DateOnly from,
        DateTime utcNow)
    {
        ArgumentNullException.ThrowIfNull(stored);
        DateOnly lastBegun = DateOnly.FromDateTime(utcNow).AddDays(1);
        return stored
            .Where(item => item.EffectiveFrom > from && item.EffectiveFrom <= lastBegun)
            .Min(item => (DateOnly?)item.EffectiveFrom);
    }
}
