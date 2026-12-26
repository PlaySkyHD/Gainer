using System.ComponentModel.DataAnnotations;
using System.Text.Json;

namespace Gainer.Contracts.Sync;

public static class SyncProtocol
{
    /// <summary>Oldest protocol still accepted for non-training operations such as nutrition.</summary>
    public const int PreviousVersion = 2;

    /// <summary>
    /// Protocol 24 adds the body measurements.
    /// Protocol 23 adds the breaks and earlier weekly goals of a training schedule; training schedules need it.
    /// Protocol 22 adds sets measured in time or distance (exercise types <c>duration</c>, <c>durationLoaded</c> and
    /// <c>carry</c>, duration and distance of a set); workouts and own exercises need it.
    /// Protocol 21 adds the daily recovery values from Apple Health (sleep, resting heart rate and HRV per day).
    /// Protocol 20 adds the treadmill (activity type <c>Treadmill</c> in cardio sessions and cardio blocks, average
    /// incline of a cardio session); cardio sessions, training plans and workouts need it.
    /// Protocol 19 adds cardio interval templates (own templates with phases, synchronized and written by assistants).
    /// Protocol 18 adds outdoor cardio with GPS (hiking, outdoor cycling, track flag, elevation, splits and best
    /// efforts); cardio sessions need it.
    /// Protocol 17 adds cardio sessions logged by a connected assistant (source <c>manual</c>) and their average heart
    /// rate without a series; cardio sessions need it.
    /// Protocol 16 adds the activity adjustment switch of a nutrition target version; no resource type needs it.
    /// Protocol 15 adds the energy of a training unit with its method and algorithm; workouts and cardio sessions need it.
    /// Protocol 14 adds the heart rate series of strength workouts and the completion time of their sets; workouts need it.
    /// Protocol 13 adds saved foods (own foods and bookmarked catalog foods with portions and barcodes).
    /// Protocol 12 adds the training rest settings (rest timer presets for warm-up and normal sets).
    /// Protocol 11 adds the training schedule mode <c>sequence</c> (next plan, weekly goal); training schedules need it.
    /// Protocol 10 adds daily activity totals from Apple Health (steps and active energy per day). Protocol 9 adds cardio activity types beyond indoor cycling; cardio sessions need it. Protocol 8 adds the user
    /// profile resource. Protocol 7 also merges foreign changes of training plans, schedules, workouts and own exercises; connected
    /// assistants write these only while the active writer speaks it. Protocol 6 merges foreign changes into waiting
    /// changes (three-way merge); connected assistants write only while the active writer speaks it. Protocol 5 removes exercise categories (no <c>ExerciseCategory</c> resource, no
    /// <c>categoryIds</c> on custom exercises); protocol 4 added the water intake resource. Older clients cannot apply
    /// these changes.
    /// </summary>
    public const int CurrentVersion = 24;

    /// <summary>Lowest protocol of an active writer that lets connected assistants write.</summary>
    public const int ForeignMergeVersion = 6;

    /// <summary>
    /// Lowest protocol of an active writer that lets connected assistants write training plans, the training schedule,
    /// workouts and own exercises.
    /// </summary>
    public const int TrainingMergeVersion = 7;

    /// <summary>
    /// Lowest protocol that knows the user profile; older apps must update before they pull it or register, and
    /// connected assistants write the profile only while the active writer speaks it.
    /// </summary>
    public const int UserProfileVersion = 8;

    /// <summary>
    /// Lowest protocol that knows all cardio activity types; older apps must update before they pull or write cardio
    /// sessions or register for an account with them.
    /// </summary>
    public const int CardioActivityTypesVersion = 9;

    /// <summary>
    /// Lowest protocol that knows the daily activity totals (steps and active energy per day from Apple Health); older
    /// apps must update before they pull or write them or register for an account with them.
    /// </summary>
    public const int DailyActivityVersion = 10;

    /// <summary>
    /// Lowest protocol that knows the training schedule mode <c>sequence</c>; older apps must update before they pull or
    /// write the training schedule or register for an account with one, and connected assistants write the schedule
    /// only while the active writer speaks it.
    /// </summary>
    public const int SequenceScheduleVersion = 11;

    /// <summary>
    /// Lowest protocol that knows the training rest settings; older apps must update before they pull or write them or
    /// register for an account with them, and connected assistants write them only while the active writer speaks it.
    /// </summary>
    public const int TrainingRestSettingsVersion = 12;

    /// <summary>
    /// Lowest protocol that knows saved foods; older apps must update before they pull or write them or register for an
    /// account with them, and connected assistants write them only while the active writer speaks it.
    /// </summary>
    public const int SavedFoodsVersion = 13;

    /// <summary>
    /// Lowest protocol that knows the heart rate series of strength workouts and the completion time of their sets;
    /// older apps must update before they pull or write workouts or register for an account with them, and connected
    /// assistants write workouts only while the active writer speaks it.
    /// </summary>
    public const int WorkoutHeartRateVersion = 14;

    /// <summary>
    /// Lowest protocol that knows the energy of a training unit with its method and algorithm (#820); older apps must
    /// update before they pull or write workouts or cardio sessions or register for an account with them, and connected
    /// assistants write workouts only while the active writer speaks it.
    /// </summary>
    public const int UnitEnergyVersion = 15;
    /// <summary>
    /// Lowest protocol that knows the activity adjustment switch of a nutrition target version (#819). No resource type
    /// needs it, because older apps omit the field and keep the stored value; connected assistants switch it on only
    /// while the active writer speaks it.
    /// </summary>
    public const int ActivityAdjustmentVersion = 16;

    /// <summary>
    /// Lowest protocol that knows cardio sessions logged by a connected assistant (source <c>manual</c>) and their
    /// average heart rate (#834); older apps must update before they pull or write cardio sessions or register for an
    /// account with them, and connected assistants log cardio sessions only while the active writer speaks it.
    /// </summary>
    public const int ManualCardioVersion = 17;

    /// <summary>
    /// Lowest protocol that knows outdoor cardio with GPS (#823): the activity types hiking and outdoor cycling, the
    /// track flag, elevation, splits and best efforts. Older apps must update before they pull or write cardio
    /// sessions or register for an account with them.
    /// </summary>
    public const int OutdoorCardioVersion = 18;

    /// <summary>
    /// Lowest protocol that knows cardio interval templates (#837); older apps must update before they pull or write them
    /// or register for an account with them, and connected assistants write them only while the active writer speaks it.
    /// </summary>
    public const int CardioTemplatesVersion = 19;

    /// <summary>
    /// Lowest protocol that knows the treadmill (#937): the activity type <c>Treadmill</c> in cardio sessions and in the
    /// cardio blocks of training plans and workouts, and the average incline of a cardio session. Older apps must update
    /// before they pull or write cardio sessions, training plans or workouts or register for an account with them.
    /// </summary>
    public const int TreadmillVersion = 20;

    /// <summary>
    /// Lowest protocol that knows the daily recovery values from Apple Health (#1187); older apps must update before they
    /// pull or write them or register for an account with them.
    /// </summary>
    public const int DailyRecoveryVersion = 21;

    /// <summary>
    /// Lowest protocol that knows exercises measured in time or distance (#1189): the exercise types <c>duration</c>,
    /// <c>durationLoaded</c> and <c>carry</c> and the duration and distance of a set. Older apps must update before they
    /// pull or write workouts or own exercises or register for an account with them, and connected assistants write both
    /// only while the active writer speaks it. The exercise catalog lists the former types for older apps.
    /// </summary>
    public const int TimedSetsVersion = 22;

    /// <summary>
    /// Lowest protocol that knows the breaks and earlier weekly goals of a training schedule (#1192). Older apps must
    /// update before they pull or write the schedule or register for an account with one, because they would drop both
    /// when saving it; connected assistants write the schedule only while the active writer speaks it.
    /// </summary>
    public const int TrainingBreaksVersion = 23;

    /// <summary>
    /// Lowest protocol that knows the body measurements (#1191); older apps must update before they pull or write them or
    /// register for an account with them, and connected assistants write them only while the active writer speaks it.
    /// </summary>
    public const int BodyMeasurementsVersion = 24;

    /// <summary>
    /// Protocol of a pull without <c>protocolVersion</c>. Apps before protocol 4 do not send it and expect
    /// version 3 in the response.
    /// </summary>
    public const int UnversionedPullVersion = 3;

    /// <summary>Lowest protocol that may send training payloads (rebuilt workout, plan and exercise contract).</summary>
    public const int TrainingContractVersion = 3;

    /// <summary>Lowest protocol that may send or receive custom exercises (without exercise categories).</summary>
    public const int CategoriesRemovedVersion = 5;

    /// <summary>
    /// Lowest protocol whose clients must send <c>X-Gainer-Account-Id</c> on pulls, mutations and
    /// client registration. Every app build sends it on all of these calls.
    /// </summary>
    public const int AccountHeaderRequiredVersion = 4;
    public const int MaximumResourcesPerMutation = 100;
    public const int MaximumBatchesPerPull = 200;
}

public sealed record ResourceVersionRequest
{
    public ResourceVersionRequest(string resourceType, Guid resourceId, long baseVersion)
    {
        ResourceType = resourceType;
        ResourceId = resourceId;
        BaseVersion = baseVersion;
    }

    [Required, StringLength(64, MinimumLength = 1)]
    public string ResourceType { get; init; }

    public Guid ResourceId { get; init; }

    public long BaseVersion { get; init; }
}

public sealed record PushMutationRequest
{
    public PushMutationRequest(
        int protocolVersion,
        Guid clientId,
        long clientSequence,
        string operation,
        IReadOnlyList<ResourceVersionRequest> resources,
        Guid? dependsOnMutationId,
        JsonElement payload)
    {
        ProtocolVersion = protocolVersion;
        ClientId = clientId;
        ClientSequence = clientSequence;
        Operation = operation;
        Resources = resources;
        DependsOnMutationId = dependsOnMutationId;
        Payload = payload;
    }

    public int ProtocolVersion { get; init; }

    public Guid ClientId { get; init; }

    public long ClientSequence { get; init; }

    [Required, StringLength(64, MinimumLength = 1)]
    public string Operation { get; init; }

    [Required, MinLength(1), MaxLength(SyncProtocol.MaximumResourcesPerMutation)]
    public IReadOnlyList<ResourceVersionRequest> Resources { get; init; }

    public Guid? DependsOnMutationId { get; init; }

    public JsonElement Payload { get; init; }
}

public sealed record SyncResourceResult(
    string ResourceType,
    Guid ResourceId,
    long Version,
    JsonElement? Snapshot,
    bool IsTombstone);

public sealed record PushMutationResponse(
    Guid MutationId,
    bool Replayed,
    long Revision,
    IReadOnlyList<SyncResourceResult> Resources);

public sealed record SyncConflictResponse(
    string Code,
    string Message,
    IReadOnlyList<SyncResourceResult> CurrentResources);

public sealed record SyncChangeResponse(
    string ResourceType,
    Guid ResourceId,
    long Version,
    bool IsTombstone,
    JsonElement? Snapshot);

public sealed record SyncChangeBatchResponse(
    Guid BatchId,
    long Revision,
    Guid? OriginMutationId,
    IReadOnlyList<SyncChangeResponse> Changes);

public sealed record PullChangesResponse(
    int ProtocolVersion,
    long NextCursor,
    bool HasMore,
    IReadOnlyList<SyncChangeBatchResponse> Batches);

public sealed record RegisterSyncClientRequest
{
    public RegisterSyncClientRequest(
        Guid clientId,
        string displayName,
        int protocolVersion,
        bool takeOverWriting)
    {
        ClientId = clientId;
        DisplayName = displayName;
        ProtocolVersion = protocolVersion;
        TakeOverWriting = takeOverWriting;
    }

    public Guid ClientId { get; init; }

    [Required, StringLength(100, MinimumLength = 1)]
    public string DisplayName { get; init; }

    public int ProtocolVersion { get; init; }

    public bool TakeOverWriting { get; init; }
}

public sealed record SyncClientResponse(
    Guid ClientId,
    string DisplayName,
    int ProtocolVersion,
    bool IsActiveWriter,
    DateTime RegisteredAtUtc,
    DateTime LastSeenAtUtc);

public sealed record BeginSyncHandoverRequest(
    Guid RequestId,
    Guid SourceClientId,
    long ExpectedRevision);

public sealed record BeginSyncHandoverResponse(
    Guid HandoverId,
    string OneTimeCode,
    long FrozenRevision,
    DateTime ExpiresAtUtc);

public sealed record CompleteSyncHandoverRequest(
    [Required, StringLength(128, MinimumLength = 1)] string OneTimeCode,
    Guid TargetClientId,
    long CaughtUpRevision);

public sealed record CompleteSyncHandoverResponse(
    Guid HandoverId,
    Guid TargetClientId,
    long FrozenRevision,
    bool IsActiveWriter,
    DateTime CompletedAtUtc);

public sealed record CancelSyncHandoverRequest(Guid SourceClientId);
