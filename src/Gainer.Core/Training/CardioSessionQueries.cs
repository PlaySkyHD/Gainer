namespace Gainer.Core.Training;

/// <summary>
/// A cardio session without its time series, for lists. The heart rate figures skip paused samples; <see cref="Pauses"/>
/// are the finished pauses in seconds from the start (empty without pause).
/// </summary>
public sealed record CardioSessionSummary(
    Guid SessionId,
    string ActivityType,
    string? TemplateName,
    DateTime StartedAtUtc,
    DateTime EndedAtUtc,
    int? AverageHeartRateBpm,
    int? MaxHeartRateBpm,
    decimal? DistanceKm,
    decimal? AveragePowerWatts,
    decimal? EnergyKcal,
    string? Notes,
    string? Source = null,
    string? SourceName = null,
    IReadOnlyList<CardioPauseValues>? Pauses = null,
    string? EnergyMethod = null,
    bool TrackRecorded = false,
    int? ElevationGainM = null,
    decimal? InclinePercent = null,
    Guid? CardioBlockId = null,
    Guid? CompletedPlanId = null);

/// <summary>
/// Heart rate figures derived from a stored series; samples of 0 mean no signal and are skipped, as are samples whose
/// start lies in a pause.
/// </summary>
public static class CardioHeartRate
{
    /// <summary>Samples outside the pauses; a sample is paused when its start lies in a pause.</summary>
    public static IEnumerable<int> Active(
        IReadOnlyList<int> series, int sampleIntervalSeconds, IReadOnlyList<CardioPauseValues>? pauses) =>
        pauses is not { Count: > 0 }
            ? series
            : series.Where((_, index) => !CardioPauses.IsPaused(pauses, index * sampleIntervalSeconds));

    public static int? Average(IEnumerable<int> series)
    {
        int[] signal = series.Where(value => value > 0).ToArray();
        return signal.Length == 0
            ? null
            : (int)Math.Round(signal.Average(), MidpointRounding.AwayFromZero);
    }

    /// <summary>
    /// The average of the series, or <paramref name="storedAverage"/> when the series has no signal (a session logged
    /// afterwards with only an average).
    /// </summary>
    public static int? AverageOr(IEnumerable<int> series, int? storedAverage) => Average(series) ?? storedAverage;

    public static int? Maximum(IEnumerable<int> series)
    {
        int[] signal = series.Where(value => value > 0).ToArray();
        return signal.Length == 0 ? null : signal.Max();
    }
}

public interface ICardioSessionQueries
{
    /// <summary>
    /// Sessions that started on the local days <paramref name="from"/> through <paramref name="through"/>, newest first.
    /// </summary>
    Task<IReadOnlyList<CardioSessionSummary>> ListAsync(
        DateOnly from,
        DateOnly through,
        TimeZoneInfo timeZone,
        CancellationToken cancellationToken = default);

    /// <summary>
    /// Sessions that can complete cardio blocks of a workout on the local day <paramref name="day"/>: those that started
    /// that day and those started from one of <paramref name="blockIds"/>.
    /// </summary>
    Task<IReadOnlyList<CardioBlockSession>> BlockSessionsAsync(
        DateOnly day,
        TimeZoneInfo timeZone,
        IReadOnlyCollection<Guid> blockIds,
        CancellationToken cancellationToken = default);

    /// <summary>Sessions that overlap the period, for the active time of a strength workout.</summary>
    Task<IReadOnlyList<CardioPeriod>> PeriodsAsync(
        DateTime fromUtc,
        DateTime toUtc,
        CancellationToken cancellationToken = default);

    /// <summary>One of the user's sessions with its full series; null for unknown or foreign IDs.</summary>
    Task<CardioSessionSnapshot?> GetAsync(Guid sessionId, CancellationToken cancellationToken = default);

    /// <summary>
    /// Best efforts of the user's sessions of <paramref name="activityType"/> that started before
    /// <paramref name="startedBeforeUtc"/>, to tell whether a best effort is a new personal best.
    /// </summary>
    Task<IReadOnlyList<CardioBestEffortValues>> EarlierBestEffortsAsync(
        string activityType,
        DateTime startedBeforeUtc,
        CancellationToken cancellationToken = default);
}

/// <summary>Personal bests across sessions (#823), as in <c>CardioBestEffort.isPersonalBest</c> of the app.</summary>
public static class CardioPersonalBests
{
    /// <summary>
    /// True when <paramref name="effort"/> is faster than every best effort of the same distance in
    /// <paramref name="earlier"/>; without an earlier one it is new, an equal time is not.
    /// </summary>
    public static bool IsPersonalBest(CardioBestEffortValues effort, IEnumerable<CardioBestEffortValues> earlier)
    {
        ArgumentNullException.ThrowIfNull(effort);
        ArgumentNullException.ThrowIfNull(earlier);
        return earlier.Where(item => item.DistanceM == effort.DistanceM).All(item => effort.Seconds < item.Seconds);
    }
}
