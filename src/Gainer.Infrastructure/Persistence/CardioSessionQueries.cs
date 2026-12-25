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
                item.CardioBlockId,
                item.CompletedPlanId,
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
                    item.InclinePercent,
                    item.CardioBlockId,
                    item.CompletedPlanId);
            })
            .ToList();
    }

    public async Task<IReadOnlyList<CardioBlockSession>> BlockSessionsAsync(
        DateOnly day,
        TimeZoneInfo timeZone,
        IReadOnlyCollection<Guid> blockIds,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(timeZone);
        ArgumentNullException.ThrowIfNull(blockIds);
        DateTime fromUtc = LocalDays.StartOfDayUtc(day, timeZone);
        DateTime beforeUtc = LocalDays.StartOfDayUtc(day.AddDays(1), timeZone);
        var sessions = await context.CardioSessions.AsNoTracking()
            .Where(item => (item.StartedAtUtc >= fromUtc && item.StartedAtUtc < beforeUtc) ||
                (item.CardioBlockId != null && blockIds.Contains(item.CardioBlockId.Value)))
            .Select(item => new { item.Id, item.ActivityType, item.StartedAtUtc, item.CardioBlockId })
            .ToListAsync(cancellationToken);
        return [.. sessions.Select(item => new CardioBlockSession(
            item.Id, item.ActivityType, item.StartedAtUtc, LocalDays.DateOf(item.StartedAtUtc, timeZone), item.CardioBlockId))];
    }

    public async Task<IReadOnlyList<CardioPeriod>> PeriodsAsync(
        DateTime fromUtc,
        DateTime toUtc,
        CancellationToken cancellationToken = default) =>
        await context.CardioSessions.AsNoTracking()
            .Where(item => item.StartedAtUtc < toUtc && item.EndedAtUtc > fromUtc)
            .Select(item => new CardioPeriod(item.StartedAtUtc, item.EndedAtUtc, item.Pauses))
            .ToListAsync(cancellationToken);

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
