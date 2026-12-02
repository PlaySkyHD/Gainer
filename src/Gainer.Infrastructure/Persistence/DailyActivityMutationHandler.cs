using Gainer.Core.BodyTracking;
using Gainer.Core.Mutations;
using Gainer.Core.Security;
using Microsoft.EntityFrameworkCore;
using Npgsql;

namespace Gainer.Infrastructure.Persistence;

/// <summary>
/// Sets the activity totals of one local day. A missing day is created from base version 0; a day is never deleted,
/// a day without any value stays a stored state.
/// </summary>
public sealed class DailyActivityMutationHandler(
    AppDbContext context,
    IUserContext userContext,
    TimeProvider timeProvider,
    IChangeCollector? changeCollector = null) : IDailyActivityMutationHandler
{
    public async Task<DailyActivityDaySnapshot> SetAsync(
        SetDailyActivityMutation mutation,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(mutation);
        _ = userContext.UserId ?? throw new UnauthorizedAccessException("An authenticated user is required.");
        DailyActivityDay? day = await context.DailyActivityDays
            .SingleOrDefaultAsync(item => item.Id == mutation.DailyActivityDayId, cancellationToken);
        DateTime utcNow = timeProvider.GetUtcNow().UtcDateTime;
        if (day is null)
        {
            if (mutation.BaseVersion != 0) throw new DailyActivityNotFoundException();
            if (await context.DailyActivityDays.AnyAsync(item => item.LocalDate == mutation.LocalDate, cancellationToken))
            {
                throw new DailyActivityDayExistsException();
            }
            day = new DailyActivityDay
            {
                Id = mutation.DailyActivityDayId,
                LocalDate = mutation.LocalDate,
                Steps = mutation.Steps,
                ActiveEnergyKcal = mutation.ActiveEnergyKcal,
                CreatedAtUtc = utcNow,
                UpdatedAtUtc = utcNow,
                Version = 1,
            };
            context.DailyActivityDays.Add(day);
        }
        else
        {
            // The id belongs to one local date; another date is a malformed request, not a stale version.
            if (day.LocalDate != mutation.LocalDate)
            {
                throw new DailyActivityValidationException(new Dictionary<string, string>(StringComparer.Ordinal)
                {
                    [nameof(mutation.LocalDate)] = "The daily activity day belongs to another local date.",
                });
            }
            if (day.Version != mutation.BaseVersion)
            {
                throw new DailyActivityConflictException("The daily activity changed since the supplied base version.");
            }
            day.Steps = mutation.Steps;
            day.ActiveEnergyKcal = mutation.ActiveEnergyKcal;
            day.UpdatedAtUtc = utcNow;
            day.Version++;
        }

        try
        {
            await context.SaveChangesAsync(cancellationToken);
        }
        catch (DbUpdateConcurrencyException)
        {
            throw new DailyActivityConflictException("The daily activity changed concurrently.");
        }
        catch (DbUpdateException exception) when (exception.InnerException is PostgresException { SqlState: PostgresErrorCodes.UniqueViolation })
        {
            // A concurrent insert under another id won the date; not a stale version (sync.instructions.md).
            throw new DailyActivityDayExistsException();
        }

        DailyActivityDaySnapshot snapshot = Snapshot(day);
        changeCollector?.CaptureUpsert(snapshot);
        return snapshot;
    }

    internal static DailyActivityDaySnapshot Snapshot(DailyActivityDay day) =>
        new(day.Id, day.LocalDate, day.Steps, day.ActiveEnergyKcal, day.CreatedAtUtc, day.UpdatedAtUtc, day.Version);
}
