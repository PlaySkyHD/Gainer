namespace Gainer.Core.Nutrition;

/// <summary>An amount of a recent food: grams and, when logged in pieces, the piece count.</summary>
public sealed record RecentPortion(decimal Grams, decimal? Pieces);

/// <summary>An entry of a logged day, input of <see cref="RecentFoods.Compute"/>.</summary>
public sealed record RecentFoodUse(DateOnly LocalDate, NutritionEntrySnapshot Entry);

/// <summary>
/// A food under „Zuletzt verwendet“: its newest entry (name, brand, values, source and piece weight), the newest
/// portion and the newest portion per meal over the whole history.
/// </summary>
public sealed record RecentFoodSnapshot(
    NutritionEntrySnapshot Newest,
    RecentPortion Last,
    IReadOnlyDictionary<MealType, RecentPortion> ByMeal)
{
    /// <summary>The habitual portion in <paramref name="meal"/>, otherwise the newest; as the app's „+“.</summary>
    public RecentPortion PortionFor(MealType? meal) =>
        meal is { } value && ByMeal.TryGetValue(value, out RecentPortion? portion) ? portion : Last;
}

/// <summary>
/// The app's rule for „Zuletzt verwendet“ (contracts/fixtures/recent-foods.json): newest day first, within a day the
/// later meal and the higher position first; a food is name | brand | barcode without regard to case.
/// </summary>
public static class RecentFoods
{
    public const int MaxLimit = 50;

    public static IReadOnlyList<RecentFoodSnapshot> Compute(IEnumerable<RecentFoodUse> uses, int limit)
    {
        ArgumentNullException.ThrowIfNull(uses);
        ArgumentOutOfRangeException.ThrowIfLessThan(limit, 1);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(limit, MaxLimit);

        var foods = new List<(NutritionEntrySnapshot Newest, RecentPortion Last, Dictionary<MealType, RecentPortion> ByMeal)>();
        var indexByKey = new Dictionary<string, int>(StringComparer.Ordinal);
        IEnumerable<NutritionEntrySnapshot> ordered = uses
            .OrderByDescending(use => use.LocalDate)
            .ThenByDescending(use => (int)use.Entry.Meal)
            .ThenByDescending(use => use.Entry.Position)
            .Select(use => use.Entry);
        foreach (NutritionEntrySnapshot entry in ordered)
        {
            var portion = new RecentPortion(entry.AmountGrams, entry.Portion?.PieceCount);
            string key = Key(entry);
            if (indexByKey.TryGetValue(key, out int index))
            {
                foods[index].ByMeal.TryAdd(entry.Meal, portion);
            }
            else if (foods.Count < limit)
            {
                indexByKey.Add(key, foods.Count);
                foods.Add((entry, portion, new Dictionary<MealType, RecentPortion> { [entry.Meal] = portion }));
            }
        }

        return foods.Select(food => new RecentFoodSnapshot(food.Newest, food.Last, food.ByMeal)).ToArray();
    }

    /// <summary>Lower-case name and brand and the exact barcode, as the app compares foods.</summary>
    public static string Key(NutritionEntrySnapshot entry)
    {
        ArgumentNullException.ThrowIfNull(entry);
        return string.Join(
            '|',
            entry.ProductName.ToLowerInvariant(),
            entry.Brand?.ToLowerInvariant() ?? string.Empty,
            entry.Source?.Barcode ?? string.Empty);
    }
}
