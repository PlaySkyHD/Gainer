using Gainer.Core.Security;

namespace Gainer.Core.Training;

/// <summary>Known cardio activity types; stored as the exact string values below.</summary>
public static class CardioActivityTypes
{
    public const string IndoorCycling = "IndoorCycling";
    public const string Running = "Running";
    public const string Walking = "Walking";
    public const string Hiking = "Hiking";
    public const string OutdoorCycling = "OutdoorCycling";
    public const string Rowing = "Rowing";
    public const string Elliptical = "Elliptical";
    public const string SkiErgometer = "SkiErgometer";
    public const string StairStepper = "StairStepper";
    public const string Treadmill = "Treadmill";

    private static readonly Dictionary<string, CardioActivityKind> Kinds = new(StringComparer.Ordinal)
    {
        [IndoorCycling] = new("Rad-Ergometer", ShowsPower: true, Stationary: true, Gps: false),
        [Running] = new("Laufen", ShowsPower: false, Stationary: false, Gps: true),
        [Walking] = new("Gehen", ShowsPower: false, Stationary: false, Gps: true),
        [Hiking] = new("Wandern", ShowsPower: false, Stationary: false, Gps: true),
        [OutdoorCycling] = new("Rad draußen", ShowsPower: false, Stationary: false, Gps: true),
        [Rowing] = new("Rudergerät", ShowsPower: true, Stationary: true, Gps: false),
        [Elliptical] = new("Crosstrainer", ShowsPower: false, Stationary: true, Gps: false),
        [SkiErgometer] = new("Ski-Ergometer", ShowsPower: true, Stationary: true, Gps: false),
        [StairStepper] = new("Stepper", ShowsPower: false, Stationary: true, Gps: false),
        [Treadmill] = new("Laufband", ShowsPower: false, Stationary: true, Gps: false),
    };

    private static readonly int[] RunningBestEffortDistances = [1_000, 5_000, 10_000, 21_097, 42_195];
    private static readonly int[] CyclingBestEffortDistances = [10_000, 20_000, 40_000];

    public static IReadOnlyList<string> Known { get; } =
        [IndoorCycling, Running, Walking, Hiking, OutdoorCycling, Rowing, Elliptical, SkiErgometer, StairStepper, Treadmill];

    public static bool IsKnown(string? value) => value is not null && Kinds.ContainsKey(value);

    /// <summary>German display name; the wire name itself for an unknown type.</summary>
    public static string Label(string activityType) =>
        Kinds.TryGetValue(activityType, out CardioActivityKind? kind) ? kind.DisplayName : activityType;

    /// <summary>True when the device shows power, so an average power may be stored.</summary>
    public static bool HasPower(string activityType) =>
        Kinds.TryGetValue(activityType, out CardioActivityKind? kind) && kind.ShowsPower;

    /// <summary>True when an average incline may be stored (treadmill only).</summary>
    public static bool HasIncline(string activityType) => activityType == Treadmill;

    /// <summary>True for stationary machines (indoor workout in Apple Health, trainer activity in Strava).</summary>
    public static bool IsIndoor(string activityType) =>
        Kinds.TryGetValue(activityType, out CardioActivityKind? kind) && kind.Stationary;

    /// <summary>True for activity types that may record a GPS track (running, walking, hiking, outdoor cycling).</summary>
    public static bool SupportsGps(string activityType) =>
        Kinds.TryGetValue(activityType, out CardioActivityKind? kind) && kind.Gps;

    /// <summary>
    /// Distances in metres for which a session with a GPS track keeps its best efforts: running 1 km to the marathon,
    /// outdoor cycling 10, 20 and 40 km, none for the others (port of <c>GpsTrackAnalysis.bestEffortDistances</c>).
    /// </summary>
    public static IReadOnlyList<int> BestEffortDistances(string activityType) => activityType switch
    {
        Running => RunningBestEffortDistances,
        OutdoorCycling => CyclingBestEffortDistances,
        _ => [],
    };

    private sealed record CardioActivityKind(string DisplayName, bool ShowsPower, bool Stationary, bool Gps);
}

/// <summary>Where a cardio session came from; null means it was recorded in Gainer.</summary>
public static class CardioSessionSources
{
    /// <summary>Imported from Apple Health (for example a watch workout); the watch already sends it to Strava.</summary>
    public const string HealthKit = "healthKit";

    /// <summary>
    /// Logged afterwards by a connected assistant (MCP tool <c>log_cardio_session</c>); the source name is the connected
    /// app. Neither exported automatically to Apple Health nor to Strava.
    /// </summary>
    public const string Manual = "manual";

    public const int MaximumSourceLength = 32;
    public const int MaximumSourceNameLength = 100;

    public static IReadOnlyList<string> Known { get; } = [HealthKit, Manual];

    public static bool IsKnown(string? value) => value is not null && Known.Contains(value, StringComparer.Ordinal);
}

/// <summary>One recorded cardio session with a heart rate time series.</summary>
public sealed class CardioSession : UserOwnedEntity
{
    public Guid Id { get; init; }
    public string ActivityType { get; set; } = CardioActivityTypes.IndoorCycling;
    public DateTime StartedAtUtc { get; set; }
    public DateTime EndedAtUtc { get; set; }
    public int? TargetZoneLowBpm { get; set; }
    public int? TargetZoneHighBpm { get; set; }
    public int SampleIntervalSeconds { get; set; }

    /// <summary>One value per sample interval; 0 means no signal.</summary>
    public int[] HeartRateBpm { get; set; } = [];
    public int[] RrIntervalsMs { get; set; } = [];
    public string? SensorName { get; set; }
    public decimal? DistanceKm { get; set; }
    public decimal? AveragePowerWatts { get; set; }

    /// <summary>Average treadmill incline in percent (0 to 30, one decimal); only for <see cref="CardioActivityTypes.Treadmill"/>.</summary>
    public decimal? InclinePercent { get; set; }
    public decimal? EnergyKcal { get; set; }

    /// <summary>
    /// Average heart rate given without a series, e.g. when the session was logged afterwards. Readers use it only when
    /// <see cref="HeartRateBpm"/> holds no signal.
    /// </summary>
    public int? AverageHeartRateBpm { get; set; }

    /// <summary>One of <see cref="UnitEnergyMethods.Known"/>; null exactly when <see cref="EnergyKcal"/> is null.</summary>
    public string? EnergyMethod { get; set; }

    /// <summary>Version of the estimate (<see cref="UnitEnergy.AlgorithmVersion"/>); null unless estimated.</summary>
    public string? EnergyAlgorithm { get; set; }
    public string? Notes { get; set; }
    public int? RecoveryStartBpm { get; set; }
    public int? RecoveryEndBpm { get; set; }
    public string? TemplateName { get; set; }

    /// <summary>Planned phases of a guided session; stored as jsonb. Null when the session was free.</summary>
    public IReadOnlyList<CardioPhaseValues>? Phases { get; set; }

    /// <summary>Finished pauses in seconds from the start; stored as jsonb. Null when the session had no pause.</summary>
    public IReadOnlyList<CardioPauseValues>? Pauses { get; set; }

    /// <summary>
    /// Null when recorded in Gainer; <see cref="CardioSessionSources.HealthKit"/> when imported from Apple Health;
    /// <see cref="CardioSessionSources.Manual"/> when logged afterwards by an assistant.
    /// </summary>
    public string? Source { get; set; }

    /// <summary>
    /// Name of the app or device that recorded an imported session, e.g. "Apple Watch" or "Garmin Connect", or of the
    /// connected app that logged it.
    /// </summary>
    public string? SourceName { get; set; }

    /// <summary>
    /// True when the phone recorded a GPS track for the session; the track itself lives in <see cref="CardioTrack"/>
    /// and may arrive later. Fixed after the first save, like the other track fields below.
    /// </summary>
    public bool TrackRecorded { get; set; }

    /// <summary>Climb and descent of the GPS track in whole metres; null without altitudes or without a track.</summary>
    public int? ElevationGainM { get; set; }
    public int? ElevationLossM { get; set; }

    /// <summary>Kilometre splits of the GPS track plus the rest; stored as jsonb. Null without a track.</summary>
    public IReadOnlyList<CardioSplitValues>? Splits { get; set; }

    /// <summary>Fastest stretches of the standard distances of the activity type; stored as jsonb. Null without any.</summary>
    public IReadOnlyList<CardioBestEffortValues>? BestEfforts { get; set; }

    /// <summary>
    /// Cardio block of a workout or plan the session was started from (#1186); null for any other session. A weak
    /// reference, fixed after the first save.
    /// </summary>
    public Guid? CardioBlockId { get; set; }

    /// <summary>
    /// Plan without exercises whose last open cardio block this session completed on its local day; the training
    /// schedule counts the plan as done. Weak and fixed like <see cref="CardioBlockId"/>.
    /// </summary>
    public Guid? CompletedPlanId { get; set; }
    public DateTime CreatedAtUtc { get; init; }
    public DateTime UpdatedAtUtc { get; set; }
    public long Version { get; set; }
}
