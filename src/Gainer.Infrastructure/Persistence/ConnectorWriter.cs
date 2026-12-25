using System.Data;
using Gainer.Core.BodyTracking;
using Gainer.Core.Connectors;
using Gainer.Core.Mutations;
using Gainer.Core.Nutrition;
using Gainer.Core.Profile;
using Gainer.Core.Security;
using Gainer.Core.Sync;
using Gainer.Core.Training;
using Microsoft.EntityFrameworkCore;

namespace Gainer.Infrastructure.Persistence;

/// <summary>
/// Server-side writes of a connected assistant. Same path as <see cref="ExerciseMuscleCorrector" />: the user's sync
/// state is locked first (the lock order of a sync push), a running handover and an active writer below the sync protocol
/// that merges the written types (6, training types 7, the profile 8) are refused, the handlers run with a change collector, and the
/// changes land in one change-feed batch without an origin mutation. Devices pull that batch as a foreign change and
/// merge it into their waiting changes. Workouts the phone is recording (without end) are never touched.
/// </summary>
public sealed partial class ConnectorWriter(
    AppDbContext context,
    IUserContext userContext,
    TimeProvider timeProvider) : IConnectorWriter
{
    /// <summary>Lowest protocol of an active writer that merges foreign changes (Contracts: <c>ForeignMergeVersion</c>).</summary>
    private const int ForeignMergeProtocol = SyncResourceProtocol.ProtocolSix;

    /// <summary>Attempts of one write; each further attempt follows a parallel push that took the revision first.</summary>
    private const int MaximumAttempts = 3;

    public Task<T> WriteAsync<T>(
        Func<IConnectorWriteSession, CancellationToken, Task<T>> write,
        CancellationToken cancellationToken = default) =>
        WriteAsync(ForeignMergeProtocol, write, cancellationToken);

    public async Task<T> WriteAsync<T>(
        int minimumProtocol,
        Func<IConnectorWriteSession, CancellationToken, Task<T>> write,
        CancellationToken cancellationToken = default)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(minimumProtocol, ForeignMergeProtocol);
        ArgumentNullException.ThrowIfNull(write);
        Guid userId = userContext.UserId
            ?? throw new UnauthorizedAccessException("An authenticated user is required.");
        // A parallel sync push can take the revision first; the next attempt reads the state it left.
        for (int attempt = 1; attempt < MaximumAttempts; attempt++)
        {
            try
            {
                return await RunAsync(userId, minimumProtocol, write, cancellationToken);
            }
            catch (Exception exception) when (context.IsConcurrentChangeFeedWrite(exception))
            {
                context.ChangeTracker.Clear();
            }
        }

        try
        {
            return await RunAsync(userId, minimumProtocol, write, cancellationToken);
        }
        catch (Exception exception) when (context.IsConcurrentChangeFeedWrite(exception))
        {
            throw new ConnectorWriteException(
                ConnectorWriteException.ConcurrentChange,
                "Gainer was saving another change at the same moment. Try again.");
        }
    }

    private async Task<T> RunAsync<T>(
        Guid userId,
        int minimumProtocol,
        Func<IConnectorWriteSession, CancellationToken, Task<T>> write,
        CancellationToken cancellationToken)
    {
        await using var transaction = await context.Database.BeginTransactionAsync(
            IsolationLevel.Serializable,
            cancellationToken);
        UserSyncState state = await SyncChangeFeedWriter.LockStateAsync(context, userId, cancellationToken)
            ?? throw new ConnectorWriteException(
                ConnectorWriteException.NoDevice,
                "The user has not signed in to the Gainer app yet; open the app once before logging data.");
        DateTime now = timeProvider.GetUtcNow().UtcDateTime;
        try
        {
            await SyncChangeFeedWriter.EnsureNoHandoverInProgressAsync(context, userId, now, cancellationToken);
        }
        catch (SyncMutationConflictException)
        {
            throw new ConnectorWriteException(
                ConnectorWriteException.HandoverInProgress,
                "The user is moving Gainer to another phone right now. Try again once the device change is finished.");
        }

        await EnsureWriterMergesAsync(state, minimumProtocol, cancellationToken);
        var collector = new ChangeCollector();
        T result = await write(new Session(context, userContext, timeProvider, collector), cancellationToken);
        if (collector.Changes.Count > 0)
        {
            SyncChangeFeedWriter.Append(context, state, mutationId: null, SyncMutationExecutor.Result(collector).Changes, now);
        }

        await context.SaveChangesAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);
        return result;
    }

    /// <summary>
    /// An app below <paramref name="minimumProtocol"/> cannot merge a foreign change of the written types into its
    /// waiting changes; it must update first.
    /// </summary>
    private async Task EnsureWriterMergesAsync(UserSyncState state, int minimumProtocol, CancellationToken cancellationToken)
    {
        if (state.ActiveClientId is not { } activeClientId)
        {
            return;
        }

        int? protocol = await context.SyncClients.AsNoTracking()
            .Where(item => item.Id == activeClientId)
            .Select(item => (int?)item.ProtocolVersion)
            .SingleOrDefaultAsync(cancellationToken);
        if (protocol < minimumProtocol)
        {
            throw new ConnectorWriteException(
                ConnectorWriteException.AppUpdateRequired,
                "The Gainer app on the user's writing phone is too old to receive changes from an assistant. " +
                "Ask the user to update the app and open it once, then try again.");
        }
    }

    /// <summary>Handlers with the shared collector; metadata ids identify nothing outside this server-side write.</summary>
    private sealed partial class Session(
        AppDbContext context,
        IUserContext userContext,
        TimeProvider timeProvider,
        ChangeCollector collector) : IConnectorWriteSession
    {
        private static MutationMetadata Metadata() => MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1);

        // The other part of this class (ConnectorWriter.Training.cs) reaches the constructor parameters through these.
        private AppDbContext Context => context;

        private IUserContext UserContext => userContext;

        private TimeProvider Clock => timeProvider;

        private ChangeCollector Collector => collector;

        public Task<NutritionDaySnapshot> SaveNutritionDayAsync(
            Guid nutritionDayId,
            DateOnly localDate,
            long baseVersion,
            IReadOnlyList<NutritionEntryInput> entries,
            NutritionDayKind? dayKind,
            CancellationToken cancellationToken) =>
            new NutritionDayMutationHandler(context, userContext, timeProvider, collector).SaveAsync(
                SaveNutritionDayMutation.Create(Metadata(), nutritionDayId, localDate, baseVersion, entries, dayKind),
                cancellationToken);

        public Task<NutritionDayTemplateSnapshot> SaveNutritionDayTemplateAsync(
            Guid templateId,
            long baseVersion,
            string name,
            NutritionDayKind? dayKind,
            IReadOnlyList<NutritionEntryInput> entries,
            CancellationToken cancellationToken) =>
            new NutritionDayTemplateMutationHandler(context, userContext, timeProvider, collector).SaveAsync(
                SaveNutritionDayTemplateMutation.Create(Metadata(), templateId, baseVersion, name, dayKind, entries),
                cancellationToken);

        public async Task DeleteNutritionDayTemplateAsync(
            Guid templateId,
            long baseVersion,
            CancellationToken cancellationToken) =>
            _ = await new NutritionDayTemplateMutationHandler(context, userContext, timeProvider, collector).DeleteAsync(
                DeleteNutritionDayTemplateMutation.Create(Metadata(), templateId, baseVersion),
                cancellationToken);

        public Task<ReusableMealSnapshot> SaveReusableMealAsync(
            Guid reusableMealId,
            long baseVersion,
            ReusableMealDraft meal,
            CancellationToken cancellationToken) =>
            new ReusableMealMutationHandler(context, userContext, timeProvider, collector).SaveAsync(
                SaveReusableMealMutation.Create(Metadata(), reusableMealId, baseVersion, meal),
                cancellationToken);

        public Task<ReusableMealSnapshot> ArchiveReusableMealAsync(
            Guid reusableMealId,
            long baseVersion,
            CancellationToken cancellationToken) =>
            new ReusableMealMutationHandler(context, userContext, timeProvider, collector).ArchiveAsync(
                ArchiveReusableMealMutation.Create(Metadata(), reusableMealId, baseVersion),
                cancellationToken);

        public Task<SavedFoodSnapshot> SaveSavedFoodAsync(
            Guid savedFoodId,
            long baseVersion,
            SavedFoodDraft food,
            CancellationToken cancellationToken) =>
            new SavedFoodMutationHandler(context, userContext, timeProvider, collector).SaveAsync(
                SaveSavedFoodMutation.Create(Metadata(), savedFoodId, baseVersion, food),
                cancellationToken);

        public Task<SavedFoodSnapshot> ArchiveSavedFoodAsync(
            Guid savedFoodId,
            long baseVersion,
            CancellationToken cancellationToken) =>
            new SavedFoodMutationHandler(context, userContext, timeProvider, collector).ArchiveAsync(
                ArchiveSavedFoodMutation.Create(Metadata(), savedFoodId, baseVersion),
                cancellationToken);

        public Task<CardioTemplateSnapshot> SaveCardioTemplateAsync(
            Guid templateId,
            long baseVersion,
            CardioTemplateDraft template,
            CancellationToken cancellationToken) =>
            new CardioTemplateMutationHandler(context, userContext, timeProvider, collector).SaveAsync(
                SaveCardioTemplateMutation.Create(Metadata(), templateId, baseVersion, template),
                cancellationToken);

        public async Task DeleteCardioTemplateAsync(Guid templateId, long baseVersion, CancellationToken cancellationToken) =>
            _ = await new CardioTemplateMutationHandler(context, userContext, timeProvider, collector).DeleteAsync(
                DeleteCardioTemplateMutation.Create(Metadata(), templateId, baseVersion),
                cancellationToken);

        public Task<NutritionTargetScheduleSnapshot> SaveNutritionTargetScheduleAsync(
            Guid scheduleId,
            long baseVersion,
            NutritionTargetScheduleDraft schedule,
            CancellationToken cancellationToken) =>
            new NutritionTargetScheduleMutationHandler(context, userContext, timeProvider, collector).SaveAsync(
                SaveNutritionTargetScheduleMutation.Create(Metadata(), scheduleId, baseVersion, schedule),
                cancellationToken);

        public Task<WaterIntakeDaySnapshot> SetWaterIntakeAsync(
            Guid waterIntakeDayId,
            DateOnly localDate,
            long baseVersion,
            int amountMl,
            CancellationToken cancellationToken) =>
            new WaterIntakeMutationHandler(context, userContext, timeProvider, collector).SetAsync(
                SetWaterIntakeMutation.Create(Metadata(), waterIntakeDayId, localDate, baseVersion, amountMl),
                cancellationToken);

        public Task<UserProfileSnapshot> SaveUserProfileAsync(UserProfileChange change, CancellationToken cancellationToken) =>
            new UserProfileMutationHandler(context, userContext, timeProvider, collector).SaveAsync(
                SaveUserProfileMutation.Create(Metadata(), change, timeProvider.GetUtcNow().UtcDateTime),
                cancellationToken);

        public Task<TrainingRestSettingsSnapshot> SaveTrainingRestSettingsAsync(
            TrainingRestSettingsChange change,
            CancellationToken cancellationToken) =>
            new TrainingRestSettingsMutationHandler(context, userContext, timeProvider, collector).SaveAsync(
                SaveTrainingRestSettingsMutation.Create(Metadata(), change),
                cancellationToken);

        public Task<BodyMeasurementDaySnapshot> SetBodyMeasurementsAsync(
            Guid bodyMeasurementDayId,
            DateOnly localDate,
            long baseVersion,
            BodyMeasurementValues values,
            CancellationToken cancellationToken) =>
            new BodyMeasurementMutationHandler(context, userContext, timeProvider, collector).SetAsync(
                SetBodyMeasurementsMutation.Create(Metadata(), bodyMeasurementDayId, localDate, baseVersion, values),
                cancellationToken);

        public Task<DailyCheckInSnapshot> CreateCheckInAsync(
            Guid checkInId,
            DateOnly localDate,
            DailyCheckInValues values,
            CancellationToken cancellationToken) =>
            new DailyCheckInMutationHandler(context, userContext, timeProvider, collector).CreateAsync(
                CreateDailyCheckInMutation.Create(Metadata(), checkInId, localDate, values),
                cancellationToken);

        public Task<DailyCheckInSnapshot> CorrectCheckInAsync(
            Guid checkInId,
            long baseVersion,
            DailyCheckInValues values,
            CancellationToken cancellationToken) =>
            new DailyCheckInMutationHandler(context, userContext, timeProvider, collector).CorrectAsync(
                CorrectDailyCheckInMutation.Create(Metadata(), checkInId, baseVersion, values),
                cancellationToken);

        public Task<BodyGoalSnapshot> ActivateBodyGoalAsync(
            Guid goalId,
            BodyGoalPlan plan,
            ActiveBodyGoalExpectation? expectedActiveGoal,
            CancellationToken cancellationToken) =>
            new BodyGoalMutationHandler(context, userContext, timeProvider, collector).ActivateAsync(
                ActivateBodyGoalMutation.Create(Metadata(), goalId, plan, expectedActiveGoal),
                cancellationToken);
    }
}
