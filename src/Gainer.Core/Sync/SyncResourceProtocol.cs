using Gainer.Core.Mutations;

namespace Gainer.Core.Sync;

/// <summary>
/// Lowest sync protocol that understands each resource type. A client below that version cannot apply the
/// resource and must update before it may pull or write it. Every <see cref="ResourceKind"/> has an entry, so a new
/// type cannot reach older apps by accident; a type without an entry is treated as needing the current protocol.
/// </summary>
/// <remarks>
/// Core does not reference <c>Gainer.Contracts</c>, so the protocol numbers are repeated here. A unit test keeps
/// them equal to <c>SyncProtocol.PreviousVersion</c>, <c>TrainingContractVersion</c>, <c>CategoriesRemovedVersion</c>,
/// <c>ForeignMergeVersion</c>, <c>TrainingMergeVersion</c>, <c>UserProfileVersion</c>, <c>CardioActivityTypesVersion</c>,
/// <c>DailyActivityVersion</c>, <c>SequenceScheduleVersion</c>,
/// <c>TrainingRestSettingsVersion</c>, <c>SavedFoodsVersion</c>, <c>WorkoutHeartRateVersion</c>,
/// <c>UnitEnergyVersion</c>, <c>ActivityAdjustmentVersion</c>, <c>ManualCardioVersion</c>, <c>OutdoorCardioVersion</c>,
/// <c>CardioTemplatesVersion</c>, <c>TreadmillVersion</c>, <c>DailyRecoveryVersion</c>,
/// <c>TimedSetsVersion</c>, <c>TrainingBreaksVersion</c>, <c>BodyMeasurementsVersion</c> and <c>CurrentVersion</c>.
/// </remarks>
public static class SyncResourceProtocol
{
    /// <summary>Oldest accepted protocol: body, check-in and nutrition types.</summary>
    public const int ProtocolTwo = 2;

    /// <summary>
    /// Rebuilt training contract. Protocol-2 apps do not know training plans and expect the
    /// replaced workout and exercise payloads, whose feed history the training rebuild deleted.
    /// </summary>
    public const int ProtocolThree = 3;

    /// <summary>
    /// Water intake, plus cardio sessions, training schedules and nutrition day templates, which shipped after
    /// protocol 3 without their own version. Cardio sessions and training schedules now need a later one.
    /// </summary>
    public const int ProtocolFour = 4;

    /// <summary>
    /// Exercise categories removed: no <c>ExerciseCategory</c> resource and no <c>categoryIds</c> on custom
    /// exercises. Protocol-4 apps would still send and expect category ids, so custom exercises need this version.
    /// </summary>
    public const int ProtocolFive = 5;

    /// <summary>
    /// The app merges foreign changes (a connected assistant writing through the server) into its waiting changes.
    /// No resource type needs it; connector writes need an active writer on this version.
    /// </summary>
    public const int ProtocolSix = 6;

    /// <summary>
    /// The app also merges foreign changes of training plans, training schedules, workouts and own exercises. No
    /// resource type needs it; connector writes of these types need an active writer on this version.
    /// </summary>
    public const int ProtocolSeven = 7;

    /// <summary>
    /// The user profile (personal data such as birth date, height and sex). Protocol-7 apps do not know the resource
    /// and would stop pulling at it; connector writes of the profile need an active writer on this version.
    /// </summary>
    public const int ProtocolEight = 8;

    /// <summary>
    /// Cardio sessions of every activity type (running, rowing and more). Protocol-8 apps know only indoor cycling and
    /// fail on any other type, so cardio sessions need this version.
    /// </summary>
    public const int ProtocolNine = 9;

    /// <summary>
    /// Daily activity totals from Apple Health (steps and active energy per local day). Protocol-9 apps do not know the
    /// resource and would stop pulling at it.
    /// </summary>
    public const int ProtocolTen = 10;

    /// <summary>
    /// Training schedules in the mode <c>sequence</c> with the next plan and the weekly goal. Protocol-10 apps fail on
    /// the unknown mode, so training schedules needed this version until <see cref="ProtocolTwentyThree"/>.
    /// </summary>
    public const int ProtocolEleven = 11;

    /// <summary>
    /// The training rest settings (rest timer presets for warm-up and normal sets). Protocol-11 apps do not know the
    /// resource and would stop pulling at it; connector writes of the settings need an active writer on this version.
    /// </summary>
    public const int ProtocolTwelve = 12;

    /// <summary>
    /// Saved foods (own foods and bookmarked catalog foods). Protocol-12 apps do not know the resource and would stop
    /// pulling at it; connector writes of saved foods, and entries or meal components created from them, need an
    /// active writer on this version.
    /// </summary>
    public const int ProtocolThirteen = 13;

    /// <summary>
    /// Workouts with a heart rate series and set completion times. Protocol-13 apps would drop both when saving a
    /// workout; connector writes of workouts need an active writer on this version.
    /// </summary>
    public const int ProtocolFourteen = 14;

    /// <summary>
    /// Energy of a training unit with method and algorithm (#820). Protocol-14 apps would drop the energy of a workout
    /// and the method of a cardio session when saving them; connector writes of workouts need an active writer on this
    /// version.
    /// </summary>
    public const int ProtocolFifteen = 15;

    /// <summary>
    /// The activity adjustment switch of a nutrition target version (#819). No resource type needs it: older apps omit
    /// the field and the server keeps the stored value. Connector writes that switch it on need an active writer on
    /// this version, so no older device writes the schedule without showing it.
    /// </summary>
    public const int ProtocolSixteen = 16;

    /// <summary>
    /// Cardio sessions logged by a connected assistant (source <c>manual</c>) with an average heart rate without a series
    /// (#834). Protocol-16 apps would treat such a session as recorded in Gainer, export it to Apple Health and drop the
    /// average when saving it, so cardio sessions need this version and the MCP tool <c>log_cardio_session</c> needs an
    /// active writer on it.
    /// </summary>
    public const int ProtocolSeventeen = 17;

    /// <summary>
    /// Outdoor cardio with GPS (#823): the activity types hiking and outdoor cycling, the track flag, elevation, splits
    /// and best efforts. Protocol-17 apps fail on the new types and would drop the new fields when saving a session, so
    /// cardio sessions need this version.
    /// </summary>
    public const int ProtocolEighteen = 18;

    /// <summary>
    /// Own cardio interval templates (#837). Protocol-18 apps do not know the resource and would stop pulling at it;
    /// connector writes of templates need an active writer on this version.
    /// </summary>
    public const int ProtocolNineteen = 19;

    /// <summary>
    /// The treadmill (#937): the activity type <c>Treadmill</c> in cardio sessions and in the cardio blocks of training
    /// plans and workouts, and the average incline <c>inclinePercent</c> of a cardio session. Protocol-19 apps fail on the
    /// unknown activity type and would drop the incline when saving a session, so cardio sessions, training plans and
    /// workouts need this version.
    /// </summary>
    public const int ProtocolTwenty = 20;

    /// <summary>
    /// Daily recovery values from Apple Health (#1187): sleep, resting heart rate and HRV (SDNN) per local day.
    /// Protocol-20 apps do not know the resource and would stop pulling at it.
    /// </summary>
    public const int ProtocolTwentyOne = 21;

    /// <summary>
    /// Exercises measured in time or distance (#1189): new exercise types and the duration and distance of a set.
    /// Protocol-21 apps fail on the unknown types and would drop both values when saving a workout, so workouts and own
    /// exercises need this version.
    /// </summary>
    public const int ProtocolTwentyTwo = 22;

    /// <summary>
    /// Breaks and earlier weekly goals of a training schedule (#1192). Protocol-22 apps would drop both when saving the
    /// schedule, so training schedules need this version, and connector writes of the schedule need an active writer on it.
    /// </summary>
    public const int ProtocolTwentyThree = 23;

    /// <summary>
    /// Body measurements (#1191): circumferences per local day. Protocol-23 apps do not know the resource and would stop
    /// pulling at it; connector writes of the measurements need an active writer on this version.
    /// </summary>
    public const int ProtocolTwentyFour = 24;

    /// <summary>Newest protocol this server speaks.</summary>
    public const int CurrentVersion = ProtocolTwentyFour;

    private static readonly Dictionary<string, int> MinimumVersions = new(StringComparer.Ordinal)
    {
        [nameof(ResourceKind.BodyGoal)] = ProtocolTwo,
        [nameof(ResourceKind.DailyCheckIn)] = ProtocolTwo,
        [nameof(ResourceKind.NutritionDay)] = ProtocolTwo,
        [nameof(ResourceKind.ReusableMeal)] = ProtocolTwo,
        [nameof(ResourceKind.NutritionTargetSchedule)] = ProtocolTwo,
        [nameof(ResourceKind.CustomExercise)] = ProtocolTwentyTwo,
        [nameof(ResourceKind.TrainingPlan)] = ProtocolTwenty,
        [nameof(ResourceKind.Workout)] = ProtocolTwentyTwo,
        [nameof(ResourceKind.CardioSession)] = ProtocolTwenty,
        [nameof(ResourceKind.TrainingSchedule)] = ProtocolTwentyThree,
        [nameof(ResourceKind.NutritionDayTemplate)] = ProtocolFour,
        [nameof(ResourceKind.WaterIntakeDay)] = ProtocolFour,
        [nameof(ResourceKind.UserProfile)] = ProtocolEight,
        [nameof(ResourceKind.DailyActivityDay)] = ProtocolTen,
        [nameof(ResourceKind.TrainingRestSettings)] = ProtocolTwelve,
        [nameof(ResourceKind.SavedFood)] = ProtocolThirteen,
        [nameof(ResourceKind.CardioTemplate)] = ProtocolNineteen,
        [nameof(ResourceKind.DailyRecoveryDay)] = ProtocolTwentyOne,
        [nameof(ResourceKind.BodyMeasurementDay)] = ProtocolTwentyFour,
    };

    /// <summary>Resource types with an entry in the table.</summary>
    public static IReadOnlyCollection<string> KnownTypes => MinimumVersions.Keys;

    /// <summary>
    /// Gets the lowest protocol that understands <paramref name="resourceType"/>. Types without an entry fail closed
    /// and require <see cref="CurrentVersion"/>.
    /// </summary>
    public static int MinimumVersionFor(string resourceType) =>
        MinimumVersions.TryGetValue(resourceType, out int version) ? version : CurrentVersion;

    /// <summary>True when a client speaking <paramref name="protocolVersion"/> can apply <paramref name="resourceType"/>.</summary>
    public static bool Supports(int protocolVersion, string resourceType) =>
        protocolVersion >= MinimumVersionFor(resourceType);

    /// <summary>Resource types a client speaking <paramref name="protocolVersion"/> cannot apply.</summary>
    public static IReadOnlyList<string> TypesNewerThan(int protocolVersion) =>
        MinimumVersions.Where(item => item.Value > protocolVersion).Select(item => item.Key).ToArray();
}
