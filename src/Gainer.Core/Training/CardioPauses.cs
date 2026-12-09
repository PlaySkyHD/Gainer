namespace Gainer.Core.Training;

/// <summary>
/// Active time of a cardio session: wall time from start to end minus its pauses. Port of <c>CardioPause</c> in
/// cardio_pause.dart; the rules are in contracts/fixtures/cardio-analysis.json.
/// </summary>
public static class CardioPauses
{
    public const int MaxPauses = 200;

    public static int TotalSeconds(IReadOnlyList<CardioPauseValues>? pauses) =>
        pauses?.Sum(pause => pause.DurationSeconds) ?? 0;

    /// <summary>Wall time minus pauses, negative as zero.</summary>
    public static TimeSpan ActiveDuration(DateTime startedAtUtc, DateTime endedAtUtc, IReadOnlyList<CardioPauseValues>? pauses)
    {
        TimeSpan active = endedAtUtc - startedAtUtc - TimeSpan.FromSeconds(TotalSeconds(pauses));
        return active < TimeSpan.Zero ? TimeSpan.Zero : active;
    }

    /// <summary>Whether the second <paramref name="second"/> since the start lies in a pause.</summary>
    public static bool IsPaused(IReadOnlyList<CardioPauseValues>? pauses, int second) =>
        pauses?.Any(pause => second >= pause.StartOffsetSeconds && second < pause.EndOffsetSeconds) ?? false;

    /// <summary>Active second for a wall second: minus all pauses that ended at or before it.</summary>
    public static int ActiveSecond(IReadOnlyList<CardioPauseValues>? pauses, int second) =>
        second - (pauses?.Where(pause => pause.EndOffsetSeconds <= second).Sum(pause => pause.DurationSeconds) ?? 0);
}
