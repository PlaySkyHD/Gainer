using Gainer.Core.Mutations;
using Gainer.Core.Security;

namespace Gainer.Core.Nutrition;

/// <summary>Where a saved food comes from: the user's own food or a bookmarked catalog food.</summary>
public enum SavedFoodOrigin
{
    Own = 1,
    Bls = 2,
    OpenFoodFacts = 3,
}

/// <summary>The fixed categories of saved foods, in their display order.</summary>
public enum SavedFoodCategory
{
    FruitVegetables = 1,
    BreadGrainsSides = 2,
    DairyEggs = 3,
    MeatFish = 4,
    LegumesNutsTofu = 5,
    SnacksSweets = 6,
    Drinks = 7,
    Supplements = 8,
    Other = 9,
}

public enum SavedFoodStatus
{
    Active = 1,
    Archived = 2,
}

/// <summary>A food the user saved: an own food or a bookmarked catalog food with editable values.</summary>
public sealed class SavedFood : UserOwnedEntity
{
    public Guid Id { get; init; }
    public SavedFoodOrigin Origin { get; set; }
    public string? SourceProvider { get; set; }
    public string? SourceCode { get; set; }
    public DateTime? SourceRetrievedAtUtc { get; set; }
    public bool ValuesEditedByUser { get; set; }
    public string Name { get; set; } = string.Empty;
    public string? Brand { get; set; }
    public SavedFoodCategory Category { get; set; }
    public decimal KilocaloriesPer100Grams { get; set; }
    public decimal? ProteinGramsPer100Grams { get; set; }
    public decimal? CarbohydrateGramsPer100Grams { get; set; }
    public decimal? FatGramsPer100Grams { get; set; }
    public decimal? SaltGramsPer100Grams { get; set; }
    public decimal? FiberGramsPer100Grams { get; set; }
    public decimal? CaffeineMilligramsPer100Grams { get; set; }
    public SavedFoodStatus Status { get; set; }
    public DateTime CreatedAtUtc { get; init; }
    public DateTime UpdatedAtUtc { get; set; }
    public long Version { get; set; }
    public ICollection<SavedFoodPortion> Portions { get; } = new List<SavedFoodPortion>();
    public ICollection<SavedFoodBarcode> Barcodes { get; } = new List<SavedFoodBarcode>();
}

/// <summary>A named portion of a saved food, such as „1 Becher“ with 150 g.</summary>
public sealed class SavedFoodPortion : UserOwnedEntity
{
    public Guid SavedFoodId { get; init; }
    public SavedFood SavedFood { get; init; } = null!;
    public int Position { get; init; }
    public string Label { get; set; } = string.Empty;
    public decimal Grams { get; set; }
}

/// <summary>A barcode of a saved food; unique among the user's active saved foods.</summary>
public sealed class SavedFoodBarcode : UserOwnedEntity
{
    public Guid SavedFoodId { get; init; }
    public SavedFood SavedFood { get; init; } = null!;
    public int Position { get; init; }
    public string Barcode { get; set; } = string.Empty;
}

/// <summary>A portion of a saved food as it is sent and stored.</summary>
public sealed record SavedFoodPortionValue(string Label, decimal Grams);

/// <summary>
/// Unvalidated values of a saved food as a client sends them. Missing nutrients stay missing; a missing energy value is a
/// validation error.
/// </summary>
public sealed record SavedFoodInput
{
    public SavedFoodOrigin Origin { get; init; } = SavedFoodOrigin.Own;
    public string? SourceProvider { get; init; }
    public string? SourceCode { get; init; }
    public DateTime? SourceRetrievedAtUtc { get; init; }
    public bool ValuesEditedByUser { get; init; }
    public string? Name { get; init; }
    public string? Brand { get; init; }
    public SavedFoodCategory Category { get; init; } = SavedFoodCategory.Other;
    public decimal? KilocaloriesPer100Grams { get; init; }
    public decimal? ProteinGramsPer100Grams { get; init; }
    public decimal? CarbohydrateGramsPer100Grams { get; init; }
    public decimal? FatGramsPer100Grams { get; init; }
    public decimal? SaltGramsPer100Grams { get; init; }
    public decimal? FiberGramsPer100Grams { get; init; }
    public decimal? CaffeineMilligramsPer100Grams { get; init; }
    public IReadOnlyList<SavedFoodPortionValue>? Portions { get; init; }
    public IReadOnlyList<string>? Barcodes { get; init; }
}

/// <summary>Validated, trimmed values of a saved food (contracts/fixtures/saved-foods.json).</summary>
public sealed record SavedFoodDraft
{
    public required SavedFoodOrigin Origin { get; init; }
    public string? SourceProvider { get; init; }
    public string? SourceCode { get; init; }
    public DateTime? SourceRetrievedAtUtc { get; init; }
    public bool ValuesEditedByUser { get; init; }
    public required string Name { get; init; }
    public string? Brand { get; init; }
    public required SavedFoodCategory Category { get; init; }
    public required NutritionPer100Grams Per100Grams { get; init; }
    public required IReadOnlyList<SavedFoodPortionValue> Portions { get; init; }
    public required IReadOnlyList<string> Barcodes { get; init; }

    /// <summary>Validates <paramref name="input"/> with the same rules as the app; throws with every field error.</summary>
    public static SavedFoodDraft Create(SavedFoodInput input)
    {
        ArgumentNullException.ThrowIfNull(input);
        var errors = new Dictionary<string, string>(StringComparer.Ordinal);
        string name = input.Name?.Trim() ?? string.Empty;
        string? brand = string.IsNullOrWhiteSpace(input.Brand) ? null : input.Brand.Trim();
        if (name.Length is 0 or > NutritionLimits.MaxSavedFoodNameLength)
            errors["Name"] = $"Name must contain 1 to {NutritionLimits.MaxSavedFoodNameLength} characters.";
        if (brand?.Length > NutritionLimits.MaxSavedFoodBrandLength)
            errors["Brand"] = $"Brand can contain at most {NutritionLimits.MaxSavedFoodBrandLength} characters.";
        if (!Enum.IsDefined(input.Category)) errors["Category"] = "Category is invalid.";
        NutritionPer100Grams per100 = SavedFoodValidation.Per100Grams(input, errors);
        IReadOnlyList<SavedFoodPortionValue> portions = SavedFoodValidation.Portions(input.Portions, errors);
        IReadOnlyList<string> barcodes = SavedFoodValidation.Barcodes(input.Barcodes, errors);
        (string? provider, string? code, DateTime? retrievedAtUtc) = SavedFoodValidation.Source(input, errors);
        if (errors.Count > 0) throw new NutritionValidationException(errors);
        return new SavedFoodDraft
        {
            Origin = input.Origin,
            SourceProvider = provider,
            SourceCode = code,
            SourceRetrievedAtUtc = retrievedAtUtc,
            // The sent flag; SavedFoodRules.ValuesEditedByUser decides the stored value with the stored origin.
            ValuesEditedByUser = input.ValuesEditedByUser,
            Name = name,
            Brand = brand,
            Category = input.Category,
            Per100Grams = per100,
            Portions = portions,
            Barcodes = barcodes,
        };
    }
}

/// <summary>A saved food as the change feed, the export and the MCP tools show it.</summary>
public sealed record SavedFoodSnapshot : IResourceSnapshot
{
    public required Guid SavedFoodId { get; init; }
    public required SavedFoodOrigin Origin { get; init; }
    public string? SourceProvider { get; init; }
    public string? SourceCode { get; init; }
    public DateTime? SourceRetrievedAtUtc { get; init; }
    public bool ValuesEditedByUser { get; init; }
    public required string Name { get; init; }
    public string? Brand { get; init; }
    public required SavedFoodCategory Category { get; init; }
    public required NutritionPer100Grams Per100Grams { get; init; }
    public required IReadOnlyList<SavedFoodPortionValue> Portions { get; init; }
    public required IReadOnlyList<string> Barcodes { get; init; }
    public required SavedFoodStatus Status { get; init; }
    public DateTime CreatedAtUtc { get; init; }
    public DateTime UpdatedAtUtc { get; init; }
    public long Version { get; init; }

    public ResourceKey Resource => ResourceKey.Create(ResourceKind.SavedFood, SavedFoodId);

    public static SavedFoodSnapshot From(SavedFood food)
    {
        ArgumentNullException.ThrowIfNull(food);
        return new SavedFoodSnapshot
        {
            SavedFoodId = food.Id,
            Origin = food.Origin,
            SourceProvider = food.SourceProvider,
            SourceCode = food.SourceCode,
            SourceRetrievedAtUtc = food.SourceRetrievedAtUtc,
            ValuesEditedByUser = food.ValuesEditedByUser,
            Name = food.Name,
            Brand = food.Brand,
            Category = food.Category,
            Per100Grams = new NutritionPer100Grams(
                food.KilocaloriesPer100Grams,
                food.ProteinGramsPer100Grams,
                food.CarbohydrateGramsPer100Grams,
                food.FatGramsPer100Grams,
                food.SaltGramsPer100Grams,
                food.FiberGramsPer100Grams,
                food.CaffeineMilligramsPer100Grams),
            Portions = food.Portions
                .OrderBy(item => item.Position)
                .Select(item => new SavedFoodPortionValue(item.Label, item.Grams))
                .ToArray(),
            Barcodes = food.Barcodes.OrderBy(item => item.Position).Select(item => item.Barcode).ToArray(),
            Status = food.Status,
            CreatedAtUtc = food.CreatedAtUtc,
            UpdatedAtUtc = food.UpdatedAtUtc,
            Version = food.Version,
        };
    }
}

/// <summary>Creates, replaces or restores a saved food; base version 0 creates it.</summary>
public sealed record SaveSavedFoodMutation : ITypedMutation
{
    private SaveSavedFoodMutation(MutationMetadata metadata, Guid savedFoodId, long baseVersion, SavedFoodDraft values)
    {
        Metadata = metadata;
        SavedFoodId = savedFoodId;
        BaseVersion = baseVersion;
        Values = values;
        Scope = AtomicMutationScope.Create(ResourceVersionExpectation.Create(
            ResourceKey.Create(ResourceKind.SavedFood, savedFoodId), baseVersion));
    }

    public MutationMetadata Metadata { get; }
    public AtomicMutationScope Scope { get; }
    public Guid SavedFoodId { get; }
    public long BaseVersion { get; }
    public SavedFoodDraft Values { get; }

    public static SaveSavedFoodMutation Create(
        MutationMetadata metadata,
        Guid savedFoodId,
        long baseVersion,
        SavedFoodDraft values)
    {
        ArgumentNullException.ThrowIfNull(metadata);
        ArgumentNullException.ThrowIfNull(values);
        if (savedFoodId == Guid.Empty) throw new ArgumentException("Saved food identifier cannot be empty.", nameof(savedFoodId));
        ArgumentOutOfRangeException.ThrowIfNegative(baseVersion);
        return new SaveSavedFoodMutation(metadata, savedFoodId, baseVersion, values);
    }
}

public sealed record ArchiveSavedFoodMutation : ITypedMutation
{
    private ArchiveSavedFoodMutation(MutationMetadata metadata, Guid savedFoodId, long baseVersion)
    {
        Metadata = metadata;
        SavedFoodId = savedFoodId;
        BaseVersion = baseVersion;
        Scope = AtomicMutationScope.Create(ResourceVersionExpectation.Create(
            ResourceKey.Create(ResourceKind.SavedFood, savedFoodId), baseVersion));
    }

    public MutationMetadata Metadata { get; }
    public AtomicMutationScope Scope { get; }
    public Guid SavedFoodId { get; }
    public long BaseVersion { get; }

    public static ArchiveSavedFoodMutation Create(MutationMetadata metadata, Guid savedFoodId, long baseVersion)
    {
        ArgumentNullException.ThrowIfNull(metadata);
        if (savedFoodId == Guid.Empty) throw new ArgumentException("Saved food identifier cannot be empty.", nameof(savedFoodId));
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(baseVersion);
        return new ArchiveSavedFoodMutation(metadata, savedFoodId, baseVersion);
    }
}

public interface ISavedFoodMutationHandler
{
    Task<SavedFoodSnapshot> SaveAsync(SaveSavedFoodMutation mutation, CancellationToken cancellationToken = default);
    Task<SavedFoodSnapshot> ArchiveAsync(ArchiveSavedFoodMutation mutation, CancellationToken cancellationToken = default);
}

/// <summary>Reads the user's own saved foods; other users' foods are never visible.</summary>
public interface ISavedFoodQueries
{
    /// <summary>All saved foods of the user, archived ones included, in display order.</summary>
    Task<IReadOnlyList<SavedFoodSnapshot>> ListAsync(CancellationToken cancellationToken = default);

    Task<SavedFoodSnapshot?> GetAsync(Guid savedFoodId, CancellationToken cancellationToken = default);

    /// <summary>The active saved food with <paramref name="barcode"/>, without any external call.</summary>
    Task<SavedFoodSnapshot?> FindActiveByBarcodeAsync(string barcode, CancellationToken cancellationToken = default);

    /// <summary>The default amount of each food (contracts/fixtures/saved-foods.json) from the user's history.</summary>
    Task<IReadOnlyDictionary<Guid, SavedFoodAmount>> DefaultAmountsAsync(
        IReadOnlyCollection<SavedFoodSnapshot> foods,
        CancellationToken cancellationToken = default);
}

public sealed class SavedFoodConflictException(string message) : Exception(message);

public sealed class SavedFoodNotFoundException : Exception;

/// <summary>Another active saved food of the user already has the barcode.</summary>
public sealed class SavedFoodBarcodeTakenException(Guid savedFoodId, string name, string barcode)
    : Exception($"Barcode {barcode} belongs to another active saved food.")
{
    public Guid SavedFoodId { get; } = savedFoodId;
    public string SavedFoodName { get; } = name;
    public string Barcode { get; } = barcode;
}

/// <summary>The user already has the maximum number of active saved foods.</summary>
public sealed class SavedFoodLimitReachedException()
    : Exception($"At most {NutritionLimits.MaxSavedFoods} saved foods can be active.");
