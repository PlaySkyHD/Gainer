using Gainer.Core.Mutations;
using Gainer.Core.Security;
using Gainer.Core.Training;
using Microsoft.EntityFrameworkCore;

namespace Gainer.Infrastructure.Persistence;

public sealed class CardioSessionMutationHandler(
    AppDbContext context,
    IUserContext userContext,
    TimeProvider timeProvider,
    IChangeCollector? changeCollector = null) : ICardioSessionMutationHandler
{
    public async Task<CardioSessionSnapshot> SaveAsync(
        SaveCardioSessionMutation mutation,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(mutation);
        _ = CurrentUserId();
        CardioSessionValues values = CardioSessionValidation.Normalize(mutation.Session);
        CardioSession? session = await context.CardioSessions
            .SingleOrDefaultAsync(item => item.Id == values.SessionId, cancellationToken);
        DateTime utcNow = timeProvider.GetUtcNow().UtcDateTime;
        if (session is null)
        {
            if (mutation.BaseVersion != 0)
            {
                throw new CardioSessionNotFoundException();
            }
            session = new CardioSession
            {
                Id = values.SessionId,
                CreatedAtUtc = utcNow,
                UpdatedAtUtc = utcNow,
                Version = 1,
                CardioBlockId = values.CardioBlockId,
                CompletedPlanId = values.CompletedPlanId,
            };
            Apply(session, values);
            context.CardioSessions.Add(session);
        }
        else
        {
            if (session.Version != mutation.BaseVersion)
            {
                throw new CardioSessionConflictException("The cardio session changed since the supplied base version.");
            }
            CardioSessionTrackValidation.EnsureUnchanged(session, values);
            Apply(session, values);
            session.UpdatedAtUtc = utcNow;
            session.Version++;
        }

        try
        {
            await context.SaveChangesAsync(cancellationToken);
        }
        catch (DbUpdateConcurrencyException)
        {
            throw new CardioSessionConflictException("The cardio session changed concurrently.");
        }
        // The lookup already found the user's own session, so a key violation means the id belongs to another user.
        // No pull heals that; the sync processor reports it as a permanent invalid payload.

        CardioSessionSnapshot snapshot = TrainingSnapshots.Cardio(session);
        changeCollector?.CaptureUpsert(snapshot);
        return snapshot;
    }

    public async Task<long> DeleteAsync(
        DeleteCardioSessionMutation mutation,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(mutation);
        _ = CurrentUserId();
        CardioSession session = await context.CardioSessions
            .SingleOrDefaultAsync(item => item.Id == mutation.SessionId, cancellationToken)
            ?? throw new CardioSessionNotFoundException();
        if (session.Version != mutation.BaseVersion)
        {
            throw new CardioSessionConflictException("The cardio session changed since the supplied base version.");
        }

        long deletedVersion = session.Version + 1;
        context.CardioSessions.Remove(session);
        try
        {
            await context.SaveChangesAsync(cancellationToken);
        }
        catch (DbUpdateConcurrencyException)
        {
            throw new CardioSessionConflictException("The cardio session changed concurrently.");
        }
        changeCollector?.CaptureDeletion(ResourceKey.Create(ResourceKind.CardioSession, session.Id), deletedVersion);
        return deletedVersion;
    }

    private Guid CurrentUserId() =>
        userContext.UserId ?? throw new UnauthorizedAccessException("An authenticated user is required.");

    private static void Apply(CardioSession session, CardioSessionValues values)
    {
        session.ActivityType = values.ActivityType;
        session.StartedAtUtc = values.StartedAtUtc;
        session.EndedAtUtc = values.EndedAtUtc;
        session.TargetZoneLowBpm = values.TargetZone?.LowBpm;
        session.TargetZoneHighBpm = values.TargetZone?.HighBpm;
        session.SampleIntervalSeconds = values.SampleIntervalSeconds;
        session.HeartRateBpm = values.HeartRateBpm.ToArray();
        session.RrIntervalsMs = values.RrIntervalsMs.ToArray();
        session.SensorName = values.SensorName;
        session.DistanceKm = values.DistanceKm;
        session.AveragePowerWatts = values.AveragePowerWatts;
        session.InclinePercent = values.InclinePercent;
        session.EnergyKcal = values.EnergyKcal;
        session.AverageHeartRateBpm = values.AverageHeartRateBpm;
        session.EnergyMethod = values.EnergyMethod;
        session.EnergyAlgorithm = values.EnergyAlgorithm;
        session.Notes = values.Notes;
        session.RecoveryStartBpm = values.RecoveryStartBpm;
        session.RecoveryEndBpm = values.RecoveryEndBpm;
        session.TemplateName = values.TemplateName;
        session.Phases = values.Phases is { Count: > 0 } ? values.Phases.ToArray() : null;
        // Older apps save without pauses; null keeps the stored pauses, an empty list removes them.
        if (values.Pauses is not null)
        {
            session.Pauses = values.Pauses.Count > 0 ? values.Pauses.ToArray() : null;
        }
        // A save without trackRecorded (an outbox entry from before protocol 18) keeps the stored track fields.
        if (values.TrackRecorded is { } trackRecorded)
        {
            session.TrackRecorded = trackRecorded;
            session.ElevationGainM = values.ElevationGainM;
            session.ElevationLossM = values.ElevationLossM;
            session.Splits = values.Splits is { Count: > 0 } ? values.Splits.ToArray() : null;
            session.BestEfforts = values.BestEfforts is { Count: > 0 } ? values.BestEfforts.ToArray() : null;
        }
        // Older apps re-save imported sessions without the source; that must not turn them into Gainer recordings.
        if (values.Source is not null || session.Source is null)
        {
            session.Source = values.Source;
            session.SourceName = values.Source is null ? null : values.SourceName;
        }
    }
}
