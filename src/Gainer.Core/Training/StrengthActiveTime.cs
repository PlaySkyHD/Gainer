namespace Gainer.Core.Training;

/// <summary>A cardio session in the period of a workout; pauses in seconds from its start.</summary>
public sealed record CardioPeriod(DateTime StartedAtUtc, DateTime EndedAtUtc, IReadOnlyList<CardioPauseValues>? Pauses = null);

/// <summary>
/// Active time of a strength workout for the energy estimate (#1186): its duration without the active time of cardio
/// sessions in the same period, because those carry their own energy. Overlapping sessions count once. The app
/// calculates the same (<c>contracts/fixtures/strength-active-time.json</c>).
/// </summary>
public static class StrengthActiveTime
{
    public static double Seconds(DateTime startedAtUtc, DateTime endedAtUtc, IEnumerable<CardioPeriod> cardio)
    {
        ArgumentNullException.ThrowIfNull(cardio);
        double cardioSeconds = 0;
        DateTime counted = startedAtUtc;
        foreach ((DateTime from, DateTime to) in cardio.SelectMany(Active).OrderBy(part => part.From))
        {
            DateTime begin = from > counted ? from : counted;
            DateTime end = to < endedAtUtc ? to : endedAtUtc;
            if (end <= begin) continue;
            cardioSeconds += (end - begin).TotalSeconds;
            counted = end;
        }
        return Math.Max(0, (endedAtUtc - startedAtUtc).TotalSeconds - cardioSeconds);
    }

    /// <summary>The parts of a session between its pauses, which are sorted and do not overlap.</summary>
    private static IEnumerable<(DateTime From, DateTime To)> Active(CardioPeriod session)
    {
        DateTime from = session.StartedAtUtc;
        foreach (CardioPauseValues pause in session.Pauses ?? [])
        {
            yield return (from, session.StartedAtUtc.AddSeconds(pause.StartOffsetSeconds));
            from = session.StartedAtUtc.AddSeconds(pause.EndOffsetSeconds);
        }
        yield return (from, session.EndedAtUtc);
    }
}
