using System.Linq.Expressions;
using Gainer.Core.Access;
using Gainer.Core.Ai;
using Gainer.Core.BodyTracking;
using Gainer.Core.Feedback;
using Gainer.Core.Integrations;
using Gainer.Core.Memory;
using Gainer.Core.Nutrition;
using Gainer.Core.Profile;
using Gainer.Core.Security;
using Gainer.Core.Sharing;
using Gainer.Core.Sync;
using Gainer.Core.Training;
using Gainer.Infrastructure.Integrations;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Storage;
using Microsoft.Extensions.Logging;

namespace Gainer.Infrastructure.Persistence;

/// <summary>
/// Deletes a deactivated account row by row in an order that fits the foreign keys, inside one transaction. Strava is
/// disconnected before, on a best-effort basis. Nothing it reads leaves the service: the caller learns only the result.
/// </summary>
public sealed partial class AccountDeletionService(
    AppDbContext database,
    IStravaApiClient strava,
    StravaTokenVault stravaTokens,
    IDeviceSessionService deviceSessions,
    TimeProvider timeProvider,
    ILogger<AccountDeletionService> logger) : IAccountDeletionService
{
    // Same lock as AccountStatusService: a deletion and a reactivation of the same account run one after another.
    private const string LockOperatorRoleSql =
        """SELECT "Id" FROM identity.roles WHERE "NormalizedName" = {0} FOR UPDATE""";

    /// <summary>
    /// Every table with a reference to the account, children before parents. Postgres checks RESTRICT foreign keys
    /// immediately, so rows another row of the same account points to with RESTRICT come after that row. The
    /// coverage test compares these types with the EF model.
    /// </summary>
    internal static readonly IReadOnlyList<IAccountDeletionStep> Steps =
    [
        // Sync metadata: the state, handovers, change feed and processed mutations point to the clients.
        Owned<UserSyncState>(),
        Owned<SyncHandover>(),
        Owned<ChangeItem>(),
        Owned<ChangeBatch>(),
        Owned<ProcessedMutation>(),
        Owned<SyncClient>(),

        // Training: sets and entries point to workouts and exercises, the rhythm and workouts to plans.
        Owned<WorkoutSet>(),
        Owned<WorkoutMobilityEntry>(),
        Owned<WorkoutCardioBlock>(),
        Owned<WorkoutExercise>(),
        Owned<Workout>(),
        Owned<TrainingScheduleSlot>(),
        Owned<TrainingScheduleShift>(),
        Owned<TrainingScheduleDeviation>(),
        Owned<TrainingScheduleBreak>(),
        Owned<TrainingScheduleGoalPeriod>(),
        Owned<TrainingSchedule>(),
        Owned<TrainingPlanEntry>(),
        Owned<TrainingPlanCardioBlock>(),
        Owned<TrainingPlan>(),
        Owned<TrainingRestSettings>(),
        Step<Exercise>(item => item.OwnerUserId),
        Owned<CardioTrack>(),
        Owned<CardioSession>(),

        // Nutrition.
        Owned<NutritionEntry>(),
        Owned<NutritionDay>(),
        Owned<NutritionDayTemplateEntry>(),
        Owned<NutritionDayTemplate>(),
        Owned<ReusableMealComponent>(),
        Owned<ReusableMeal>(),
        Owned<SavedFoodBarcode>(),
        Owned<SavedFoodPortion>(),
        Owned<SavedFood>(),
        Owned<CardioTemplate>(),
        Owned<NutritionTargetVersion>(),
        Owned<NutritionTargetSchedule>(),
        Owned<WaterIntakeDay>(),

        // Body, profile, memory, consent and integrations.
        Owned<DailyActivityDay>(),
        Owned<DailyRecoveryDay>(),
        Owned<BodyMeasurementDay>(),
        Owned<DailyCheckIn>(),
        Owned<BodyGoal>(),
        Owned<UserProfile>(),
        Owned<UserMemoryEntry>(),
        Owned<FeedbackEntry>(),
        Owned<ShareLink>(),
        Owned<AiConsent>(),
        Owned<HealthConsent>(),
        Owned<AccountDeletionRequest>(),
        Owned<StravaExport>(),
        Owned<StravaConnection>(),

        // Access: sessions (connector sessions are the MCP connections), the invitation, Identity rows, the user.
        Step<DeviceSession>(item => item.UserId),
        Step<AccountInvitation>(item => item.UserId),
        Step<IdentityUserClaim<Guid>>(item => item.UserId),
        Step<IdentityUserLogin<Guid>>(item => item.UserId),
        Step<IdentityUserPasskey<Guid>>(item => item.UserId),
        Step<IdentityUserRole<Guid>>(item => item.UserId),
        Step<IdentityUserToken<Guid>>(item => item.UserId),
        Step<AppUser>(item => item.Id),
    ];

    /// <inheritdoc />
    public async Task<AccountDeletionResult> DeleteAsync(Guid accountId, CancellationToken cancellationToken = default)
    {
        AccountDeletionResult? refused = await RefusalAsync(accountId, cancellationToken);
        if (refused is { } early)
        {
            return early;
        }

        await DisconnectStravaAsync(accountId, cancellationToken);

        await using IDbContextTransaction transaction = await database.Database.BeginTransactionAsync(cancellationToken);
        await database.Database.ExecuteSqlRawAsync(
            LockOperatorRoleSql,
            [AccountOperatorQueries.NormalizedOperatorRole],
            cancellationToken);
        // Decide again under the lock: the account may have been reactivated meanwhile.
        if (await RefusalAsync(accountId, cancellationToken) is { } late)
        {
            return late;
        }

        DateTimeOffset now = timeProvider.GetUtcNow();
        await KeepSessionMarkersAsync(accountId, now, CancellationToken.None);
        // A workout can name another workout of the account as its source; RESTRICT would refuse deleting both at once.
        await database.Workouts.IgnoreQueryFilters()
            .Where(item => item.UserId == accountId && item.SourceWorkoutId != null)
            .ExecuteUpdateAsync(update => update.SetProperty(item => item.SourceWorkoutId, (Guid?)null), CancellationToken.None);
        foreach (IAccountDeletionStep step in Steps)
        {
            await step.DeleteAsync(database, accountId, CancellationToken.None);
        }

        await deviceSessions.RemoveExpiredSignalsAsync(CancellationToken.None);
        await transaction.CommitAsync(CancellationToken.None);
        database.ChangeTracker.Clear();
        LogAccountDeleted(logger, accountId, now);
        return AccountDeletionResult.Deleted;
    }

    /// <summary>Null when the account exists and is deactivated: confirmed, but no longer active.</summary>
    private async Task<AccountDeletionResult?> RefusalAsync(Guid accountId, CancellationToken cancellationToken)
    {
        var account = await database.Users.AsNoTracking()
            .Where(item => item.Id == accountId)
            .Select(item => new { item.IsActive, item.EmailConfirmed })
            .SingleOrDefaultAsync(cancellationToken);
        if (account is null)
        {
            return AccountDeletionResult.NotFound;
        }

        return account.EmailConfirmed && !account.IsActive ? null : AccountDeletionResult.NotDeactivated;
    }

    /// <summary>Copies the hashes of the account's app sessions, so its devices learn about the deletion.</summary>
    private async Task KeepSessionMarkersAsync(Guid accountId, DateTimeOffset now, CancellationToken cancellationToken)
    {
        List<DeletedAccountSession> markers = await database.DeviceSessions
            .Where(item => item.UserId == accountId && item.Kind == DeviceSessionKind.App)
            .Select(item => new DeletedAccountSession
            {
                Id = item.Id,
                AccountId = item.UserId,
                RefreshTokenHash = item.RefreshTokenHash,
                PreviousRefreshTokenHash = item.PreviousRefreshTokenHash,
                DeletedAt = now,
            })
            .ToListAsync(cancellationToken);
        database.DeletedAccountSessions.AddRange(markers);
        await database.SaveChangesAsync(cancellationToken);
    }

    /// <summary>Best effort: a failure never stops the deletion, and the log names only the failure kind.</summary>
    private async Task DisconnectStravaAsync(Guid accountId, CancellationToken cancellationToken)
    {
        StravaConnection? connection = await database.StravaConnections.IgnoreQueryFilters()
            .AsNoTracking()
            .SingleOrDefaultAsync(item => item.UserId == accountId, cancellationToken);
        if (connection is null)
        {
            return;
        }

        try
        {
            string accessToken = await stravaTokens.AccessTokenAsync(connection, cancellationToken);
            await strava.DeauthorizeAsync(accessToken, cancellationToken);
        }
        catch (StravaApiException exception)
        {
            LogStravaDisconnectFailed(logger, accountId, exception.Failure);
        }
    }

    private static AccountDeletionStep<T> Owned<T>()
        where T : UserOwnedEntity => Step<T>(item => item.UserId);

    private static AccountDeletionStep<T> Step<T>(Expression<Func<T, Guid>> owner)
        where T : class => new(owner);

    private static AccountDeletionStep<T> Step<T>(Expression<Func<T, Guid?>> owner)
        where T : class => new(owner);

    [LoggerMessage(Level = LogLevel.Information, Message = "Account {AccountId} deleted at {DeletedAt}.")]
    private static partial void LogAccountDeleted(ILogger logger, Guid accountId, DateTimeOffset deletedAt);

    [LoggerMessage(
        Level = LogLevel.Information,
        Message = "Strava could not be disconnected for account {AccountId} ({Failure}); the account is deleted anyway.")]
    private static partial void LogStravaDisconnectFailed(ILogger logger, Guid accountId, StravaFailure failure);
}

/// <summary>Deletes every row of one table that belongs to an account.</summary>
internal interface IAccountDeletionStep
{
    /// <summary>The EF entity type this step deletes.</summary>
    Type EntityType { get; }

    Task DeleteAsync(AppDbContext database, Guid accountId, CancellationToken cancellationToken);
}

internal sealed class AccountDeletionStep<T>(LambdaExpression owner) : IAccountDeletionStep
    where T : class
{
    private readonly LambdaExpression owner = owner;

    public Type EntityType => typeof(T);

    public Task DeleteAsync(AppDbContext database, Guid accountId, CancellationToken cancellationToken)
    {
        // item => item.Owner == accountId, with the owner converted to Guid? so both key types share one filter.
        ParameterExpression item = owner.Parameters[0];
        Guid? account = accountId;
        Expression<Func<Guid?>> parameter = () => account;
        Expression body = Expression.Equal(Expression.Convert(owner.Body, typeof(Guid?)), parameter.Body);
        var filter = Expression.Lambda<Func<T, bool>>(body, item);
        return database.Set<T>().IgnoreQueryFilters().Where(filter).ExecuteDeleteAsync(cancellationToken);
    }
}
