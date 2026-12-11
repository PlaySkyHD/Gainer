using Gainer.Core.Sharing;
using Gainer.Core.Training;

namespace Gainer.Api.Sharing;

/// <summary>
/// The cardio part of a share snapshot (#844): the session, its track and the best efforts of earlier sessions, all of
/// the session's user through <see cref="ICardioSessionQueries" /> and <see cref="ICardioTrackStore" />. No external
/// service is called.
/// </summary>
public sealed class ShareCardioSource(ICardioSessionQueries cardio, ICardioTrackStore tracks, TimeProvider timeProvider)
{
    /// <summary>
    /// A recorded track usually reaches the server seconds after its session; until this long after the end a link waits
    /// for it (as the Strava export does), later it is created without the route.
    /// </summary>
    public static readonly TimeSpan TrackWaitLimit = TimeSpan.FromDays(7);

    /// <summary>
    /// Loads the session; throws <see cref="ShareLinkException" /> with <c>share_link_not_found</c> for unknown, foreign
    /// or deleted sessions and a missing track within <see cref="TrackWaitLimit" />, <c>share_link_invalid</c> for a
    /// session without track and distance.
    /// </summary>
    public async Task<ShareCardioInput> LoadAsync(Guid sessionId, CancellationToken cancellationToken)
    {
        CardioSessionSnapshot session = await cardio.GetAsync(sessionId, cancellationToken)
            ?? throw new ShareLinkException(ShareLinkException.NotFound, "The cardio session was not found.");
        if (!ShareCardioSnapshots.IsShareable(session))
        {
            throw new ShareLinkException(ShareLinkException.Invalid, "A cardio link needs a session with a track or a distance.");
        }

        CardioTrackValues? track = session.TrackRecorded ? await tracks.GetAsync(sessionId, cancellationToken) : null;
        DateTime deadline = DateTime.SpecifyKind(session.EndedAtUtc, DateTimeKind.Utc) + TrackWaitLimit;
        if (session.TrackRecorded && track is null && timeProvider.GetUtcNow().UtcDateTime < deadline)
        {
            throw new ShareLinkException(ShareLinkException.NotFound, "The track of the cardio session is not uploaded yet.");
        }

        IReadOnlyList<CardioBestEffortValues> earlier = session.BestEfforts is { Count: > 0 }
            ? await cardio.EarlierBestEffortsAsync(session.ActivityType, session.StartedAtUtc, cancellationToken)
            : [];
        return new ShareCardioInput(session, track, earlier);
    }
}
