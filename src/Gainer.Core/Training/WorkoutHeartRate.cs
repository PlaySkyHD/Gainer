namespace Gainer.Core.Training;

/// <summary>Bounds of a strength workout's heart rate series; the same as for cardio sessions.</summary>
public static class WorkoutHeartRateSeries
{
    public const int DefaultSampleIntervalSeconds = 5;
    public const int MinimumSampleIntervalSeconds = 1;
    public const int MaximumSampleIntervalSeconds = 60;
    public const int MinimumBpm = 25;
    public const int MaximumBpm = 250;
    public const int MaximumSensorNameLength = 100;
    private const int MaximumDurationSeconds = 24 * 60 * 60;

    /// <summary>
    /// At most 24 hours of values plus the started interval. The length is not bound to the workout's duration because
    /// start and end of a finished workout stay editable; the analysis ignores values outside it.
    /// </summary>
    public static int MaximumValues(int sampleIntervalSeconds) => MaximumDurationSeconds / sampleIntervalSeconds + 1;

    /// <summary>Checks a series and trims the sensor name; null keeps the stored series and is not checked.</summary>
    internal static WorkoutHeartRateValues? Normalize(
        WorkoutHeartRateValues? heartRate,
        Dictionary<string, string> errors)
    {
        if (heartRate is null) return null;
        const string prefix = nameof(WorkoutValues.HeartRate);
        int interval = heartRate.SampleIntervalSeconds;
        bool intervalValid = interval is >= MinimumSampleIntervalSeconds and <= MaximumSampleIntervalSeconds;
        if (!intervalValid)
        {
            errors[$"{prefix}.{nameof(WorkoutHeartRateValues.SampleIntervalSeconds)}"] =
                $"The sample interval must be between {MinimumSampleIntervalSeconds} and {MaximumSampleIntervalSeconds} seconds.";
        }
        int[] values = heartRate.HeartRateBpm?.ToArray() ?? [];
        if (values.Any(value => value != 0 && (value < MinimumBpm || value > MaximumBpm)))
        {
            errors[$"{prefix}.{nameof(WorkoutHeartRateValues.HeartRateBpm)}"] =
                $"Each heart rate must be 0 or between {MinimumBpm} and {MaximumBpm}.";
        }
        else if (intervalValid && values.Length > MaximumValues(interval))
        {
            errors[$"{prefix}.{nameof(WorkoutHeartRateValues.HeartRateBpm)}"] =
                "There are more heart rate values than 24 hours allow.";
        }
        string? sensorName = WorkoutValidation.NormalizeText(heartRate.SensorName);
        if (sensorName?.Length > MaximumSensorNameLength)
        {
            errors[$"{prefix}.{nameof(WorkoutHeartRateValues.SensorName)}"] =
                $"The sensor name cannot exceed {MaximumSensorNameLength} characters.";
        }
        return new WorkoutHeartRateValues(interval, values, sensorName);
    }
}

/// <summary>Why a completed set has no complete heart rate values.</summary>
public enum WorkoutSetHeartRateNote
{
    /// <summary>The next set was completed less than 60 s later, so there is no recovery value.</summary>
    ShortRest,

    /// <summary>The series has neither a start nor a peak value around the set.</summary>
    NoData,
}

/// <summary>Heart rate values of one completed set; recovery is the drop in bpm (positive when the pulse fell).</summary>
public sealed record WorkoutSetHeartRate(
    Guid SetId,
    int? StartBpm,
    int? PeakBpm,
    int? RiseBpm,
    int? Recovery60Bpm,
    WorkoutSetHeartRateNote? Note);

/// <summary>Means of the set values of one exercise, each over the sets that have the value.</summary>
public sealed record WorkoutExerciseHeartRate(
    Guid WorkoutExerciseId,
    int? AverageStartBpm,
    int? AveragePeakBpm,
    int? AverageRiseBpm,
    int? AverageRecovery60Bpm);

/// <summary>Derived heart rate figures of a workout; <see cref="Sets"/> holds only sets with a completion time.</summary>
public sealed record WorkoutHeartRateAnalysis(
    int? AverageBpm,
    int? MaximumBpm,
    int? AverageRecovery60Bpm,
    IReadOnlyList<WorkoutSetHeartRate> Sets,
    IReadOnlyList<WorkoutExerciseHeartRate> Exercises)
{
    public WorkoutSetHeartRate? ForSet(Guid setId) => Sets.FirstOrDefault(item => item.SetId == setId);

    public WorkoutExerciseHeartRate? ForExercise(Guid workoutExerciseId) =>
        Exercises.FirstOrDefault(item => item.WorkoutExerciseId == workoutExerciseId);
}

/// <summary>
/// Heart rate per set of a strength workout, computed the same way as in the app
/// (contracts/fixtures/workout-heart-rate.json). For a set completed at t: peak = maximum in [t − 30 s, t + 15 s],
/// start = minimum in [max(t − 120 s, previous completion + 15 s), t − 10 s], rise = peak − start, recovery = peak
/// minus the value at t + 60 s unless the next set was completed before t + 60 s. Previous and next are the nearest
/// completion times of any exercise; equal times do not count. A window covers every interval it touches; values 0
/// do not count. Means round half away from zero.
/// </summary>
public static class WorkoutHeartRate
{
    private static readonly TimeSpan PeakBefore = TimeSpan.FromSeconds(30);
    private static readonly TimeSpan PeakAfter = TimeSpan.FromSeconds(15);
    private static readonly TimeSpan StartBefore = TimeSpan.FromSeconds(120);
    private static readonly TimeSpan StartEndBefore = TimeSpan.FromSeconds(10);
    private static readonly TimeSpan StartAfterPrevious = TimeSpan.FromSeconds(15);
    private static readonly TimeSpan Recovery = TimeSpan.FromSeconds(60);
    private static readonly DateTime EarliestSetTime = DateTime.MinValue.AddDays(1);
    private static readonly DateTime LatestSetTime = DateTime.MaxValue.AddDays(-1);

    /// <summary>Null without a recorded series.</summary>
    public static WorkoutHeartRateAnalysis? Analyze(
        DateTime startedAtUtc,
        WorkoutHeartRateValues? heartRate,
        IReadOnlyList<WorkoutExerciseValues> exercises)
    {
        ArgumentNullException.ThrowIfNull(exercises);
        if (heartRate is not { HeartRateBpm.Count: > 0, SampleIntervalSeconds: > 0 }) return null;
        var series = new Series(WorkoutValidation.ToUtc(startedAtUtc), heartRate.SampleIntervalSeconds, heartRate.HeartRateBpm);
        DateTime[] completions = exercises
            .SelectMany(exercise => exercise.Sets)
            .Select(set => set.CompletedAtUtc)
            .OfType<DateTime>()
            .Select(WorkoutValidation.ToUtc)
            .Distinct()
            .Order()
            .ToArray();

        var sets = new List<WorkoutSetHeartRate>();
        var perExercise = new List<WorkoutExerciseHeartRate>(exercises.Count);
        foreach (WorkoutExerciseValues exercise in exercises)
        {
            List<WorkoutSetHeartRate> own = exercise.Sets
                .Where(set => set.CompletedAtUtc is not null)
                .Select(set => ForSet(series, set.SetId, WorkoutValidation.ToUtc(set.CompletedAtUtc!.Value), completions))
                .ToList();
            sets.AddRange(own);
            perExercise.Add(new WorkoutExerciseHeartRate(
                exercise.WorkoutExerciseId,
                Mean(own.Select(item => item.StartBpm)),
                Mean(own.Select(item => item.PeakBpm)),
                Mean(own.Select(item => item.RiseBpm)),
                Mean(own.Select(item => item.Recovery60Bpm))));
        }
        return new WorkoutHeartRateAnalysis(
            CardioHeartRate.Average(heartRate.HeartRateBpm),
            CardioHeartRate.Maximum(heartRate.HeartRateBpm),
            Mean(sets.Select(item => item.Recovery60Bpm)),
            sets,
            perExercise);
    }

    /// <summary>Mean of the present values, rounded half away from zero; null without values.</summary>
    public static int? Mean(IEnumerable<int?> values)
    {
        ArgumentNullException.ThrowIfNull(values);
        long sum = 0;
        int count = 0;
        foreach (int value in values.OfType<int>())
        {
            sum += value;
            count++;
        }
        return count == 0 ? null : (int)Math.Round((decimal)sum / count, MidpointRounding.AwayFromZero);
    }

    private static WorkoutSetHeartRate ForSet(Series series, Guid setId, DateTime completedAt, DateTime[] completions)
    {
        // A set time at the ends of the DateTime range has no windows; adding to it would throw.
        if (completedAt < EarliestSetTime || completedAt > LatestSetTime)
        {
            return new WorkoutSetHeartRate(setId, null, null, null, null, WorkoutSetHeartRateNote.NoData);
        }
        int? peak = series.Window(completedAt - PeakBefore, completedAt + PeakAfter).Select(value => (int?)value).Max();
        DateTime startFrom = completedAt - StartBefore;
        if (Previous(completions, completedAt) is { } previous && previous + StartAfterPrevious > startFrom)
        {
            startFrom = previous + StartAfterPrevious;
        }
        int? start = series.Window(startFrom, completedAt - StartEndBefore).Select(value => (int?)value).Min();
        int? rise = peak - start;
        bool shortRest = Next(completions, completedAt) is { } next && next < completedAt + Recovery;
        int? recovery = shortRest ? null : peak - series.At(completedAt + Recovery);
        WorkoutSetHeartRateNote? note = null;
        if (start is null && peak is null)
        {
            note = WorkoutSetHeartRateNote.NoData;
        }
        else if (shortRest)
        {
            note = WorkoutSetHeartRateNote.ShortRest;
        }
        return new WorkoutSetHeartRate(setId, start, peak, rise, recovery, note);
    }

    private static DateTime? Previous(DateTime[] completions, DateTime completedAt)
    {
        DateTime? previous = null;
        foreach (DateTime time in completions)
        {
            if (time >= completedAt) break;
            previous = time;
        }
        return previous;
    }

    private static DateTime? Next(DateTime[] completions, DateTime completedAt)
    {
        foreach (DateTime time in completions)
        {
            if (time > completedAt) return time;
        }
        return null;
    }

    private sealed class Series(DateTime startedAtUtc, int sampleIntervalSeconds, IReadOnlyList<int> values)
    {
        private readonly long intervalTicks = sampleIntervalSeconds * TimeSpan.TicksPerSecond;

        /// <summary>Values above 0 of every interval that touches [from, to]; empty when from is after to.</summary>
        public IEnumerable<int> Window(DateTime from, DateTime to)
        {
            if (from > to) yield break;
            long first = Math.Max(Index(from), 0);
            long last = Math.Min(Index(to), values.Count - 1);
            for (long index = first; index <= last; index++)
            {
                int value = values[(int)index];
                if (value > 0) yield return value;
            }
        }

        /// <summary>Value of the interval that contains <paramref name="at"/>; null outside the series or without signal.</summary>
        public int? At(DateTime at)
        {
            long index = Index(at);
            return index >= 0 && index < values.Count && values[(int)index] > 0 ? values[(int)index] : null;
        }

        /// <summary>Interval index, rounded down also before the start.</summary>
        private long Index(DateTime at) => Math.DivRem((at - startedAtUtc).Ticks, intervalTicks) switch
        {
            var (quotient, remainder) when remainder < 0 => quotient - 1,
            var (quotient, _) => quotient,
        };
    }
}
