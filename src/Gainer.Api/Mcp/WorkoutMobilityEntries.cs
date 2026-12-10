using System.Text.Json;
using Gainer.Core.Training;
using ModelContextProtocol;

namespace Gainer.Api.Mcp;

/// <summary>
/// The block "Dehnen &amp; Mobilität" after a call of log_workout or update_workout: <paramref name="Entries"/> null
/// keeps the stored entries; <paramref name="Names"/> holds the German catalog names of stored and new entries.
/// </summary>
internal sealed record MobilityWrite(
    IReadOnlyList<WorkoutMobilityEntryValues>? Entries,
    IReadOnlyDictionary<Guid, string> Names);

/// <summary>Turns the mobilityEntries argument of the workout write tools into workout values and describes them.</summary>
internal static class WorkoutMobilityEntries
{
    private const string Field = "mobilityEntries";
    private const string Unnamed = "Eintrag";

    /// <summary>log_workout adds a new workout, so no entry may name an ID.</summary>
    internal static void EnsureNew(IReadOnlyList<MobilityEntryInput>? inputs)
    {
        if (inputs?.Any(input => input?.MobilityEntryId is not null) == true)
        {
            throw new McpException("log_workout adds a new workout; mobilityEntryId belongs to update_workout.");
        }
    }

    /// <summary>
    /// The entries after the call, resolved against the catalog. The catalog is loaded only when the call or the stored
    /// workout has entries.
    /// </summary>
    internal static async Task<MobilityWrite> ResolveAsync(
        IMobilityCatalogQueries mobility,
        IReadOnlyList<MobilityEntryInput>? inputs,
        IReadOnlyList<WorkoutMobilityEntryValues> stored,
        CancellationToken cancellationToken)
    {
        if (inputs is not { Count: > 0 } && stored.Count == 0)
        {
            return new MobilityWrite(inputs is null ? null : [], new Dictionary<Guid, string>());
        }

        IReadOnlyList<MobilityCatalogItem> items = await mobility.ListAsync(new MobilityCatalogFilter(), cancellationToken);
        Dictionary<Guid, MobilityCatalogItem> catalog = items.ToDictionary(item => item.Id);
        return new MobilityWrite(
            inputs is null ? null : Resolve(inputs, stored, catalog),
            catalog.ToDictionary(item => item.Key, item => item.Value.Name));
    }

    /// <summary>
    /// Everything that is saved, with generated IDs as tokens: the binding of a confirmation, the unchanged check and
    /// the key against double logging.
    /// </summary>
    internal static string Describe(IReadOnlyList<WorkoutMobilityEntryValues> entries, StableIds ids) =>
        JsonSerializer.Serialize(entries.Select(entry => new object[]
        {
            ids.Of(entry.MobilityEntryId), entry.MobilityExerciseId, entry.DurationSeconds, entry.PerSide,
        }));

    /// <summary>Entries in German for a result, e.g. „; Dehnen &amp; Mobilität: Wadendehnung 60 s je Seite“; empty without entries.</summary>
    internal static string Summary(IReadOnlyList<WorkoutMobilityEntryValues> entries, IReadOnlyDictionary<Guid, string> names) =>
        entries.Count == 0 ? string.Empty : $"; Dehnen & Mobilität: {string.Join(", ", entries.Select(entry => Text(entry, names)))}";

    /// <summary>
    /// What a correction changes in German, e.g. „Dehnen &amp; Mobilität: Wadendehnung 45 s je Seite, Katzenbuckel
    /// entfernen“; null when the entries stay as they are.
    /// </summary>
    internal static string? Changes(
        IReadOnlyList<WorkoutMobilityEntryValues> stored,
        IReadOnlyList<WorkoutMobilityEntryValues> after,
        IReadOnlyDictionary<Guid, string> names)
    {
        Dictionary<Guid, WorkoutMobilityEntryValues> before = stored.ToDictionary(entry => entry.MobilityEntryId);
        var changes = after
            .Where(entry => !before.TryGetValue(entry.MobilityEntryId, out WorkoutMobilityEntryValues? old) || old != entry)
            .Select(entry => Text(entry, names))
            .ToList();
        HashSet<Guid> remaining = after.Select(entry => entry.MobilityEntryId).ToHashSet();
        changes.AddRange(stored.Where(entry => !remaining.Contains(entry.MobilityEntryId))
            .Select(entry => $"{Text(entry, names)} entfernen"));
        if (changes.Count == 0 && !stored.SequenceEqual(after))
        {
            changes.Add("Reihenfolge");
        }

        return changes.Count == 0 ? null : $"Dehnen & Mobilität: {string.Join(", ", changes)}";
    }

    private static List<WorkoutMobilityEntryValues> Resolve(
        IReadOnlyList<MobilityEntryInput> inputs,
        IReadOnlyList<WorkoutMobilityEntryValues> stored,
        Dictionary<Guid, MobilityCatalogItem> catalog)
    {
        if (inputs.Count > WorkoutValidation.MaximumMobilityEntries)
        {
            throw new McpException($"A workout has at most {WorkoutValidation.MaximumMobilityEntries} mobility entries.");
        }

        Dictionary<Guid, WorkoutMobilityEntryValues> kept = stored.ToDictionary(entry => entry.MobilityEntryId);
        var seen = new HashSet<Guid>();
        var result = new List<WorkoutMobilityEntryValues>(inputs.Count);
        for (int index = 0; index < inputs.Count; index++)
        {
            string at = $"{Field}[{index}]";
            MobilityEntryInput input = inputs[index] ?? throw new McpException($"{at} is missing.");
            WorkoutMobilityEntryValues? previous = null;
            if (input.MobilityEntryId is { } id && (!kept.TryGetValue(id, out previous) || !seen.Add(id)))
            {
                throw new McpException(
                    $"{at}: The workout has no mobility entry with this ID, or it appears twice; get_workout shows them.");
            }

            result.Add(Entry(input, previous, catalog, at));
        }

        return result;
    }

    /// <summary>
    /// A kept entry keeps every omitted field and its "je Seite" while the exercise stays; a new or changed exercise
    /// takes "je Seite" from the catalog, and a new entry its default duration.
    /// </summary>
    private static WorkoutMobilityEntryValues Entry(
        MobilityEntryInput input,
        WorkoutMobilityEntryValues? previous,
        Dictionary<Guid, MobilityCatalogItem> catalog,
        string at)
    {
        MobilityCatalogItem? exercise = null;
        if (input.MobilityExerciseId is { } exerciseId)
        {
            exercise = catalog.GetValueOrDefault(exerciseId) ?? throw new McpException(
                $"{at}: No mobility exercise with ID {exerciseId:D}; search_mobility_exercises lists them.");
        }
        else if (previous is null)
        {
            throw new McpException($"{at}: A new entry needs mobilityExerciseId from search_mobility_exercises.");
        }

        int seconds = input.DurationSeconds ?? previous?.DurationSeconds ?? exercise!.DefaultDurationSeconds;
        if (seconds is < WorkoutValidation.MinimumMobilityDurationSeconds or > WorkoutValidation.MaximumMobilityDurationSeconds)
        {
            throw new McpException($"{at}.durationSeconds must be between 5 and 1800.");
        }

        bool sameExercise = previous is not null && (exercise is null || exercise.Id == previous.MobilityExerciseId);
        return new WorkoutMobilityEntryValues(
            previous?.MobilityEntryId ?? Guid.NewGuid(),
            exercise?.Id ?? previous!.MobilityExerciseId,
            seconds,
            sameExercise ? previous!.PerSide : exercise!.PerSide);
    }

    /// <summary>One entry as the app writes it, e.g. „Wadendehnung 60 s je Seite“.</summary>
    private static string Text(WorkoutMobilityEntryValues entry, IReadOnlyDictionary<Guid, string> names) =>
        $"{Name(entry, names)} {entry.DurationSeconds} s{(entry.PerSide ? " je Seite" : string.Empty)}";

    private static string Name(WorkoutMobilityEntryValues entry, IReadOnlyDictionary<Guid, string> names) =>
        names.GetValueOrDefault(entry.MobilityExerciseId, Unnamed);
}
