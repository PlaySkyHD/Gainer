using Gainer.Core.Security;

namespace Gainer.Core.Training;

/// <summary>Known cardio activity types; stored as the exact string values below.</summary>
public static class CardioActivityTypes
{
    public const string IndoorCycling = "IndoorCycling";
    public const string Running = "Running";
    public const string Walking = "Walking";
    public const string Rowing = "Rowing";
    public const string Elliptical = "Elliptical";
    public const string SkiErgometer = "SkiErgometer";
    public const string StairStepper = "StairStepper";

    private static readonly Dictionary<string, CardioActivityKind> Kinds = new(StringComparer.Ordinal)
    {
        [IndoorCycling] = new("Rad-Ergometer", ShowsPower: true, Stationary: true),
        [Running] = new("Laufen", ShowsPower: false, Stationary: false),
        [Walking] = new("Gehen", ShowsPower: false, Stationary: false),
        [Rowing] = new("Rudergerät", ShowsPower: true, Stationary: true),
        [Elliptical] = new("Crosstrainer", ShowsPower: false, Stationary: true),
        [SkiErgometer] = new("Ski-Ergometer", ShowsPower: true, Stationary: true),
        [StairStepper] = new("Stepper", ShowsPower: false, Stationary: true),
    };

    public static IReadOnlyList<string> Known { get; } =
        [IndoorCycling, Running, Walking, Rowing, Elliptical, SkiErgometer, StairStepper];

    public static bool IsKnown(string? value) => value is not null && Kinds.ContainsKey(value);

    /// <summary>German display name; the wire name itself for an unknown type.</summary>
    public static string Label(string activityType) =>
        Kinds.TryGetValue(activityType, out CardioActivityKind? kind) ? kind.DisplayName : activityType;

    /// <summary>True when the device shows power, so an average power may be stored.</summary>
    public static bool HasPower(string activityType) =>
        Kinds.TryGetValue(activityType, out CardioActivityKind? kind) && kind.ShowsPower;

    /// <summary>True for stationary machines (indoor workout in Apple Health, trainer activity in Strava).</summary>
    public static bool IsIndoor(string activityType) =>
        Kinds.TryGetValue(activityType, out CardioActivityKind? kind) && kind.Stationary;

    private sealed record CardioActivityKind(string DisplayName, bool ShowsPower, bool Stationary);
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
    public DateTime CreatedAtUtc { get; init; }
    public DateTime UpdatedAtUtc { get; set; }
    public long Version { get; set; }
}
