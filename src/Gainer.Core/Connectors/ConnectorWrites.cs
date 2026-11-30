using Gainer.Core.BodyTracking;
using Gainer.Core.Nutrition;

namespace Gainer.Core.Connectors;

/// <summary>
/// Writes of a connected assistant. The server becomes a second writer next to the active writing device: every write
/// runs through the same handlers as a sync push and lands in the change feed without an origin mutation, so the device
/// pulls it as a foreign change and merges it into its waiting changes (sync protocol 6).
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

    Task<NutritionTargetScheduleSnapshot> SaveNutritionTargetScheduleAsync(
        Guid scheduleId,
        long baseVersion,
        NutritionTargetScheduleDraft schedule,
        CancellationToken cancellationToken);

    Task<WaterIntakeDaySnapshot> SetWaterIntakeAsync(
        Guid waterIntakeDayId,
        DateOnly localDate,
        long baseVersion,
        int amountMl,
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
}

/// <summary>Why a connector write could not run; <see cref="Code"/> is stable, the message is for the assistant.</summary>
public sealed class ConnectorWriteException(string code, string message) : Exception(message)
{
    /// <summary>The account has no sync state: no device ever signed in.</summary>
    public const string NoDevice = "no_device";

    /// <summary>A device handover froze the account's revision.</summary>
    public const string HandoverInProgress = "handover_in_progress";

    /// <summary>The active writer runs an app below sync protocol 6, which cannot merge foreign changes.</summary>
    public const string AppUpdateRequired = "app_update_required";

    /// <summary>A sync push changed the account at the same time; the write can be retried.</summary>
    public const string ConcurrentChange = "concurrent_change";

    public string Code { get; } = code;
}
