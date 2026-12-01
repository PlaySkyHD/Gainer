using Gainer.Core.Mutations;
using Gainer.Core.Profile;
using Gainer.Core.Security;
using Microsoft.EntityFrameworkCore;

namespace Gainer.Infrastructure.Persistence;

/// <summary>
/// Saves the user's profile, the one per user. A normal change checks the base version and sets exactly its explicit
/// fields; filling missing values reads the current profile in the same transaction and writes only empty fields that
/// were never set or cleared on purpose, whatever its base version. Sync pushes and connector writes lock the user's
/// sync state first, so a write that loses a race reads the winner's profile on its retry instead of replacing it.
/// </summary>
public sealed class UserProfileMutationHandler(
    AppDbContext context,
    IUserContext userContext,
    TimeProvider timeProvider,
    IChangeCollector? changeCollector = null) : IUserProfileMutationHandler
{
    public async Task<UserProfileSnapshot> SaveAsync(
        SaveUserProfileMutation mutation,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(mutation);
        Guid userId = userContext.UserId ?? throw new UnauthorizedAccessException("An authenticated user is required.");
        UserProfileChange change = mutation.Change;
        DateTime utcNow = timeProvider.GetUtcNow().UtcDateTime;
        UserProfile? profile = await context.UserProfiles
            .SingleOrDefaultAsync(item => item.Id == change.UserProfileId, cancellationToken);
        if (profile is null)
        {
            profile = Create(userId, change, utcNow);
            context.UserProfiles.Add(profile);
        }
        else
        {
            if (!change.FillMissingOnly && profile.Version != change.BaseVersion)
            {
                throw new UserProfileConflictException("The profile changed since the supplied base version.");
            }
            // Also a fill that fills nothing gets a new version: every applied sync mutation needs a change in its
            // batch (SyncChangeFeedWriter.Append), and the app removes a sent entry only when it pulls that batch.
            // Another device's waiting change on the old version merges on its next pull.
            profile.UpdatedAtUtc = utcNow;
            profile.Version++;
        }

        if (change.FillMissingOnly)
        {
            UserProfileFieldRules.FillMissing(profile, change.Values);
        }
        else
        {
            UserProfileFieldRules.ApplyExplicit(profile, change.Values, change.ExplicitFields);
        }

        try
        {
            await context.SaveChangesAsync(cancellationToken);
        }
        catch (DbUpdateConcurrencyException)
        {
            throw new UserProfileConflictException("The profile changed concurrently.");
        }
        // The lookup by the fixed id found nothing, so a key or "one profile per user" violation means a parallel
        // write created the profile first; the retry reads it.
        catch (DbUpdateException exception) when (
            context.IsKeyViolation<UserProfile>(exception) ||
            context.IsUniqueIndexViolation<UserProfile>(exception, nameof(UserProfile.UserId)))
        {
            throw new UserProfileConflictException("The profile was created concurrently.");
        }

        UserProfileSnapshot snapshot = UserProfileSnapshot.From(profile);
        changeCollector?.CaptureUpsert(snapshot);
        return snapshot;
    }

    /// <summary>
    /// A missing profile is created under the user's fixed id. A normal change needs base version 0; filling missing
    /// values creates it from any base, because it never relies on a stored state.
    /// </summary>
    private static UserProfile Create(Guid userId, UserProfileChange change, DateTime utcNow)
    {
        if (!change.FillMissingOnly && change.BaseVersion != 0) throw new UserProfileNotFoundException();
        if (change.UserProfileId != UserProfileIdentity.For(userId))
        {
            throw new UserProfileValidationException(new Dictionary<string, string>(StringComparer.Ordinal)
            {
                ["userProfileId"] = "The profile id must be the fixed id of the account.",
            });
        }
        return new UserProfile
        {
            Id = change.UserProfileId,
            CreatedAtUtc = utcNow,
            UpdatedAtUtc = utcNow,
            Version = 1,
        };
    }
}
