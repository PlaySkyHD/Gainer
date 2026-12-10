using Gainer.Core.Training;

namespace Gainer.Core.Sharing;

/// <summary>
/// The heart rate parts of a shared workout (#843). Every figure comes from <see cref="WorkoutHeartRate.Analyze" />, the
/// function behind get_workout and get_workout_summary; this class only picks the values and cuts the series for the
/// charts. Without a series with signal there is nothing.
/// </summary>
public sealed class ShareWorkoutHeartRates
{
    /// <summary>The chart of the whole workout has at most this many points.</summary>
    public const int MaxCurvePoints = 720;

    /// <summary>A set window starts this many seconds before the completion …</summary>
    public const int WindowBeforeSeconds = 40;

    /// <summary>… and ends this many seconds after it.</summary>
    public const int WindowAfterSeconds = 90;

    private readonly ShareWorkoutInput workout;
    private readonly WorkoutHeartRateValues series;
    private readonly WorkoutHeartRateAnalysis analysis;
    private readonly Guid[][] setIds;

    private ShareWorkoutHeartRates(
        ShareWorkoutInput workout,
        WorkoutHeartRateValues series,
        WorkoutHeartRateAnalysis analysis,
        Guid[][] setIds)
    {
        this.workout = workout;
        this.series = series;
        this.analysis = analysis;
        this.setIds = setIds;
    }

    /// <summary>The analysis of the workout; null without a series or when no value is above 0.</summary>
    public static ShareWorkoutHeartRates? Of(ShareWorkoutInput workout)
    {
        ArgumentNullException.ThrowIfNull(workout);
        if (workout.HeartRate is not { } series)
        {
            return null;
        }

        // The analysis maps its results by set id; the share input has none, so each set gets one for this call.
        Guid[][] setIds = workout.Exercises.Select(block => block.Sets.Select(_ => Guid.NewGuid()).ToArray()).ToArray();
        WorkoutExerciseValues[] exercises = workout.Exercises
            .Select((block, blockIndex) => new WorkoutExerciseValues(
                block.WorkoutExerciseId,
                block.SourceExerciseId,
                block.Name,
                ExerciseTypes.ToStorageValue(block.Type),
                null,
                null,
                block.Sets
                    .Select((set, setIndex) => new WorkoutSetValues(
                        setIds[blockIndex][setIndex],
                        WorkoutSetTypes.ToStorageValue(set.Type),
                        set.WeightKg,
                        set.Reps,
                        set.Rir,
                        null,
                        set.CompletedAtUtc))
                    .ToArray()))
            .ToArray();
        WorkoutHeartRateAnalysis? analysis = WorkoutHeartRate.Analyze(workout.StartedAtUtc, series, exercises);
        return analysis is { AverageBpm: not null }
            ? new ShareWorkoutHeartRates(workout, series, analysis, setIds)
            : null;
    }

    /// <summary>
    /// Heart rate of a working set with a completion time: the analysis values and the window from 40 s before to 90 s
    /// after the completion; null for a set without completion time.
    /// </summary>
    public SharedSetHeartRate? ForSet(int exerciseIndex, int setIndex)
    {
        ShareSetInput set = workout.Exercises[exerciseIndex].Sets[setIndex];
        if (set.CompletedAtUtc is not { } completedAt ||
            analysis.ForSet(setIds[exerciseIndex][setIndex]) is not { } values)
        {
            return null;
        }

        int interval = series.SampleIntervalSeconds;
        long completedSecond = SecondsFromStart(completedAt);
        long first = Math.Max(FloorDiv(completedSecond - WindowBeforeSeconds, interval), 0);
        long last = Math.Min(FloorDiv(completedSecond + WindowAfterSeconds, interval), series.HeartRateBpm.Count - 1);
        int[] window = first > last
            ? []
            : series.HeartRateBpm.Skip((int)first).Take((int)(last - first + 1)).ToArray();
        return new SharedSetHeartRate
        {
            CompletedSecond = (int)completedSecond,
            StartBpm = values.StartBpm,
            PeakBpm = values.PeakBpm,
            RiseBpm = values.RiseBpm,
            Recovery60Bpm = values.Recovery60Bpm,
            ShortRest = values.Note == WorkoutSetHeartRateNote.ShortRest,
            WindowOffsetSeconds = (int)(first * interval - completedSecond),
            Window = window,
        };
    }

    /// <summary>Peak and recovery means of the exercise as in get_workout_summary; null without either.</summary>
    public SharedExerciseHeartRate? ForExercise(int exerciseIndex)
    {
        WorkoutExerciseHeartRate? values = analysis.ForExercise(workout.Exercises[exerciseIndex].WorkoutExerciseId);
        return values is { AveragePeakBpm: null, AverageRecovery60Bpm: null } or null
            ? null
            : new SharedExerciseHeartRate(values.AveragePeakBpm, values.AverageRecovery60Bpm);
    }

    /// <summary>
    /// The figures of the workout with its curve and the working set with the highest peak; <paramref name="exercises" />
    /// are the shared blocks with the set values of <see cref="ForSet" />.
    /// </summary>
    public SharedWorkoutHeartRate Summary(IReadOnlyList<SharedExercise> exercises)
    {
        ArgumentNullException.ThrowIfNull(exercises);
        return new SharedWorkoutHeartRate
        {
            AverageBpm = analysis.AverageBpm,
            MaximumBpm = analysis.MaximumBpm,
            SensorName = series.SensorName,
            SampleIntervalSeconds = series.SampleIntervalSeconds,
            Curve = Curve(series, (workout.EndedAtUtc - workout.StartedAtUtc).TotalSeconds),
            Peak = Peak(exercises),
        };
    }

    /// <summary>
    /// The series from the start to <paramref name="durationSeconds" />, at most <see cref="MaxCurvePoints" /> values:
    /// k = ⌈n / 720⌉ recorded values become one, the largest above 0 or 0 without signal.
    /// </summary>
    public static SharedHeartRateCurve Curve(WorkoutHeartRateValues series, double durationSeconds)
    {
        ArgumentNullException.ThrowIfNull(series);
        int interval = series.SampleIntervalSeconds;
        int count = (int)Math.Min(series.HeartRateBpm.Count, Math.Ceiling(Math.Max(durationSeconds, 0) / interval));
        int factor = Math.Max(1, (count + MaxCurvePoints - 1) / MaxCurvePoints);
        var points = new List<int>((count + factor - 1) / factor);
        for (int start = 0; start < count; start += factor)
        {
            int peak = 0;
            for (int index = start; index < Math.Min(start + factor, count); index++)
            {
                peak = Math.Max(peak, series.HeartRateBpm[index]);
            }

            points.Add(peak);
        }

        return new SharedHeartRateCurve(interval * factor, points);
    }

    /// <summary>The working set with the highest peak; the first one on a tie, null without a peak.</summary>
    private static SharedHeartRatePeak? Peak(IReadOnlyList<SharedExercise> exercises)
    {
        SharedHeartRatePeak? best = null;
        int bestBpm = int.MinValue;
        for (int exercise = 0; exercise < exercises.Count; exercise++)
        {
            IReadOnlyList<SharedSet> sets = exercises[exercise].Sets;
            for (int set = 0; set < sets.Count; set++)
            {
                if (sets[set].HeartRate?.PeakBpm is { } peak && peak > bestBpm)
                {
                    bestBpm = peak;
                    best = new SharedHeartRatePeak(exercise, set);
                }
            }
        }

        return best;
    }

    private long SecondsFromStart(DateTime completedAt) => (long)Math.Floor(
        (WorkoutValidation.ToUtc(completedAt) - WorkoutValidation.ToUtc(workout.StartedAtUtc)).TotalSeconds);

    private static long FloorDiv(long value, int divisor)
    {
        long quotient = Math.DivRem(value, divisor, out long remainder);
        return remainder < 0 ? quotient - 1 : quotient;
    }
}
