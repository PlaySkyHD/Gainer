using Gainer.Core.Insights;
using Gainer.Core.Training;
using Microsoft.EntityFrameworkCore;

namespace Gainer.Infrastructure.Persistence;

public sealed class CardioSessionQueries(AppDbContext context) : ICardioSessionQueries
{
    public async Task<IReadOnlyList<CardioSessionSummary>> ListAsync(
        DateOnly from,
        DateOnly through,
        TimeZoneInfo timeZone,
        CancellationToken cancellationToken = default)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(through, from);
        ArgumentNullException.ThrowIfNull(timeZone);
        DateTime fromUtc = LocalDays.StartOfDayUtc(from, timeZone);
        DateTime beforeUtc = LocalDays.StartOfDayUtc(through.AddDays(1), timeZone);
        // The RR intervals stay in the database; the list only needs the heart rate series.
        var sessions = await context.CardioSessions.AsNoTracking()
            .Where(item => item.StartedAtUtc >= fromUtc && item.StartedAtUtc < beforeUtc)
            .OrderByDescending(item => item.StartedAtUtc)
            .ThenByDescending(item => item.Id)
            .Select(item => new
            {
                item.Id,
                item.ActivityType,
                item.TemplateName,
                item.StartedAtUtc,
                item.EndedAtUtc,
                item.HeartRateBpm,
                item.AverageHeartRateBpm,
                item.SampleIntervalSeconds,
                item.Pauses,
                item.DistanceKm,
                item.AveragePowerWatts,
                item.EnergyKcal,
                item.EnergyMethod,
                item.Notes,
                item.Source,
                item.SourceName,
                item.TrackRecorded,
                item.ElevationGainM,
                item.InclinePercent,
            })
            .ToListAsync(cancellationToken);
        return sessions
            .Select(item =>
            {
                int[] active = CardioHeartRate.Active(item.HeartRateBpm, item.SampleIntervalSeconds, item.Pauses).ToArray();
                return new CardioSessionSummary(
                    item.Id,
                    item.ActivityType,
                    item.TemplateName,
                    item.StartedAtUtc,
                    item.EndedAtUtc,
                    CardioHeartRate.AverageOr(active, item.AverageHeartRateBpm),
                    CardioHeartRate.Maximum(active),
                    item.DistanceKm,
                    item.AveragePowerWatts,
                    item.EnergyKcal,
                    item.Notes,
                    item.Source,
                    item.SourceName,
                    item.Pauses?.ToArray() ?? [],
                    item.EnergyMethod,
                    item.TrackRecorded,
                    item.ElevationGainM,
                    item.InclinePercent);
            })
            .ToList();
    }

    public async Task<CardioSessionSnapshot?> GetAsync(Guid sessionId, CancellationToken cancellationToken = default)
    {
        CardioSession? session = await context.CardioSessions.AsNoTracking()
            .SingleOrDefaultAsync(item => item.Id == sessionId, cancellationToken);
        return session is null ? null : TrainingSnapshots.Cardio(session);
    }

    public async Task<IReadOnlyList<CardioBestEffortValues>> EarlierBestEffortsAsync(
        string activityType,
        DateTime startedBeforeUtc,
        CancellationToken cancellationToken = default)
    {
        var lists = await context.CardioSessions.AsNoTracking()
            .Where(item => item.ActivityType == activityType && item.StartedAtUtc < startedBeforeUtc && item.BestEfforts != null)
            .Select(item => item.BestEfforts)
            .ToListAsync(cancellationToken);
        return lists.SelectMany(efforts => efforts ?? []).ToList();
    }
}
