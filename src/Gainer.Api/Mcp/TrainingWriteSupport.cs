using System.ComponentModel;
using System.Globalization;
using Gainer.Core.Connectors;
using Gainer.Core.Insights;
using Gainer.Core.Sync;
using Gainer.Core.Training;
using ModelContextProtocol;

namespace Gainer.Api.Mcp;

/// <summary>
/// Shared rules of the training write tools: the sync protocol the phone needs to merge training changes, the
/// translation of training failures into tool errors, and the lookup of exercises and plans by ID or name.
/// </summary>
internal static class TrainingWrites
{
    /// <summary>An active writer below this protocol cannot merge foreign training changes.</summary>
    public const int Protocol = SyncResourceProtocol.ProtocolSeven;

    /// <summary>Tool description part of the tools that change or delete existing training data.</summary>
    public const string ConfirmHint = " Changing or deleting existing data needs the user's confirmation: the first " +
        "call changes nothing and returns a summary and a confirmationToken (unless the client asks the user itself); " +
        "show the summary, and only after the user agrees call again with the same arguments and the token. Only on " +
        "the user's explicit request.";

    /// <summary>Tool description part of the tools that add or move without confirmation.</summary>
    public const string WriteHint = " Only on the user's explicit request; say first what you will change.";

    /// <summary>Error of a write whose resource moved on after the confirmation.</summary>
    public const string ChangedSinceConfirmation =
        "The data changed since the confirmation, for example on the phone; call again without the token for a new summary.";

    internal const string Changed = "The data changed at the same moment, for example on the phone. Read it again and retry.";

    /// <summary>
    /// An active writer below this protocol cannot read a training schedule and would drop its breaks and earlier weekly
    /// goals (#1192); every schedule write needs it, whatever the mode.
    /// </summary>
    public const int ScheduleProtocol = SyncResourceProtocol.ProtocolTwentyThree;

    /// <summary>The complete stored schedule as the values of the next write.</summary>
    internal static TrainingScheduleValues Values(TrainingScheduleSnapshot schedule) => new(
        schedule.ScheduleId, schedule.Mode, schedule.AnchorDate, schedule.ValidFrom, schedule.Slots, schedule.Shifts,
        schedule.Exceptions, schedule.NextPlanId, schedule.NextSetAtUtc, schedule.WeeklyGoal)
    {
        Breaks = schedule.Breaks,
        GoalHistory = schedule.GoalHistory,
    };

    /// <summary>
    /// An active writer below this protocol cannot read exercises measured in time or carries and drops the duration and
    /// distance of a set (#1189); every write of a finished workout or an own exercise needs it.
    /// </summary>
    public const int TimedSetsProtocol = SyncResourceProtocol.ProtocolTwentyTwo;

    /// <summary>Runs a training write on protocol 7 and turns rejections into tool errors without echoing stored values.</summary>
    public static Task<T> RunAsync<T>(
        IConnectorWriter writer,
        Func<IConnectorWriteSession, CancellationToken, Task<T>> write,
        CancellationToken cancellationToken) =>
        McpWrites.RunAsync(() => TranslateAsync(() => writer.WriteAsync(Protocol, write, cancellationToken)));

    /// <summary>Runs a write of a finished workout or an own exercise on <see cref="TimedSetsProtocol"/>, otherwise like <see cref="RunAsync{T}"/>.</summary>
    public static Task<T> RunTimedSetsAsync<T>(
        IConnectorWriter writer,
        Func<IConnectorWriteSession, CancellationToken, Task<T>> write,
        CancellationToken cancellationToken) =>
        McpWrites.RunAsync(() => TranslateAsync(() => writer.WriteAsync(TimedSetsProtocol, write, cancellationToken)));

    /// <summary>Runs a write of the training schedule on <see cref="ScheduleProtocol"/>, otherwise like <see cref="RunAsync{T}"/>.</summary>
    public static Task<T> RunScheduleAsync<T>(
        IConnectorWriter writer,
        Func<IConnectorWriteSession, CancellationToken, Task<T>> write,
        CancellationToken cancellationToken) =>
        McpWrites.RunAsync(() => TranslateAsync(() => writer.WriteAsync(ScheduleProtocol, write, cancellationToken)));

    private static async Task<T> TranslateAsync<T>(Func<Task<T>> write)
    {
        try
        {
            return await write();
        }
        catch (TrainingPlanValidationException exception)
        {
            throw Invalid(exception.Errors);
        }
        catch (TrainingScheduleValidationException exception)
        {
            throw Invalid(exception.Errors);
        }
        catch (WorkoutValidationException exception)
        {
            throw Invalid(exception.Errors);
        }
        catch (CustomExerciseValidationException exception)
        {
            throw Invalid(exception.Errors);
        }
        catch (Exception exception) when (exception is TrainingPlanConflictException or TrainingScheduleConflictException
            or WorkoutConflictException or CustomExerciseConflictException)
        {
            throw new McpException(Changed);
        }
        catch (ActiveWorkoutExistsException)
        {
            throw new McpException("The phone is recording a workout right now; try again once it is finished.");
        }
        catch (Exception exception) when (exception is TrainingPlanNotFoundException or TrainingScheduleNotFoundException
            or WorkoutNotFoundException or CustomExerciseNotFoundException)
        {
            throw new McpException("Not found.");
        }
        catch (ArgumentException)
        {
            // Mutation factories and wire values (previous value source, exercise type) reject malformed input.
            throw new McpException("The values are invalid.");
        }
    }

    private static McpException Invalid(IReadOnlyDictionary<string, string> errors) =>
        new("The values are invalid: " + string.Join("; ", errors.Select(error => $"{error.Key}: {error.Value}")));

    /// <summary>
    /// Resolves exercises by ID or name like get_exercise_context. A missing or ambiguous one is a tool error that names
    /// its position (<paramref name="field"/>[index]) and, when ambiguous, the user's own and catalog candidates.
    /// </summary>
    public static async Task<IReadOnlyList<CatalogExerciseInput>> ExercisesAsync(
        IExerciseCatalogQueries catalog,
        IReadOnlyList<ExerciseSelector> selectors,
        string field,
        CancellationToken cancellationToken)
    {
        IReadOnlyList<ExerciseLookup> lookups = await catalog.LookupAsync(selectors, cancellationToken);
        var exercises = new CatalogExerciseInput[lookups.Count];
        for (int index = 0; index < lookups.Count; index++)
        {
            exercises[index] = lookups[index].Exercise
                ?? throw new McpException($"{field}[{index}]: {GainerExerciseTools.LookupFailed(lookups[index]).Message}");
        }

        return exercises;
    }

    /// <summary>Selector of an exercise argument; a tool error when neither ID nor name is given.</summary>
    public static ExerciseSelector Selector(Guid? exerciseId, string? name, string field)
    {
        try
        {
            return GainerExerciseTools.Selector(exerciseId, name);
        }
        catch (McpException exception)
        {
            throw new McpException($"{field}: {exception.Message}");
        }
    }

    /// <summary>
    /// A plan by ID (any own plan, archived included) or by name (active plans, ignoring case). Unknown and foreign IDs
    /// give the same error; ambiguous names list the candidates.
    /// </summary>
    public static TrainingPlanDetail Plan(IReadOnlyList<TrainingPlanDetail> plans, Guid? planId, string? planName, string field)
    {
        if (planId is { } id)
        {
            foreach (TrainingPlanDetail plan in plans)
            {
                if (plan.Plan.PlanId == id) return plan;
            }

            throw new McpException($"{field}: No training plan with this ID.");
        }

        string name = planName?.Trim() ?? string.Empty;
        if (name.Length == 0) throw new McpException($"{field}: Pass planId or planName.");
        TrainingPlanDetail[] matches = plans
            .Where(plan => !plan.Plan.IsArchived && string.Equals(plan.Plan.Name.Trim(), name, StringComparison.OrdinalIgnoreCase))
            .ToArray();
        return matches.Length switch
        {
            1 => matches[0],
            0 => throw new McpException($"{field}: No active training plan with this name; list_training_plans shows them."),
            _ => throw new McpException($"{field}: Several plans have this name: " +
                string.Join("; ", matches.Select(plan => $"{plan.Plan.Name} (ID {plan.Plan.PlanId})")) + ". Pass planId."),
        };
    }

    /// <summary>German set count as the app writes it, e.g. „1 Aufwärmsatz, 3 Sätze“.</summary>
    public static string Sets(int warmupSets, int workingSets)
    {
        string working = workingSets == 1 ? "1 Satz" : $"{workingSets} Sätze";
        return warmupSets switch
        {
            0 => working,
            1 => $"1 Aufwärmsatz, {working}",
            _ => $"{warmupSets} Aufwärmsätze, {working}",
        };
    }

    /// <summary>Invariant number for operation bindings.</summary>
    public static string Invariant(decimal? value) => value?.ToString(CultureInfo.InvariantCulture) ?? string.Empty;

    /// <summary>Optional text argument: null keeps the current value, an empty or blank string clears it.</summary>
    public static string? Text(string? argument, string? current)
    {
        if (argument is null)
        {
            return current;
        }

        return string.IsNullOrWhiteSpace(argument) ? null : argument.Trim();
    }
}

/// <summary>
/// Turns superset labels of tool arguments into superset IDs. Entries with the same label form one superset; a label
/// that is an existing superset ID of the plan or workout keeps it, any other label gets a new ID for this call.
/// </summary>
internal sealed class SupersetLabels(IEnumerable<Guid?> existing)
{
    private readonly HashSet<Guid> known = existing.OfType<Guid>().ToHashSet();
    private readonly Dictionary<string, Guid> created = new(StringComparer.OrdinalIgnoreCase);

    public Guid? Map(string? label)
    {
        string trimmed = label?.Trim() ?? string.Empty;
        if (trimmed.Length == 0) return null;
        if (Guid.TryParse(trimmed, out Guid id) && known.Contains(id)) return id;
        if (!created.TryGetValue(trimmed, out Guid mapped))
        {
            mapped = Guid.NewGuid();
            created[trimmed] = mapped;
        }

        return mapped;
    }

    /// <summary>Label of an argument for an operation binding: the same labels give the same binding.</summary>
    public static string Describe(string? label) => label?.Trim().ToUpperInvariant() ?? string.Empty;
}

/// <summary>
/// Writes IDs into a confirmation binding or an unchanged check. Stored IDs stay as they are; IDs the call generates
/// (new entries, sets, supersets) become tokens in the order they first appear, so a second call with the same
/// arguments gives the same text although it generates other IDs.
/// </summary>
internal sealed class StableIds(IEnumerable<Guid> stored)
{
    private readonly HashSet<Guid> known = stored.ToHashSet();
    private readonly Dictionary<Guid, string> tokens = [];

    public string Of(Guid? id)
    {
        if (id is not { } value) return string.Empty;
        if (known.Contains(value)) return value.ToString("N");
        if (!tokens.TryGetValue(value, out string? token))
        {
            token = $"new{tokens.Count}";
            tokens[value] = token;
        }

        return token;
    }
}

/// <summary>An exercise of a workout with its sets, as log_workout and update_workout take it.</summary>
public sealed record WorkoutExerciseInput(
    [property: Description("update_workout only: ID of an exercise of this workout (WorkoutExerciseId from get_workout) " +
        "to keep; omitted fields keep their values.")] Guid? WorkoutExerciseId = null,
    [property: Description("ID of the exercise from search_exercises.")] Guid? ExerciseId = null,
    [property: Description("Exercise name when no ID is given (resolved like get_exercise_context).")] string? ExerciseName = null,
    [property: Description("Superset: exercises with the same value were trained together and should follow each " +
        "other, e.g. \"A\"; an existing SupersetId keeps that superset, an empty string removes it.")] string? Superset = null,
    [property: Description("Notes for this exercise; an empty string clears them.")] string? Notes = null,
    [property: Description("The sets in order, 1 to 50; replaces all sets of a kept exercise.")] IReadOnlyList<WorkoutSetInput>? Sets = null);

/// <summary>One set of a workout exercise.</summary>
public sealed record WorkoutSetInput(
    [property: Description("Normal (default), Warmup or Dropset.")] string? Type = null,
    [property: Description("Weight in kg (additional weight for body-weight exercises, assistance for assisted ones).")] decimal? WeightKg = null,
    [property: Description("Repetitions; not for exercises of type Duration, DurationLoaded or Carry.")] int? Repetitions = null,
    [property: Description("Reps in reserve, 0 to 10; only with repetitions.")] decimal? Rir = null,
    [property: Description("Notes for this set.")] string? Notes = null,
    [property: Description("Held or carried time in seconds, 1 to 7200; for types Duration, DurationLoaded and Carry.")] int? DurationSeconds = null,
    [property: Description("Carried distance in metres, 1 to 10000; only for type Carry.")] int? DistanceMeters = null);

/// <summary>An entry of the block "Dehnen &amp; Mobilität" for log_workout and update_workout.</summary>
public sealed record MobilityEntryInput(
    [property: Description("update_workout only: ID of an entry of this workout (MobilityEntryId from get_workout) to " +
        "keep; omitted fields keep their values. Omit for a new entry.")] Guid? MobilityEntryId = null,
    [property: Description("ID of the stretching, mobility or foam-rolling exercise from search_mobility_exercises. " +
        "Required for a new entry; PerSide is taken from the catalog.")] Guid? MobilityExerciseId = null,
    [property: Description("Duration in seconds, 5 to 1800, per side for a PerSide exercise; a new entry defaults to " +
        "the exercise's default duration.")] int? DurationSeconds = null);

/// <summary>The manual tick of a cardio block of a workout, as update_workout takes it.</summary>
public sealed record CardioBlockCheckInput(
    [property: Description("ID of a cardio block of this workout (CardioBlockId from get_workout).")] Guid CardioBlockId,
    [property: Description("True ticks the block off by hand, false takes the tick back.")] bool Completed);

/// <summary>A cardio block for save_training_plan; a kept block keeps every omitted field.</summary>
public sealed record PlanCardioBlockInput(
    [property: Description("ID of a cardio block of this plan (CardioBlockId from get_training_plan) to keep; omitted " +
        "fields keep their values. Omit for a new block.")] Guid? CardioBlockId = null,
    [property: Description("before or after the strength part; a new block defaults to after for kind cooldown, " +
        "else before.")] string? Placement = null,
    [property: Description("warmup, cooldown or standalone; a new block defaults to cooldown when placed after, else " +
        "warmup.")] string? Kind = null,
    [property: Description("Activity or machine: IndoorCycling (Rad-Ergometer), Running (Laufen), Walking (Gehen), " +
        "Hiking (Wandern), OutdoorCycling (Rad draußen), Rowing (Rudergerät), Elliptical (Crosstrainer), SkiErgometer " +
        "(Ski-Ergometer), StairStepper (Stepper) or Treadmill (Laufband); the German name works too. Required for a new block.")] string? Activity = null,
    [property: Description("Target duration in minutes, 1 to 180. Required for a new block.")] int? TargetMinutes = null,
    [property: Description("Optional intensity note, e.g. \"locker, leichtes Anschwitzen\" (at most 200 characters); " +
        "an empty string clears it.")] string? Intensity = null,
    [property: Description("What the block aims at; a new block defaults to none. With a template TargetMinutes comes " +
        "from the template (rounded up, 1 to 180).")] CardioBlockTargetInput? Target = null);

/// <summary>The target of a cardio block for save_training_plan.</summary>
public sealed record CardioBlockTargetInput(
    [property: Description("none (clears it), zone, bpm or template.")] string Type,
    [property: Description("zone: heart rate zone 1 to 5; the phone uses the user's zones when the session starts.")] int? Zone = null,
    [property: Description("bpm: lower bound, at least 40.")] int? LowBpm = null,
    [property: Description("bpm: upper bound, at most 230 and above the lower one.")] int? HighBpm = null,
    [property: Description("template: templateId from list_cardio_templates, built-in or own.")] string? TemplateId = null);

/// <summary>An entry of a training plan, as save_training_plan takes it.</summary>
public sealed record PlanEntryInput(
    [property: Description("ID of an entry of this plan (EntryId from get_training_plan) to keep; omitted fields keep " +
        "their values. Omit for a new entry.")] Guid? EntryId = null,
    [property: Description("ID of the exercise from search_exercises.")] Guid? ExerciseId = null,
    [property: Description("Exercise name when no ID is given (resolved like get_exercise_context).")] string? ExerciseName = null,
    [property: Description("Warm-up sets, 0 to 20; default 0 for a new entry.")] int? WarmupSets = null,
    [property: Description("Working sets, 0 to 50 (at least one set in total); default 3 for a new entry.")] int? WorkingSets = null,
    [property: Description("Superset: entries with the same value are trained together and should follow each other, " +
        "e.g. \"A\"; an existing SupersetId keeps that superset, an empty string removes it.")] string? Superset = null,
    [property: Description("Notes for this exercise in the plan; an empty string clears them.")] string? Notes = null,
    [property: Description("Repetitions to aim at in every working set; Gainer's suggestions follow this range. A new " +
        "entry defaults to none. Not shown or used for exercises measured in time or carries.")] RepetitionTargetInput? RepetitionTarget = null);

/// <summary>The repetition target of a plan entry for save_training_plan.</summary>
public sealed record RepetitionTargetInput(
    [property: Description("range (with low and high) or none (clears it).")] string Type,
    [property: Description("range: lower end, 1 to 100.")] int? Low = null,
    [property: Description("range: upper end, low to 100.")] int? High = null);
