using System.ComponentModel;
using Gainer.Core.Connectors;
using Gainer.Core.Insights;
using Gainer.Core.Security;
using Gainer.Core.Training;
using ModelContextProtocol;
using ModelContextProtocol.Protocol;
using ModelContextProtocol.Server;

namespace Gainer.Api.Mcp;

/// <summary>
/// Creates, changes, archives and orders training plans for connected assistants with write permission. Plans reach
/// the phone as foreign changes, which the app merges into its waiting changes from sync protocol 7.
/// </summary>
[McpServerToolType]
public sealed class GainerTrainingPlanWriteTools(
    IConnectorWriter writer,
    ITrainingPlanQueries plans,
    ITrainingScheduleQueries schedules,
    IExerciseCatalogQueries catalog,
    ICardioTemplateQueries templates,
    ConnectorConfirmations confirmations,
    ConnectorWriteDeduplicator deduplicator,
    IUserContext userContext)
{
    private const int DefaultWorkingSets = 3;
    private const string ExerciseSource = "exercise";
    private const string PlanSource = "plan";

    [McpServerTool(Name = "save_training_plan", Title = "Trainingsplan speichern", ReadOnly = false, Destructive = true,
        Idempotent = false, OpenWorld = false, UseStructuredContent = true)]
    [Description("Creates a training plan or changes one (planId from list_training_plans). A plan has a name, " +
        "optional notes, previousValues (Exercise: a workout from the plan shows each exercise's values of its last " +
        "workout, the default; Plan: the values of the last workout from this plan) and entries in order: an exercise " +
        "by ID or name, warm-up and working sets, an optional repetition target (repetitionTarget range such as 8 to 10; " +
        "get_training_analysis progresses in this range), an optional superset label and notes. Passing entries replaces the " +
        "list in the given order; keep an existing entry by its EntryId (from get_training_plan), then omitted fields " +
        "keep their values. Cardio such as 5 minutes easy on the cross trainer before and 10 minutes easy cardio after " +
        "the workout belongs in cardioBlocks, not in the notes: passing cardioBlocks replaces them in the given order " +
        "(keep one by its CardioBlockId, then omitted fields keep their values); omitting it keeps them. A block's target " +
        "(heart rate zone, bpm range or interval template) prefills the start sheet when the user starts the block in the " +
        "app. Cardio blocks " +
        "are no sets. Omitted plan fields keep their values. Archived exercises are only allowed in entries " +
        "that already used them. A repeated identical call creating a plan within 2 minutes returns the first result " +
        "marked AlreadyDone; pass again=true only when the user wants a second plan with the same content. Propose " +
        "plans only when the user asks; prefer Gainer's recommendation from get_training_analysis when suggesting " +
        "changes." + TrainingWrites.ConfirmHint)]
    public async Task<WriteResult<TrainingPlanResult>> SaveTrainingPlan(
        RequestContext<CallToolRequestParams> request,
        [Description("ID of an existing plan to change; omit to create a plan.")] Guid? planId = null,
        [Description("Name, 1 to 160 characters; required for a new plan.")] string? name = null,
        [Description("Notes; an empty string clears them.")] string? notes = null,
        [Description("Exercise (default) or Plan: where a workout from this plan takes its previous values from.")] string? previousValues = null,
        [Description("The entries in order (at most 50); replaces all entries of an existing plan.")] IReadOnlyList<PlanEntryInput>? entries = null,
        [Description("The cardio blocks in order (at most 10); replaces all cardio blocks, an empty list removes them.")] IReadOnlyList<PlanCardioBlockInput>? cardioBlocks = null,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        [Description("New plan only: true to create it again although an identical call was saved less than 2 minutes ago.")] bool again = false,
        CancellationToken cancellationToken = default)
    {
        TrainingPlanDetail? existing = planId is { } id
            ? await plans.GetAsync(id, cancellationToken) ?? throw new McpException("No training plan with this ID.")
            : null;
        if (existing?.Plan.IsArchived == true)
        {
            throw new McpException("The plan is archived; archived plans cannot be changed.");
        }

        if (existing is null && string.IsNullOrWhiteSpace(name))
        {
            throw new McpException("A new plan needs a name.");
        }

        IReadOnlyList<CardioTemplateSnapshot> own = await templates.ListAsync(cancellationToken);
        IReadOnlyList<TrainingPlanCardioBlockValues> blocks = cardioBlocks is null
            ? existing?.Plan.CardioBlocks ?? []
            : PlanCardioBlocks.Resolve(cardioBlocks, existing?.Plan.CardioBlocks ?? [], own);
        (TrainingPlanValues values, IReadOnlyDictionary<Guid, string> names) =
            await ValuesAsync(existing, (name, notes, previousValues), entries, blocks, cancellationToken);
        if (existing is null)
        {
            // A retried call must not create the plan twice; generated IDs are tokens in the key.
            return await deduplicator.RunOnceAsync(request.User, "save_training_plan", Describe(values, []), again,
                () => SaveAsync(null, values, (names, own), cancellationToken), cancellationToken);
        }

        IReadOnlyList<Guid> stored = StoredIds(existing.Plan);
        if (Describe(values, stored) == Describe(existing.Plan, stored))
        {
            return new WriteResult<TrainingPlanResult>(WriteStatus.Unchanged, "Der Plan hatte schon diese Werte.",
                Result: GainerTrainingTools.Plan(existing));
        }

        string question = Question(existing, values, (names, own));
        string operation = string.Join('|', existing.Plan.PlanId, existing.Plan.Version, Describe(values, stored));
        if (confirmations.Check<TrainingPlanResult>(request, UserId(), operation, question, confirmationToken) is { } pending)
        {
            return pending;
        }

        return await SaveAsync(existing, values, (names, own), cancellationToken);
    }

    /// <summary>Creates the plan, or saves the confirmed change of <paramref name="existing"/>.</summary>
    private Task<WriteResult<TrainingPlanResult>> SaveAsync(
        TrainingPlanDetail? existing,
        TrainingPlanValues values,
        (IReadOnlyDictionary<Guid, string> Exercises, IReadOnlyList<CardioTemplateSnapshot> Templates) names,
        CancellationToken cancellationToken) =>
        TrainingWrites.RunAsync(writer, async (session, token) =>
        {
            TrainingPlanSnapshot saved = existing is null
                ? await session.CreateTrainingPlanAsync(values, token)
                : await UpdateAsync(session, existing, values, token);
            TrainingPlanDetail detail = await plans.GetAsync(saved.PlanId, token) ?? new TrainingPlanDetail(saved, names.Exercises);
            string cardio = saved.CardioBlocks.Count == 0 ? string.Empty : $"; Cardio: {PlanCardioBlocks.Summary(saved.CardioBlocks, names.Templates)}";
            string summary = $"Trainingsplan „{saved.Name}“ gespeichert ({Entries(saved.Entries, detail.ExerciseNames)}{cardio}).";
            return new WriteResult<TrainingPlanResult>(WriteStatus.Done, summary, Result: GainerTrainingTools.Plan(detail));
        }, cancellationToken);

    /// <summary>Saves the confirmed change unless the plan moved on since the confirmation.</summary>
    private async Task<TrainingPlanSnapshot> UpdateAsync(
        IConnectorWriteSession session,
        TrainingPlanDetail confirmed,
        TrainingPlanValues values,
        CancellationToken cancellationToken)
    {
        TrainingPlanDetail? current = await plans.GetAsync(confirmed.Plan.PlanId, cancellationToken);
        return current?.Plan.Version == confirmed.Plan.Version
            ? await session.UpdateTrainingPlanAsync(confirmed.Plan.Version, values, cancellationToken)
            : throw new McpException(TrainingWrites.ChangedSinceConfirmation);
    }

    [McpServerTool(Name = "archive_training_plan", Title = "Trainingsplan archivieren", ReadOnly = false,
        Destructive = true, Idempotent = false, OpenWorld = false, UseStructuredContent = true)]
    [Description("Archives a training plan (planId from list_training_plans), as in the app: it disappears from the " +
        "plan list, logged workouts stay, and days of the training schedule that plan it become rest days." +
        TrainingWrites.ConfirmHint)]
    public async Task<WriteResult<TrainingPlanResult>> ArchiveTrainingPlan(
        RequestContext<CallToolRequestParams> request,
        [Description("ID of the plan.")] Guid planId,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        CancellationToken cancellationToken = default)
    {
        TrainingPlanDetail existing = await plans.GetAsync(planId, cancellationToken)
            ?? throw new McpException("No training plan with this ID.");
        if (existing.Plan.IsArchived)
        {
            return new WriteResult<TrainingPlanResult>(WriteStatus.Unchanged, "Der Plan ist schon archiviert.",
                Result: GainerTrainingTools.Plan(existing));
        }

        StoredTrainingSchedule? schedule = await schedules.GetStoredAsync(cancellationToken);
        bool scheduled = schedule is { IsDeleted: false } live && live.Schedule.Slots.Any(slot => slot.PlanId == planId);
        string question = $"Trainingsplan „{existing.Plan.Name}“ archivieren?" +
            (scheduled ? " Seine Tage im Trainingsrhythmus werden zu Ruhetagen." : string.Empty);
        if (confirmations.Check<TrainingPlanResult>(request, UserId(), $"{planId}|{existing.Plan.Version}", question,
            confirmationToken) is { } pending)
        {
            return pending;
        }

        return await TrainingWrites.RunAsync(writer, async (session, token) =>
        {
            TrainingPlanDetail current = await plans.GetAsync(planId, token) ?? throw new McpException("Not found.");
            if (current.Plan.Version != existing.Plan.Version)
            {
                throw new McpException(TrainingWrites.ChangedSinceConfirmation);
            }

            TrainingPlanSnapshot saved = await session.ArchiveTrainingPlanAsync(planId, existing.Plan.Version, token);
            return new WriteResult<TrainingPlanResult>(WriteStatus.Done, $"Trainingsplan „{saved.Name}“ archiviert.",
                Result: GainerTrainingTools.Plan(new TrainingPlanDetail(saved, current.ExerciseNames)));
        }, cancellationToken);
    }

    [McpServerTool(Name = "reorder_training_plans", Title = "Trainingspläne sortieren", ReadOnly = false,
        Destructive = false, Idempotent = true, OpenWorld = false, UseStructuredContent = true)]
    [Description("Sets the order of the active training plans, as when sorting them in the app. Pass every active " +
        "plan (IDs from list_training_plans) exactly once, in the new order." + TrainingWrites.WriteHint)]
    public async Task<WriteResult<TrainingPlansResult>> ReorderTrainingPlans(
        [Description("IDs of all active plans in the new order.")] IReadOnlyList<Guid> planIds,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(planIds);
        return await TrainingWrites.RunAsync(writer, async (session, token) =>
        {
            IReadOnlyList<TrainingPlanDetail> active = await plans.ListAsync(includeArchived: false, token);
            HashSet<Guid> activeIds = active.Select(plan => plan.Plan.PlanId).ToHashSet();
            if (planIds.Count != active.Count || planIds.Distinct().Count() != planIds.Count || !planIds.All(activeIds.Contains))
            {
                throw new McpException("Pass every active plan exactly once; list_training_plans shows them.");
            }

            if (active.Select(plan => plan.Plan.PlanId).SequenceEqual(planIds))
            {
                return new WriteResult<TrainingPlansResult>(WriteStatus.Unchanged, "Die Pläne hatten schon diese Reihenfolge.",
                    Result: new TrainingPlansResult(active.Select(GainerTrainingTools.Plan).ToList()));
            }

            Dictionary<Guid, TrainingPlanDetail> byId = active.ToDictionary(plan => plan.Plan.PlanId);
            await session.ReorderTrainingPlansAsync(
                planIds.Select(id => new TrainingPlanVersion(id, byId[id].Plan.Version)).ToList(), token);
            IReadOnlyList<TrainingPlanDetail> saved = await plans.ListAsync(includeArchived: false, token);
            return new WriteResult<TrainingPlansResult>(WriteStatus.Done,
                "Neue Reihenfolge: " + string.Join(", ", saved.Select(plan => $"„{plan.Plan.Name}“")) + ".",
                Result: new TrainingPlansResult(saved.Select(GainerTrainingTools.Plan).ToList()));
        }, cancellationToken);
    }

    /// <summary>The plan after the call: omitted fields keep their values, entries replace the list in order.</summary>
    private async Task<(TrainingPlanValues Values, IReadOnlyDictionary<Guid, string> Names)> ValuesAsync(
        TrainingPlanDetail? existing,
        (string? Name, string? Notes, string? PreviousValues) fields,
        IReadOnlyList<PlanEntryInput>? entries,
        IReadOnlyList<TrainingPlanCardioBlockValues> cardioBlocks,
        CancellationToken cancellationToken)
    {
        (string? name, string? notes, string? previousValues) = fields;
        TrainingPlanSnapshot? plan = existing?.Plan;
        var names = new Dictionary<Guid, string>(existing?.ExerciseNames ?? new Dictionary<Guid, string>());
        IReadOnlyList<TrainingPlanEntryValues> values = entries is null
            ? plan?.Entries ?? []
            : await EntriesAsync(plan, entries, names, cancellationToken);
        return (new TrainingPlanValues(
            plan?.PlanId ?? Guid.NewGuid(),
            string.IsNullOrWhiteSpace(name) ? plan!.Name : name.Trim(),
            TrainingWrites.Text(notes, plan?.Notes),
            Source(previousValues, plan?.PreviousValueSource),
            values,
            cardioBlocks), names);
    }

    private async Task<IReadOnlyList<TrainingPlanEntryValues>> EntriesAsync(
        TrainingPlanSnapshot? plan,
        IReadOnlyList<PlanEntryInput> entries,
        Dictionary<Guid, string> names,
        CancellationToken cancellationToken)
    {
        Dictionary<Guid, TrainingPlanEntryValues> kept = (plan?.Entries ?? []).ToDictionary(entry => entry.EntryId);
        (List<ExerciseSelector> selectors, Dictionary<int, int> selectorIndex) = Selectors(entries, kept);
        IReadOnlyList<CatalogExerciseInput> exercises =
            await TrainingWrites.ExercisesAsync(catalog, selectors, "entries", cancellationToken);
        foreach (CatalogExerciseInput exercise in exercises)
        {
            names[exercise.ExerciseId] = exercise.Name;
        }

        var supersets = new SupersetLabels((plan?.Entries ?? []).Select(entry => entry.SupersetId));
        var result = new List<TrainingPlanEntryValues>(entries.Count);
        for (int index = 0; index < entries.Count; index++)
        {
            PlanEntryInput entry = entries[index];
            TrainingPlanEntryValues? previous = entry.EntryId is { } entryId ? kept[entryId] : null;
            Guid exerciseId = selectorIndex.TryGetValue(index, out int position)
                ? exercises[position].ExerciseId
                : previous!.ExerciseId;
            result.Add(new TrainingPlanEntryValues(
                previous?.EntryId ?? Guid.NewGuid(),
                exerciseId,
                entry.WarmupSets ?? previous?.WarmupSets ?? 0,
                entry.WorkingSets ?? previous?.WorkingSets ?? DefaultWorkingSets,
                TrainingWrites.Text(entry.Notes, previous?.Notes),
                entry.Superset is null ? previous?.SupersetId : supersets.Map(entry.Superset),
                entry.RepetitionTarget is { } target ? ParseTarget(target, $"entries[{index}]") : previous?.RepetitionTarget));
        }

        return result;
    }

    private static RepetitionTarget ParseTarget(RepetitionTargetInput input, string at)
    {
        var target = new RepetitionTarget(input.Type?.Trim().ToLowerInvariant() ?? string.Empty)
        {
            Low = input.Low,
            High = input.High,
        };
        return target.IsValid()
            ? target
            : throw new McpException($"{at}.repetitionTarget must be none, or range with 1 <= low <= high <= 100.");
    }

    /// <summary>Checks the entry arguments and collects the exercises to look up: new entries and changed exercises.</summary>
    private static (List<ExerciseSelector> Selectors, Dictionary<int, int> Index) Selectors(
        IReadOnlyList<PlanEntryInput> entries,
        Dictionary<Guid, TrainingPlanEntryValues> kept)
    {
        if (entries.Count > TrainingPlanValidation.MaximumEntries)
        {
            throw new McpException($"A plan has at most {TrainingPlanValidation.MaximumEntries} entries.");
        }

        var seen = new HashSet<Guid>();
        var selectors = new List<ExerciseSelector>();
        var index = new Dictionary<int, int>();
        for (int position = 0; position < entries.Count; position++)
        {
            PlanEntryInput entry = entries[position] ?? throw new McpException($"entries[{position}] is missing.");
            if (entry.EntryId is { } entryId && (!kept.ContainsKey(entryId) || !seen.Add(entryId)))
            {
                throw new McpException(
                    $"entries[{position}]: The plan has no entry with this ID, or it appears twice; get_training_plan shows them.");
            }

            if (entry.EntryId is null || entry.ExerciseId is not null || entry.ExerciseName is not null)
            {
                index[position] = selectors.Count;
                selectors.Add(TrainingWrites.Selector(entry.ExerciseId, entry.ExerciseName, $"entries[{position}]"));
            }
        }

        return (selectors, index);
    }

    private static string Source(string? argument, string? current)
    {
        if (argument is null) return current ?? ExerciseSource;
        return argument.Trim().ToLowerInvariant() switch
        {
            ExerciseSource => ExerciseSource,
            PlanSource => PlanSource,
            _ => throw new McpException("previousValues must be Exercise or Plan."),
        };
    }

    private static string Question(
        TrainingPlanDetail existing,
        TrainingPlanValues values,
        (IReadOnlyDictionary<Guid, string> Exercises, IReadOnlyList<CardioTemplateSnapshot> Templates) names)
    {
        TrainingPlanSnapshot plan = existing.Plan;
        var changes = new List<string>();
        if (values.Name != plan.Name) changes.Add($"neuer Name „{values.Name}“");
        if (values.Notes != plan.Notes) changes.Add(values.Notes is null ? "Notizen entfernen" : "Notizen ändern");
        if (values.PreviousValueSource != plan.PreviousValueSource)
        {
            changes.Add(values.PreviousValueSource == PlanSource ? "Vorwerte aus diesem Plan" : "Vorwerte aus dem letzten Training je Übung");
        }

        // Kept and new entries and superset IDs count, so regrouping or replacing an entry shows the list too.
        IReadOnlyList<Guid> stored = StoredIds(plan);
        if (DescribeEntries(values.Entries, stored) != DescribeEntries(plan.Entries, stored))
        {
            changes.Add($"Übungen: {Entries(values.Entries, names.Exercises)}");
        }

        if (PlanCardioBlocks.Describe(values.CardioBlocks ?? [], new StableIds(stored)) !=
            PlanCardioBlocks.Describe(plan.CardioBlocks, new StableIds(stored)))
        {
            changes.Add($"Cardio: {PlanCardioBlocks.Summary(values.CardioBlocks ?? [], names.Templates)}");
        }

        if (changes.Count == 0) changes.Add("Einträge und Supersets neu zuordnen");
        return $"Trainingsplan „{plan.Name}“ ändern: {string.Join("; ", changes)}?";
    }

    /// <summary>Entries in German, e.g. „Bankdrücken (3 Sätze, Ziel 8–10 Wdh., Superset A)“.</summary>
    private static string Entries(IReadOnlyList<TrainingPlanEntryValues> entries, IReadOnlyDictionary<Guid, string> names)
    {
        if (entries.Count == 0) return "keine Übungen";
        var letters = new Dictionary<Guid, char>();
        foreach (Guid superset in entries.Select(entry => entry.SupersetId).OfType<Guid>())
        {
            letters.TryAdd(superset, (char)('A' + (letters.Count % 26)));
        }

        return string.Join(", ", entries.Select(entry =>
        {
            string superset = entry.SupersetId is { } id ? $", Superset {letters[id]}" : string.Empty;
            string target = entry.RepetitionTarget?.OrNull() is { } range ? $", {range.Label()}" : string.Empty;
            return $"{names.GetValueOrDefault(entry.ExerciseId, "Übung")} " +
                $"({TrainingWrites.Sets(entry.WarmupSets, entry.WorkingSets)}{target}{superset})";
        }));
    }

    /// <summary>Entry and superset IDs the stored plan has; others are tokens in a description.</summary>
    private static Guid[] StoredIds(TrainingPlanSnapshot plan) =>
        plan.Entries.Select(entry => entry.EntryId)
            .Concat(plan.Entries.Select(entry => entry.SupersetId).OfType<Guid>())
            .Concat(plan.CardioBlocks.Select(block => block.CardioBlockId))
            .ToArray();

    /// <summary>
    /// Everything of a plan that is saved, with generated IDs as tokens: the binding of a confirmation, the unchanged
    /// check and the key against creating a plan twice.
    /// </summary>
    private static string Describe(TrainingPlanValues plan, IReadOnlyList<Guid> stored) =>
        string.Join('|', plan.Name.Trim(), plan.Notes?.Trim(), plan.PreviousValueSource, DescribeEntries(plan.Entries, stored),
            PlanCardioBlocks.Describe(plan.CardioBlocks ?? [], new StableIds(stored)));

    private static string Describe(TrainingPlanSnapshot plan, IReadOnlyList<Guid> stored) =>
        string.Join('|', plan.Name.Trim(), plan.Notes?.Trim(), plan.PreviousValueSource, DescribeEntries(plan.Entries, stored),
            PlanCardioBlocks.Describe(plan.CardioBlocks, new StableIds(stored)));

    private static string DescribeEntries(IReadOnlyList<TrainingPlanEntryValues> entries, IReadOnlyList<Guid> stored)
    {
        var ids = new StableIds(stored);
        return string.Join(';', entries.Select(entry => string.Join(',', ids.Of(entry.EntryId), entry.ExerciseId,
            entry.WarmupSets, entry.WorkingSets, entry.RepetitionTarget?.Low, entry.RepetitionTarget?.High,
            entry.Notes?.Trim(), ids.Of(entry.SupersetId))));
    }

    private Guid UserId() => userContext.UserId ?? throw new McpException("No user.");
}
