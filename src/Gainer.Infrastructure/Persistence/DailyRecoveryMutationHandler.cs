using Gainer.Core.BodyTracking;
using Gainer.Core.Mutations;
using Gainer.Core.Security;
using Microsoft.EntityFrameworkCore;
using Npgsql;

namespace Gainer.Infrastructure.Persistence;

/// <summary>
/// Sets the recovery values of one local day. A missing day is created from base version 0; a day is never deleted,
/// a day without any value stays a stored state.
/// </summary>
public sealed class DailyRecoveryMutationHandler(
    AppDbContext context,
    IUserContext userContext,
    TimeProvider timeProvider,
    IChangeCollector? changeCollector = null) : IDailyRecoveryMutationHandler
{
    public async Task<DailyRecoveryDaySnapshot> SetAsync(
        SetDailyRecoveryMutation mutation,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(mutation);
        _ = userContext.UserId ?? throw new UnauthorizedAccessException("An authenticated user is required.");
        DailyRecoveryDay? day = await context.DailyRecoveryDays
            .SingleOrDefaultAsync(item => item.Id == mutation.DailyRecoveryDayId, cancellationToken);
        DateTime utcNow = timeProvider.GetUtcNow().UtcDateTime;
        if (day is null)
        {
            if (mutation.BaseVersion != 0) throw new DailyRecoveryNotFoundException();
            if (await context.DailyRecoveryDays.AnyAsync(item => item.LocalDate == mutation.LocalDate, cancellationToken))
            {
                throw new DailyRecoveryDayExistsException();
            }
            day = new DailyRecoveryDay
            {
                Id = mutation.DailyRecoveryDayId,
                LocalDate = mutation.LocalDate,
                SleepMinutes = mutation.Values.SleepMinutes,
                RestingHeartRateBpm = mutation.Values.RestingHeartRateBpm,
                HrvSdnnMs = mutation.Values.HrvSdnnMs,
                CreatedAtUtc = utcNow,
                UpdatedAtUtc = utcNow,
                Version = 1,
            };
            context.DailyRecoveryDays.Add(day);
        }
        else
        {
            // The id belongs to one local date; another date is a malformed request, not a stale version.
            if (day.LocalDate != mutation.LocalDate)
            {
                throw new DailyRecoveryValidationException(new Dictionary<string, string>(StringComparer.Ordinal)
                {
                    [nameof(mutation.LocalDate)] = "The daily recovery day belongs to another local date.",
                });
            }
            if (day.Version != mutation.BaseVersion)
            {
                throw new DailyRecoveryConflictException("The daily recovery changed since the supplied base version.");
            }
            day.SleepMinutes = mutation.Values.SleepMinutes;
            day.RestingHeartRateBpm = mutation.Values.RestingHeartRateBpm;
            day.HrvSdnnMs = mutation.Values.HrvSdnnMs;
            day.UpdatedAtUtc = utcNow;
            day.Version++;
        }

        try
        {
            await context.SaveChangesAsync(cancellationToken);
        }
        catch (DbUpdateConcurrencyException)
        {
            throw new DailyRecoveryConflictException("The daily recovery changed concurrently.");
        }
        catch (DbUpdateException exception) when (exception.InnerException is PostgresException { SqlState: PostgresErrorCodes.UniqueViolation })
        {
            // A concurrent insert under another id won the date; not a stale version (sync.instructions.md).
            throw new DailyRecoveryDayExistsException();
        }

        DailyRecoveryDaySnapshot snapshot = Snapshot(day);
        changeCollector?.CaptureUpsert(snapshot);
        return snapshot;
    }

    internal static DailyRecoveryDaySnapshot Snapshot(DailyRecoveryDay day) =>
        new(day.Id, day.LocalDate, day.SleepMinutes, day.RestingHeartRateBpm, day.HrvSdnnMs,
            day.CreatedAtUtc, day.UpdatedAtUtc, day.Version);
}
