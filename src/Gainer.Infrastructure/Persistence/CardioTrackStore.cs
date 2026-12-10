using Gainer.Core.Security;
using Gainer.Core.Training;
using Microsoft.EntityFrameworkCore;
using Npgsql;

namespace Gainer.Infrastructure.Persistence;

/// <summary>
/// Stores and reads the GPS track of the current user's sessions. The query filter limits every lookup to the user, so
/// a foreign session looks like an unknown one.
/// </summary>
public sealed class CardioTrackStore(AppDbContext context, IUserContext userContext, TimeProvider timeProvider) : ICardioTrackStore
{
    public async Task<CardioTrackSaveResult> SaveAsync(
        Guid sessionId,
        CardioTrackValues track,
        CancellationToken cancellationToken = default)
    {
        _ = userContext.UserId ?? throw new UnauthorizedAccessException("An authenticated user is required.");
        var session = await context.CardioSessions.AsNoTracking()
            .Where(item => item.Id == sessionId)
            .Select(item => new { item.TrackRecorded, item.StartedAtUtc, item.EndedAtUtc })
            .SingleOrDefaultAsync(cancellationToken);
        if (session is null) return CardioTrackSaveResult.SessionNotFound;
        if (!session.TrackRecorded) return CardioTrackSaveResult.NotRecorded;
        long wallMilliseconds = (long)(session.EndedAtUtc - session.StartedAtUtc).TotalMilliseconds;
        if (CardioTrackValidation.Error(track, wallMilliseconds) is { } error)
        {
            throw new CardioTrackValidationException(error);
        }

        CardioTrackValues? stored = await GetAsync(sessionId, cancellationToken);
        if (stored is not null) return Compare(stored, track);
        context.CardioTracks.Add(new CardioTrack
        {
            SessionId = sessionId,
            OffsetsMs = track.OffsetsMs.ToArray(),
            LatitudesE6 = track.LatitudesE6.ToArray(),
            LongitudesE6 = track.LongitudesE6.ToArray(),
            AltitudesDm = track.StoredAltitudes(),
            CreatedAtUtc = timeProvider.GetUtcNow().UtcDateTime,
        });
        try
        {
            await context.SaveChangesAsync(cancellationToken);
            return CardioTrackSaveResult.Saved;
        }
        catch (DbUpdateException exception) when (exception.InnerException is PostgresException
        {
            SqlState: PostgresErrorCodes.UniqueViolation or PostgresErrorCodes.ForeignKeyViolation,
        })
        {
            // A parallel upload stored a track first, or the session was deleted meanwhile.
            context.ChangeTracker.Clear();
            CardioTrackValues? winner = await GetAsync(sessionId, cancellationToken);
            return winner is null ? CardioTrackSaveResult.SessionNotFound : Compare(winner, track);
        }
    }

    public async Task<CardioTrackValues?> GetAsync(Guid sessionId, CancellationToken cancellationToken = default)
    {
        CardioTrack? track = await context.CardioTracks.AsNoTracking()
            .SingleOrDefaultAsync(item => item.SessionId == sessionId, cancellationToken);
        return track?.ToValues();
    }

    private static CardioTrackSaveResult Compare(CardioTrackValues stored, CardioTrackValues track) =>
        stored.SameAs(track) ? CardioTrackSaveResult.Unchanged : CardioTrackSaveResult.Immutable;
}
