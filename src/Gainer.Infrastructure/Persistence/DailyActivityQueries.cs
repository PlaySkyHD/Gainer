using Gainer.Core.BodyTracking;
using Microsoft.EntityFrameworkCore;

namespace Gainer.Infrastructure.Persistence;

/// <summary>The global query filter limits every read to the signed-in user.</summary>
public sealed class DailyActivityQueries(AppDbContext context) : IDailyActivityQueries
{
    public async Task<IReadOnlyList<DailyActivityDaySnapshot>> GetDaysAsync(
        DateOnly from,
        DateOnly through,
        CancellationToken cancellationToken = default)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(through, from);
        List<DailyActivityDay> days = await context.DailyActivityDays.AsNoTracking()
            .Where(item => item.LocalDate >= from && item.LocalDate <= through)
            .OrderBy(item => item.LocalDate)
            .ToListAsync(cancellationToken);
        return days.Select(DailyActivityMutationHandler.Snapshot).ToList();
    }
}
