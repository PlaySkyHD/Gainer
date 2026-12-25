using System.ComponentModel;
using Gainer.Core.Connectors;
using Gainer.Core.Insights;
using Gainer.Core.Security;
using Gainer.Core.Training;
using ModelContextProtocol;
using ModelContextProtocol.Protocol;
using ModelContextProtocol.Server;

namespace Gainer.Api.Mcp;

/// <summary>Creates, changes, archives and merges the user's own exercises; catalog exercises stay unchanged.</summary>
[McpServerToolType]
public sealed class GainerExerciseWriteTools(
    IConnectorWriter writer,
    IExerciseCatalogQueries catalog,
    IExerciseResolver exercises,
    ConnectorConfirmations confirmations,
    IUserContext userContext)
{
    private const string TypeNames = "Strength, BodyweightLoaded, BodyweightOnly or Assisted for repetitions, Duration (held for " +
        "a time), DurationLoaded (held with added weight) or Carry (weight over a distance or time)";

    private const string MuscleHint = "Muscle keys as in search_exercises: " +
        "chest, frontDelts, sideDelts, rearDelts, rotatorCuff, biceps, triceps, forearms, abs, obliques, lats, traps, " +
        "lowerBack, glutes, quads, hamstrings, adductors, calves.";

    [McpServerTool(Name = "save_exercise", Title = "Eigene Übung speichern", ReadOnly = false, Destructive = true,
        Idempotent = false, OpenWorld = false, UseStructuredContent = true)]
    [Description("Creates an own exercise or changes one (exerciseId of an own exercise from search_exercises): name, " +
        "type (" + TypeNames + "), up to 3 primary and 6 secondary muscles, " +
        "equipment, description, notes, body-weight share (0 to 1) and weight factor (above 0 to 10). Omitted fields " +
        "keep their values; an empty string clears a text, an empty list a muscle list. Catalog exercises cannot be " +
        "changed. A new exercise must not repeat the name of an active exercise; use that one instead. " + MuscleHint +
        TrainingWrites.ConfirmHint)]
    public async Task<WriteResult<OwnExerciseResult>> SaveExercise(
        RequestContext<CallToolRequestParams> request,
        [Description("ID of an own exercise to change; omit to create one.")] Guid? exerciseId = null,
        [Description("Name, 1 to 160 characters; required for a new exercise.")] string? name = null,
        [Description(TypeNames + "; required for a new exercise.")] string? type = null,
        [Description("Primary muscles (at most 3).")] IReadOnlyList<string>? primaryMuscles = null,
        [Description("Secondary muscles (at most 6).")] IReadOnlyList<string>? secondaryMuscles = null,
        [Description("Equipment, e.g. Kurzhantel.")] string? equipment = null,
        [Description("Description.")] string? description = null,
        [Description("Notes.")] string? notes = null,
        [Description("Share of the body weight that counts as load, 0 to 1.")] decimal? bodyweightFactor = null,
        [Description("Factor on the entered weight, above 0 to 10 (e.g. 2 for dumbbells entered per hand).")] decimal? weightFactor = null,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        CancellationToken cancellationToken = default)
    {
        ExerciseCatalogItem? existing = exerciseId is { } id ? await OwnAsync(id, cancellationToken) : null;
        if (existing is null && (string.IsNullOrWhiteSpace(name) || string.IsNullOrWhiteSpace(type)))
        {
            throw new McpException("A new exercise needs name and type.");
        }

        CustomExerciseValues values = Values(existing, new CustomExerciseValues(
            name ?? string.Empty,
            type ?? string.Empty,
            description,
            Equipment: equipment,
            Notes: notes,
            BodyweightFactor: bodyweightFactor,
            WeightFactor: weightFactor,
            PrimaryMuscles: primaryMuscles,
            SecondaryMuscles: secondaryMuscles));
        if (existing is null || !string.Equals(values.Name, existing.Name, StringComparison.OrdinalIgnoreCase))
        {
            await EnsureNewNameAsync(values.Name, cancellationToken);
        }

        if (existing is not null)
        {
            if (Describe(values) == Describe(Values(existing)))
            {
                return new WriteResult<OwnExerciseResult>(WriteStatus.Unchanged, "Die Übung hatte schon diese Werte.",
                    Result: Result(existing.Id, Values(existing), isArchived: false));
            }

            string question = $"Eigene Übung „{existing.Name}“ ändern: {Changes(Values(existing), values)}?";
            if (confirmations.Check<OwnExerciseResult>(request, UserId(), $"{existing.Id}|{existing.Version}|{Describe(values)}",
                question, confirmationToken) is { } pending)
            {
                return pending;
            }
        }

        return await TrainingWrites.RunTimedSetsAsync(writer, async (session, token) =>
        {
            CustomExerciseSnapshot saved;
            if (existing is null)
            {
                saved = await session.CreateCustomExerciseAsync(Guid.NewGuid(), values, token);
            }
            else
            {
                await CurrentAsync(existing.Id, existing.Version, token);
                saved = await session.UpdateCustomExerciseAsync(existing.Id, existing.Version, values, token);
            }

            return new WriteResult<OwnExerciseResult>(WriteStatus.Done, $"Eigene Übung „{saved.Values.Name}“ gespeichert.",
                Result: Result(saved.ExerciseId, saved.Values, saved.IsArchived));
        }, cancellationToken);
    }

    [McpServerTool(Name = "archive_exercise", Title = "Eigene Übung archivieren", ReadOnly = false, Destructive = true,
        Idempotent = false, OpenWorld = false, UseStructuredContent = true)]
    [Description("Archives an own exercise (by ID or name), as in the app: it can no longer be chosen for new plan " +
        "entries, while plans and workouts that use it keep it. Catalog exercises cannot be archived." +
        TrainingWrites.ConfirmHint)]
    public async Task<WriteResult<OwnExerciseResult>> ArchiveExercise(
        RequestContext<CallToolRequestParams> request,
        [Description("ID of the own exercise.")] Guid? exerciseId = null,
        [Description("Name of the own exercise when no ID is given.")] string? name = null,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        CancellationToken cancellationToken = default)
    {
        CatalogExerciseInput found = await FindAsync(exerciseId, name, "exercise", cancellationToken);
        if (!found.IsCustom)
        {
            throw new McpException("Catalog exercises cannot be archived; only own exercises.");
        }

        ExerciseCatalogItem item = await exercises.ResolveAsync(found.ExerciseId, includeArchived: true, cancellationToken)
            ?? throw new McpException("No exercise with this ID.");
        if (found.IsArchived)
        {
            return new WriteResult<OwnExerciseResult>(WriteStatus.Unchanged, "Die Übung ist schon archiviert.",
                Result: Result(item.Id, Values(item), isArchived: true));
        }

        string question = $"Eigene Übung „{item.Name}“ archivieren? Pläne und Trainings mit ihr bleiben unverändert.";
        if (confirmations.Check<OwnExerciseResult>(request, UserId(), $"{item.Id}|{item.Version}", question,
            confirmationToken) is { } pending)
        {
            return pending;
        }

        return await TrainingWrites.RunTimedSetsAsync(writer, async (session, token) =>
        {
            await CurrentAsync(item.Id, item.Version, token);
            CustomExerciseSnapshot saved = await session.ArchiveCustomExerciseAsync(item.Id, item.Version, token);
            return new WriteResult<OwnExerciseResult>(WriteStatus.Done, $"Eigene Übung „{saved.Values.Name}“ archiviert.",
                Result: Result(saved.ExerciseId, saved.Values, saved.IsArchived));
        }, cancellationToken);
    }

    [McpServerTool(Name = "merge_exercises", Title = "Übungen zusammenführen", ReadOnly = false, Destructive = true,
        Idempotent = false, OpenWorld = false, UseStructuredContent = true)]
    [Description("Merges an own exercise (source) into another active exercise (target, own or from the catalog), as " +
        "in the app: every workout and plan entry of the source then uses the target, the source is archived; names " +
        "shown in past workouts stay. Not possible while the phone records a workout with the source. This cannot be " +
        "undone." + TrainingWrites.ConfirmHint)]
    public async Task<WriteResult<ExerciseMergeResult>> MergeExercises(
        RequestContext<CallToolRequestParams> request,
        [Description("ID of the own exercise to merge away.")] Guid? sourceExerciseId = null,
        [Description("Name of the source when no ID is given.")] string? sourceName = null,
        [Description("ID of the exercise to keep.")] Guid? targetExerciseId = null,
        [Description("Name of the target when no ID is given.")] string? targetName = null,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        CancellationToken cancellationToken = default)
    {
        CatalogExerciseInput source = await FindAsync(sourceExerciseId, sourceName, "source", cancellationToken);
        CatalogExerciseInput target = await FindAsync(targetExerciseId, targetName, "target", cancellationToken);
        if (!source.IsCustom || source.IsArchived)
        {
            throw new McpException("The source must be an active own exercise.");
        }

        if (target.IsArchived || target.ExerciseId == source.ExerciseId)
        {
            throw new McpException("The target must be another active exercise.");
        }

        long sourceVersion = await VersionAsync(source.ExerciseId, cancellationToken);
        long? targetVersion = target.IsCustom ? await VersionAsync(target.ExerciseId, cancellationToken) : null;
        string question = $"„{source.Name}“ mit „{target.Name}“ zusammenführen? Alle Trainings und Pläne mit „{source.Name}“ " +
            $"nutzen danach „{target.Name}“, und „{source.Name}“ wird archiviert. Das lässt sich nicht rückgängig machen.";
        string operation = string.Join('|', source.ExerciseId, sourceVersion, target.ExerciseId, targetVersion);
        if (confirmations.Check<ExerciseMergeResult>(request, UserId(), operation, question, confirmationToken) is { } pending)
        {
            return pending;
        }

        return await TrainingWrites.RunTimedSetsAsync(writer, async (session, token) =>
        {
            await CurrentAsync(source.ExerciseId, sourceVersion, token);
            if (targetVersion is { } version) await CurrentAsync(target.ExerciseId, version, token);
            MergeExercisesResult merged = await session.MergeExercisesAsync(
                source.ExerciseId, sourceVersion, target.ExerciseId, targetVersion, token);
            return new WriteResult<ExerciseMergeResult>(WriteStatus.Done,
                $"„{source.Name}“ mit „{target.Name}“ zusammengeführt: {merged.UpdatedWorkoutCount} Trainings und " +
                $"{merged.UpdatedPlanCount} Pläne umgestellt.",
                Result: new ExerciseMergeResult(source.ExerciseId, target.ExerciseId, target.Name,
                    merged.UpdatedWorkoutCount, merged.UpdatedPlanCount));
        }, cancellationToken);
    }

    /// <summary>An own, active exercise with all its values; catalog, archived, unknown and foreign ones are tool errors.</summary>
    private async Task<ExerciseCatalogItem> OwnAsync(Guid exerciseId, CancellationToken cancellationToken)
    {
        CatalogExerciseInput found = await FindAsync(exerciseId, null, "exerciseId", cancellationToken);
        if (!found.IsCustom)
        {
            throw new McpException("Catalog exercises cannot be changed; save_exercise changes own exercises only.");
        }

        if (found.IsArchived)
        {
            throw new McpException("The exercise is archived; archived exercises cannot be changed.");
        }

        return await exercises.ResolveAsync(exerciseId, includeArchived: false, cancellationToken)
            ?? throw new McpException("No exercise with this ID.");
    }

    private async Task<CatalogExerciseInput> FindAsync(Guid? exerciseId, string? name, string field, CancellationToken cancellationToken) =>
        (await TrainingWrites.ExercisesAsync(catalog, [TrainingWrites.Selector(exerciseId, name, field)], field, cancellationToken))[0];

    private async Task<long> VersionAsync(Guid exerciseId, CancellationToken cancellationToken) =>
        (await exercises.ResolveAsync(exerciseId, includeArchived: true, cancellationToken)
            ?? throw new McpException("No exercise with this ID.")).Version;

    /// <summary>The exercise inside the write; a version other than the confirmed one needs a new confirmation.</summary>
    private async Task CurrentAsync(Guid exerciseId, long confirmedVersion, CancellationToken cancellationToken)
    {
        ExerciseCatalogItem? current = await exercises.ResolveAsync(exerciseId, includeArchived: true, cancellationToken);
        if (current is null || current.Version != confirmedVersion)
        {
            throw new McpException(TrainingWrites.ChangedSinceConfirmation);
        }
    }

    /// <summary>A new name must not repeat an active exercise, so the assistant does not copy the catalog.</summary>
    private async Task EnsureNewNameAsync(string name, CancellationToken cancellationToken)
    {
        if (name.Length > ExerciseNameResolver.MaximumNameLength) return;
        ExerciseLookup lookup = (await catalog.LookupAsync([new ExerciseSelector(null, name)], cancellationToken))[0];
        IEnumerable<CatalogExerciseInput> matches = lookup.Exercise is { } exercise ? [exercise] : lookup.Candidates;
        foreach (CatalogExerciseInput match in matches)
        {
            if (!match.IsArchived && string.Equals(match.Name.Trim(), name, StringComparison.OrdinalIgnoreCase))
            {
                throw new McpException(
                    $"An active exercise is already called „{match.Name}“ (ID {match.ExerciseId}); use it or choose another name.");
            }
        }
    }

    /// <summary>
    /// The exercise after the call: the arguments (<paramref name="arguments"/>, empty name or type when not given) over
    /// the stored values; null keeps a value, an empty text or list clears it.
    /// </summary>
    private static CustomExerciseValues Values(ExerciseCatalogItem? existing, CustomExerciseValues arguments) => new(
        string.IsNullOrWhiteSpace(arguments.Name) ? existing!.Name : arguments.Name.Trim(),
        string.IsNullOrWhiteSpace(arguments.ExerciseType)
            ? ExerciseTypes.ToStorageValue(existing!.ExerciseType)
            : Type(arguments.ExerciseType),
        TrainingWrites.Text(arguments.Description, existing?.Description),
        existing?.TargetMuscle,
        existing?.MuscleGroup,
        TrainingWrites.Text(arguments.Equipment, existing?.Equipment),
        TrainingWrites.Text(arguments.Notes, existing?.Notes),
        arguments.BodyweightFactor ?? existing?.BodyweightFactor,
        arguments.WeightFactor ?? existing?.WeightFactor,
        Muscles(arguments.PrimaryMuscles, existing?.PrimaryMuscles),
        Muscles(arguments.SecondaryMuscles, existing?.SecondaryMuscles));

    /// <summary>The stored values of an exercise.</summary>
    private static CustomExerciseValues Values(ExerciseCatalogItem item) => new(
        item.Name,
        ExerciseTypes.ToStorageValue(item.ExerciseType),
        item.Description,
        item.TargetMuscle,
        item.MuscleGroup,
        item.Equipment,
        item.Notes,
        item.BodyweightFactor,
        item.WeightFactor,
        item.PrimaryMuscles,
        item.SecondaryMuscles);

    private static string Type(string type) =>
        ExerciseTypes.TryParse(type.Trim(), out ExerciseType parsed)
            ? ExerciseTypes.ToStorageValue(parsed)
            : throw new McpException($"type must be {TypeNames}.");

    /// <summary>Muscle keys in their canonical spelling; unknown keys stay and the handler rejects them.</summary>
    private static IReadOnlyList<string> Muscles(IReadOnlyList<string>? argument, IReadOnlyList<string>? current) =>
        argument is null
            ? current ?? []
            : argument.Select(key => MuscleKeys.Canonical(key?.Trim()) ?? key?.Trim() ?? string.Empty).ToArray();

    /// <summary>Everything of an exercise that is saved: the binding of a confirmation and the unchanged check.</summary>
    private static string Describe(CustomExerciseValues values) => string.Join('|',
        values.Name.Trim(),
        values.ExerciseType.ToUpperInvariant(),
        values.Description,
        values.Equipment,
        values.Notes,
        TrainingWrites.Invariant(values.BodyweightFactor),
        TrainingWrites.Invariant(values.WeightFactor),
        string.Join(',', values.PrimaryMuscles ?? []),
        string.Join(',', values.SecondaryMuscles ?? []));

    private static string Changes(CustomExerciseValues before, CustomExerciseValues after)
    {
        var changes = new List<string>();
        if (after.Name != before.Name) changes.Add($"Name „{after.Name}“");
        if (!string.Equals(after.ExerciseType, before.ExerciseType, StringComparison.OrdinalIgnoreCase)) changes.Add($"Typ {after.ExerciseType}");
        if (!(after.PrimaryMuscles ?? []).SequenceEqual(before.PrimaryMuscles ?? []) ||
            !(after.SecondaryMuscles ?? []).SequenceEqual(before.SecondaryMuscles ?? []))
        {
            changes.Add($"Muskeln {string.Join(", ", after.PrimaryMuscles ?? [])} (Hilfsmuskeln {string.Join(", ", after.SecondaryMuscles ?? [])})");
        }

        if (after.Equipment != before.Equipment) changes.Add($"Gerät „{after.Equipment}“");
        if (after.BodyweightFactor != before.BodyweightFactor || after.WeightFactor != before.WeightFactor)
        {
            changes.Add("Rechenfaktoren");
        }

        if (after.Description != before.Description || after.Notes != before.Notes) changes.Add("Beschreibung oder Notizen");
        return string.Join("; ", changes);
    }

    private static OwnExerciseResult Result(Guid exerciseId, CustomExerciseValues values, bool isArchived) => new(
        exerciseId,
        values.Name,
        ExerciseTypes.Parse(values.ExerciseType),
        values.Equipment,
        isArchived,
        values.PrimaryMuscles ?? [],
        values.SecondaryMuscles ?? [],
        values.BodyweightFactor,
        values.WeightFactor,
        values.Description,
        values.Notes);

    private Guid UserId() => userContext.UserId ?? throw new McpException("No user.");
}

/// <summary>An own exercise after a write.</summary>
public sealed record OwnExerciseResult(
    Guid ExerciseId,
    string Name,
    ExerciseType Type,
    string? Equipment,
    bool Archived,
    IReadOnlyList<string> PrimaryMuscles,
    IReadOnlyList<string> SecondaryMuscles,
    decimal? BodyweightFactor,
    decimal? WeightFactor,
    string? Description,
    string? Notes);

/// <summary>The result of merging two exercises: the kept exercise and how many workouts and plans now use it.</summary>
public sealed record ExerciseMergeResult(
    Guid ArchivedExerciseId,
    Guid KeptExerciseId,
    string KeptExerciseName,
    int UpdatedWorkouts,
    int UpdatedPlans);
