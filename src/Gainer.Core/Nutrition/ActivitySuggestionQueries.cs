namespace Gainer.Core.Nutrition;

public interface IActivitySuggestionQueries
{
    /// <summary>
    /// <see cref="ActivitySuggestions"/> from the check-ins, finished workouts and cardio sessions of the signed-in
    /// user. Workouts and cardio sessions belong to the local day on which they started in
    /// <paramref name="timeZone"/>.
    /// </summary>
    Task<ActivitySuggestion> GetAsync(
        DateOnly onDate,
        TimeZoneInfo timeZone,
        CancellationToken cancellationToken = default);
}
