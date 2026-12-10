using Gainer.Core.Mutations;
using Gainer.Core.Security;

namespace Gainer.Core.BodyTracking;

/// <summary>
/// Daily activity totals of one local day from Apple Health. Null means the source had no data for that metric,
/// never zero. Active energy is a wearable estimate; only the opt-in activity adjustment of the calorie target uses it
/// (<see cref="Gainer.Core.Nutrition.ActivityAdjustmentRule"/>), never the energy balance or the observed TDEE.
/// </summary>
public sealed class DailyActivityDay : UserOwnedEntity
{
    public Guid Id { get; init; }
    public DateOnly LocalDate { get; init; }
    public int? Steps { get; set; }
    public int? ActiveEnergyKcal { get; set; }
    public DateTime CreatedAtUtc { get; init; }
    public DateTime UpdatedAtUtc { get; set; }
    public long Version { get; set; }
}

public static class DailyActivityLimits
{
    public const int MaxSteps = 200_000;
    public const int MaxActiveEnergyKcal = 20_000;
}

public sealed record DailyActivityDaySnapshot(
    Guid DailyActivityDayId,
    DateOnly LocalDate,
    int? Steps,
    int? ActiveEnergyKcal,
    DateTime CreatedAtUtc,
    DateTime UpdatedAtUtc,
    long Version) : IResourceSnapshot
{
    public ResourceKey Resource => ResourceKey.Create(ResourceKind.DailyActivityDay, DailyActivityDayId);
}

/// <summary>
/// Sets both totals of one local day; creates the day from base version 0. Like water, the client sends totals, so a
/// later import replaces the day instead of adding to it. A day with both values null stays a stored state.
/// </summary>
public sealed record SetDailyActivityMutation : ITypedMutation
{
    private SetDailyActivityMutation(
        MutationMetadata metadata,
        Guid dailyActivityDayId,
        DateOnly localDate,
        long baseVersion,
        int? steps,
        int? activeEnergyKcal)
    {
        Metadata = metadata;
        DailyActivityDayId = dailyActivityDayId;
        LocalDate = localDate;
        BaseVersion = baseVersion;
        Steps = steps;
        ActiveEnergyKcal = activeEnergyKcal;
        Scope = AtomicMutationScope.Create(ResourceVersionExpectation.Create(
            ResourceKey.Create(ResourceKind.DailyActivityDay, dailyActivityDayId), baseVersion));
    }

    public MutationMetadata Metadata { get; }
    public AtomicMutationScope Scope { get; }
    public Guid DailyActivityDayId { get; }
    public DateOnly LocalDate { get; }
    public long BaseVersion { get; }

    /// <summary>Steps of the day; null when the source had none.</summary>
    public int? Steps { get; }

    /// <summary>Active energy of the day in whole kcal; null when the source had none.</summary>
    public int? ActiveEnergyKcal { get; }

    public static SetDailyActivityMutation Create(
        MutationMetadata metadata,
        Guid dailyActivityDayId,
        DateOnly localDate,
        long baseVersion,
        int? steps,
        int? activeEnergyKcal)
    {
        ArgumentNullException.ThrowIfNull(metadata);
        if (dailyActivityDayId == Guid.Empty)
        {
            throw new ArgumentException("The daily activity day identifier cannot be empty.", nameof(dailyActivityDayId));
        }
        ArgumentOutOfRangeException.ThrowIfNegative(baseVersion);
        var errors = new Dictionary<string, string>(StringComparer.Ordinal);
        if (steps is < 0 or > DailyActivityLimits.MaxSteps)
        {
            errors[nameof(Steps)] = $"Steps must be between 0 and {DailyActivityLimits.MaxSteps}.";
        }
        if (activeEnergyKcal is < 0 or > DailyActivityLimits.MaxActiveEnergyKcal)
        {
            errors[nameof(ActiveEnergyKcal)] =
                $"Active energy must be between 0 and {DailyActivityLimits.MaxActiveEnergyKcal} kcal.";
        }
        return errors.Count > 0
            ? throw new DailyActivityValidationException(errors)
            : new SetDailyActivityMutation(metadata, dailyActivityDayId, localDate, baseVersion, steps, activeEnergyKcal);
    }
}

public interface IDailyActivityMutationHandler
{
    Task<DailyActivityDaySnapshot> SetAsync(
        SetDailyActivityMutation mutation,
        CancellationToken cancellationToken = default);
}

public interface IDailyActivityQueries
{
    /// <summary>Stored activity days in the inclusive range, oldest first; days without a stored row are missing.</summary>
    Task<IReadOnlyList<DailyActivityDaySnapshot>> GetDaysAsync(
        DateOnly from,
        DateOnly through,
        CancellationToken cancellationToken = default);
}

public sealed class DailyActivityValidationException(IReadOnlyDictionary<string, string> errors)
    : Exception("The daily activity is invalid.")
{
    public IReadOnlyDictionary<string, string> Errors { get; } = errors;
}

public sealed class DailyActivityConflictException(string message) : Exception(message);

public sealed class DailyActivityNotFoundException : Exception;

/// <summary>
/// Another id already holds this local date. Clients derive the id from account and date, so this is a malformed
/// request rather than a newer version: retrying with a new base version cannot resolve it.
/// </summary>
public sealed class DailyActivityDayExistsException : Exception;
