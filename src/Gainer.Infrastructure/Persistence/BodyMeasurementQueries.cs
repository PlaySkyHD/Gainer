using Gainer.Core.BodyTracking;
using Microsoft.EntityFrameworkCore;

namespace Gainer.Infrastructure.Persistence;

/// <summary>The global query filter limits every read to the signed-in user.</summary>
public sealed class BodyMeasurementQueries(AppDbContext context) : IBodyMeasurementQueries
{
    public async Task<IReadOnlyList<BodyMeasurementDaySnapshot>> GetDaysAsync(
        DateOnly from,
        DateOnly through,
        CancellationToken cancellationToken = default)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(through, from);
        List<BodyMeasurementDay> days = await context.BodyMeasurementDays.AsNoTracking()
            .Where(item => item.LocalDate >= from && item.LocalDate <= through)
            .OrderBy(item => item.LocalDate)
            .ToListAsync(cancellationToken);
        return [.. days.Select(Snapshot)];
    }

    internal static BodyMeasurementDaySnapshot Snapshot(BodyMeasurementDay day) =>
        new(day.Id, day.LocalDate, day.WaistCm, day.HipCm, day.ChestCm, day.UpperArmLeftCm, day.UpperArmRightCm,
            day.ThighLeftCm, day.ThighRightCm, day.CreatedAtUtc, day.UpdatedAtUtc, day.Version);
}
