using System.Reflection;
using System.Text.Json;
using Gainer.Core.Training;

namespace Gainer.Infrastructure.Catalog;

/// <summary>The embedded, static catalog of stretching, mobility and foam-rolling exercises.</summary>
internal static class MobilityCatalogSnapshot
{
    private const string ResourceSuffix = "Catalog.mobility-catalog.v1.json";
    private static readonly JsonSerializerOptions DeserializeOptions = new() { PropertyNameCaseInsensitive = true };
    private static readonly Lazy<MobilityCatalogDocument> DocumentHolder = new(Load);

    public static MobilityCatalogDocument Document => DocumentHolder.Value;

    private static MobilityCatalogDocument Load()
    {
        Assembly assembly = typeof(MobilityCatalogSnapshot).Assembly;
        string resourceName = assembly.GetManifestResourceNames()
            .Single(name => name.EndsWith(ResourceSuffix, StringComparison.Ordinal));
        using Stream stream = assembly.GetManifestResourceStream(resourceName)
            ?? throw new InvalidOperationException("The embedded mobility catalog is unavailable.");
        MobilityCatalogDocument? document = JsonSerializer.Deserialize<MobilityCatalogDocument>(stream, DeserializeOptions);
        if (document is null || document.SchemaVersion != 1 || document.Entries.Count == 0)
        {
            throw new InvalidOperationException("The embedded mobility catalog is invalid.");
        }

        if (document.Entries.Select(item => item.Id).Distinct().Count() != document.Entries.Count)
        {
            throw new InvalidOperationException("Mobility catalog IDs must be unique.");
        }

        foreach (MobilityCatalogEntry entry in document.Entries)
        {
            MobilityExerciseKinds.Parse(entry.Kind);
            if (entry.Regions.Count == 0 || entry.Regions.Any(region => MuscleRegions.Find(region) is null))
            {
                throw new InvalidOperationException("Every mobility catalog entry needs known body regions.");
            }
        }

        return document;
    }

    /// <summary>The entries as rows for seeding, with the catalog version of the document.</summary>
    public static IEnumerable<MobilityExercise> Rows() =>
        Document.Entries.Select(item => new MobilityExercise
        {
            Id = item.Id,
            Name = item.Name,
            EnglishName = item.EnglishName,
            Instructions = item.Instructions,
            Kind = MobilityExerciseKinds.Parse(item.Kind),
            Regions = [.. item.Regions],
            Equipment = item.Equipment,
            PerSide = item.PerSide,
            DefaultDurationSeconds = item.DefaultDurationSeconds,
            CatalogVersion = Document.CatalogVersion,
        });
}

internal sealed record MobilityCatalogDocument(
    int SchemaVersion,
    string CatalogVersion,
    string Source,
    IReadOnlyList<MobilityCatalogEntry> Entries);

internal sealed record MobilityCatalogEntry(
    Guid Id,
    string SourceId,
    string Name,
    string EnglishName,
    string Instructions,
    string Kind,
    IReadOnlyList<string> Regions,
    string Equipment,
    bool PerSide,
    int DefaultDurationSeconds);
