using System.Text.Json;
using Gainer.Core.Nutrition;
using Gainer.Core.Sync;

namespace Gainer.Infrastructure.Persistence;

/// <summary>
/// Payloads of <c>saveSavedFood</c> and <c>archiveSavedFood</c>. The app sends the working copy of the food without
/// status and timestamps; values per 100 g stay nested as in the snapshot, and enums are their names.
/// </summary>
internal static class SavedFoodSyncPayload
{
    private const string InvalidPayloadCode = "invalid_payload";
    private static readonly JsonSerializerOptions SerializerOptions = new(JsonSerializerDefaults.Web);

    public static (Guid SavedFoodId, long BaseVersion, SavedFoodDraft Values) ParseSave(JsonElement payload)
    {
        SavePayload save = Deserialize<SavePayload>(payload);
        if (save.SavedFoodId == Guid.Empty) throw Invalid("The saved food id is missing.");
        if (save.BaseVersion < 0) throw Invalid("The base version is invalid.");
        NutrientsPayload? per100 = save.Per100Grams;
        SavedFoodDraft values = SavedFoodDraft.Create(new SavedFoodInput
        {
            Origin = Parse<SavedFoodOrigin>(save.Origin),
            SourceProvider = save.SourceProvider,
            SourceCode = save.SourceCode,
            SourceRetrievedAtUtc = save.SourceRetrievedAtUtc,
            ValuesEditedByUser = save.ValuesEditedByUser,
            Name = save.Name,
            Brand = save.Brand,
            Category = save.Category is null ? SavedFoodCategory.Other : Parse<SavedFoodCategory>(save.Category),
            KilocaloriesPer100Grams = per100?.Kilocalories,
            ProteinGramsPer100Grams = per100?.ProteinGrams,
            CarbohydrateGramsPer100Grams = per100?.CarbohydrateGrams,
            FatGramsPer100Grams = per100?.FatGrams,
            SaltGramsPer100Grams = per100?.SaltGrams,
            FiberGramsPer100Grams = per100?.FiberGrams,
            CaffeineMilligramsPer100Grams = per100?.CaffeineMilligrams,
            Portions = save.Portions,
            Barcodes = save.Barcodes,
        });
        return (save.SavedFoodId, save.BaseVersion, values);
    }

    public static (Guid SavedFoodId, long BaseVersion) ParseArchive(JsonElement payload)
    {
        ArchivePayload archive = Deserialize<ArchivePayload>(payload);
        if (archive.SavedFoodId == Guid.Empty) throw Invalid("The saved food id is missing.");
        return archive.BaseVersion > 0
            ? (archive.SavedFoodId, archive.BaseVersion)
            : throw Invalid("Only a stored saved food can be archived.");
    }

    /// <summary>An enum by its exact name; anything else becomes 0, which the draft reports as an invalid field.</summary>
    private static T Parse<T>(string? name)
        where T : struct, Enum =>
        Enum.GetValues<T>().FirstOrDefault(value => string.Equals(value.ToString(), name, StringComparison.Ordinal));

    private static T Deserialize<T>(JsonElement payload)
    {
        try
        {
            return payload.Deserialize<T>(SerializerOptions) ?? throw new JsonException("Payload was null.");
        }
        catch (JsonException exception)
        {
            // The serializer message can quote payload content, so it never becomes the client-visible title.
            throw new SyncMutationValidationException(InvalidPayloadCode, "The mutation payload is invalid.", exception);
        }
    }

    private static SyncMutationValidationException Invalid(string message) => new(InvalidPayloadCode, message);

    internal sealed record SavePayload(Guid SavedFoodId, long BaseVersion, string? Origin, string? Name)
    {
        public string? SourceProvider { get; init; }
        public string? SourceCode { get; init; }
        public DateTime? SourceRetrievedAtUtc { get; init; }
        public bool ValuesEditedByUser { get; init; }
        public string? Brand { get; init; }
        public string? Category { get; init; }
        public NutrientsPayload? Per100Grams { get; init; }
        public IReadOnlyList<SavedFoodPortionValue>? Portions { get; init; }
        public IReadOnlyList<string>? Barcodes { get; init; }
    }

    internal sealed record NutrientsPayload(
        decimal? Kilocalories,
        decimal? ProteinGrams,
        decimal? CarbohydrateGrams,
        decimal? FatGrams,
        decimal? SaltGrams,
        decimal? FiberGrams,
        decimal? CaffeineMilligrams);

    private sealed record ArchivePayload(Guid SavedFoodId, long BaseVersion);
}
