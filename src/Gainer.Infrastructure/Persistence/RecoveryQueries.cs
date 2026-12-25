using System.Data;
using Gainer.Core.Insights;
using Microsoft.EntityFrameworkCore;

namespace Gainer.Infrastructure.Persistence;

/// <summary>The global query filter limits every read to the signed-in user.</summary>
public sealed class RecoveryQueries(AppDbContext context) : IRecoveryQueries
{
    public async Task<IReadOnlyList<RecoveryAssessment>> GetAssessmentsAsync(
        DateOnly from,
        DateOnly through,
        CancellationToken cancellationToken = default)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(through, from);
        await using var transaction = await context.Database.BeginTransactionAsync(IsolationLevel.RepeatableRead, cancellationToken);
        IReadOnlyList<RecoveryDayValues> days = await ReadDaysAsync(context, from, through, cancellationToken);
        await transaction.CommitAsync(cancellationToken);
        return Enumerable.Range(0, through.DayNumber - from.DayNumber + 1)
            .Select(offset => RecoveryBaseline.Assess(days, from.AddDays(offset)))
            .ToList();
    }

    /// <summary>
    /// Values that count per day, from the comparison window before <paramref name="from"/> on. The sleep of a check-in
    /// wins over Apple Health; its resting heart rate and HRV stay out. The caller owns the transaction.
    /// </summary>
    internal static async Task<IReadOnlyList<RecoveryDayValues>> ReadDaysAsync(
        AppDbContext context,
        DateOnly from,
        DateOnly through,
        CancellationToken cancellationToken)
    {
        DateOnly start = from.AddDays(-RecoveryBaseline.WindowDays);
        Dictionary<DateOnly, int> entered = await context.DailyCheckIns.AsNoTracking()
            .Where(item => item.LocalDate >= start && item.LocalDate <= through && item.SleepMinutes != null)
            .ToDictionaryAsync(item => item.LocalDate, item => item.SleepMinutes!.Value, cancellationToken);
        List<RecoveryDayValues> fromAppleHealth = await context.DailyRecoveryDays.AsNoTracking()
            .Where(item => item.LocalDate >= start && item.LocalDate <= through)
            .Select(item => new RecoveryDayValues(
                item.LocalDate, item.SleepMinutes, item.RestingHeartRateBpm, item.HrvSdnnMs))
            .ToListAsync(cancellationToken);
        return RecoveryBaseline.Days(entered, fromAppleHealth);
    }
}
