using Gainer.Core.Nutrition;

namespace Gainer.Api.Mcp;

/// <summary>A page of the user's saved foods with the number of all matches.</summary>
public sealed record SavedFoodsResult(int Total, int Offset, int Limit, IReadOnlyList<SavedFoodResult> Foods);

/// <summary>
/// A saved food with every field of the contract except sync internals; <see cref="DefaultAmount"/> is the amount the
/// app suggests and log_food takes without an amount (null in write results).
/// </summary>
public sealed record SavedFoodResult(
    Guid SavedFoodId,
    string Name,
    string? Brand,
    SavedFoodCategory Category,
    SavedFoodOrigin Origin,
    string? SourceProvider,
    string? SourceCode,
    DateTime? SourceRetrievedAtUtc,
    bool ValuesEditedByUser,
    NutritionPer100Grams Per100Grams,
    IReadOnlyList<SavedFoodPortionResult> Portions,
    IReadOnlyList<string> Barcodes,
    SavedFoodStatus Status,
    DateTime CreatedAtUtc,
    DateTime UpdatedAtUtc,
    SavedFoodAmountResult? DefaultAmount)
{
    internal static SavedFoodResult From(SavedFoodSnapshot food, SavedFoodAmount? defaultAmount = null) => new(
        food.SavedFoodId,
        food.Name,
        food.Brand,
        food.Category,
        food.Origin,
        food.SourceProvider,
        food.SourceCode,
        food.SourceRetrievedAtUtc,
        food.ValuesEditedByUser,
        food.Per100Grams,
        food.Portions.Select(portion => new SavedFoodPortionResult(portion.Label, portion.Grams)).ToList(),
        food.Barcodes,
        food.Status,
        food.CreatedAtUtc,
        food.UpdatedAtUtc,
        defaultAmount is null
            ? null
            : new SavedFoodAmountResult(defaultAmount.Grams, defaultAmount.Portion?.PieceCount, defaultAmount.Portion?.PieceGrams));
}

/// <summary>A named portion of a saved food.</summary>
public sealed record SavedFoodPortionResult(string Label, decimal Grams);

/// <summary>Grams and, for a portion or piece amount, the pieces and the piece weight.</summary>
public sealed record SavedFoodAmountResult(decimal Grams, decimal? Pieces, decimal? PieceGrams);

/// <summary>A portion of a saved food as an assistant passes it.</summary>
public sealed record SavedFoodPortionInput(
    [property: System.ComponentModel.Description("Label, 1 to 40 characters, e.g. „1 Becher“.")] string Label,
    [property: System.ComponentModel.Description("Weight of the portion in grams, 0.01 to 5000.")] decimal Grams);
