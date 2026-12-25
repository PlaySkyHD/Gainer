using System.ComponentModel;
using System.Globalization;
using Gainer.Core.Connectors;
using Gainer.Core.Insights;
using Gainer.Core.Security;
using Gainer.Core.Training;
using ModelContextProtocol;
using ModelContextProtocol.Protocol;
using ModelContextProtocol.Server;

namespace Gainer.Api.Mcp;

/// <summary>
/// Logs, corrects and deletes finished strength workouts for connected assistants with write permission. A workout the
/// phone is recording (without end) is never touched.
/// </summary>
[McpServerToolType]
public sealed class GainerWorkoutWriteTools(
    IConnectorWriter writer,
    IWorkoutHistoryQueries workouts,
    ITrainingPlanQueries plans,
    IExerciseCatalogQueries catalog,
    IMobilityCatalogQueries mobility,
    ICardioSessionQueries cardio,
    ConnectorConfirmations confirmations,
    ConnectorWriteDeduplicator deduplicator,
    IUserContext userContext,
    TimeProvider timeProvider,
    WorkoutEnergy energy)
{
    private const string DefaultTitle = "Training";
    private const string ExerciseSource = "exercise";
    private const int MaximumMinutes = 600;
    private const string Recording = "The phone is recording this workout right now; it can be changed once the user " +
        "has finished it in the Gainer app.";

    [McpServerTool(Name = "log_workout", Title = "Training eintragen", ReadOnly = false, Destructive = false,
        Idempotent = false, OpenWorld = false, UseStructuredContent = true)]
    [Description("Adds a finished strength workout of a past local day (today back to 30 days ago) with its " +
        "exercises and sets, as if it had been recorded in the app; running workouts are recorded on the phone only. " +
        "Each exercise by ID or name (resolved like get_exercise_context) with its sets in order: type Normal, Warmup or " +
        "Dropset, weight in kg, repetitions, optional reps in reserve. Exercises of type Duration and DurationLoaded take " +
        "DurationSeconds instead of repetitions (DurationLoaded with an optional weight), type Carry takes a weight with " +
        "DistanceMeters or DurationSeconds. The workout must be over: startTime plus " +
        "durationMinutes may not lie in the future. With a plan (planId or planName) the workout counts for that plan " +
        "in the training rhythm, takes the plan's name and previous-value setting and, as in the app, the plan's cardio " +
        "blocks; completedCardioBlockIds ticks them off. mobilityEntries adds the block \"Dehnen & Mobilität\" " +
        "(exercises from search_mobility_exercises; no sets, volume or records). A repeated identical call within " +
        "2 minutes returns the first result marked AlreadyDone; pass again=true only when the user really did the same " +
        "workout twice." + TrainingWrites.WriteHint)]
    public async Task<WriteResult<WorkoutResult>> LogWorkout(
        RequestContext<CallToolRequestParams> request,
        [Description("Local start time (HH:mm, Europe/Berlin).")] string startTime,
        [Description("The exercises in order (1 to 50), each with its sets.")] IReadOnlyList<WorkoutExerciseInput> exercises,
        [Description("Local day (YYYY-MM-DD), default today; at most 30 days ago.")] DateOnly? date = null,
        [Description("Duration in minutes, 1 to 600; default 60.")] int durationMinutes = 60,
        [Description("Title; default the plan's name or \"Training\".")] string? title = null,
        [Description("Notes for the workout.")] string? notes = null,
        [Description("ID of the plan the workout followed.")] Guid? planId = null,
        [Description("Name of an active plan instead of planId.")] string? planName = null,
        [Description("The block \"Dehnen & Mobilität\" in order, at most 50 entries.")] IReadOnlyList<MobilityEntryInput>? mobilityEntries = null,
        [Description("With a plan: IDs of the plan's cardio blocks (CardioBlockId from get_training_plan) the user did; " +
            "they are ticked off by hand.")] IReadOnlyList<Guid>? completedCardioBlockIds = null,
        [Description("True to log the same again although an identical call was saved less than 2 minutes ago.")] bool again = false,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(exercises);
        WorkoutMobilityEntries.EnsureNew(mobilityEntries);
        DateOnly day = McpWrites.Day(timeProvider, date);
        if (durationMinutes is < 1 or > MaximumMinutes)
        {
            throw new McpException("durationMinutes must be between 1 and 600.");
        }

        DateTime started = McpWrites.StartUtc(day, startTime);
        DateTime ended = started.AddMinutes(durationMinutes);
        if (ended > timeProvider.GetUtcNow().UtcDateTime)
        {
            throw new McpException("The workout must be over: startTime plus durationMinutes lies in the future.");
        }

        TrainingPlanDetail? plan = planId is null && string.IsNullOrWhiteSpace(planName)
            ? null
            : TrainingWrites.Plan(await plans.ListAsync(includeArchived: true, cancellationToken), planId, planName, "plan");
        if (exercises.Any(exercise => exercise?.WorkoutExerciseId is not null))
        {
            throw new McpException("log_workout adds a new workout; WorkoutExerciseId belongs to update_workout.");
        }

        IReadOnlyList<WorkoutExerciseValues> blocks = await ExercisesAsync(exercises, null, cancellationToken);
        MobilityWrite mobilityWrite = await WorkoutMobilityEntries.ResolveAsync(mobility, mobilityEntries, [], cancellationToken);
        IReadOnlyList<WorkoutCardioBlockValues> cardioBlocks = WorkoutCardioBlocks.FromPlan(plan?.Plan, completedCardioBlockIds);
        IReadOnlyList<CardioBlockSession> cardioSessions =
            await GainerMcpTools.CardioSessionsAsync(cardio, started, cardioBlocks, cancellationToken);
        var values = new WorkoutValues(
            Guid.NewGuid(),
            string.IsNullOrWhiteSpace(title) ? plan?.Plan.Name ?? DefaultTitle : title.Trim(),
            TrainingWrites.Text(notes, null),
            started,
            ended,
            plan?.Plan.PreviousValueSource ?? ExerciseSource,
            plan?.Plan.PlanId,
            null,
            blocks,
            mobilityWrite.Entries ?? [],
            cardioBlocks);
        values = values.WithEnergy(await energy.ResolveAsync(started, ended, null, cancellationToken));
        // Generated IDs become tokens and the ticked plan blocks a set, so a repeated call has the same key.
        string arguments = string.Join('|', values.Title, values.Notes, values.StartedAtUtc.ToString("O", CultureInfo.InvariantCulture),
            durationMinutes, values.SourcePlanId, Describe(values.Exercises, null),
            WorkoutMobilityEntries.Describe(values.MobilityEntries!, new StableIds([])),
            string.Join(',', (completedCardioBlockIds ?? []).Distinct().Order()));
        return await deduplicator.RunOnceAsync(request.User, "log_workout", arguments, again, () =>
            TrainingWrites.RunTimedSetsAsync(writer, async (session, token) =>
            {
                WorkoutSnapshot saved = await session.CreateWorkoutAsync(values, token);
                return new WriteResult<WorkoutResult>(WriteStatus.Done,
                    $"Training „{saved.Title}“ am {McpWrites.Date(day)} um {startTime.Trim()} eingetragen: {Blocks(saved.Exercises)}" +
                    $"{WorkoutMobilityEntries.Summary(saved.MobilityEntries, mobilityWrite.Names)}" +
                    $"{WorkoutCardioBlocks.Summary(saved, cardioSessions)}.",
                    Result: GainerMcpTools.Workout(saved, mobilityWrite.Names, cardioSessions));
            }, cancellationToken), cancellationToken);
    }

    [McpServerTool(Name = "update_workout", Title = "Training korrigieren", ReadOnly = false, Destructive = true,
        Idempotent = false, OpenWorld = false, UseStructuredContent = true)]
    [Description("Corrects a finished workout (workoutId from list_workouts): title, notes, its exercises and sets, " +
        "the block \"Dehnen & Mobilität\" or the ticks of its cardio blocks. Passing exercises replaces the list in the " +
        "given order; keep an exercise by its WorkoutExerciseId from get_workout, then omitted fields keep their " +
        "values, and passed sets replace its sets. mobilityEntries works the same way (keep an entry by its " +
        "MobilityEntryId; an empty list removes the block). cardioBlocks ticks blocks off by hand or takes the tick " +
        "back; the blocks come from the plan and are added or removed only there (save_training_plan), and a block " +
        "done by a cardio session stays done. The recorded heart rate stays, and a set keeps its " +
        "completion time by position; added sets have none. A workout the phone is recording cannot be changed." +
        TrainingWrites.ConfirmHint)]
    public async Task<WriteResult<WorkoutResult>> UpdateWorkout(
        RequestContext<CallToolRequestParams> request,
        [Description("ID of the workout.")] Guid workoutId,
        [Description("New title.")] string? title = null,
        [Description("New notes; an empty string clears them.")] string? notes = null,
        [Description("The exercises in order (1 to 50); replaces all exercises.")] IReadOnlyList<WorkoutExerciseInput>? exercises = null,
        [Description("The block \"Dehnen & Mobilität\" in order, at most 50 entries; replaces all entries, an empty " +
            "list removes them, omitted keeps them.")] IReadOnlyList<MobilityEntryInput>? mobilityEntries = null,
        [Description("Ticks of the workout's cardio blocks (CardioBlockId from get_workout); blocks not named stay as " +
            "they are.")] IReadOnlyList<CardioBlockCheckInput>? cardioBlocks = null,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        CancellationToken cancellationToken = default)
    {
        WorkoutSnapshot current = await FinishedAsync(workoutId, cancellationToken);
        MobilityWrite mobilityWrite = await WorkoutMobilityEntries.ResolveAsync(
            mobility, mobilityEntries, current.MobilityEntries, cancellationToken);
        // The day of the workout never changes here, so the cardio sessions of that day stay valid.
        IReadOnlyList<CardioBlockSession> cardioSessions =
            await GainerMcpTools.CardioSessionsAsync(cardio, current, cancellationToken);
        IReadOnlyList<WorkoutExerciseValues> blocks = exercises is null
            ? current.Exercises
            : await ExercisesAsync(exercises, current, cancellationToken);
        var values = new WorkoutValues(
            current.WorkoutId,
            string.IsNullOrWhiteSpace(title) ? current.Title : title.Trim(),
            TrainingWrites.Text(notes, current.Notes),
            current.StartedAtUtc,
            current.EndedAtUtc,
            current.PreviousValueSource,
            current.SourcePlanId,
            current.SourceWorkoutId,
            blocks,
            mobilityWrite.Entries,
            cardioBlocks is null ? null : WorkoutCardioBlocks.Tick(cardioBlocks, current, cardioSessions));
        string after = State(values.Title, values.Notes, values.Exercises, values.MobilityEntries ?? current.MobilityEntries,
            values.CardioBlocks ?? current.CardioBlocks, current);
        if (after == State(current.Title, current.Notes, current.Exercises, current.MobilityEntries, current.CardioBlocks, current))
        {
            return new WriteResult<WorkoutResult>(WriteStatus.Unchanged, "Das Training hatte schon diese Werte.",
                Result: GainerMcpTools.Workout(current, mobilityWrite.Names, cardioSessions));
        }

        string question = $"Training „{current.Title}“ vom {McpWrites.Date(LocalDay(current))} ändern: " +
            $"{Changes(current, values, mobilityWrite.Names)}?";
        if (confirmations.Check<WorkoutResult>(request, UserId(), $"{workoutId}|{current.Version}|{after}", question,
            confirmationToken) is { } pending)
        {
            return pending;
        }

        // A newer check-in or profile changes an estimate; energy by hand, from the watch or imported stays.
        values = values.WithEnergy(
            await energy.ResolveAsync(current.StartedAtUtc, current.EndedAtUtc!.Value, current.Energy, cancellationToken));
        return await TrainingWrites.RunTimedSetsAsync(writer, async (session, token) =>
        {
            await CurrentAsync(workoutId, current.Version, token);
            WorkoutSnapshot saved = await session.SaveWorkoutAsync(current.Version, values, token);
            return new WriteResult<WorkoutResult>(WriteStatus.Done,
                $"Training „{saved.Title}“ vom {McpWrites.Date(LocalDay(saved))} korrigiert.",
                Result: GainerMcpTools.Workout(saved, mobilityWrite.Names, cardioSessions));
        }, cancellationToken);
    }

    [McpServerTool(Name = "delete_workout", Title = "Training löschen", ReadOnly = false, Destructive = true,
        Idempotent = false, OpenWorld = false, UseStructuredContent = true)]
    [Description("Deletes a finished workout (workoutId from list_workouts), as in the app's diary. A workout the phone " +
        "is recording cannot be deleted here." + TrainingWrites.ConfirmHint)]
    public async Task<WriteResult<WorkoutResult>> DeleteWorkout(
        RequestContext<CallToolRequestParams> request,
        [Description("ID of the workout.")] Guid workoutId,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        CancellationToken cancellationToken = default)
    {
        WorkoutSnapshot current = await FinishedAsync(workoutId, cancellationToken);
        int sets = current.Exercises.Sum(exercise => exercise.Sets.Count);
        string question = $"Training „{current.Title}“ vom {McpWrites.Date(LocalDay(current))} " +
            $"({current.Exercises.Count} Übungen, {sets} Sätze) löschen?";
        if (confirmations.Check<WorkoutResult>(request, UserId(), $"{workoutId}|{current.Version}", question,
            confirmationToken) is { } pending)
        {
            return pending;
        }

        return await TrainingWrites.RunTimedSetsAsync(writer, async (session, token) =>
        {
            await CurrentAsync(workoutId, current.Version, token);
            await session.DeleteWorkoutAsync(workoutId, current.Version, token);
            return new WriteResult<WorkoutResult>(WriteStatus.Done,
                $"Training „{current.Title}“ vom {McpWrites.Date(LocalDay(current))} gelöscht.");
        }, cancellationToken);
    }

    /// <summary>A finished workout of the user; unknown, foreign and recording ones are tool errors.</summary>
    private async Task<WorkoutSnapshot> FinishedAsync(Guid workoutId, CancellationToken cancellationToken)
    {
        WorkoutSnapshot workout = await workouts.GetAsync(workoutId, cancellationToken)
            ?? throw new McpException("No workout with this ID.");
        return workout.EndedAtUtc is null ? throw new McpException(Recording) : workout;
    }

    /// <summary>The workout inside the write; a version other than the confirmed one needs a new confirmation.</summary>
    private async Task CurrentAsync(Guid workoutId, long confirmedVersion, CancellationToken cancellationToken)
    {
        WorkoutSnapshot? current = await workouts.GetAsync(workoutId, cancellationToken);
        if (current is null || current.Version != confirmedVersion || current.EndedAtUtc is null)
        {
            throw new McpException(TrainingWrites.ChangedSinceConfirmation);
        }
    }

    /// <summary>
    /// The exercises after the call. Kept exercises keep their ID, exercise and sets unless the call changes them; their
    /// set IDs stay by position, so the phone sees a change only where values changed.
    /// </summary>
    private async Task<IReadOnlyList<WorkoutExerciseValues>> ExercisesAsync(
        IReadOnlyList<WorkoutExerciseInput> inputs,
        WorkoutSnapshot? current,
        CancellationToken cancellationToken)
    {
        Dictionary<Guid, WorkoutExerciseValues> kept = (current?.Exercises ?? []).ToDictionary(item => item.WorkoutExerciseId);
        (List<ExerciseSelector> selectors, Dictionary<int, int> selectorIndex) = Selectors(inputs, kept);
        IReadOnlyList<CatalogExerciseInput> resolved =
            await TrainingWrites.ExercisesAsync(catalog, selectors, "exercises", cancellationToken);
        var supersets = new SupersetLabels((current?.Exercises ?? []).Select(item => item.SupersetId));
        var blocks = new List<WorkoutExerciseValues>(inputs.Count);
        for (int index = 0; index < inputs.Count; index++)
        {
            WorkoutExerciseInput input = inputs[index];
            WorkoutExerciseValues? previous = input.WorkoutExerciseId is { } id ? kept[id] : null;
            CatalogExerciseInput? exercise = selectorIndex.TryGetValue(index, out int position) ? resolved[position] : null;
            var block = new WorkoutExerciseValues(
                previous?.WorkoutExerciseId ?? Guid.NewGuid(),
                exercise?.ExerciseId ?? previous!.SourceExerciseId,
                exercise?.Name ?? previous!.ExerciseNameSnapshot,
                exercise is null ? previous!.ExerciseTypeSnapshot : ExerciseTypes.ToStorageValue(exercise.ExerciseType),
                TrainingWrites.Text(input.Notes, previous?.Notes),
                input.Superset is null ? previous?.SupersetId : supersets.Map(input.Superset),
                input.Sets is null ? previous!.Sets : Sets(input.Sets, previous?.Sets ?? [], $"exercises[{index}]"));
            if (input.Sets is not null || exercise is not null) EnsureMeasure(block, $"exercises[{index}]");
            blocks.Add(block);
        }

        return blocks;
    }

    /// <summary>Checks the exercise arguments and collects the exercises to look up: new ones and changed ones.</summary>
    private static (List<ExerciseSelector> Selectors, Dictionary<int, int> Index) Selectors(
        IReadOnlyList<WorkoutExerciseInput> inputs,
        Dictionary<Guid, WorkoutExerciseValues> kept)
    {
        if (inputs.Count is < 1 or > WorkoutValidation.MaximumExercises)
        {
            throw new McpException($"A workout has 1 to {WorkoutValidation.MaximumExercises} exercises.");
        }

        var seen = new HashSet<Guid>();
        var selectors = new List<ExerciseSelector>();
        var index = new Dictionary<int, int>();
        for (int position = 0; position < inputs.Count; position++)
        {
            WorkoutExerciseInput input = inputs[position] ?? throw new McpException($"exercises[{position}] is missing.");
            if (input.WorkoutExerciseId is { } id && (!kept.ContainsKey(id) || !seen.Add(id)))
            {
                throw new McpException(
                    $"exercises[{position}]: The workout has no exercise with this ID, or it appears twice; get_workout shows them.");
            }

            if (input.WorkoutExerciseId is null && input.Sets is null)
            {
                throw new McpException($"exercises[{position}]: A new exercise needs its sets.");
            }

            if (input.WorkoutExerciseId is null || input.ExerciseId is not null || input.ExerciseName is not null)
            {
                index[position] = selectors.Count;
                selectors.Add(TrainingWrites.Selector(input.ExerciseId, input.ExerciseName, $"exercises[{position}]"));
            }
        }

        return (selectors, index);
    }

    /// <summary>
    /// Values that do not belong to the type of the exercise would be saved but never counted, so the call fails and names
    /// the expected fields. Kept sets of an unchanged exercise are not checked.
    /// </summary>
    private static void EnsureMeasure(WorkoutExerciseValues block, string field)
    {
        ExerciseType type = ExerciseTypes.Parse(block.ExerciseTypeSnapshot);
        (bool Fits, string Expected) = ExerciseTypes.MeasureOf(type) switch
        {
            SetMeasure.Duration when type == ExerciseType.Duration && block.Sets.Any(set => set.WeightKg is not null) =>
                (false, "is measured in time without weight: pass DurationSeconds, without WeightKg"),
            SetMeasure.Duration => (block.Sets.All(set => set is { Repetitions: null, Rir: null, DistanceMeters: null }),
                "is measured in time: pass DurationSeconds, without Repetitions, Rir and DistanceMeters"),
            SetMeasure.Carry => (block.Sets.All(set => set is { Repetitions: null, Rir: null }),
                "is a carry: pass WeightKg with DistanceMeters or DurationSeconds, without Repetitions and Rir"),
            _ => (block.Sets.All(set => set is { DurationSeconds: null, DistanceMeters: null }),
                "is measured in repetitions: pass Repetitions, without DurationSeconds and DistanceMeters"),
        };
        if (!Fits) throw new McpException($"{field}: {block.ExerciseNameSnapshot} {Expected}.");
    }

    private static List<WorkoutSetValues> Sets(IReadOnlyList<WorkoutSetInput> sets, IReadOnlyList<WorkoutSetValues> previous, string field)
    {
        if (sets.Count is < 1 or > WorkoutValidation.MaximumSetsPerExercise)
        {
            throw new McpException($"{field}: An exercise has 1 to {WorkoutValidation.MaximumSetsPerExercise} sets.");
        }

        var result = new List<WorkoutSetValues>(sets.Count);
        for (int index = 0; index < sets.Count; index++)
        {
            WorkoutSetInput set = sets[index] ?? throw new McpException($"{field}.sets[{index}] is missing.");
            if (!WorkoutSetTypes.TryParse(set.Type ?? nameof(WorkoutSetType.Normal), out WorkoutSetType type))
            {
                throw new McpException($"{field}.sets[{index}]: type must be Normal, Warmup or Dropset.");
            }

            result.Add(new WorkoutSetValues(
                index < previous.Count ? previous[index].SetId : Guid.NewGuid(),
                WorkoutSetTypes.ToStorageValue(type),
                set.WeightKg,
                set.Repetitions,
                set.Rir,
                string.IsNullOrWhiteSpace(set.Notes) ? null : set.Notes.Trim(),
                // A kept set keeps when it was ticked off; new sets have no completion time.
                index < previous.Count ? previous[index].CompletedAtUtc : null,
                set.DurationSeconds,
                set.DistanceMeters));
        }

        return result;
    }

    /// <summary>
    /// Everything of the exercises that is saved, with generated IDs as tokens: the binding of a confirmation, the
    /// unchanged check and the key against double logging.
    /// </summary>
    private static string Describe(IReadOnlyList<WorkoutExerciseValues> exercises, WorkoutSnapshot? stored)
    {
        var ids = new StableIds((stored?.Exercises ?? []).SelectMany(exercise =>
            exercise.Sets.Select(set => set.SetId).Append(exercise.WorkoutExerciseId).Append(exercise.SupersetId ?? Guid.Empty)));
        return string.Join(';', exercises.Select(exercise => string.Join(',',
            ids.Of(exercise.WorkoutExerciseId), exercise.SourceExerciseId, exercise.ExerciseNameSnapshot,
            exercise.ExerciseTypeSnapshot, exercise.Notes?.Trim(), ids.Of(exercise.SupersetId),
            string.Join('/', exercise.Sets.Select(set => string.Join(' ', ids.Of(set.SetId),
                WorkoutSetTypes.ToStorageValue(WorkoutSetTypes.ParseOrNormal(set.SetType)), TrainingWrites.Invariant(set.WeightKg),
                set.Repetitions, TrainingWrites.Invariant(set.Rir), set.DurationSeconds, set.DistanceMeters, set.Notes?.Trim()))))));
    }

    /// <summary>
    /// Everything a correction saves: the binding of a confirmation and the unchanged check. Mobility entries and cardio
    /// ticks are JSON, so no title or note can make two different states look alike.
    /// </summary>
    private static string State(
        string title,
        string? notes,
        IReadOnlyList<WorkoutExerciseValues> exercises,
        IReadOnlyList<WorkoutMobilityEntryValues> mobilityEntries,
        IReadOnlyList<WorkoutCardioBlockValues> cardioBlocks,
        WorkoutSnapshot stored) =>
        string.Join('|', title, notes, Describe(exercises, stored),
            WorkoutMobilityEntries.Describe(mobilityEntries, new StableIds(stored.MobilityEntries.Select(entry => entry.MobilityEntryId))),
            WorkoutCardioBlocks.Describe(cardioBlocks));

    /// <summary>What a correction changes, in German, for the confirmation question.</summary>
    private static string Changes(WorkoutSnapshot current, WorkoutValues values, IReadOnlyDictionary<Guid, string> mobilityNames)
    {
        var changes = new List<string>();
        if (values.Title != current.Title) changes.Add($"Titel „{values.Title}“");
        if (values.Notes != current.Notes) changes.Add(values.Notes is null ? "Notizen entfernen" : "Notizen ändern");
        changes.AddRange(ExerciseChanges(current, values.Exercises));
        if (values.MobilityEntries is { } entries &&
            WorkoutMobilityEntries.Changes(current.MobilityEntries, entries, mobilityNames) is { } mobilityChanges)
        {
            changes.Add(mobilityChanges);
        }

        changes.AddRange(WorkoutCardioBlocks.Changes(current.CardioBlocks, values.CardioBlocks ?? current.CardioBlocks));
        return string.Join("; ", changes);
    }

    /// <summary>Changed and added exercises with their sets, removed ones, or else a new order.</summary>
    private static List<string> ExerciseChanges(WorkoutSnapshot current, IReadOnlyList<WorkoutExerciseValues> exercises)
    {
        Dictionary<Guid, WorkoutExerciseValues> before = current.Exercises.ToDictionary(item => item.WorkoutExerciseId);
        List<string> changes = [.. exercises
            .Where(exercise => !before.TryGetValue(exercise.WorkoutExerciseId, out WorkoutExerciseValues? old) ||
                Describe([exercise], current) != Describe([old], current))
            .Select(exercise => $"{exercise.ExerciseNameSnapshot}: {SetsText(exercise.Sets)}")];
        HashSet<Guid> remaining = exercises.Select(item => item.WorkoutExerciseId).ToHashSet();
        changes.AddRange(current.Exercises.Where(item => !remaining.Contains(item.WorkoutExerciseId))
            .Select(item => $"{item.ExerciseNameSnapshot} entfernen"));
        if (changes.Count == 0 && Describe(exercises, current) != Describe(current.Exercises, current))
        {
            changes.Add("Reihenfolge der Übungen");
        }

        return changes;
    }

    private static string Blocks(IReadOnlyList<WorkoutExerciseValues> exercises) =>
        string.Join(", ", exercises.Select(exercise => $"{exercise.ExerciseNameSnapshot} ({SetsText(exercise.Sets)})"));

    /// <summary>Sets as the app writes them, e.g. „Aufwärmen 40 kg × 10, 80 kg × 8“.</summary>
    private static string SetsText(IReadOnlyList<WorkoutSetValues> sets) => string.Join(", ", sets.Select(set =>
    {
        string type = WorkoutSetTypes.ParseOrNormal(set.SetType) switch
        {
            WorkoutSetType.Warmup => "Aufwärmen ",
            WorkoutSetType.Dropset => "Dropsatz ",
            _ => string.Empty,
        };
        string? weight = set.WeightKg is { } kg ? $"{McpWrites.Number(kg)} kg" : null;
        return type + (TimedSetText.Values(weight, set.DistanceMeters, set.DurationSeconds) ?? RepetitionsText(weight, set.Repetitions));
    }));

    private static string RepetitionsText(string? weight, int? repetitions)
    {
        string text = repetitions is { } count ? $"× {count}" : "ohne Wiederholungen";
        return weight is null ? text : $"{weight} {text}";
    }

    private static DateOnly LocalDay(WorkoutSnapshot workout) => LocalDays.DateOf(workout.StartedAtUtc, McpDates.TimeZone);

    private Guid UserId() => userContext.UserId ?? throw new McpException("No user.");
}
