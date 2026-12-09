using Gainer.Core.Insights;
using Gainer.Core.Nutrition;
using Gainer.Core.Training;
using Microsoft.EntityFrameworkCore;

namespace Gainer.Infrastructure.Persistence;

/// <summary>The global query filter limits every read to the signed-in user.</summary>
public sealed class ActivitySuggestionQueries(AppDbContext context) : IActivitySuggestionQueries
{
    public async Task<ActivitySuggestion> GetAsync(
        DateOnly onDate,
        TimeZoneInfo timeZone,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(timeZone);
        DateOnly from = ActivitySuggestions.WindowStart(onDate);
        List<ActivityStepDay> stepDays = await context.DailyCheckIns.AsNoTracking()
            .Where(item => item.LocalDate >= from && item.LocalDate < onDate && item.Steps != null)
            .Select(item => new ActivityStepDay(item.LocalDate, item.Steps))
            .ToListAsync(cancellationToken);
        // Apple Health steps arrive per day, also on days without a weighed check-in. A day with both a check-in and
        // an activity row counts once: the suggestion takes the highest steps of a day. Active energy stays unused.
        stepDays.AddRange(await context.DailyActivityDays.AsNoTracking()
            .Where(item => item.LocalDate >= from && item.LocalDate < onDate && item.Steps != null)
            .Select(item => new ActivityStepDay(item.LocalDate, item.Steps))
            .ToListAsync(cancellationToken));

        DateTime fromUtc = LocalDays.StartOfDayUtc(from, timeZone);
        DateTime beforeUtc = LocalDays.StartOfDayUtc(onDate, timeZone);
        var workouts = await context.Workouts.AsNoTracking()
            .Where(item => item.EndedAtUtc != null && item.DeletedAtUtc == null)
            .Where(item => item.StartedAtUtc >= fromUtc && item.StartedAtUtc < beforeUtc)
            .Select(item => new { item.StartedAtUtc, item.EndedAtUtc })
            .ToListAsync(cancellationToken);
        var cardio = await context.CardioSessions.AsNoTracking()
            .Where(item => item.StartedAtUtc >= fromUtc && item.StartedAtUtc < beforeUtc)
            .Select(item => new { item.ActivityType, item.StartedAtUtc, item.EndedAtUtc, item.Pauses })
            .ToListAsync(cancellationToken);

        RecordedActivity Recorded(string kind, DateTime startedAtUtc, DateTime? endedAtUtc, long pausedSeconds = 0) =>
            new(kind, startedAtUtc, endedAtUtc, LocalDays.DateOf(startedAtUtc, timeZone), pausedSeconds);
        IEnumerable<RecordedActivity> activities = workouts
            .Select(item => Recorded(EnergyActivityKinds.Strength, item.StartedAtUtc, item.EndedAtUtc))
            .Concat(cardio.Select(item => Recorded(
                item.ActivityType, item.StartedAtUtc, item.EndedAtUtc, CardioPauses.TotalSeconds(item.Pauses))));
        return ActivitySuggestions.Suggest(stepDays, activities, onDate);
    }
}
