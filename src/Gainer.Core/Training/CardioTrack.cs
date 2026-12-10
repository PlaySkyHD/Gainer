using Gainer.Core.Security;

namespace Gainer.Core.Training;

/// <summary>
/// GPS track of a cardio session (#823), stored column-wise like the app sends it. It lives outside the sync payload,
/// cannot change once stored and goes with its session.
/// </summary>
public sealed class CardioTrack : UserOwnedEntity
{
    /// <summary>The session; also the key, as a session has at most one track.</summary>
    public Guid SessionId { get; init; }

    /// <summary>Milliseconds from the start of the session (clock time, pauses included), strictly ascending.</summary>
    public int[] OffsetsMs { get; init; } = [];

    /// <summary>Degrees · 10⁶, rounded.</summary>
    public int[] LatitudesE6 { get; init; } = [];
    public int[] LongitudesE6 { get; init; } = [];

    /// <summary>Altitude in decimetres per point (null where unknown); null when no point has an altitude.</summary>
    public int?[]? AltitudesDm { get; init; }
    public DateTime CreatedAtUtc { get; init; }

    public CardioTrackValues ToValues() => new(OffsetsMs, LatitudesE6, LongitudesE6, AltitudesDm);
}

/// <summary>
/// A GPS track as the app uploads and downloads it: one column per value, all of the same length. <see cref="AltitudesDm"/>
/// is null without any altitude and otherwise holds null for points without one.
/// </summary>
public sealed record CardioTrackValues(
    IReadOnlyList<int> OffsetsMs,
    IReadOnlyList<int> LatitudesE6,
    IReadOnlyList<int> LongitudesE6,
    IReadOnlyList<int?>? AltitudesDm)
{
    public int Count => OffsetsMs.Count;

    /// <summary>Same points with the same values; an altitude column of only nulls equals no column.</summary>
    public bool SameAs(CardioTrackValues other)
    {
        ArgumentNullException.ThrowIfNull(other);
        return OffsetsMs.SequenceEqual(other.OffsetsMs) &&
               LatitudesE6.SequenceEqual(other.LatitudesE6) &&
               LongitudesE6.SequenceEqual(other.LongitudesE6) &&
               Altitudes().SequenceEqual(other.Altitudes());
    }

    /// <summary>The altitude per point, null where unknown.</summary>
    public IReadOnlyList<int?> Altitudes() =>
        AltitudesDm ?? Enumerable.Repeat<int?>(null, Count).ToArray();

    /// <summary>The altitude column as stored: null when no point has an altitude.</summary>
    public int?[]? StoredAltitudes() =>
        AltitudesDm is { } altitudes && altitudes.Any(value => value is not null) ? altitudes.ToArray() : null;
}

/// <summary>Bounds of a track upload (design #823, decision 6).</summary>
public static class CardioTrackValidation
{
    public const int MaximumPoints = 15_000;
    public const int MaximumOffsetSlackMs = 1_000;
    public const int MaximumLatitudeE6 = 90_000_000;
    public const int MaximumLongitudeE6 = 180_000_000;
    public const int MinimumAltitudeDm = -5_000;
    public const int MaximumAltitudeDm = 90_000;

    /// <summary>
    /// Null when the track fits a session of <paramref name="wallMilliseconds"/> (end minus start): 1 to 15,000 points,
    /// columns of equal length, offsets strictly ascending from 0 up to the wall time + 1 s, coordinates and altitudes
    /// in range. Otherwise the reason.
    /// </summary>
    public static string? Error(CardioTrackValues? track, long wallMilliseconds)
    {
        if (track?.OffsetsMs is null || track.LatitudesE6 is null || track.LongitudesE6 is null)
        {
            return "offsetsMs, latitudesE6 and longitudesE6 are required.";
        }
        int count = track.OffsetsMs.Count;
        if (count is < 1 or > MaximumPoints)
        {
            return $"A track has 1 to {MaximumPoints} points.";
        }
        if (track.LatitudesE6.Count != count || track.LongitudesE6.Count != count ||
            (track.AltitudesDm is not null && track.AltitudesDm.Count != count))
        {
            return "All columns of the track must have the same length.";
        }
        return OffsetError(track.OffsetsMs, wallMilliseconds) ?? PositionError(track);
    }

    private static string? OffsetError(IReadOnlyList<int> offsets, long wallMilliseconds)
    {
        long previous = -1;
        foreach (int offset in offsets)
        {
            if (offset <= previous || offset > wallMilliseconds + MaximumOffsetSlackMs)
            {
                return "Offsets must ascend strictly from 0 and lie within the session.";
            }
            previous = offset;
        }
        return null;
    }

    private static string? PositionError(CardioTrackValues track)
    {
        if (track.LatitudesE6.Any(value => value is < -MaximumLatitudeE6 or > MaximumLatitudeE6) ||
            track.LongitudesE6.Any(value => value is < -MaximumLongitudeE6 or > MaximumLongitudeE6))
        {
            return "Latitude and longitude must lie within ±90° and ±180°.";
        }
        return track.AltitudesDm?.Any(value => value is < MinimumAltitudeDm or > MaximumAltitudeDm) == true
            ? $"Altitudes must lie between {MinimumAltitudeDm} and {MaximumAltitudeDm} dm."
            : null;
    }
}

/// <summary>Outcome of storing a track.</summary>
public enum CardioTrackSaveResult
{
    /// <summary>Stored now.</summary>
    Saved,

    /// <summary>The same track was stored before.</summary>
    Unchanged,

    /// <summary>A different track is stored; tracks cannot change.</summary>
    Immutable,

    /// <summary>No session of the user with this id.</summary>
    SessionNotFound,

    /// <summary>The session was saved without <c>trackRecorded</c>.</summary>
    NotRecorded,
}

/// <summary>Invalid track upload; <see cref="Exception.Message"/> names the reason without track data.</summary>
public sealed class CardioTrackValidationException(string message) : Exception(message);

/// <summary>Tracks of the authenticated user's sessions.</summary>
public interface ICardioTrackStore
{
    /// <summary>Stores the track of an own session with <c>trackRecorded</c>; throws <see cref="CardioTrackValidationException"/>.</summary>
    Task<CardioTrackSaveResult> SaveAsync(Guid sessionId, CardioTrackValues track, CancellationToken cancellationToken = default);

    /// <summary>The track of an own session; null for unknown, foreign or deleted sessions and sessions without track.</summary>
    Task<CardioTrackValues?> GetAsync(Guid sessionId, CancellationToken cancellationToken = default);
}
