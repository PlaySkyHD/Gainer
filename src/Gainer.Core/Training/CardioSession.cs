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
        [IndoorCycling] = new("Rad-Ergometer", HasPower: true, IsIndoor: true),
        [Running] = new("Laufen", HasPower: false, IsIndoor: false),
        [Walking] = new("Gehen", HasPower: false, IsIndoor: false),
        [Rowing] = new("Rudergerät", HasPower: true, IsIndoor: true),
        [Elliptical] = new("Crosstrainer", HasPower: false, IsIndoor: true),
        [SkiErgometer] = new("Ski-Ergometer", HasPower: true, IsIndoor: true),
        [StairStepper] = new("Stepper", HasPower: false, IsIndoor: true),
    };

    public static IReadOnlyList<string> Known { get; } =
        [IndoorCycling, Running, Walking, Rowing, Elliptical, SkiErgometer, StairStepper];

    public static bool IsKnown(string? value) => value is not null && Kinds.ContainsKey(value);

    /// <summary>German display name; the wire name itself for an unknown type.</summary>
    public static string Label(string activityType) =>
        Kinds.TryGetValue(activityType, out CardioActivityKind? kind) ? kind.Label : activityType;

    /// <summary>True when the device shows power, so an average power may be stored.</summary>
    public static bool HasPower(string activityType) =>
        Kinds.TryGetValue(activityType, out CardioActivityKind? kind) && kind.HasPower;

    /// <summary>True for stationary machines (indoor workout in Apple Health, trainer activity in Strava).</summary>
    public static bool IsIndoor(string activityType) =>
        Kinds.TryGetValue(activityType, out CardioActivityKind? kind) && kind.IsIndoor;

    private sealed record CardioActivityKind(string Label, bool HasPower, bool IsIndoor);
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
    public string? Notes { get; set; }
    public int? RecoveryStartBpm { get; set; }
    public int? RecoveryEndBpm { get; set; }
    public string? TemplateName { get; set; }

    /// <summary>Planned phases of a guided session; stored as jsonb. Null when the session was free.</summary>
    public IReadOnlyList<CardioPhaseValues>? Phases { get; set; }
    public DateTime CreatedAtUtc { get; init; }
    public DateTime UpdatedAtUtc { get; set; }
    public long Version { get; set; }
}
