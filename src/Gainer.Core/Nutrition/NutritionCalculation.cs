namespace Gainer.Core.Nutrition;

public sealed record NutritionPer100Grams(
    decimal Kilocalories,
    decimal? ProteinGrams,
    decimal? CarbohydrateGrams,
    decimal? FatGrams,
    decimal? SaltGrams = null,
    decimal? FiberGrams = null,
    decimal? CaffeineMilligrams = null);

/// <summary>
/// Salt, fiber and caffeine are optional: entries without a value leave it null and do not count towards that total.
/// </summary>
public sealed record NutritionTotals(
    decimal Kilocalories,
    decimal? ProteinGrams,
    decimal? CarbohydrateGrams,
    decimal? FatGrams,
    decimal? SaltGrams = null,
    decimal? FiberGrams = null,
    decimal? CaffeineMilligrams = null)
{
    public static NutritionTotals Empty { get; } = new(0m, 0m, 0m, 0m);
}

public static class NutritionCalculator
{
    public static NutritionTotals Calculate(decimal amountGrams, NutritionPer100Grams values)
    {
        ArgumentNullException.ThrowIfNull(values);
        var errors = new Dictionary<string, string>(StringComparer.Ordinal);
        ValidatePositive(amountGrams, nameof(amountGrams), "AmountGrams", errors);
        // 0 kcal is valid, e.g. for salt, water or zero drinks.
        ValidateNonNegative(values.Kilocalories, "KilocaloriesPer100Grams", errors);
        ValidateOptional(values.ProteinGrams, "ProteinGramsPer100Grams", errors);
        ValidateOptional(values.CarbohydrateGrams, "CarbohydrateGramsPer100Grams", errors);
        ValidateOptional(values.FatGrams, "FatGramsPer100Grams", errors);
        ValidateOptional(values.SaltGrams, "SaltGramsPer100Grams", errors);
        if (values.SaltGrams > NutritionLimits.MaxSaltGramsPer100Grams)
            errors["SaltGramsPer100Grams"] = "SaltGramsPer100Grams cannot exceed 100.";
        ValidateOptional(values.FiberGrams, "FiberGramsPer100Grams", errors);
        if (values.FiberGrams > NutritionLimits.MaxFiberGramsPer100Grams)
            errors["FiberGramsPer100Grams"] = "FiberGramsPer100Grams cannot exceed 100.";
        ValidateOptional(values.CaffeineMilligrams, "CaffeineMilligramsPer100Grams", errors);
        if (values.CaffeineMilligrams > NutritionLimits.MaxCaffeineMilligramsPer100Grams)
            errors["CaffeineMilligramsPer100Grams"] = "CaffeineMilligramsPer100Grams cannot exceed 100000.";
        if (errors.Count > 0)
        {
            throw new NutritionValidationException(errors);
        }

        decimal factor = amountGrams / 100m;
        return new NutritionTotals(
            Round(values.Kilocalories * factor),
            Scale(values.ProteinGrams, factor),
            Scale(values.CarbohydrateGrams, factor),
            Scale(values.FatGrams, factor),
            Scale(values.SaltGrams, factor),
            Scale(values.FiberGrams, factor),
            Scale(values.CaffeineMilligrams, factor));
    }

    public static NutritionTotals Sum(IEnumerable<NutritionTotals> values)
    {
        ArgumentNullException.ThrowIfNull(values);
        NutritionTotals[] items = values.ToArray();
        return new NutritionTotals(
            Round(items.Sum(item => item.Kilocalories)),
            SumOptional(items.Select(item => item.ProteinGrams)),
            SumOptional(items.Select(item => item.CarbohydrateGrams)),
            SumOptional(items.Select(item => item.FatGrams)),
            SumOptional(items.Select(item => item.SaltGrams)),
            SumOptional(items.Select(item => item.FiberGrams)),
            SumOptional(items.Select(item => item.CaffeineMilligrams)));
    }

    public static NutritionTotals Scale(NutritionTotals values, decimal factor)
    {
        ArgumentNullException.ThrowIfNull(values);
        if (factor is < NutritionLimits.MinPortionFactor or > NutritionLimits.MaxPortionFactor)
        {
            throw new NutritionValidationException(new Dictionary<string, string>
            {
                [nameof(factor)] = "Portion factor is outside the allowed range.",
            });
        }

        return new NutritionTotals(
            Round(values.Kilocalories * factor),
            Scale(values.ProteinGrams, factor),
            Scale(values.CarbohydrateGrams, factor),
            Scale(values.FatGrams, factor),
            Scale(values.SaltGrams, factor),
            Scale(values.FiberGrams, factor),
            Scale(values.CaffeineMilligrams, factor));
    }

    public static decimal CalculateMacroEnergy(
        decimal proteinGrams,
        decimal carbohydrateGrams,
        decimal fatGrams)
    {
        var errors = new Dictionary<string, string>(StringComparer.Ordinal);
        ValidateNonNegative(proteinGrams, nameof(proteinGrams), errors);
        ValidateNonNegative(carbohydrateGrams, nameof(carbohydrateGrams), errors);
        ValidateNonNegative(fatGrams, nameof(fatGrams), errors);
        if (errors.Count > 0) throw new NutritionValidationException(errors);
        return Round((proteinGrams * 4m) + (carbohydrateGrams * 4m) + (fatGrams * 9m));
    }

    public static bool HasMacroEnergyMismatch(
        decimal targetKilocalories,
        decimal proteinGrams,
        decimal carbohydrateGrams,
        decimal fatGrams)
    {
        if (targetKilocalories <= 0m)
        {
            throw new NutritionValidationException(new Dictionary<string, string>
            {
                [nameof(targetKilocalories)] = "Target kilocalories must be positive.",
            });
        }

        decimal macroEnergy = CalculateMacroEnergy(proteinGrams, carbohydrateGrams, fatGrams);
        return decimal.Abs(macroEnergy - targetKilocalories) / targetKilocalories >
               NutritionLimits.MacroEnergyMismatchThreshold;
    }

    public static NutritionTotals CalculateMacroTargetsFromPercent(
        decimal targetKilocalories,
        decimal proteinPercent,
        decimal carbohydratePercent,
        decimal fatPercent)
    {
        var errors = new Dictionary<string, string>(StringComparer.Ordinal);
        if (targetKilocalories <= 0m)
            errors[nameof(targetKilocalories)] = "Target kilocalories must be positive.";
        ValidatePercent(proteinPercent, nameof(proteinPercent), errors);
        ValidatePercent(carbohydratePercent, nameof(carbohydratePercent), errors);
        ValidatePercent(fatPercent, nameof(fatPercent), errors);
        if (proteinPercent + carbohydratePercent + fatPercent != NutritionLimits.MacroDistributionTotalPercent)
            errors["MacroDistribution"] = "Macro percentages must add up to exactly 100.";
        if (errors.Count > 0) throw new NutritionValidationException(errors);

        return new NutritionTotals(
            Round(targetKilocalories),
            Round(targetKilocalories * proteinPercent / 100m / 4m),
            Round(targetKilocalories * carbohydratePercent / 100m / 4m),
            Round(targetKilocalories * fatPercent / 100m / 9m));
    }

    private static decimal? Scale(decimal? value, decimal factor) =>
        value is null ? null : Round(value.Value * factor);

    private static decimal? SumOptional(IEnumerable<decimal?> values)
    {
        decimal?[] items = values.ToArray();
        return items.Any(item => item.HasValue)
            ? Round(items.Where(item => item.HasValue).Sum(item => item!.Value))
            : null;
    }

    private static decimal Round(decimal value) =>
        decimal.Round(value, 2, MidpointRounding.AwayFromZero);

    private static void ValidatePositive(
        decimal value,
        string sourceName,
        string field,
        Dictionary<string, string> errors)
    {
        _ = sourceName;
        if (value <= 0m)
        {
            errors[field] = $"{field} must be positive.";
        }
    }

    private static void ValidateOptional(decimal? value, string field, Dictionary<string, string> errors)
    {
        if (value is < 0m)
        {
            errors[field] = $"{field} cannot be negative.";
        }
    }

    private static void ValidateNonNegative(decimal value, string field, Dictionary<string, string> errors)
    {
        if (value < 0m) errors[field] = $"{field} cannot be negative.";
    }

    private static void ValidatePercent(decimal value, string field, Dictionary<string, string> errors)
    {
        if (value is <= 0m or > 100m) errors[field] = $"{field} must be positive and no greater than 100.";
    }
}

public sealed class NutritionValidationException(IReadOnlyDictionary<string, string> errors)
    : Exception("The nutrition data is invalid.")
{
    public IReadOnlyDictionary<string, string> Errors { get; } = errors;
}
