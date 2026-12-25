namespace Gainer.Core.Training;

/// <summary>
/// The user's stored rhythm with its version. <see cref="IsDeleted"/> marks the tombstone of a deleted rhythm, which the
/// app saves again under the same ID with the tombstone version as base version.
/// </summary>
public sealed record StoredTrainingSchedule(TrainingScheduleSnapshot Schedule, bool IsDeleted);

/// <summary>Loads the user's training rhythm, plans and workouts for <see cref="TrainingScheduleProjection"/>.</summary>
public interface ITrainingScheduleQueries
{
    /// <summary>
    /// Projection of the user's rhythm (none when no live rhythm exists) with all plans, archived ones included, and
    /// the finished strength workouts started on the local days <paramref name="from"/> through
    /// <paramref name="through"/> in <paramref name="timeZone"/>. Days outside that range know no workouts, except for a
    /// sequence: it also gets the latest finished workout from a plan of its list, however old, and the finished workouts
    /// from Monday of the week of <paramref name="today"/> through today, for the plan due next and the weekly goal.
    /// </summary>
    Task<TrainingScheduleProjection> ProjectionAsync(
        DateOnly from,
        DateOnly through,
        DateOnly today,
        TimeZoneInfo timeZone,
        CancellationToken cancellationToken = default);

    /// <summary>
    /// The streak of reached weekly goals up to and including the week starting on Monday <paramref name="week"/>, from
    /// all finished strength workouts of the user and the goals and breaks of <paramref name="schedule"/>.
    /// </summary>
    Task<WeekStreakResult> WeekStreakAsync(
        ScheduleProjectionInput? schedule,
        DateOnly week,
        DateOnly today,
        TimeZoneInfo timeZone,
        CancellationToken cancellationToken = default);

    /// <summary>
    /// The live rhythm with slots, shifts and exceptions; without one the most recent tombstone; null when the user never
    /// had a rhythm. Runs inside an ambient transaction, so a connector write reads the locked state.
    /// </summary>
    Task<StoredTrainingSchedule?> GetStoredAsync(CancellationToken cancellationToken = default);
}
