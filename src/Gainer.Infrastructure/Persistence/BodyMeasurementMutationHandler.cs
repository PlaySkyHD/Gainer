using Gainer.Core.BodyTracking;
using Gainer.Core.Mutations;
using Gainer.Core.Security;
using Microsoft.EntityFrameworkCore;
using Npgsql;

namespace Gainer.Infrastructure.Persistence;

/// <summary>Sets the circumferences of one local day. A missing day is created from base version 0 and never deleted.</summary>
public sealed class BodyMeasurementMutationHandler(
    AppDbContext context,
    IUserContext userContext,
    TimeProvider timeProvider,
    IChangeCollector? changeCollector = null) : IBodyMeasurementMutationHandler
{
    public async Task<BodyMeasurementDaySnapshot> SetAsync(
        SetBodyMeasurementsMutation mutation,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(mutation);
        _ = userContext.UserId ?? throw new UnauthorizedAccessException("An authenticated user is required.");
        BodyMeasurementDay? stored = await context.BodyMeasurementDays
            .SingleOrDefaultAsync(item => item.Id == mutation.BodyMeasurementDayId, cancellationToken);
        BodyMeasurementDay day = stored is null ? await AddAsync(mutation, cancellationToken) : Checked(stored, mutation);
        day.Set(mutation.Values);
        day.UpdatedAtUtc = timeProvider.GetUtcNow().UtcDateTime;
        day.Version++;

        try
        {
            await context.SaveChangesAsync(cancellationToken);
        }
        catch (DbUpdateConcurrencyException)
        {
            throw new BodyMeasurementConflictException("The body measurements changed concurrently.");
        }
        catch (DbUpdateException exception) when (exception.InnerException is PostgresException { SqlState: PostgresErrorCodes.UniqueViolation })
        {
            // A concurrent insert under another id won the date; not a stale version (sync.instructions.md).
            throw new BodyMeasurementDayExistsException();
        }

        BodyMeasurementDaySnapshot snapshot = BodyMeasurementQueries.Snapshot(day);
        changeCollector?.CaptureUpsert(snapshot);
        return snapshot;
    }

    private async Task<BodyMeasurementDay> AddAsync(
        SetBodyMeasurementsMutation mutation,
        CancellationToken cancellationToken)
    {
        if (mutation.BaseVersion != 0) throw new BodyMeasurementNotFoundException();
        if (await context.BodyMeasurementDays.AnyAsync(item => item.LocalDate == mutation.LocalDate, cancellationToken))
        {
            throw new BodyMeasurementDayExistsException();
        }

        var day = new BodyMeasurementDay
        {
            Id = mutation.BodyMeasurementDayId,
            LocalDate = mutation.LocalDate,
            CreatedAtUtc = timeProvider.GetUtcNow().UtcDateTime,
        };
        context.BodyMeasurementDays.Add(day);
        return day;
    }

    private static BodyMeasurementDay Checked(BodyMeasurementDay day, SetBodyMeasurementsMutation mutation)
    {
        // The id belongs to one local date; another date is a malformed request, not a stale version.
        if (day.LocalDate != mutation.LocalDate)
        {
            throw new BodyMeasurementValidationException(new Dictionary<string, string>(StringComparer.Ordinal)
            {
                [nameof(mutation.LocalDate)] = "The body measurement day belongs to another local date.",
            });
        }

        return day.Version == mutation.BaseVersion
            ? day
            : throw new BodyMeasurementConflictException("The body measurements changed since the supplied base version.");
    }
}
