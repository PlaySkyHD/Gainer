using Gainer.Core.Mutations;
using Gainer.Core.Security;
using Gainer.Core.Training;
using Microsoft.EntityFrameworkCore;

namespace Gainer.Infrastructure.Persistence;

/// <summary>
/// Saves the user's rest and training presets, the one row per user. A change checks the base version and sets exactly
/// the presets and switches it names; a missing row is created from the defaults on base version 0. Sync pushes and connector writes lock the
/// user's sync state first, so a write that loses a race reads the winner's row on its retry instead of replacing it.
/// </summary>
public sealed class TrainingRestSettingsMutationHandler(
    AppDbContext context,
    IUserContext userContext,
    TimeProvider timeProvider,
    IChangeCollector? changeCollector = null) : ITrainingRestSettingsMutationHandler
{
    public async Task<TrainingRestSettingsSnapshot> SaveAsync(
        SaveTrainingRestSettingsMutation mutation,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(mutation);
        Guid userId = userContext.UserId ?? throw new UnauthorizedAccessException("An authenticated user is required.");
        TrainingRestSettingsChange change = mutation.Change;
        DateTime utcNow = timeProvider.GetUtcNow().UtcDateTime;
        TrainingRestSettings? settings = await context.TrainingRestSettings
            .SingleOrDefaultAsync(item => item.Id == change.TrainingRestSettingsId, cancellationToken);
        if (settings is null)
        {
            settings = Create(userId, change, utcNow);
            context.TrainingRestSettings.Add(settings);
        }
        else
        {
            if (settings.Version != change.BaseVersion)
            {
                throw new TrainingRestSettingsConflictException("The rest settings changed since the supplied base version.");
            }
            // Also a change to the stored values gets a new version: every applied sync mutation needs a change in its
            // batch (SyncChangeFeedWriter.Append), and the app removes a sent entry only when it pulls that batch.
            settings.UpdatedAtUtc = utcNow;
            settings.Version++;
        }

        if (change.WarmupRestSeconds is { } warmup) settings.WarmupRestSeconds = warmup;
        if (change.NormalRestSeconds is { } normal) settings.NormalRestSeconds = normal;
        if (change.SuggestionsAsPreviousValues is { } suggestions) settings.SuggestionsAsPreviousValues = suggestions;
        if (change.ShowSuggestionHint is { } hint) settings.ShowSuggestionHint = hint;

        try
        {
            await context.SaveChangesAsync(cancellationToken);
        }
        catch (DbUpdateConcurrencyException)
        {
            throw new TrainingRestSettingsConflictException("The rest settings changed concurrently.");
        }
        // The lookup by the fixed id found nothing, so a key or "one row per user" violation means a parallel write
        // created the settings first; the retry reads them.
        catch (DbUpdateException exception) when (
            context.IsKeyViolation<TrainingRestSettings>(exception) ||
            context.IsUniqueIndexViolation<TrainingRestSettings>(exception, nameof(TrainingRestSettings.UserId)))
        {
            throw new TrainingRestSettingsConflictException("The rest settings were created concurrently.");
        }

        TrainingRestSettingsSnapshot snapshot = TrainingRestSettingsSnapshot.From(settings);
        changeCollector?.CaptureUpsert(snapshot);
        return snapshot;
    }

    /// <summary>A missing row is created under the user's fixed id from the defaults, and only on base version 0.</summary>
    private static TrainingRestSettings Create(Guid userId, TrainingRestSettingsChange change, DateTime utcNow)
    {
        if (change.BaseVersion != 0) throw new TrainingRestSettingsNotFoundException();
        if (change.TrainingRestSettingsId != TrainingRestSettingsIdentity.For(userId))
        {
            throw new TrainingRestSettingsValidationException(new Dictionary<string, string>(StringComparer.Ordinal)
            {
                ["trainingRestSettingsId"] = "The rest settings id must be the fixed id of the account.",
            });
        }
        return new TrainingRestSettings
        {
            Id = change.TrainingRestSettingsId,
            WarmupRestSeconds = TrainingRestSettingsLimits.DefaultWarmupRestSeconds,
            NormalRestSeconds = TrainingRestSettingsLimits.DefaultNormalRestSeconds,
            CreatedAtUtc = utcNow,
            UpdatedAtUtc = utcNow,
            Version = 1,
        };
    }
}
