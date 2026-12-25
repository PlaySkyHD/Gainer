using Gainer.Core.Insights;
using Gainer.Core.Training;

namespace Gainer.Core.Sharing;

/// <summary>A completed workout of the user with everything the share page shows of it.</summary>
public sealed record ShareWorkoutInput
{
    public required Guid WorkoutId { get; init; }
    public required string Title { get; init; }
    public string? Notes { get; init; }
    public required DateTime StartedAtUtc { get; init; }
    public required DateTime EndedAtUtc { get; init; }
    public required PreviousValueSource Source { get; init; }
    public Guid? SourcePlanId { get; init; }
    public Guid? SourceWorkoutId { get; init; }
    public required IReadOnlyList<ShareExerciseInput> Exercises { get; init; }

    /// <summary>The recorded heart rate series (#804); null without one.</summary>
    public WorkoutHeartRateValues? HeartRate { get; init; }

    /// <summary>The stored energy (#820); null without energy.</summary>
    public decimal? EnergyKcal { get; init; }

    public string? EnergyMethod { get; init; }
}

/// <summary>One exercise block in the order of the workout.</summary>
public sealed record ShareExerciseInput(
    Guid WorkoutExerciseId,
    Guid SourceExerciseId,
    string Name,
    ExerciseType Type,
    string? Notes,
    IReadOnlyList<ShareSetInput> Sets);

/// <summary>
/// One logged set in the order of its block; <paramref name="CompletedAtUtc" /> is when it was ticked off in the active
/// workout (#804), null otherwise.
/// </summary>
public sealed record ShareSetInput(
    WorkoutSetType Type,
    decimal? WeightKg,
    int? Reps,
    decimal? Rir,
    string? Notes,
    DateTime? CompletedAtUtc = null,
    int? DurationSeconds = null,
    int? DistanceMeters = null)
{
    public TrainingSetInput ToStatistics() => new(Type, WeightKg, Reps, Rir, DurationSeconds, DistanceMeters);
}

/// <summary>
/// The workout and its context, loaded by <see cref="IShareTrainingSource" /> for one user: the earlier workouts for
/// previous values, the last earlier completed workout of the same plan, factors, weights and muscles.
/// </summary>
public sealed record ShareWorkoutData
{
    public required ShareWorkoutInput Workout { get; init; }
    public required IReadOnlyList<PreviousValuesWorkout> History { get; init; }
    public TrainingWorkoutInput? PreviousSamePlan { get; init; }
    public required IReadOnlyDictionary<Guid, ExerciseFactorInput> Factors { get; init; }
    public required IReadOnlyList<CheckInWeight> CheckIns { get; init; }
    public required IReadOnlyDictionary<Guid, MuscleExerciseInput> MuscleExercises { get; init; }
}

/// <summary>Loads the training part of a share snapshot for the user of the session.</summary>
public interface IShareTrainingSource
{
    /// <summary>Null for unknown, foreign, deleted or still active workouts.</summary>
    Task<ShareWorkoutData?> WorkoutAsync(Guid workoutId, CancellationToken cancellationToken = default);

    /// <summary>Completed, not deleted workouts that started on the local day, in the order of their start.</summary>
    Task<IReadOnlyList<Guid>> CompletedWorkoutsOnAsync(
        DateOnly date,
        TimeZoneInfo timeZone,
        CancellationToken cancellationToken = default);

    /// <summary>
    /// Completed, not deleted workouts that started on a local day from <paramref name="from" /> through
    /// <paramref name="through" />, in the order of their start, with factors, muscles and check-in weights.
    /// </summary>
    Task<SharePeriodTraining> PeriodAsync(
        DateOnly from,
        DateOnly through,
        TimeZoneInfo timeZone,
        CancellationToken cancellationToken = default);
}

/// <summary>
/// Maps a loaded workout to its part of the share snapshot: totals, records, muscles, set tables with previous values,
/// the volume comparison with the same plan, the stored energy and the spacing of the working sets. Without body
/// weight, exercises with a body weight share keep their entered values but lose volume, 1RM and weight records and
/// leave the totals, and an estimated energy is left out (#930). With the heart rate switch and a recorded series the workout, its exercises and
/// working sets carry the values of <see cref="ShareWorkoutHeartRates" />.
/// </summary>
public static class ShareWorkoutSnapshots
{
    private const string OneRepMaxKind = "oneRepMax";
    private const string MaxWeightKind = "maxWeight";
    private const string MaxRepetitionsKind = "maxRepetitions";

    public static SharedWorkout Build(
        ShareWorkoutData data,
        IReadOnlyList<NewRecord> newRecords,
        ShareLinkInclude include,
        TimeZoneInfo timeZone)
    {
        ArgumentNullException.ThrowIfNull(data);
        ArgumentNullException.ThrowIfNull(newRecords);
        ArgumentNullException.ThrowIfNull(include);
        ShareWorkoutInput workout = data.Workout;
        var context = new Context(data, include, timeZone);
        IReadOnlyList<SharedRecord> records = Records(context, newRecords);
        IReadOnlyDictionary<Guid, IReadOnlyList<TrainingSetInput?>> previous =
            PreviousValues.For(PreviousKey(workout), data.History);
        ShareWorkoutHeartRates? heartRate = include.HeartRate ? ShareWorkoutHeartRates.Of(workout) : null;
        SharedExercise[] exercises = workout.Exercises
            .Select((block, index) =>
                Exercise(context, block, previous[block.WorkoutExerciseId], newRecords, (heartRate, index)))
            .ToArray();
        ShareExerciseInput[] counted = workout.Exercises.Where(block => !context.Excluded(block)).ToArray();

        return new SharedWorkout
        {
            Title = workout.Title,
            StartLocal = Local(workout.StartedAtUtc, timeZone),
            EndLocal = Local(workout.EndedAtUtc, timeZone),
            DurationMinutes = (int)Math.Round(
                (workout.EndedAtUtc - workout.StartedAtUtc).TotalMinutes, MidpointRounding.AwayFromZero),
            WorkingSets = workout.Exercises.Sum(block => block.Sets.Count(set =>
                set.Type != WorkoutSetType.Warmup && IsRecorded(set, block.Type))),
            WarmupSets = workout.Exercises.Sum(block => block.Sets.Count(set =>
                set.Type == WorkoutSetType.Warmup && IsRecorded(set, block.Type))),
            VolumeKg = counted.Length == 0
                ? null
                : TrainingStatistics.RoundForOutput(counted.Sum(context.VolumeOf)),
            VolumeWithoutBodyweight = counted.Length < workout.Exercises.Count,
            Records = records,
            Muscles = Muscles(data),
            Exercises = exercises,
            Comparison = Comparison(context),
            Notes = include.Notes ? Blank(workout.Notes) : null,
            Energy = SharedEnergy.Visible(workout.EnergyKcal, workout.EnergyMethod, include.BodyWeight),
            EnergyHidden = SharedEnergy.IsHidden(workout.EnergyKcal, workout.EnergyMethod, include.BodyWeight),
            HeartRate = heartRate?.Summary(exercises),
        };
    }

    /// <summary>
    /// Mean time from one completed working set to the next: (last − first) / (count − 1) of the completion times, whole
    /// seconds half away from zero; null with fewer than two times.
    /// </summary>
    public static int? SetSpacingSeconds(IEnumerable<DateTime> completedAtUtc)
    {
        ArgumentNullException.ThrowIfNull(completedAtUtc);
        DateTime[] times = completedAtUtc.Select(time => DateTime.SpecifyKind(time, DateTimeKind.Utc)).Order().ToArray();
        if (times.Length < 2)
        {
            return null;
        }

        decimal seconds = (decimal)(times[^1] - times[0]).Ticks / TimeSpan.TicksPerSecond / (times.Length - 1);
        return (int)Math.Round(seconds, MidpointRounding.AwayFromZero);
    }

    /// <summary>
    /// The page heading of a workout: with a record "&lt;Titel&gt; mit neuem Bestwert in &lt;Übung&gt;" (1RM first),
    /// otherwise with a comparison "… mit x % mehr/weniger Volumen", otherwise the title.
    /// </summary>
    public static string Headline(SharedWorkout workout)
    {
        ArgumentNullException.ThrowIfNull(workout);
        SharedRecord? record = workout.Records.FirstOrDefault(item => item.Kind == OneRepMaxKind);
        if (record is null && workout.Records is [var first, ..])
        {
            record = first;
        }

        if (record is not null)
        {
            return $"{workout.Title} mit neuem Bestwert in {record.Exercise}";
        }

        int? percent = workout.Comparison is { } comparison
            ? ChangePercent(comparison.PreviousVolumeKg, comparison.VolumeKg)
            : null;
        return percent switch
        {
            > 0 => $"{workout.Title} mit {percent} % mehr Volumen",
            < 0 => $"{workout.Title} mit {-percent} % weniger Volumen",
            _ => workout.Title,
        };
    }

    /// <summary>The whole-number change from <paramref name="before" /> to <paramref name="after" />; null without a base.</summary>
    public static int? ChangePercent(decimal? before, decimal? after)
    {
        if (before is not { } baseValue || baseValue <= 0 || after is not { } value)
        {
            return null;
        }

        return (int)Math.Round((value - baseValue) / baseValue * 100m, MidpointRounding.AwayFromZero);
    }

    /// <summary>The wire name of a record kind.</summary>
    public static string RecordKindName(RecordKind kind) => kind switch
    {
        RecordKind.EstimatedOneRepMax => OneRepMaxKind,
        RecordKind.MaxWeight => MaxWeightKind,
        RecordKind.Volume => "volume",
        RecordKind.MaxLoad => "maxLoad",
        RecordKind.MaxDuration => "maxDuration",
        RecordKind.MaxDistance => "maxDistance",
        _ => MaxRepetitionsKind,
    };

    private static SharedRecord[] Records(Context context, IReadOnlyList<NewRecord> newRecords) => newRecords
        .Where(record => context.RecordVisible(record))
        .OrderBy(record => record.Kind == RecordKind.EstimatedOneRepMax ? 0 : 1)
        .Select(record => new SharedRecord(
            context.NameOf(record.ExerciseId),
            RecordKindName(record.Kind),
            TrainingStatistics.RoundForOutput(record.Value)))
        .ToArray();

    private static SharedExercise Exercise(
        Context context,
        ShareExerciseInput block,
        IReadOnlyList<TrainingSetInput?> previous,
        IReadOnlyList<NewRecord> newRecords,
        (ShareWorkoutHeartRates? Values, int Index) heartRate)
    {
        bool excluded = context.Excluded(block);
        int? recordIndex = RecordSetIndex(context, block, newRecords);
        var sets = new SharedSet[block.Sets.Count];
        for (int index = 0; index < block.Sets.Count; index++)
        {
            ShareSetInput set = block.Sets[index];
            sets[index] = Set(context, block, set, previous[index], index == recordIndex) with
            {
                HeartRate = IsWorking(set, block.Type) ? heartRate.Values?.ForSet(heartRate.Index, index) : null,
            };
        }

        return new SharedExercise
        {
            Name = block.Name,
            BodyweightShare = context.BodyweightFactor(block) > 0,
            WithoutBodyweight = excluded,
            VolumeKg = excluded || IsTimed(block.Type) ? null : TrainingStatistics.RoundForOutput(context.VolumeOf(block)),
            Notes = context.Include.Notes ? Blank(block.Notes) : null,
            Sets = sets,
            SetSpacingSeconds = SetSpacingSeconds(block.Sets
                .Where(set => IsWorking(set, block.Type))
                .Select(set => set.CompletedAtUtc)
                .OfType<DateTime>()),
            HeartRate = heartRate.Values?.ForExercise(heartRate.Index),
        };
    }

    /// <summary>Whether the exercise measures time or carries; its sets have no volume, 1RM or body weight share.</summary>
    private static bool IsTimed(ExerciseType type) => ExerciseTypes.MeasureOf(type) != SetMeasure.Repetitions;

    /// <summary>A working set as the totals count it: no warm-up and recorded.</summary>
    private static bool IsWorking(ShareSetInput set, ExerciseType type) =>
        set.Type != WorkoutSetType.Warmup && IsRecorded(set, type);

    private static SharedSet Set(
        Context context,
        ShareExerciseInput block,
        ShareSetInput set,
        TrainingSetInput? previous,
        bool record)
    {
        bool counts = IsWorking(set, block.Type) && !IsTimed(block.Type) && !context.Excluded(block);
        return new SharedSet
        {
            Type = WorkoutSetTypes.ToStorageValue(set.Type),
            WeightKg = TimedSets.WeightOf(block.Type, set.WeightKg),
            Reps = set.Reps,
            Rir = set.Rir,
            DurationSeconds = set.DurationSeconds,
            DistanceMeters = set.DistanceMeters,
            OneRepMaxKg = counts
                ? TrainingStatistics.RoundForOutput(context.Recorded(block, set).EstimatedOneRepMaxKg)
                : null,
            Previous = previous is null ? null : new SharedPreviousSet(
                previous.WeightKg, previous.Repetitions, previous.DurationSeconds, previous.DistanceMeters),
            Record = record,
            Notes = context.Include.Notes ? Blank(set.Notes) : null,
        };
    }

    /// <summary>
    /// The set that carries the exercise's record in this block: best 1RM, else heaviest, else most reps. For blocks measured
    /// in time or distance see <see cref="TimedRecordSetIndex" />.
    /// </summary>
    private static int? RecordSetIndex(Context context, ShareExerciseInput block, IReadOnlyList<NewRecord> newRecords)
    {
        NewRecord[] records = newRecords
            .Where(record => record.ExerciseId == block.SourceExerciseId && context.RecordVisible(record))
            .ToArray();
        if (IsTimed(block.Type)) return TimedRecordSetIndex(context, block, records);

        RecordKind[] kinds = records.Select(record => record.Kind).ToArray();
        (int Index, RecordedSet Set)[] working = block.Sets
            .Select((set, index) => (index, set))
            .Where(item => IsWorking(item.set, block.Type))
            .Select(item => (item.index, context.Recorded(block, item.set)))
            .ToArray();
        if (working.Length == 0)
        {
            return null;
        }

        Func<RecordedSet, decimal>? measure = kinds switch
        {
            _ when kinds.Contains(RecordKind.EstimatedOneRepMax) => set => set.EstimatedOneRepMaxKg,
            _ when kinds.Contains(RecordKind.MaxWeight) => set => set.EffectiveWeightKg,
            _ when kinds.Contains(RecordKind.MaxRepetitions) => set => set.Repetitions,
            _ => null,
        };
        return measure is null ? null : working.MaxBy(item => measure(item.Set)).Index;
    }

    /// <summary>
    /// The first set that reaches a new record: heaviest, else farthest, else longest. The exercise may have further blocks
    /// in another measure, so a set only counts when it has the value of the record itself.
    /// </summary>
    private static int? TimedRecordSetIndex(Context context, ShareExerciseInput block, NewRecord[] records)
    {
        (int Index, TimedSet Set)[] working = block.Sets
            .Select((set, index) => (index, set))
            .Where(item => IsWorking(item.set, block.Type))
            .Select(item => (item.index, context.Timed(block, item.set)))
            .ToArray();
        (RecordKind Kind, Func<TimedSet, decimal?> Value)[] measures =
        [
            (RecordKind.MaxLoad, set => TrainingStatistics.RoundForOutput(set.LoadKg)),
            (RecordKind.MaxDistance, set => set.DistanceMeters),
            (RecordKind.MaxDuration, set => set.DurationSeconds),
        ];
        return measures
            .SelectMany(measure => records
                .Where(record => record.Kind == measure.Kind)
                .SelectMany(record => working
                    .Where(item => measure.Value(item.Set) == TrainingStatistics.RoundForOutput(record.Value))
                    .Select(item => (int?)item.Index)))
            .FirstOrDefault();
    }

    private static List<SharedMuscle> Muscles(ShareWorkoutData data)
    {
        ShareWorkoutInput workout = data.Workout;
        var input = new MuscleWorkoutInput(
            workout.StartedAtUtc,
            workout.EndedAtUtc,
            null,
            workout.Exercises
                .Select(block => new MuscleBlockInput(
                    block.SourceExerciseId,
                    block.Name,
                    block.Type,
                    block.Sets.Select(set => set.ToStatistics()).ToArray()))
                .ToArray());
        return Muscles([input], data.MuscleExercises, workout.StartedAtUtc, workout.StartedAtUtc.AddTicks(1));
    }

    /// <summary>
    /// Trained muscles of the completed workouts that started in [<paramref name="fromUtc" />, <paramref name="toUtc" />)
    /// with weighted sets (secondary muscles count half), level and exercises.
    /// </summary>
    public static List<SharedMuscle> Muscles(
        IReadOnlyList<MuscleWorkoutInput> workouts,
        IReadOnlyDictionary<Guid, MuscleExerciseInput> muscleExercises,
        DateTime fromUtc,
        DateTime toUtc)
    {
        MuscleVolumeSnapshot snapshot = MuscleVolume.FromWorkouts(workouts, muscleExercises, fromUtc, toUtc, weeks: 1);
        return snapshot.Muscles
            .Where(muscle => muscle.Sets > 0)
            .Select(muscle => new SharedMuscle(
                muscle.Muscle,
                TrainingStatistics.RoundForOutput(muscle.Sets),
                LevelName(muscle.Level),
                muscle.Contributions
                    .Select(item => new SharedMuscleExercise(
                        item.ExerciseName,
                        item.Role == MuscleRole.Primary ? "primary" : "secondary",
                        TrainingStatistics.RoundForOutput(item.Sets)))
                    .ToArray()))
            .ToList();
    }

    private static SharedComparison? Comparison(Context context)
    {
        if (context.Data.PreviousSamePlan is not { EndedAtUtc: not null } previous)
        {
            return null;
        }

        var rows = new ComparisonRows();
        bool withoutBodyweight = false;
        foreach (ShareExerciseInput block in context.Data.Workout.Exercises)
        {
            bool excluded = context.Excluded(block);
            withoutBodyweight |= excluded;
            if (!excluded && !IsTimed(block.Type)) rows.AddToday(block.SourceExerciseId, block.Name, context.VolumeOf(block));
        }

        Dictionary<Guid, TrainingBlockInput> previousInputs = previous.Exercises
            .ToDictionary(block => block.WorkoutExerciseId);
        foreach (BlockStatistics block in TrainingStatistics.WorkoutBlocks(
                     previous, context.Data.CheckIns, context.Data.Factors, context.TimeZone))
        {
            TrainingBlockInput input = previousInputs[block.WorkoutExerciseId];
            bool excluded = context.Excluded(input.SourceExerciseId, input.ExerciseType);
            withoutBodyweight |= excluded;
            if (!excluded && !IsTimed(input.ExerciseType)) rows.AddBefore(block.SourceExerciseId, input.Name, block.VolumeKg);
        }

        return new SharedComparison
        {
            PreviousStartLocal = Local(previous.StartedAtUtc, context.TimeZone),
            PreviousVolumeKg = TrainingStatistics.RoundForOutput(rows.BeforeTotal),
            VolumeKg = TrainingStatistics.RoundForOutput(rows.TodayTotal),
            WithoutBodyweight = withoutBodyweight,
            Rows = rows.Result(),
        };
    }

    private static PreviousValuesWorkout PreviousKey(ShareWorkoutInput workout) => new(
        workout.WorkoutId,
        workout.StartedAtUtc,
        null,
        workout.Source,
        workout.SourcePlanId,
        workout.SourceWorkoutId,
        workout.Exercises
            .Select(block => new TrainingBlockInput(
                block.WorkoutExerciseId,
                block.SourceExerciseId,
                block.Type,
                block.Sets.Select(set => set.ToStatistics()).ToArray(),
                block.Name))
            .ToArray());

    private static bool IsRecorded(ShareSetInput set, ExerciseType type) =>
        TrainingStatistics.IsRecorded(set.ToStatistics(), type);

    private static string LevelName(MuscleLevel level) => level switch
    {
        MuscleLevel.None => "none",
        MuscleLevel.Low => "low",
        MuscleLevel.Medium => "medium",
        MuscleLevel.High => "high",
        _ => "veryHigh",
    };

    private static DateTime Local(DateTime utc, TimeZoneInfo timeZone) => DateTime.SpecifyKind(
        TimeZoneInfo.ConvertTimeFromUtc(DateTime.SpecifyKind(utc, DateTimeKind.Utc), timeZone),
        DateTimeKind.Unspecified);

    private static string? Blank(string? value) => string.IsNullOrWhiteSpace(value) ? null : value.Trim();

    /// <summary>Volume per exercise in the order of today's workout, then exercises only done before.</summary>
    private sealed class ComparisonRows
    {
        private readonly List<Guid> order = [];
        private readonly Dictionary<Guid, (string Name, decimal? Before, decimal? Today)> values = [];

        public decimal BeforeTotal => values.Values.Sum(row => row.Before ?? 0m);

        public decimal TodayTotal => values.Values.Sum(row => row.Today ?? 0m);

        public void AddToday(Guid exerciseId, string name, decimal volumeKg)
        {
            (string Name, decimal? Before, decimal? Today) row = Row(exerciseId, name);
            values[exerciseId] = row with { Today = (row.Today ?? 0m) + volumeKg };
        }

        public void AddBefore(Guid exerciseId, string? name, decimal volumeKg)
        {
            (string Name, decimal? Before, decimal? Today) row = Row(exerciseId, name ?? MuscleVolume.FallbackExerciseName);
            values[exerciseId] = row with { Before = (row.Before ?? 0m) + volumeKg };
        }

        public SharedComparisonRow[] Result() => order
            .Select(id => values[id])
            .Select(row => new SharedComparisonRow(
                row.Name,
                TrainingStatistics.RoundForOutput(row.Before),
                TrainingStatistics.RoundForOutput(row.Today)))
            .ToArray();

        private (string Name, decimal? Before, decimal? Today) Row(Guid exerciseId, string name)
        {
            if (values.TryGetValue(exerciseId, out var row)) return row;
            order.Add(exerciseId);
            return (name, null, null);
        }
    }

    /// <summary>Shared lookups of one build: factors, body weight and the body weight switch.</summary>
    private sealed class Context(ShareWorkoutData data, ShareLinkInclude include, TimeZoneInfo timeZone)
    {
        private readonly decimal? bodyweightKg =
            TrainingStatistics.BodyweightFor(data.Workout.StartedAtUtc, data.CheckIns, timeZone);

        public ShareWorkoutData Data { get; } = data;
        public ShareLinkInclude Include { get; } = include;
        public TimeZoneInfo TimeZone { get; } = timeZone;

        public decimal BodyweightFactor(ShareExerciseInput block) => FactorOf(block.SourceExerciseId, block.Type).Bodyweight;

        public bool Excluded(ShareExerciseInput block) => Excluded(block.SourceExerciseId, block.Type);

        public bool Excluded(Guid exerciseId, ExerciseType type) =>
            !Include.BodyWeight && FactorOf(exerciseId, type).Bodyweight > 0;

        /// <summary>
        /// Weight records reveal the body weight; excluded exercises keep repetition records and those in time, distance and
        /// carried weight, which never contain body weight. One excluded block is enough: the exercise may have further blocks
        /// in another measure.
        /// </summary>
        public bool RecordVisible(NewRecord record)
        {
            ShareExerciseInput[] blocks = Data.Workout.Exercises
                .Where(item => item.SourceExerciseId == record.ExerciseId)
                .ToArray();
            return blocks.Length > 0 && (!blocks.Any(Excluded) || !SharePeriods.ShowsBodyweight(record.Kind));
        }

        /// <summary>The values of a set measured in time or distance as the statistics count them.</summary>
        public TimedSet Timed(ShareExerciseInput block, ShareSetInput set) =>
            TimedSets.Of(block.Type, set.ToStatistics(), FactorOf(block.SourceExerciseId, block.Type).Weight);

        public string NameOf(Guid exerciseId) =>
            Data.Workout.Exercises.First(item => item.SourceExerciseId == exerciseId).Name;

        public RecordedSet Recorded(ShareExerciseInput block, ShareSetInput set)
        {
            (decimal bodyweight, decimal weight) = FactorOf(block.SourceExerciseId, block.Type);
            return new RecordedSet(
                TrainingStatistics.EffectiveWeightKg(block.Type, set.WeightKg, bodyweight, weight, bodyweightKg),
                set.Reps ?? 0);
        }

        /// <summary>Working-set volume of the block with effective weights, as the workout summary counts it.</summary>
        public decimal VolumeOf(ShareExerciseInput block) => IsTimed(block.Type) ? 0m : block.Sets
            .Where(set => set.Type != WorkoutSetType.Warmup && IsRecorded(set, block.Type))
            .Sum(set => Recorded(block, set).VolumeKg);

        private (decimal Bodyweight, decimal Weight) FactorOf(Guid exerciseId, ExerciseType type)
        {
            Data.Factors.TryGetValue(exerciseId, out ExerciseFactorInput? factor);
            if (IsTimed(type)) return (0m, factor?.WeightFactor ?? 1m);
            return (
                factor?.BodyweightFactor ?? ExerciseFactors.DefaultBodyweightFactor(type),
                factor?.WeightFactor ?? 1m);
        }
    }
}
