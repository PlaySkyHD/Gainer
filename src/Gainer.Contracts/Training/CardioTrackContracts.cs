namespace Gainer.Contracts.Training;

/// <summary>
/// GPS track of a cardio session, one column per value: offset in ms from the start (clock time), latitude and
/// longitude in degrees · 10⁶, altitude in dm. <paramref name="AltitudesDm"/> is null without any altitude and otherwise
/// holds null for points without one.
/// </summary>
public sealed record CardioTrackRequest(
    IReadOnlyList<int> OffsetsMs,
    IReadOnlyList<int> LatitudesE6,
    IReadOnlyList<int> LongitudesE6,
    IReadOnlyList<int?>? AltitudesDm = null);

/// <summary>The stored GPS track of a cardio session, in the shape of <see cref="CardioTrackRequest"/>.</summary>
public sealed record CardioTrackResponse(
    IReadOnlyList<int> OffsetsMs,
    IReadOnlyList<int> LatitudesE6,
    IReadOnlyList<int> LongitudesE6,
    IReadOnlyList<int?>? AltitudesDm);
