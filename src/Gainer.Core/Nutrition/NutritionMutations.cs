using System.Text.Json.Serialization;
using Gainer.Core.Mutations;

namespace Gainer.Core.Nutrition;

public sealed record NutritionSourceSnapshot(
    string? Provider,
    string? Barcode,
    DateTime? RetrievedAtUtc,
    decimal BasisGrams);

/// <summary>Optional descriptive details of a logged food item or meal component.</summary>
public sealed record NutritionItemDetails(
    string? Brand = null,
    NutritionSourceSnapshot? Source = null,
    NutritionPortion? Portion = null);

public sealed record NutritionEntryInput
{
    private NutritionEntryInput(
        Guid entryId,
        MealType meal,
        int position,
        string productName,
        decimal amountGrams,
        NutritionPer100Grams per100Grams,
        NutritionItemDetails details)
    {
        EntryId = entryId;
        Meal = meal;
        Position = position;
        ProductName = productName.Trim();
        Brand = string.IsNullOrWhiteSpace(details.Brand) ? null : details.Brand.Trim();
        AmountGrams = amountGrams;
        Per100Grams = per100Grams;
        Source = details.Source;
        Portion = details.Portion;
    }

    public Guid EntryId { get; }
    public MealType Meal { get; }
    public int Position { get; }
    public string ProductName { get; }
    public string? Brand { get; }
    public decimal AmountGrams { get; }
    public NutritionPer100Grams Per100Grams { get; }
    public NutritionSourceSnapshot? Source { get; }
    public NutritionPortion? Portion { get; }

    /// <summary>
    /// Time of day of a diary entry; null when the sender has none (older apps, templates, MCP without time). The
    /// handler then keeps the stored time of the same entry or takes the default of the meal.
    /// </summary>
    public TimeOnly? LocalTime { get; private init; }

    /// <summary>The same entry eaten at <paramref name="localTime"/>; only whole minutes are valid.</summary>
    public NutritionEntryInput WithLocalTime(TimeOnly? localTime)
    {
        if (localTime is { } time && !NutritionMealTimes.IsWholeMinute(time))
        {
            throw new NutritionValidationException(new Dictionary<string, string>
            {
                [nameof(LocalTime)] = "LocalTime must be whole minutes.",
            });
        }

        return this with { LocalTime = localTime };
    }

    public static NutritionEntryInput Create(
        Guid entryId,
        MealType meal,
        int position,
        string? productName,
        decimal amountGrams,
        NutritionPer100Grams per100Grams,
        NutritionItemDetails? details = null)
    {
        ArgumentNullException.ThrowIfNull(per100Grams);
        details ??= new NutritionItemDetails();
        (string? brand, NutritionSourceSnapshot? source, NutritionPortion? portion) = (details.Brand, details.Source, details.Portion);
        // A missing name in a sync payload is a validation error, not a server fault.
        productName ??= string.Empty;
        var errors = new Dictionary<string, string>(StringComparer.Ordinal);
        if (entryId == Guid.Empty) errors[nameof(EntryId)] = "EntryId cannot be empty.";
        if (!Enum.IsDefined(meal)) errors[nameof(Meal)] = "Meal is invalid.";
        if (position < 0) errors[nameof(Position)] = "Position cannot be negative.";
        if (string.IsNullOrWhiteSpace(productName)) errors[nameof(ProductName)] = "ProductName is required.";
        if (productName.Length > 200) errors[nameof(ProductName)] = "ProductName is too long.";
        if (brand?.Length > 160) errors[nameof(Brand)] = "Brand is too long.";
        ValidateRanges(amountGrams, per100Grams, source, errors);
        try
        {
            NutritionTotals totals = NutritionCalculator.Calculate(amountGrams, per100Grams);
            if (totals.Kilocalories > NutritionLimits.MaxEntryKilocalories)
                errors["Kilocalories"] = $"An entry can contain at most {NutritionLimits.MaxEntryKilocalories} kcal.";
        }
        catch (NutritionValidationException exception)
        {
            foreach ((string field, string error) in exception.Errors) errors[field] = error;
        }
        portion?.Validate(amountGrams, errors);
        if (errors.Count > 0) throw new NutritionValidationException(errors);
        return new NutritionEntryInput(entryId, meal, position, productName, amountGrams, per100Grams, details);
    }

    /// <summary>The same per-100-gram ranges as reusable meal components; they keep every stored value inside its column range.</summary>
    private static void ValidateRanges(
        decimal amountGrams,
        NutritionPer100Grams per100Grams,
        NutritionSourceSnapshot? source,
        Dictionary<string, string> errors)
    {
        if (amountGrams > NutritionLimits.MaxAmountGrams)
            errors["AmountGrams"] = $"AmountGrams cannot exceed {NutritionLimits.MaxAmountGrams}.";
        NutritionLimits.ValidatePer100Grams(per100Grams, errors);
        if (source is { BasisGrams: <= 0m or > NutritionLimits.MaxSourceBasisGrams })
            errors["BasisGrams"] = $"BasisGrams must be positive and at most {NutritionLimits.MaxSourceBasisGrams}.";
    }
}

public sealed record SaveNutritionDayMutation : ITypedMutation
{
    private SaveNutritionDayMutation(
        MutationMetadata metadata,
        Guid nutritionDayId,
        DateOnly localDate,
        long baseVersion,
        IReadOnlyList<NutritionEntryInput> entries,
        NutritionDayKind? dayKind)
    {
        Metadata = metadata;
        NutritionDayId = nutritionDayId;
        LocalDate = localDate;
        BaseVersion = baseVersion;
        Entries = entries;
        DayKind = dayKind;
        Scope = AtomicMutationScope.Create(ResourceVersionExpectation.Create(
            ResourceKey.Create(ResourceKind.NutritionDay, nutritionDayId),
            baseVersion));
    }

    public MutationMetadata Metadata { get; }
    public AtomicMutationScope Scope { get; }
    public Guid NutritionDayId { get; }
    public DateOnly LocalDate { get; }
    public long BaseVersion { get; }
    public IReadOnlyList<NutritionEntryInput> Entries { get; }
    public NutritionDayKind? DayKind { get; }

    public static SaveNutritionDayMutation Create(
        MutationMetadata metadata,
        Guid nutritionDayId,
        DateOnly localDate,
        long baseVersion,
        IEnumerable<NutritionEntryInput> entries,
        NutritionDayKind? dayKind = null)
    {
        ArgumentNullException.ThrowIfNull(metadata);
        ArgumentNullException.ThrowIfNull(entries);
        if (nutritionDayId == Guid.Empty) throw new ArgumentException("Nutrition day identifier cannot be empty.", nameof(nutritionDayId));
        ArgumentOutOfRangeException.ThrowIfNegative(baseVersion);
        NutritionEntryInput[] entryArray = entries.ToArray();
        ValidateEntries(entryArray);
        if (dayKind is { } kind && !Enum.IsDefined(kind))
            throw new NutritionValidationException(new Dictionary<string, string> { [nameof(DayKind)] = "Day kind is invalid." });
        return new SaveNutritionDayMutation(metadata, nutritionDayId, localDate, baseVersion, entryArray, dayKind);
    }

    internal static void ValidateEntries(NutritionEntryInput[] entries)
    {
        if (entries.Length > 200) throw new NutritionValidationException(new Dictionary<string, string> { [nameof(Entries)] = "A day can contain at most 200 entries." });
        if (entries.Select(item => item.EntryId).Distinct().Count() != entries.Length)
            throw new NutritionValidationException(new Dictionary<string, string> { [nameof(Entries)] = "Entry identifiers must be unique." });
        if (entries.GroupBy(item => item.Meal).Any(group => group.Select(item => item.Position).Distinct().Count() != group.Count()))
            throw new NutritionValidationException(new Dictionary<string, string> { [nameof(Entries)] = "Positions must be unique within a meal." });
    }
}

public sealed record NutritionEntrySnapshot(
    Guid EntryId,
    MealType Meal,
    int Position,
    string ProductName,
    string? Brand,
    decimal AmountGrams,
    NutritionTotals Totals,
    NutritionPer100Grams Per100Grams,
    NutritionSourceSnapshot? Source,
    NutritionPortion? Portion = null,
    [property: JsonConverter(typeof(NutritionTimeJsonConverter))]
    [property: JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    TimeOnly? LocalTime = null);

public sealed record NutritionDaySnapshot(
    Guid NutritionDayId,
    DateOnly LocalDate,
    IReadOnlyList<NutritionEntrySnapshot> Entries,
    NutritionTotals Totals,
    DateTime CreatedAtUtc,
    DateTime UpdatedAtUtc,
    long Version,
    NutritionDayKind? DayKind = null) : IResourceSnapshot
{
    public ResourceKey Resource => ResourceKey.Create(ResourceKind.NutritionDay, NutritionDayId);
}

public sealed record DeleteNutritionDayMutation : ITypedMutation
{
    private DeleteNutritionDayMutation(MutationMetadata metadata, Guid nutritionDayId, long baseVersion)
    {
        Metadata = metadata;
        NutritionDayId = nutritionDayId;
        BaseVersion = baseVersion;
        Scope = AtomicMutationScope.Create(ResourceVersionExpectation.Create(
            ResourceKey.Create(ResourceKind.NutritionDay, nutritionDayId),
            baseVersion));
    }

    public MutationMetadata Metadata { get; }
    public AtomicMutationScope Scope { get; }
    public Guid NutritionDayId { get; }
    public long BaseVersion { get; }

    public static DeleteNutritionDayMutation Create(MutationMetadata metadata, Guid nutritionDayId, long baseVersion)
    {
        ArgumentNullException.ThrowIfNull(metadata);
        if (nutritionDayId == Guid.Empty) throw new ArgumentException("Nutrition day identifier cannot be empty.", nameof(nutritionDayId));
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(baseVersion);
        return new DeleteNutritionDayMutation(metadata, nutritionDayId, baseVersion);
    }
}

public interface INutritionDayMutationHandler
{
    Task<NutritionDaySnapshot> SaveAsync(SaveNutritionDayMutation mutation, CancellationToken cancellationToken = default);
    Task<long> DeleteAsync(DeleteNutritionDayMutation mutation, CancellationToken cancellationToken = default);
}

public sealed class NutritionDayConflictException(string message) : Exception(message);
public sealed class NutritionDayNotFoundException : Exception;
