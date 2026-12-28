using Gainer.Core.Training;

namespace Gainer.Core.Insights;

/// <summary>
/// Trainingskennzahlen nach training-volume-v2 und e1rm-epley-v2. Die Regeln entsprechen
/// contracts/fixtures/training-statistics.json. Berechnet wird ungerundet; die Ausgabe rundet
/// <see cref="RoundForOutput(decimal)"/>.
/// </summary>
public static class TrainingStatistics
{
    public const string DefaultTimeZoneId = "Europe/Berlin";

    private static readonly int[] RepetitionThresholds = [1, 3, 5, 8, 10, 12];

    public static bool IsCounted(TrainingWorkoutInput workout) => workout.EndedAtUtc is not null && workout.DeletedAtUtc is null;

    public static bool IsRecorded(TrainingSetInput set, ExerciseType type)
    {
        bool hasRepetitions = set.Repetitions is >= 1;
        bool hasDuration = set.DurationSeconds is >= 1;
        return type switch
        {
            ExerciseType.Strength or ExerciseType.Assisted => set.WeightKg is not null && hasRepetitions,
            ExerciseType.Duration or ExerciseType.DurationLoaded => hasDuration,
            ExerciseType.Carry => set.WeightKg is not null && (hasDuration || set.DistanceMeters is >= 1),
            _ => hasRepetitions,
        };
    }

    /// <summary>Gewicht des jüngsten Check-ins am oder vor dem lokalen Starttag des Trainings.</summary>
    public static decimal? BodyweightFor(DateTime startedAtUtc, IEnumerable<CheckInWeight> checkIns, TimeZoneInfo timeZone)
    {
        DateOnly startDay = LocalDays.DateOf(startedAtUtc, timeZone);
        return checkIns.Where(item => item.LocalDate <= startDay)
            .OrderBy(item => item.LocalDate)
            .LastOrDefault()?.WeightKg;
    }

    /// <summary>Kennzahlen je Block eines beendeten Trainings. Nur erfasste Sätze fließen ein.</summary>
    public static IReadOnlyList<BlockStatistics> WorkoutBlocks(
        TrainingWorkoutInput workout,
        IReadOnlyCollection<CheckInWeight> checkIns,
        IReadOnlyDictionary<Guid, ExerciseFactorInput> exercises,
        TimeZoneInfo timeZone,
        bool includeWarmups = false)
    {
        DateTime completedAtUtc = workout.EndedAtUtc
            ?? throw new ArgumentException("Only completed workouts have statistics.", nameof(workout));
        decimal? bodyweightKg = BodyweightFor(workout.StartedAtUtc, checkIns, timeZone);
        return workout.Exercises
            .Select(block => Block(workout.WorkoutId, completedAtUtc, block, bodyweightKg, exercises, includeWarmups))
            .ToArray();
    }

    /// <summary>Rekordgrundlage einer Übung über die übergebenen Trainings (nur beendet, nicht gelöscht).</summary>
    public static ExerciseHistory History(
        Guid sourceExerciseId,
        IEnumerable<TrainingWorkoutInput> workouts,
        IReadOnlyCollection<CheckInWeight> checkIns,
        IReadOnlyDictionary<Guid, ExerciseFactorInput> exercises,
        TimeZoneInfo timeZone,
        bool includeWarmups = false)
    {
        var totals = new List<ExerciseWorkoutTotals>();
        var sets = new List<RecordedSet>();
        foreach (TrainingWorkoutInput workout in Chronological(workouts))
        {
            BlockStatistics[] blocks = WorkoutBlocks(workout, checkIns, exercises, timeZone, includeWarmups)
                .Where(block => block.SourceExerciseId == sourceExerciseId)
                .ToArray();
            sets.AddRange(blocks.SelectMany(block => block.Sets));
            BlockStatistics[] recorded = blocks.Where(block => block.SetCount > 0).ToArray();
            if (recorded.Length > 0) totals.Add(Totals(workout.StartedAtUtc, recorded));
        }
        return new ExerciseHistory(totals, sets);
    }

    /// <summary>Zusammenfassung eines beendeten Trainings. <paramref name="history"/> darf das Training selbst enthalten.</summary>
    public static TrainingSummary Summarize(
        TrainingWorkoutInput workout,
        IEnumerable<TrainingWorkoutInput> history,
        IReadOnlyCollection<CheckInWeight> checkIns,
        IReadOnlyDictionary<Guid, ExerciseFactorInput> exercises,
        TimeZoneInfo timeZone,
        bool includeWarmups = false)
    {
        if (!IsCounted(workout))
        {
            throw new ArgumentException("Only completed, not deleted workouts can be summarized.", nameof(workout));
        }

        IReadOnlyList<BlockStatistics> blocks = WorkoutBlocks(workout, checkIns, exercises, timeZone, includeWarmups);
        List<TrainingWorkoutInput> workouts = history.Where(item => item.WorkoutId != workout.WorkoutId).Append(workout).ToList();
        var newRecords = new List<NewRecord>();
        var comparisons = new List<ExerciseComparison>();
        var timedComparisons = new List<TimedComparison>();
        foreach (Guid exerciseId in blocks.Select(block => block.SourceExerciseId).Distinct())
        {
            ExerciseHistory performed = History(exerciseId, workouts, checkIns, exercises, timeZone, includeWarmups);
            if (Compare(exerciseId, workout.WorkoutId, performed.Workouts) is { } comparison) comparisons.Add(comparison);
            timedComparisons.AddRange(TimedSets.Compare(exerciseId, workout.WorkoutId, performed.Workouts));
            ExerciseRecords records = performed.Records();
            foreach (RecordKind kind in Enum.GetValues<RecordKind>())
            {
                newRecords.AddRange(records.Events(kind)
                    .Where(item => item.WorkoutId == workout.WorkoutId)
                    .Select(item => new NewRecord(exerciseId, kind, item.Value)));
            }
        }

        return new TrainingSummary(
            workout.WorkoutId,
            workout.EndedAtUtc!.Value - workout.StartedAtUtc,
            blocks.Sum(block => block.SetCount),
            blocks.Sum(block => block.TotalRepetitions),
            blocks.Sum(block => block.VolumeKg),
            blocks.Select(block => block.Best).OfType<BestSet>().ToArray(),
            newRecords,
            comparisons)
        {
            TimedComparisons = timedComparisons,
        };
    }

    /// <summary>
    /// Vergleicht die Übung in diesem Training mit dem letzten Eintrag davor in ihrem chronologischen Verlauf, der einen
    /// Satz in Wiederholungen hat; null ohne solchen Satz in diesem Training. Beide Seiten werden erst gerundet, dann verglichen und abgezogen.
    /// </summary>
    private static ExerciseComparison? Compare(
        Guid exerciseId, Guid workoutId, IReadOnlyList<ExerciseWorkoutTotals> performed)
    {
        int index = performed.TakeWhile(item => item.WorkoutId != workoutId).Count();
        if (index == performed.Count || ComparedSet.Of(performed[index].Best) is not { } best) return null;
        ExerciseWorkoutTotals? before = performed.Take(index).LastOrDefault(item => item.Best is not null);
        if (before is null || ComparedSet.Of(before.Best) is not { } previousBest)
        {
            return new ExerciseComparison(exerciseId, best);
        }

        var previous = new PreviousBest(before.WorkoutId, before.StartedAtUtc, previousBest);
        return before.BodyweightMissing != performed[index].BodyweightMissing
            ? new ExerciseComparison(exerciseId, best, previous)
            : new ExerciseComparison(
                exerciseId,
                best,
                previous,
                best.WeightKg - previousBest.WeightKg,
                best.Repetitions - previousBest.Repetitions,
                Trend(best, previousBest));
    }

    private static ComparisonTrend Trend(ComparedSet now, ComparedSet before)
    {
        int order = (now.EstimatedOneRepMaxKg, now.WeightKg, now.Repetitions)
            .CompareTo((before.EstimatedOneRepMaxKg, before.WeightKg, before.Repetitions));
        if (order == 0) return ComparisonTrend.Same;
        return order > 0 ? ComparisonTrend.Up : ComparisonTrend.Down;
    }

    /// <summary>
    /// Zähler „n. Training · m. diese Woche“ wie <c>workoutCounts</c> der App: alle gezählten Trainings und die,
    /// deren lokaler Starttag in der Woche (Montag bis Sonntag) von <paramref name="nowUtc"/> liegt.
    /// </summary>
    public static WorkoutCounts Counts(IEnumerable<TrainingWorkoutInput> workouts, DateTime nowUtc, TimeZoneInfo timeZone) =>
        CountsFromStarts(workouts.Where(IsCounted).Select(workout => workout.StartedAtUtc), nowUtc, timeZone);

    /// <summary>
    /// Counters from the start times of all counted workouts: the total and those whose local start
    /// day lies in the Monday-to-Sunday week of <paramref name="nowUtc"/>.
    /// </summary>
    public static WorkoutCounts CountsFromStarts(IEnumerable<DateTime> countedStartsUtc, DateTime nowUtc, TimeZoneInfo timeZone)
    {
        DateTime[] starts = countedStartsUtc.ToArray();
        DateOnly today = LocalDays.DateOf(nowUtc, timeZone);
        DateOnly monday = today.AddDays(-(((int)today.DayOfWeek + 6) % 7));
        DateOnly sunday = monday.AddDays(6);
        int thisWeek = starts.Count(start =>
        {
            DateOnly day = LocalDays.DateOf(start, timeZone);
            return day >= monday && day <= sunday;
        });
        return new WorkoutCounts(starts.Length, thisWeek);
    }

    /// <summary>Bestes Ergebnis über mehrere Kandidaten: höchstes 1RM, dann Gewicht, Wiederholungen, Zeitpunkt.</summary>
    public static BestSet? BestOf(IEnumerable<BestSet?> candidates) => candidates
        .OfType<BestSet>()
        .OrderByDescending(item => item.EstimatedOneRepMaxKg)
        .ThenByDescending(item => item.EffectiveWeightKg)
        .ThenByDescending(item => item.Repetitions)
        .ThenByDescending(item => item.CompletedAtUtc)
        .ThenBy(item => item.WorkoutId)
        .FirstOrDefault();

    /// <summary>Kaufmännische Rundung auf zwei Nachkommastellen.</summary>
    public static decimal RoundForOutput(decimal value) => decimal.Round(value, 2, MidpointRounding.AwayFromZero);

    public static decimal? RoundForOutput(decimal? value) => value is null ? null : RoundForOutput(value.Value);

    private static BlockStatistics Block(
        Guid workoutId,
        DateTime completedAtUtc,
        TrainingBlockInput block,
        decimal? bodyweightKg,
        IReadOnlyDictionary<Guid, ExerciseFactorInput> exercises,
        bool includeWarmups)
    {
        exercises.TryGetValue(block.SourceExerciseId, out ExerciseFactorInput? factor);
        decimal bodyweightFactor = factor?.BodyweightFactor ?? ExerciseFactors.DefaultBodyweightFactor(block.ExerciseType);
        decimal weightFactor = factor?.WeightFactor ?? 1m;

        SetMeasure measure = ExerciseTypes.MeasureOf(block.ExerciseType);
        var sets = new List<RecordedSet>();
        var timed = new List<TimedSet>();
        foreach (TrainingSetInput set in block.Sets)
        {
            if (!includeWarmups && set.SetType == WorkoutSetType.Warmup) continue;
            if (!IsRecorded(set, block.ExerciseType)) continue;
            if (measure != SetMeasure.Repetitions)
            {
                timed.Add(TimedSets.Of(block.ExerciseType, set, weightFactor));
                continue;
            }
            sets.Add(new RecordedSet(
                EffectiveWeightKg(block.ExerciseType, set.WeightKg, bodyweightFactor, weightFactor, bodyweightKg),
                set.Repetitions!.Value));
        }

        return new BlockStatistics(
            workoutId,
            completedAtUtc,
            block.WorkoutExerciseId,
            block.SourceExerciseId,
            sets,
            bodyweightKg,
            bodyweightKg is null && bodyweightFactor > 0 && sets.Count > 0)
        {
            TimedSets = timed,
        };
    }

    internal static decimal EffectiveWeightKg(
        ExerciseType type,
        decimal? weightKg,
        decimal bodyweightFactor,
        decimal weightFactor,
        decimal? bodyweightKg)
    {
        decimal bodyweightPart = (bodyweightKg ?? 0m) * bodyweightFactor;
        if (type == ExerciseType.Assisted)
        {
            return Math.Max(0m, bodyweightPart - (weightKg ?? 0m));
        }

        return (weightKg ?? 0m) * weightFactor + bodyweightPart;
    }

    private static ExerciseWorkoutTotals Totals(DateTime startedAtUtc, BlockStatistics[] blocks) => new(
        blocks[0].WorkoutId,
        startedAtUtc,
        blocks[0].CompletedAtUtc,
        blocks.Sum(block => block.SetCount),
        blocks.Max(block => block.MaxRepetitions),
        blocks.Sum(block => block.VolumeKg),
        MaxOrNull(blocks.Select(block => block.MaxWeightKg)),
        MaxOrNull(blocks.Select(block => block.EstimatedOneRepMaxKg)),
        blocks.Any(block => block.BodyweightMissing),
        BestOf(blocks.Select(block => block.Best)))
    {
        TimedBests = TimedSets.BestPerMeasure(blocks.SelectMany(block => block.TimedSets)),
        MaxLoadKg = MaxOrNull(blocks.Select(block => block.MaxLoadKg)),
        MaxDurationSeconds = blocks.Max(block => block.MaxDurationSeconds),
        MaxDistanceMeters = blocks.Max(block => block.MaxDistanceMeters),
    };

    private static TrainingWorkoutInput[] Chronological(IEnumerable<TrainingWorkoutInput> workouts) =>
        workouts.Where(IsCounted).OrderBy(item => item.StartedAtUtc).ThenBy(item => item.WorkoutId).ToArray();

    internal static decimal? MaxOrNull(IEnumerable<decimal?> values)
    {
        decimal? max = null;
        foreach (decimal? value in values)
        {
            if (value is { } number && (max is null || number > max)) max = number;
        }
        return max;
    }

    internal static IReadOnlyList<RecordEvent> StrictRecords(IEnumerable<RecordEvent> chronological)
    {
        var events = new List<RecordEvent>();
        decimal? best = null;
        foreach (RecordEvent item in chronological)
        {
            if (best is null || item.Value > best)
            {
                events.Add(item);
                best = item.Value;
            }
        }
        return events;
    }

    internal static IReadOnlyList<RepetitionRecord> RepetitionRecords(IEnumerable<RecordedSet> sets)
    {
        RecordedSet[] list = sets.ToArray();
        return RepetitionThresholds
            .Select(threshold => new RepetitionRecord(
                threshold,
                MaxOrNull(list.Where(set => set.Repetitions >= threshold).Select(set => (decimal?)set.EffectiveWeightKg))))
            .ToArray();
    }
}

public sealed record CheckInWeight(DateOnly LocalDate, decimal WeightKg);

/// <summary>Katalogfaktoren einer Übung; fehlende Werte nehmen die Typvorgabe bzw. 1 an.</summary>
public sealed record ExerciseFactorInput(Guid ExerciseId, decimal? BodyweightFactor, decimal? WeightFactor);

/// <summary>
/// A logged set; <paramref name="Rir"/> (repetitions in reserve) is only read by <see cref="TrainingAnalysis"/>, duration
/// and distance only for exercises measured in time or carries.
/// </summary>
public sealed record TrainingSetInput(
    WorkoutSetType SetType,
    decimal? WeightKg,
    int? Repetitions,
    decimal? Rir = null,
    int? DurationSeconds = null,
    int? DistanceMeters = null);

public sealed record TrainingBlockInput(
    Guid WorkoutExerciseId,
    Guid SourceExerciseId,
    ExerciseType ExerciseType,
    IReadOnlyList<TrainingSetInput> Sets,
    string? Name = null);

public sealed record TrainingWorkoutInput(
    Guid WorkoutId,
    DateTime StartedAtUtc,
    DateTime? EndedAtUtc,
    DateTime? DeletedAtUtc,
    IReadOnlyList<TrainingBlockInput> Exercises,
    Guid? SourcePlanId = null);

/// <summary>Ein erfasster Satz in Wiederholungen mit effektivem Gewicht.</summary>
public sealed record RecordedSet(decimal EffectiveWeightKg, int Repetitions)
{
    public decimal VolumeKg => EffectiveWeightKg * Repetitions;

    /// <summary>
    /// Epley: Gewicht × (1 + Wdh. / 30), erst multipliziert, dann geteilt. 7 / 30 ist nicht endlich darstellbar: 48,75 kg × 7
    /// läge sonst knapp unter 60,125, und gleiche 1RM wie 297,5 kg × 4 und 289 kg × 5 wären in der letzten Stelle verschieden.
    /// </summary>
    public decimal EstimatedOneRepMaxKg => Repetitions switch
    {
        <= 0 => 0m,
        1 => EffectiveWeightKg,
        _ => EffectiveWeightKg * (30 + Repetitions) / 30m,
    };
}

public sealed record BestSet(
    Guid WorkoutId,
    Guid ExerciseId,
    DateTime CompletedAtUtc,
    decimal EffectiveWeightKg,
    int Repetitions,
    decimal EstimatedOneRepMaxKg);

/// <summary>
/// Kennzahlen eines Blocks (Übung) in einem Training. <paramref name="Sets"/> und alle Kennzahlen daraus gelten nur für
/// Sätze in Wiederholungen; Sätze auf Zeit oder Strecke stehen in <see cref="TimedSets"/>.
/// </summary>
public sealed record BlockStatistics(
    Guid WorkoutId,
    DateTime CompletedAtUtc,
    Guid WorkoutExerciseId,
    Guid SourceExerciseId,
    IReadOnlyList<RecordedSet> Sets,
    decimal? BodyweightKg,
    bool BodyweightMissing)
{
    public IReadOnlyList<TimedSet> TimedSets { get; init; } = [];

    public int SetCount => Sets.Count + TimedSets.Count;

    public decimal? MaxLoadKg => TrainingStatistics.MaxOrNull(TimedSets.Select(set => set.LoadKg));

    public int? MaxDurationSeconds => TimedSets.Max(set => set.DurationSeconds);

    public int? MaxDistanceMeters => TimedSets.Max(set => set.DistanceMeters);

    public int TotalRepetitions => Sets.Sum(set => set.Repetitions);

    public int MaxRepetitions => Sets.Count == 0 ? 0 : Sets.Max(set => set.Repetitions);

    public decimal VolumeKg => Sets.Sum(set => set.VolumeKg);

    public decimal? MaxWeightKg => TrainingStatistics.MaxOrNull(Sets.Select(set => (decimal?)set.EffectiveWeightKg));

    public decimal? AverageWeightKg
    {
        get
        {
            if (Sets.Count == 0) return null;
            if (TotalRepetitions == 0) return 0m;
            return VolumeKg / TotalRepetitions;
        }
    }

    public decimal? EstimatedOneRepMaxKg => TrainingStatistics.MaxOrNull(Sets.Select(set => (decimal?)set.EstimatedOneRepMaxKg));

    /// <summary>Satz mit dem höchsten geschätzten 1RM; bei Gleichstand der erste.</summary>
    public BestSet? Best
    {
        get
        {
            RecordedSet? best = Sets.MaxBy(set => set.EstimatedOneRepMaxKg);
            return best is null
                ? null
                : new BestSet(WorkoutId, SourceExerciseId, CompletedAtUtc, best.EffectiveWeightKg, best.Repetitions,
                    best.EstimatedOneRepMaxKg);
        }
    }
}

/// <summary>
/// Zusammenfassung einer Übung in einem Training (über alle Blöcke derselben Übung). <paramref name="Best"/> ist null,
/// wenn das Training die Übung nur auf Zeit oder Strecke enthält; dann gelten auch Volumen und Wiederholungen nicht.
/// </summary>
public sealed record ExerciseWorkoutTotals(
    Guid WorkoutId,
    DateTime StartedAtUtc,
    DateTime CompletedAtUtc,
    int SetCount,
    int MaxRepetitions,
    decimal VolumeKg,
    decimal? MaxWeightKg,
    decimal? EstimatedOneRepMaxKg,
    bool BodyweightMissing,
    BestSet? Best)
{
    /// <summary>Bester Satz je Messart (Zeit, Tragen); leer ohne Sätze auf Zeit oder Strecke.</summary>
    public IReadOnlyList<TimedSet> TimedBests { get; init; } = [];

    public decimal? MaxLoadKg { get; init; }

    public int? MaxDurationSeconds { get; init; }

    public int? MaxDistanceMeters { get; init; }
}

public sealed record RecordEvent(Guid WorkoutId, decimal Value);

public sealed record RepetitionRecord(int Repetitions, decimal? MaxWeightKg);

public enum RecordKind
{
    MaxWeight,
    EstimatedOneRepMax,
    Volume,
    MaxRepetitions,

    /// <summary>Höchstes Gewicht eines Satzes auf Zeit oder Strecke, ohne Körpergewicht.</summary>
    MaxLoad,

    /// <summary>Längste Zeit eines Satzes in Sekunden.</summary>
    MaxDuration,

    /// <summary>Weiteste Strecke eines Satzes in Metern.</summary>
    MaxDistance,
}

public sealed record ExerciseRecords(
    IReadOnlyList<RecordEvent> MaxWeight,
    IReadOnlyList<RecordEvent> EstimatedOneRepMax,
    IReadOnlyList<RecordEvent> Volume,
    IReadOnlyList<RecordEvent> MaxRepetitions,
    IReadOnlyList<RepetitionRecord> RepetitionRecords)
{
    public IReadOnlyList<RecordEvent> MaxLoad { get; init; } = [];

    public IReadOnlyList<RecordEvent> MaxDuration { get; init; } = [];

    public IReadOnlyList<RecordEvent> MaxDistance { get; init; } = [];

    public IReadOnlyList<RecordEvent> Events(RecordKind kind) => kind switch
    {
        RecordKind.MaxWeight => MaxWeight,
        RecordKind.EstimatedOneRepMax => EstimatedOneRepMax,
        RecordKind.Volume => Volume,
        RecordKind.MaxLoad => MaxLoad,
        RecordKind.MaxDuration => MaxDuration,
        RecordKind.MaxDistance => MaxDistance,
        _ => MaxRepetitions,
    };

    public RecordEvent? Current(RecordKind kind)
    {
        IReadOnlyList<RecordEvent> events = Events(kind);
        return events.Count == 0 ? null : events[^1];
    }
}

public sealed record ExerciseHistory(IReadOnlyList<ExerciseWorkoutTotals> Workouts, IReadOnlyList<RecordedSet> Sets)
{
    public ExerciseRecords Records() => new(
        TrainingStatistics.StrictRecords(Workouts
            .Where(item => item.MaxWeightKg is not null)
            .Select(item => new RecordEvent(item.WorkoutId, item.MaxWeightKg!.Value))),
        TrainingStatistics.StrictRecords(Workouts
            .Where(item => item.EstimatedOneRepMaxKg is not null)
            .Select(item => new RecordEvent(item.WorkoutId, item.EstimatedOneRepMaxKg!.Value))),
        TrainingStatistics.StrictRecords(Workouts
            .Where(item => item.Best is not null)
            .Select(item => new RecordEvent(item.WorkoutId, item.VolumeKg))),
        TrainingStatistics.StrictRecords(Workouts
            .Where(item => item.Best is not null)
            .Select(item => new RecordEvent(item.WorkoutId, item.MaxRepetitions))),
        TrainingStatistics.RepetitionRecords(Sets))
    {
        MaxLoad = Timed(item => item.MaxLoadKg),
        MaxDuration = Timed(item => item.MaxDurationSeconds),
        MaxDistance = Timed(item => item.MaxDistanceMeters),
    };

    private IReadOnlyList<RecordEvent> Timed(Func<ExerciseWorkoutTotals, decimal?> value) =>
        TrainingStatistics.StrictRecords(Workouts
            .Where(item => value(item) is not null)
            .Select(item => new RecordEvent(item.WorkoutId, value(item)!.Value)));
}

public sealed record NewRecord(Guid ExerciseId, RecordKind Kind, decimal Value);

/// <summary>Richtung gegenüber dem letzten Mal: 1RM, bei Gleichstand Gewicht, dann Wiederholungen.</summary>
public enum ComparisonTrend
{
    Up,
    Down,
    Same,
}

/// <summary>Bester Satz einer Übung für den Vergleich; effektives Gewicht und 1RM auf zwei Stellen in kg gerundet.</summary>
public sealed record ComparedSet(decimal WeightKg, int Repetitions, decimal EstimatedOneRepMaxKg)
{
    internal static ComparedSet? Of(BestSet? best) => best is null
        ? null
        : new ComparedSet(
            TrainingStatistics.RoundForOutput(best.EffectiveWeightKg),
            best.Repetitions,
            TrainingStatistics.RoundForOutput(best.EstimatedOneRepMaxKg));
}

/// <summary>Bester Satz des letzten Trainings, in dem die Übung einen erfassten Satz hatte.</summary>
public sealed record PreviousBest(Guid WorkoutId, DateTime StartedAtUtc, ComparedSet Best);

/// <summary>
/// Vergleich einer Übung mit dem letzten Mal. Ohne <paramref name="Previous"/> ist es das erste Mal; Änderungen und
/// Richtung fehlen auch, wenn das Körpergewicht in genau einem der beiden Trainings fehlt.
/// </summary>
public sealed record ExerciseComparison(
    Guid ExerciseId,
    ComparedSet Best,
    PreviousBest? Previous = null,
    decimal? WeightChangeKg = null,
    int? RepetitionsChange = null,
    ComparisonTrend? Trend = null);

/// <summary>Gezählte Trainings insgesamt und in der Kalenderwoche.</summary>
public sealed record WorkoutCounts(int Total, int ThisWeek);

public sealed record TrainingSummary(
    Guid WorkoutId,
    TimeSpan Duration,
    int SetCount,
    int TotalRepetitions,
    decimal VolumeKg,
    IReadOnlyList<BestSet> BestSets,
    IReadOnlyList<NewRecord> NewRecords,
    IReadOnlyList<ExerciseComparison> Comparisons)
{
    /// <summary>Vergleich mit dem letzten Mal für Sätze auf Zeit oder Strecke.</summary>
    public IReadOnlyList<TimedComparison> TimedComparisons { get; init; } = [];
}
