using Gainer.Core.Security;

namespace Gainer.Core.Training;

/// <summary>
/// Date-bound training rhythm of a user; at most one live schedule exists per user. A deleted schedule stays as a
/// tombstone row without children so that saving the same id from its tombstone version can recreate it.
/// </summary>
public sealed class TrainingSchedule : UserOwnedEntity
{
    public Guid Id { get; init; }
    public TrainingScheduleMode Mode { get; set; }

    /// <summary>Cycle only: the day on which slot 0 lies before any shift; null for weekly schedules.</summary>
    public DateOnly? AnchorDate { get; set; }

    /// <summary>Day of the last change to mode or slots; nothing is planned before it.</summary>
    public DateOnly ValidFrom { get; set; }

    /// <summary>Sequence only: plan chosen as next ("Überspringen", "Als Nächstes festlegen"); set with <see cref="NextSetAtUtc"/>.</summary>
    public Guid? NextPlanId { get; set; }

    /// <summary>Sequence only: when <see cref="NextPlanId"/> was chosen; a later finished workout from the list replaces it.</summary>
    public DateTime? NextSetAtUtc { get; set; }

    /// <summary>Sequence only: training days per week, 1 to 7; null without a goal.</summary>
    public int? WeeklyGoal { get; set; }
    public DateTime CreatedAtUtc { get; init; }
    public DateTime UpdatedAtUtc { get; set; }
    public long Version { get; set; }
    public DateTime? DeletedAtUtc { get; set; }
}

/// <summary>One day of the rhythm; a missing plan is a rest day. Weekly position 0 is Monday; in a sequence the order.</summary>
public sealed class TrainingScheduleSlot : UserOwnedEntity
{
    public Guid Id { get; init; }
    public Guid ScheduleId { get; init; }
    public int Position { get; init; }
    public Guid? PlanId { get; init; }
}

/// <summary>Cycle only: from <see cref="FromDate"/> on, the whole rhythm lies <see cref="Days"/> days later.</summary>
public sealed class TrainingScheduleShift : UserOwnedEntity
{
    public Guid Id { get; init; }
    public Guid ScheduleId { get; init; }
    public int Position { get; init; }
    public DateOnly FromDate { get; init; }
    public int Days { get; init; }
}

/// <summary>Moves (or, without a target date, skips) the planned workout of one plan on one day.</summary>
public sealed class TrainingScheduleDeviation : UserOwnedEntity
{
    public Guid Id { get; init; }
    public Guid ScheduleId { get; init; }
    public int Position { get; init; }
    public DateOnly Date { get; init; }
    public Guid PlanId { get; init; }
    public DateOnly? MovedToDate { get; init; }
}

/// <summary>A training break ("Pause"): a neutral period of local days, both ends included, without a reason.</summary>
public sealed class TrainingScheduleBreak : UserOwnedEntity
{
    public Guid Id { get; init; }
    public Guid ScheduleId { get; init; }
    public DateOnly FromDate { get; init; }
    public DateOnly ThroughDate { get; init; }
}

/// <summary>An earlier weekly goal with the Monday of the last week it applied to; a null goal means none applied.</summary>
public sealed class TrainingScheduleGoalPeriod : UserOwnedEntity
{
    public Guid Id { get; init; }
    public Guid ScheduleId { get; init; }
    public DateOnly ThroughWeek { get; init; }
    public int? Goal { get; init; }
}

public enum TrainingScheduleMode
{
    Cycle,
    Weekly,

    /// <summary>Ordered plans without dates: only the plan due next is derived.</summary>
    Sequence,
}

/// <summary>Maps schedule modes to their wire and storage values.</summary>
public static class TrainingScheduleModes
{
    public const string Cycle = "cycle";
    public const string Weekly = "weekly";
    public const string Sequence = "sequence";

    public static string ToWireValue(TrainingScheduleMode mode) => mode switch
    {
        TrainingScheduleMode.Cycle => Cycle,
        TrainingScheduleMode.Weekly => Weekly,
        TrainingScheduleMode.Sequence => Sequence,
        _ => throw new ArgumentOutOfRangeException(nameof(mode)),
    };

    public static bool TryParse(string? value, out TrainingScheduleMode mode)
    {
        switch (value)
        {
            case Cycle:
                mode = TrainingScheduleMode.Cycle;
                return true;
            case Weekly:
                mode = TrainingScheduleMode.Weekly;
                return true;
            case Sequence:
                mode = TrainingScheduleMode.Sequence;
                return true;
            default:
                mode = default;
                return false;
        }
    }

    public static TrainingScheduleMode Parse(string value) =>
        TryParse(value, out TrainingScheduleMode mode)
            ? mode
            : throw new ArgumentOutOfRangeException(nameof(value), value, "Unknown training schedule mode.");
}
