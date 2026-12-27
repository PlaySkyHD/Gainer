using Gainer.Core.Insights;
using Gainer.Core.Integrations;
using Gainer.Core.Training;
using Gainer.Core.Usage;
using Gainer.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using Npgsql;

namespace Gainer.Infrastructure.Integrations;

/// <summary>
/// One export pass for the user of the current scope: queue new records of the switched-on kinds,
/// send due entries and check uploads Strava is still processing.
/// </summary>
public sealed class StravaExportProcessor(
    AppDbContext context,
    IStravaApiClient strava,
    StravaTokenVault tokens,
    IOptions<StravaOptions> options,
    TimeProvider timeProvider,
    ILogger<StravaExportProcessor> logger,
    UsageCounters usage)
{
    public const int MaximumAttempts = 6;
    public const int MaximumProcessingChecks = 30;
    public const int EntriesPerPass = 5;
    private const int QueuedPerPass = 20;
    private static readonly TimeSpan RateLimitPause = TimeSpan.FromMinutes(15);
    private static readonly TimeSpan ProcessingCheckDelay = TimeSpan.FromSeconds(5);

    /// <summary>How long a session recorded with GPS waits after its end for the phone to upload the track.</summary>
    public static readonly TimeSpan TrackWaitLimit = TimeSpan.FromDays(7);

    /// <summary>How often a waiting session checks for its track.</summary>
    public static readonly TimeSpan TrackCheckDelay = TimeSpan.FromMinutes(15);
    private static readonly TimeSpan[] RetryDelays =
        [TimeSpan.FromMinutes(1), TimeSpan.FromMinutes(5), TimeSpan.FromMinutes(15), TimeSpan.FromMinutes(60)];

    private readonly StravaOptions settings = options.Value;

    public async Task RunAsync(CancellationToken cancellationToken = default)
    {
        StravaConnection? connection = await context.StravaConnections.SingleOrDefaultAsync(cancellationToken);
        DateTime utcNow = Now();
        if (connection is null || connection.NeedsReconnect || connection.PausedUntilUtc > utcNow)
        {
            return;
        }

        await QueueAsync(connection, utcNow, cancellationToken);
        StravaExport[] due = await context.StravaExports
            .Where(item => item.AthleteId == connection.AthleteId &&
                (item.Status == StravaExportStatus.Pending || item.Status == StravaExportStatus.Processing) &&
                item.NextAttemptAtUtc <= utcNow)
            .OrderBy(item => item.NextAttemptAtUtc)
            .Take(EntriesPerPass)
            .ToArrayAsync(cancellationToken);
        if (due.Length == 0) return;

        string accessToken;
        try
        {
            accessToken = await tokens.AccessTokenAsync(connection, cancellationToken);
            await context.SaveChangesAsync(cancellationToken);
        }
        catch (StravaApiException exception)
        {
            HandleConnectionFailure(connection, exception);
            await context.SaveChangesAsync(cancellationToken);
            return;
        }

        foreach (StravaExport export in due)
        {
            try
            {
                await ProcessAsync(export, accessToken, cancellationToken);
            }
            catch (StravaApiException exception) when (exception.Failure is StravaFailure.Unauthorized or StravaFailure.RateLimited)
            {
                HandleConnectionFailure(connection, exception);
                await context.SaveChangesAsync(cancellationToken);
                return;
            }
            catch (StravaApiException exception) when (exception.Failure == StravaFailure.Transient)
            {
                Retry(export, "strava_unavailable");
            }
            catch (StravaApiException exception)
            {
                logger.LogWarning(exception, "Strava rejected export {ExportId} with status {Status}.", export.Id, exception.StatusCode);
                Fail(export, "strava_rejected");
            }
            await context.SaveChangesAsync(cancellationToken);
            CountFinished(export);
        }
    }

    private void CountFinished(StravaExport export)
    {
        if (export.Status is not (StravaExportStatus.Completed or StravaExportStatus.Failed)) return;
        usage.Add(
            UsageCounters.StravaArea,
            UsageCounters.StravaExport,
            export.Status == StravaExportStatus.Completed ? UsageCounters.Ok : UsageCounters.Failed);
    }

    private async Task QueueAsync(StravaConnection connection, DateTime utcNow, CancellationToken cancellationToken)
    {
        DateTime settledBefore = utcNow - TimeSpan.FromSeconds(settings.SettleSeconds);
        long athleteId = connection.AthleteId;
        var queued = new List<(StravaExportKind Kind, Guid Id)>();
        if (connection.CardioExportSinceUtc is { } cardioSince)
        {
            // Imported sessions reach Strava from the recording watch or app; uploading them again would duplicate them.
            // Sessions logged afterwards are sent only on request: the activity may already be on Strava.
            Guid[] ids = await context.CardioSessions
                .Where(item => item.EndedAtUtc >= cardioSince && item.UpdatedAtUtc <= settledBefore)
                .Where(item => item.Source != CardioSessionSources.HealthKit && item.Source != CardioSessionSources.Manual)
                .Where(item => !context.StravaExports.Any(export =>
                    export.Kind == StravaExportKind.Cardio && export.ResourceId == item.Id && export.AthleteId == athleteId))
                .OrderBy(item => item.EndedAtUtc)
                .Select(item => item.Id)
                .Take(QueuedPerPass)
                .ToArrayAsync(cancellationToken);
            queued.AddRange(ids.Select(id => (StravaExportKind.Cardio, id)));
        }
        if (connection.StrengthExportSinceUtc is { } strengthSince)
        {
            Guid[] ids = await context.Workouts
                .Where(item => item.DeletedAtUtc == null && item.EndedAtUtc != null &&
                    item.EndedAtUtc >= strengthSince && item.UpdatedAtUtc <= settledBefore)
                .Where(item => !context.StravaExports.Any(export =>
                    export.Kind == StravaExportKind.Strength && export.ResourceId == item.Id && export.AthleteId == athleteId))
                .OrderBy(item => item.EndedAtUtc)
                .Select(item => item.Id)
                .Take(QueuedPerPass)
                .ToArrayAsync(cancellationToken);
            queued.AddRange(ids.Select(id => (StravaExportKind.Strength, id)));
        }
        if (queued.Count == 0) return;

        foreach ((StravaExportKind kind, Guid id) in queued)
        {
            context.StravaExports.Add(new StravaExport
            {
                Id = Guid.NewGuid(),
                Kind = kind,
                ResourceId = id,
                AthleteId = athleteId,
                Status = StravaExportStatus.Pending,
                NextAttemptAtUtc = utcNow,
                CreatedAtUtc = utcNow,
                UpdatedAtUtc = utcNow,
            });
        }
        try
        {
            await context.SaveChangesAsync(cancellationToken);
        }
        catch (DbUpdateException exception) when (exception.InnerException is PostgresException { SqlState: PostgresErrorCodes.UniqueViolation })
        {
            // A manual request queued one of them meanwhile; the next pass picks up the rest.
            foreach (var entry in context.ChangeTracker.Entries<StravaExport>().Where(entry => entry.State == EntityState.Added).ToArray())
            {
                entry.State = EntityState.Detached;
            }
        }
    }

    private async Task ProcessAsync(StravaExport export, string accessToken, CancellationToken cancellationToken)
    {
        if (export.Status == StravaExportStatus.Processing)
        {
            if (export.ActivityId is { } activityId)
            {
                // Uploaded; only the activity type is still missing.
                await FinishAsync(export, activityId, accessToken, cancellationToken);
                return;
            }
            if (export.UploadId is not { } uploadId)
            {
                // A logged session whose creation got no confirmation may be on Strava already; only the user retries.
                if (await ManualCardioAsync(export, cancellationToken) is not null)
                {
                    Fail(export, StravaExportNames.UnconfirmedCode);
                    return;
                }
                export.Status = StravaExportStatus.Pending;
                return;
            }
            StravaUploadState state = await strava.GetUploadAsync(accessToken, uploadId, cancellationToken);
            await ApplyAsync(export, state, accessToken, cancellationToken);
            return;
        }

        if (await ManualCardioAsync(export, cancellationToken) is { } manual)
        {
            await CreateAsync(export, manual, accessToken, cancellationToken);
            return;
        }

        StravaContent content = await BuildAsync(export, cancellationToken);
        if (content.WaitUntilUtc is { } waitUntil)
        {
            // The phone has not uploaded the GPS track yet; the entry waits without counting as an attempt.
            export.NextAttemptAtUtc = waitUntil;
            export.UpdatedAtUtc = Now();
            return;
        }
        if (content.Upload is not { } upload)
        {
            // Deleted before it was sent.
            context.StravaExports.Remove(export);
            return;
        }
        StravaUploadState uploaded = await strava.UploadAsync(accessToken, upload, cancellationToken);
        export.Attempts = 0;
        await ApplyAsync(export, uploaded, accessToken, cancellationToken);
    }

    /// <summary>
    /// Creates the activity of a logged session. Without a series there is no file; Strava creates it at once, but
    /// unlike an upload it has no duplicate check. The attempt is stored as Processing first, so neither a lost answer
    /// nor a crash before saving the ID creates a second activity: such an entry fails with
    /// <see cref="StravaExportNames.UnconfirmedCode"/> and waits for the user. Only a refusal (4xx, including 401 and
    /// 429) means nothing was created and is handled as usual; a server error (5xx, 408) may come after Strava stored
    /// the activity, and an unreadable success answer means it did, so both end unconfirmed like a lost answer.
    /// </summary>
    private async Task CreateAsync(
        StravaExport export, StravaManualActivity activity, string accessToken, CancellationToken cancellationToken)
    {
        export.Status = StravaExportStatus.Processing;
        export.UpdatedAtUtc = Now();
        await context.SaveChangesAsync(cancellationToken);
        long activityId;
        try
        {
            activityId = await strava.CreateActivityAsync(accessToken, activity, cancellationToken);
        }
        catch (StravaApiException exception) when (exception.StatusCode is not null && exception.Failure != StravaFailure.Transient)
        {
            export.Status = StravaExportStatus.Pending;
            throw;
        }
        catch (StravaApiException exception)
        {
            logger.LogWarning(exception, "Strava did not confirm the activity of export {ExportId} (status {Status}).",
                export.Id, exception.StatusCode);
            Fail(export, StravaExportNames.UnconfirmedCode);
            return;
        }
        Complete(export, activityId);
    }

    private async Task ApplyAsync(StravaExport export, StravaUploadState state, string accessToken, CancellationToken cancellationToken)
    {
        export.UploadId = state.UploadId;
        export.UpdatedAtUtc = Now();
        if (state.DuplicateOfActivityId is { } duplicate)
        {
            Complete(export, duplicate);
            return;
        }
        if (state.Error is not null)
        {
            logger.LogWarning("Strava could not process upload {UploadId} of export {ExportId}.", state.UploadId, export.Id);
            Fail(export, "strava_upload_error");
            return;
        }
        if (state.ActivityId is { } activityId)
        {
            export.ActivityId = activityId;
            await FinishAsync(export, activityId, accessToken, cancellationToken);
            return;
        }
        export.Status = StravaExportStatus.Processing;
        export.Attempts++;
        if (export.Attempts > MaximumProcessingChecks)
        {
            Fail(export, "strava_processing_timeout");
            return;
        }
        export.NextAttemptAtUtc = Now() + ProcessingCheckDelay;
    }

    private async Task FinishAsync(StravaExport export, long activityId, string accessToken, CancellationToken cancellationToken)
    {
        string? sportType = await SportTypeAsync(export, cancellationToken);
        if (sportType is not null)
        {
            try
            {
                await strava.SetSportTypeAsync(accessToken, activityId, sportType, cancellationToken);
            }
            catch (StravaApiException exception) when (exception.Failure == StravaFailure.Transient)
            {
                export.Status = StravaExportStatus.Processing;
                Retry(export, "strava_unavailable");
                return;
            }
            catch (StravaApiException exception) when (exception.Failure == StravaFailure.Rejected)
            {
                // The activity exists; a wrong type is not worth a duplicate.
                logger.LogWarning(exception, "Strava refused the activity type of export {ExportId}.", export.Id);
            }
        }
        Complete(export, activityId);
    }

    /// <summary>
    /// Type set after the upload: weight training, or the cardio activity's type (null keeps what Strava derived from
    /// the file, e.g. for indoor cycling or a session deleted meanwhile).
    /// </summary>
    private async Task<string?> SportTypeAsync(StravaExport export, CancellationToken cancellationToken)
    {
        if (export.Kind == StravaExportKind.Strength) return StravaActivityContent.StrengthSportType;
        string? activityType = await context.CardioSessions.AsNoTracking()
            .Where(item => item.Id == export.ResourceId)
            .Select(item => item.ActivityType)
            .SingleOrDefaultAsync(cancellationToken);
        return activityType is null ? null : StravaActivityContent.CardioSportType(activityType);
    }

    /// <summary>The manual activity of a cardio session logged afterwards (#834); null for every other entry.</summary>
    private async Task<StravaManualActivity?> ManualCardioAsync(StravaExport export, CancellationToken cancellationToken)
    {
        if (export.Kind != StravaExportKind.Cardio) return null;
        CardioSession? session = await context.CardioSessions.AsNoTracking()
            .SingleOrDefaultAsync(
                item => item.Id == export.ResourceId && item.Source == CardioSessionSources.Manual, cancellationToken);
        return session is null ? null : StravaActivityContent.ForManualCardio(session, LocalDays.Default);
    }

    private async Task<StravaContent> BuildAsync(StravaExport export, CancellationToken cancellationToken) =>
        export.Kind == StravaExportKind.Cardio
            ? await BuildCardioAsync(export, cancellationToken)
            : new StravaContent(await BuildStrengthAsync(export, cancellationToken), null);

    /// <summary>
    /// A session recorded with GPS goes out with its track. Until the phone uploads it the entry waits, at most
    /// <see cref="TrackWaitLimit"/> after the end of the session; then it goes out without GPS.
    /// </summary>
    private async Task<StravaContent> BuildCardioAsync(StravaExport export, CancellationToken cancellationToken)
    {
        CardioSession? session = await context.CardioSessions.AsNoTracking()
            .SingleOrDefaultAsync(item => item.Id == export.ResourceId, cancellationToken);
        // An entry queued before the session turned out to be imported is dropped like a deleted session.
        if (session is null || session.Source == CardioSessionSources.HealthKit) return new StravaContent(null, null);
        if (!session.TrackRecorded) return new StravaContent(StravaActivityContent.ForCardio(session), null);

        CardioTrack? track = await context.CardioTracks.AsNoTracking()
            .SingleOrDefaultAsync(item => item.SessionId == session.Id, cancellationToken);
        if (track is not null) return new StravaContent(StravaActivityContent.ForCardio(session, track.ToValues()), null);

        DateTime deadline = DateTime.SpecifyKind(session.EndedAtUtc, DateTimeKind.Utc) + TrackWaitLimit;
        DateTime utcNow = Now();
        if (utcNow >= deadline) return new StravaContent(StravaActivityContent.ForCardio(session), null);
        DateTime nextCheck = utcNow + TrackCheckDelay;
        return new StravaContent(null, nextCheck < deadline ? nextCheck : deadline);
    }

    private async Task<StravaUpload?> BuildStrengthAsync(StravaExport export, CancellationToken cancellationToken)
    {
        Workout? workout = await context.Workouts.AsNoTracking()
            .SingleOrDefaultAsync(item => item.Id == export.ResourceId && item.DeletedAtUtc == null && item.EndedAtUtc != null, cancellationToken);
        if (workout is null) return null;
        WorkoutExercise[] exercises = await context.WorkoutExercises.AsNoTracking()
            .Where(item => item.WorkoutId == workout.Id)
            .OrderBy(item => item.Position)
            .ToArrayAsync(cancellationToken);
        ILookup<Guid, WorkoutSet> sets = (await context.WorkoutSets.AsNoTracking()
                .Where(item => item.WorkoutId == workout.Id)
                .OrderBy(item => item.Position)
                .ToArrayAsync(cancellationToken))
            .ToLookup(item => item.WorkoutExerciseId);
        return StravaActivityContent.ForStrength(
            workout,
            exercises.Select(exercise => new StravaStrengthExercise(
                exercise.ExerciseNameSnapshot,
                sets[exercise.Id].Select(set => new StravaStrengthSet(
                    set.SetType,
                    TimedSets.WeightOf(exercise.ExerciseTypeSnapshot, set.WeightKg),
                    set.Repetitions,
                    set.DurationSeconds,
                    set.DistanceMeters)).ToArray()))
            .ToArray());
    }

    private void HandleConnectionFailure(StravaConnection connection, StravaApiException exception)
    {
        DateTime utcNow = Now();
        switch (exception.Failure)
        {
            case StravaFailure.Unauthorized:
                logger.LogInformation("Strava rejected the tokens; the user has to connect again.");
                connection.NeedsReconnect = true;
                break;
            case StravaFailure.RateLimited:
                connection.PausedUntilUtc = utcNow + RateLimitPause;
                break;
            default:
                connection.PausedUntilUtc = utcNow + RetryDelays[0];
                break;
        }
        connection.UpdatedAtUtc = utcNow;
    }

    private void Retry(StravaExport export, string code)
    {
        export.Attempts++;
        export.LastErrorCode = code;
        export.UpdatedAtUtc = Now();
        if (export.Attempts >= MaximumAttempts)
        {
            Fail(export, code);
            return;
        }
        export.NextAttemptAtUtc = Now() + RetryDelays[Math.Min(export.Attempts - 1, RetryDelays.Length - 1)];
    }

    private void Complete(StravaExport export, long activityId)
    {
        export.Status = StravaExportStatus.Completed;
        export.ActivityId = activityId;
        export.LastErrorCode = null;
        export.UpdatedAtUtc = Now();
    }

    private void Fail(StravaExport export, string code)
    {
        export.Status = StravaExportStatus.Failed;
        export.LastErrorCode = code;
        export.UpdatedAtUtc = Now();
    }

    private DateTime Now() => timeProvider.GetUtcNow().UtcDateTime;

    /// <summary>What to send; neither an upload nor a wait means the record is gone.</summary>
    private sealed record StravaContent(StravaUpload? Upload, DateTime? WaitUntilUtc);
}
