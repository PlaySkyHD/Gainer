using Gainer.Core.BodyTracking;
using Gainer.Core.Nutrition;
using Gainer.Core.Profile;
using Gainer.Core.Sync;
using Gainer.Core.Training;

namespace Gainer.Core.Connectors;

/// <summary>
/// Writes of a connected assistant. The server becomes a second writer next to the active writing device: every write
/// runs through the same handlers as a sync push and lands in the change feed without an origin mutation, so the device
/// pulls it as a foreign change and merges it into its waiting changes (sync protocol 6, training types from 7).
/// </summary>
public interface IConnectorWriter
{
    /// <summary>
    /// Runs <paramref name="write"/> in one serializable transaction that holds the user's sync state, after refusing a
    /// running device handover and an active writer below sync protocol 6. Reads inside <paramref name="write"/> see the
    /// locked state, so the base versions it passes on are current. All changes form one change-feed batch.
    /// </summary>
    /// <exception cref="ConnectorWriteException">The account cannot take a server-side write now.</exception>
    Task<T> WriteAsync<T>(
        Func<IConnectorWriteSession, CancellationToken, Task<T>> write,
        CancellationToken cancellationToken = default);

    /// <summary>
    /// Like <see cref="WriteAsync{T}(Func{IConnectorWriteSession, CancellationToken, Task{T}}, CancellationToken)"/>,
    /// but refuses an active writer below <paramref name="minimumProtocol"/>: an app merges foreign changes of training
    /// plans, the training schedule, workouts and own exercises only from <see cref="SyncResourceProtocol.ProtocolSeven"/>.
    /// </summary>
    /// <exception cref="ConnectorWriteException">The account cannot take a server-side write now.</exception>
    Task<T> WriteAsync<T>(
        int minimumProtocol,
        Func<IConnectorWriteSession, CancellationToken, Task<T>> write,
        CancellationToken cancellationToken = default);
}

/// <summary>The sync handlers available to a connector write; each call checks its base version.</summary>
public interface IConnectorWriteSession
{
    Task<NutritionDaySnapshot> SaveNutritionDayAsync(
        Guid nutritionDayId,
        DateOnly localDate,
        long baseVersion,
        IReadOnlyList<NutritionEntryInput> entries,
        NutritionDayKind? dayKind,
        CancellationToken cancellationToken);

    Task<NutritionDayTemplateSnapshot> SaveNutritionDayTemplateAsync(
        Guid templateId,
        long baseVersion,
        string name,
        NutritionDayKind? dayKind,
        IReadOnlyList<NutritionEntryInput> entries,
        CancellationToken cancellationToken);

    Task DeleteNutritionDayTemplateAsync(Guid templateId, long baseVersion, CancellationToken cancellationToken);

    Task<ReusableMealSnapshot> SaveReusableMealAsync(
        Guid reusableMealId,
        long baseVersion,
        ReusableMealDraft meal,
        CancellationToken cancellationToken);

    Task<ReusableMealSnapshot> ArchiveReusableMealAsync(
        Guid reusableMealId,
        long baseVersion,
        CancellationToken cancellationToken);

    /// <summary>Creates, replaces or restores a saved food; needs an active writer on protocol 13.</summary>
    Task<SavedFoodSnapshot> SaveSavedFoodAsync(
        Guid savedFoodId,
        long baseVersion,
        SavedFoodDraft food,
        CancellationToken cancellationToken);

    Task<SavedFoodSnapshot> ArchiveSavedFoodAsync(
        Guid savedFoodId,
        long baseVersion,
        CancellationToken cancellationToken);

    /// <summary>Creates or replaces an own cardio template; needs an active writer on protocol 19.</summary>
    Task<CardioTemplateSnapshot> SaveCardioTemplateAsync(
        Guid templateId,
        long baseVersion,
        CardioTemplateDraft template,
        CancellationToken cancellationToken);

    Task DeleteCardioTemplateAsync(Guid templateId, long baseVersion, CancellationToken cancellationToken);

    Task<NutritionTargetScheduleSnapshot> SaveNutritionTargetScheduleAsync(
        Guid scheduleId,
        long baseVersion,
        NutritionTargetScheduleDraft schedule,
        CancellationToken cancellationToken);

    /// <summary>
    /// Saves the profile; needs <see cref="IConnectorWriter.WriteAsync{T}(int, Func{IConnectorWriteSession, CancellationToken, Task{T}}, CancellationToken)"/>
    /// with <see cref="SyncResourceProtocol.ProtocolEight"/>, because older apps do not know the profile.
    /// </summary>
    Task<UserProfileSnapshot> SaveUserProfileAsync(UserProfileChange change, CancellationToken cancellationToken);

    /// <summary>
    /// Saves the rest timer presets; needs <see cref="IConnectorWriter.WriteAsync{T}(int, Func{IConnectorWriteSession, CancellationToken, Task{T}}, CancellationToken)"/>
    /// with <see cref="SyncResourceProtocol.ProtocolTwelve"/>, because older apps do not know the settings.
    /// </summary>
    Task<TrainingRestSettingsSnapshot> SaveTrainingRestSettingsAsync(
        TrainingRestSettingsChange change,
        CancellationToken cancellationToken);

    Task<WaterIntakeDaySnapshot> SetWaterIntakeAsync(
        Guid waterIntakeDayId,
        DateOnly localDate,
        long baseVersion,
        int amountMl,
        CancellationToken cancellationToken);

    /// <summary>
    /// Sets the circumferences of a day; needs <see cref="IConnectorWriter.WriteAsync{T}(int, Func{IConnectorWriteSession, CancellationToken, Task{T}}, CancellationToken)"/>
    /// with <see cref="SyncResourceProtocol.ProtocolTwentyFour"/>, because older apps do not know the measurements.
    /// </summary>
    Task<BodyMeasurementDaySnapshot> SetBodyMeasurementsAsync(
        Guid bodyMeasurementDayId,
        DateOnly localDate,
        long baseVersion,
        BodyMeasurementValues values,
        CancellationToken cancellationToken);

    Task<DailyCheckInSnapshot> CreateCheckInAsync(
        Guid checkInId,
        DateOnly localDate,
        DailyCheckInValues values,
        CancellationToken cancellationToken);

    Task<DailyCheckInSnapshot> CorrectCheckInAsync(
        Guid checkInId,
        long baseVersion,
        DailyCheckInValues values,
        CancellationToken cancellationToken);

    Task<BodyGoalSnapshot> ActivateBodyGoalAsync(
        Guid goalId,
        BodyGoalPlan plan,
        ActiveBodyGoalExpectation? expectedActiveGoal,
        CancellationToken cancellationToken);

    Task<TrainingPlanSnapshot> CreateTrainingPlanAsync(TrainingPlanValues plan, CancellationToken cancellationToken);

    Task<TrainingPlanSnapshot> UpdateTrainingPlanAsync(
        long baseVersion,
        TrainingPlanValues plan,
        CancellationToken cancellationToken);

    Task<TrainingPlanSnapshot> ArchiveTrainingPlanAsync(Guid planId, long baseVersion, CancellationToken cancellationToken);

    Task<IReadOnlyList<TrainingPlanSnapshot>> ReorderTrainingPlansAsync(
        IReadOnlyList<TrainingPlanVersion> plans,
        CancellationToken cancellationToken);

    Task<TrainingScheduleSnapshot> SaveTrainingScheduleAsync(
        long baseVersion,
        TrainingScheduleValues schedule,
        CancellationToken cancellationToken);

    Task DeleteTrainingScheduleAsync(Guid scheduleId, long baseVersion, CancellationToken cancellationToken);

    /// <summary>Logs a finished workout; an active one (without end) is refused, the phone records those.</summary>
    Task<WorkoutSnapshot> CreateWorkoutAsync(WorkoutValues workout, CancellationToken cancellationToken);

    /// <summary>Changes a finished workout; the stored and the new state must both be finished.</summary>
    Task<WorkoutSnapshot> SaveWorkoutAsync(long baseVersion, WorkoutValues workout, CancellationToken cancellationToken);

    /// <summary>Deletes a finished workout; an active one is refused.</summary>
    Task DeleteWorkoutAsync(Guid workoutId, long baseVersion, CancellationToken cancellationToken);

    /// <summary>
    /// Creates a cardio session logged afterwards. Throws <see cref="CardioSessionOverlapException"/> when one of the
    /// user's sessions shares at least half of the shorter duration (<see cref="CardioSessionOverlap"/>), checked in the
    /// same write, so a parallel import or log cannot slip in between.
    /// </summary>
    Task<CardioSessionSnapshot> CreateCardioSessionAsync(CardioSessionValues session, CancellationToken cancellationToken);

    /// <summary>
    /// Changes a stored cardio session; <paramref name="baseVersion"/> must be positive, so nothing is created. The
    /// values replace the stored ones, so the caller passes the unchanged fields from the stored session.
    /// </summary>
    Task<CardioSessionSnapshot> UpdateCardioSessionAsync(
        long baseVersion,
        CardioSessionValues session,
        CancellationToken cancellationToken);

    Task DeleteCardioSessionAsync(Guid sessionId, long baseVersion, CancellationToken cancellationToken);

    Task<CustomExerciseSnapshot> CreateCustomExerciseAsync(
        Guid exerciseId,
        CustomExerciseValues values,
        CancellationToken cancellationToken);

    Task<CustomExerciseSnapshot> UpdateCustomExerciseAsync(
        Guid exerciseId,
        long baseVersion,
        CustomExerciseValues values,
        CancellationToken cancellationToken);

    Task<CustomExerciseSnapshot> ArchiveCustomExerciseAsync(
        Guid exerciseId,
        long baseVersion,
        CancellationToken cancellationToken);

    /// <summary>
    /// Repoints workouts and plan entries from an own exercise to the target and archives the source; refused while an
    /// active workout uses the source.
    /// </summary>
    Task<MergeExercisesResult> MergeExercisesAsync(
        Guid sourceExerciseId,
        long sourceBaseVersion,
        Guid targetExerciseId,
        long? targetBaseVersion,
        CancellationToken cancellationToken);
}

/// <summary>Why a connector write could not run; <see cref="Code"/> is stable, the message is for the assistant.</summary>
public sealed class ConnectorWriteException(string code, string message) : Exception(message)
{
    /// <summary>The account has no sync state: no device ever signed in.</summary>
    public const string NoDevice = "no_device";

    /// <summary>A device handover froze the account's revision.</summary>
    public const string HandoverInProgress = "handover_in_progress";

    /// <summary>The active writer runs an app below the sync protocol that merges the written types.</summary>
    public const string AppUpdateRequired = "app_update_required";

    /// <summary>A sync push changed the account at the same time; the write can be retried.</summary>
    public const string ConcurrentChange = "concurrent_change";

    /// <summary>The write would touch a workout the phone is recording right now.</summary>
    public const string ActiveWorkout = "active_workout";

    public string Code { get; } = code;
}
