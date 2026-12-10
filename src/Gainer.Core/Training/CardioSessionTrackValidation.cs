namespace Gainer.Core.Training;

/// <summary>
/// Checks the GPS fields of a cardio session (#823): <c>trackRecorded</c>, elevation, splits and best efforts. The
/// shape checks run before saving; <see cref="EnsureUnchanged"/> keeps the fields and the distance of a session with a
/// track fixed after its first save.
/// </summary>
public static class CardioSessionTrackValidation
{
    public const int MaximumSplits = 1_000;
    public const int MaximumElevationM = 20_000;
    public const int MaximumSplitElevationM = 10_000;
    public const int MetersPerSplit = 1_000;

    private const int MinimumHeartRateBpm = 25;
    private const int MaximumHeartRateBpm = 250;

    /// <summary>Adds an error per invalid track field; <paramref name="activeSeconds"/> is the active duration.</summary>
    internal static void Validate(CardioSessionValues session, double activeSeconds, Dictionary<string, string> errors)
    {
        ValidateTrackRecorded(session, errors);
        // Elevation, splits and best efforts come from the track only (#823).
        bool recorded = session.TrackRecorded == true;
        ValidateElevation(session.ElevationGainM, recorded, nameof(CardioSessionValues.ElevationGainM), errors);
        ValidateElevation(session.ElevationLossM, recorded, nameof(CardioSessionValues.ElevationLossM), errors);
        if (session.Splits is { Count: > 0 } splits &&
            (recorded ? SplitsError(splits, session.DistanceKm, activeSeconds) : "Splits need trackRecorded.") is { } error)
        {
            errors[nameof(CardioSessionValues.Splits)] = error;
        }
        if (session.BestEfforts is { Count: > 0 } efforts &&
            (recorded
                ? BestEffortsError(efforts, session.ActivityType, session.DistanceKm, activeSeconds)
                : "Best efforts need trackRecorded.") is { } effortError)
        {
            errors[nameof(CardioSessionValues.BestEfforts)] = effortError;
        }
    }

    /// <summary>
    /// Rejects a save that changes the track fields or, for a session with a track, the distance. A save without
    /// <c>trackRecorded</c> keeps the stored track fields and is only checked for the distance.
    /// </summary>
    public static void EnsureUnchanged(CardioSession stored, CardioSessionValues incoming)
    {
        ArgumentNullException.ThrowIfNull(stored);
        ArgumentNullException.ThrowIfNull(incoming);
        var errors = new Dictionary<string, string>(StringComparer.Ordinal);
        if (stored.TrackRecorded && incoming.DistanceKm != stored.DistanceKm)
        {
            errors[nameof(CardioSessionValues.DistanceKm)] = "The distance of a session with a GPS track cannot change.";
        }
        if (incoming.TrackRecorded is { } trackRecorded &&
            (trackRecorded != stored.TrackRecorded ||
             incoming.ElevationGainM != stored.ElevationGainM ||
             incoming.ElevationLossM != stored.ElevationLossM ||
             !SameItems(incoming.Splits, stored.Splits) ||
             !SameItems(incoming.BestEfforts, stored.BestEfforts)))
        {
            errors[nameof(CardioSessionValues.TrackRecorded)] =
                "trackRecorded, elevation, splits and best efforts cannot change after the first save.";
        }
        if (errors.Count > 0)
        {
            throw new CardioSessionValidationException(errors);
        }
    }

    /// <summary>Empty lists count as no list, as they are stored.</summary>
    internal static T[]? Normalized<T>(IReadOnlyList<T>? items) => items is { Count: > 0 } ? items.ToArray() : null;

    private static bool SameItems<T>(IReadOnlyList<T>? left, IReadOnlyList<T>? right) =>
        (Normalized(left) ?? []).SequenceEqual(Normalized(right) ?? []);

    private static void ValidateTrackRecorded(CardioSessionValues session, Dictionary<string, string> errors)
    {
        if (session.TrackRecorded != true)
        {
            return;
        }
        if (!CardioActivityTypes.SupportsGps(session.ActivityType))
        {
            errors[nameof(CardioSessionValues.TrackRecorded)] =
                "Only running, walking, hiking and outdoor cycling record a GPS track.";
        }
        else if (session.Source is not null)
        {
            errors[nameof(CardioSessionValues.TrackRecorded)] = "An imported session has no GPS track.";
        }
    }

    private static void ValidateElevation(int? value, bool recorded, string key, Dictionary<string, string> errors)
    {
        if (value is null)
        {
            return;
        }
        if (!recorded)
        {
            errors[key] = "Elevation needs trackRecorded.";
        }
        else if (value is < 0 or > MaximumElevationM)
        {
            errors[key] = $"The elevation must be between 0 and {MaximumElevationM} m.";
        }
    }

    /// <summary>
    /// Splits are 1, 2, 3 … with 1,000 m each except the last (1 to 1,000 m), sum to the rounded distance ± 1 m and
    /// take at most the active duration + 1 s.
    /// </summary>
    private static string? SplitsError(IReadOnlyList<CardioSplitValues> splits, decimal? distanceKm, double activeSeconds)
    {
        if (splits.Count > MaximumSplits)
        {
            return $"At most {MaximumSplits} splits are allowed.";
        }
        long meters = 0;
        long seconds = 0;
        for (int position = 0; position < splits.Count; position++)
        {
            CardioSplitValues? split = splits[position];
            if (SplitError(split, position, position == splits.Count - 1) is { } error)
            {
                return error;
            }
            meters += split!.DistanceM;
            seconds += split.ActiveSeconds;
        }
        if (distanceKm is not { } km ||
            Math.Abs(meters - (long)Math.Round(km * MetersPerSplit, MidpointRounding.AwayFromZero)) > 1)
        {
            return "The splits must add up to the distance.";
        }
        return seconds > activeSeconds + 1 ? "The splits cannot take longer than the active duration." : null;
    }

    private static string? SplitError(CardioSplitValues? split, int position, bool last)
    {
        if (split is null || split.Index != position + 1)
        {
            return "Splits must be numbered 1, 2, 3 … without gaps.";
        }
        if (split.DistanceM is < 1 or > MetersPerSplit || (!last && split.DistanceM != MetersPerSplit))
        {
            return $"Every split but the last covers {MetersPerSplit} m; the last 1 to {MetersPerSplit} m.";
        }
        if (split.ActiveSeconds < 0)
        {
            return "The time of a split cannot be negative.";
        }
        if (split.AverageHeartRateBpm is < MinimumHeartRateBpm or > MaximumHeartRateBpm)
        {
            return $"The heart rate of a split must be between {MinimumHeartRateBpm} and {MaximumHeartRateBpm}.";
        }
        return split.ElevationGainM is < 0 or > MaximumSplitElevationM ||
               split.ElevationLossM is < 0 or > MaximumSplitElevationM
            ? $"The elevation of a split must be between 0 and {MaximumSplitElevationM} m."
            : null;
    }

    /// <summary>
    /// Each best effort covers a distance of the activity type once, at most the session's distance + 1 m, and lies
    /// within the active duration + 1 s.
    /// </summary>
    private static string? BestEffortsError(
        IReadOnlyList<CardioBestEffortValues> efforts, string activityType, decimal? distanceKm, double activeSeconds)
    {
        IReadOnlyList<int> allowed = CardioActivityTypes.BestEffortDistances(activityType);
        var seen = new HashSet<int>();
        foreach (CardioBestEffortValues? effort in efforts)
        {
            if (effort is null || !allowed.Contains(effort.DistanceM) || !seen.Add(effort.DistanceM))
            {
                return "Best efforts need a distinct standard distance of the activity type.";
            }
            if (distanceKm is not { } km || effort.DistanceM > km * MetersPerSplit + 1)
            {
                return "A best effort cannot be longer than the session.";
            }
            if (effort.Seconds <= 0 || effort.StartOffsetSeconds < 0 ||
                (long)effort.StartOffsetSeconds + effort.Seconds > activeSeconds + 1)
            {
                return "A best effort must lie within the active duration.";
            }
        }
        return null;
    }
}
