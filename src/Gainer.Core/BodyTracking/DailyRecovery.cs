using Gainer.Core.Mutations;
using Gainer.Core.Security;

namespace Gainer.Core.BodyTracking;

/// <summary>
/// Recovery values of one local day from Apple Health. Null means the source had no data, never zero. The values never
/// replace a check-in, and guided measurements never come here: <see cref="HrvSdnnMs"/> is SDNN of the Apple Watch
/// during the sleep, not RMSSD of a chest strap.
/// </summary>
public sealed class DailyRecoveryDay : UserOwnedEntity
{
    public Guid Id { get; init; }
    public DateOnly LocalDate { get; init; }

    /// <summary>From going to bed to getting up, like the sleep of a check-in; the night before the day.</summary>
    public int? SleepMinutes { get; set; }
    public int? RestingHeartRateBpm { get; set; }
    public int? HrvSdnnMs { get; set; }
    public DateTime CreatedAtUtc { get; init; }
    public DateTime UpdatedAtUtc { get; set; }
    public long Version { get; set; }
}

public static class DailyRecoveryLimits
{
    public const int MinSleepMinutes = 1;
    public const int MaxSleepMinutes = 1440;
    public const int MinRestingHeartRateBpm = 25;
    public const int MaxRestingHeartRateBpm = 150;
    public const int MinHrvSdnnMs = 1;
    public const int MaxHrvSdnnMs = 300;
}

/// <summary>The values of a day; each may be missing.</summary>
public sealed record DailyRecoveryValues(int? SleepMinutes, int? RestingHeartRateBpm, int? HrvSdnnMs);

public sealed record DailyRecoveryDaySnapshot(
    Guid DailyRecoveryDayId,
    DateOnly LocalDate,
    int? SleepMinutes,
    int? RestingHeartRateBpm,
    int? HrvSdnnMs,
    DateTime CreatedAtUtc,
    DateTime UpdatedAtUtc,
    long Version) : IResourceSnapshot
{
    public ResourceKey Resource => ResourceKey.Create(ResourceKind.DailyRecoveryDay, DailyRecoveryDayId);
}

/// <summary>Sets all values of one local day; creates the day from base version 0, like the daily activity.</summary>
public sealed record SetDailyRecoveryMutation : ITypedMutation
{
    private SetDailyRecoveryMutation(
        MutationMetadata metadata,
        Guid dailyRecoveryDayId,
        DateOnly localDate,
        long baseVersion,
        DailyRecoveryValues values)
    {
        Metadata = metadata;
        DailyRecoveryDayId = dailyRecoveryDayId;
        LocalDate = localDate;
        BaseVersion = baseVersion;
        Values = values;
        Scope = AtomicMutationScope.Create(ResourceVersionExpectation.Create(
            ResourceKey.Create(ResourceKind.DailyRecoveryDay, dailyRecoveryDayId), baseVersion));
    }

    public MutationMetadata Metadata { get; }
    public AtomicMutationScope Scope { get; }
    public Guid DailyRecoveryDayId { get; }
    public DateOnly LocalDate { get; }
    public long BaseVersion { get; }
    public DailyRecoveryValues Values { get; }

    public static SetDailyRecoveryMutation Create(
        MutationMetadata metadata,
        Guid dailyRecoveryDayId,
        DateOnly localDate,
        long baseVersion,
        DailyRecoveryValues values)
    {
        ArgumentNullException.ThrowIfNull(metadata);
        ArgumentNullException.ThrowIfNull(values);
        if (dailyRecoveryDayId == Guid.Empty)
        {
            throw new ArgumentException("The daily recovery day identifier cannot be empty.", nameof(dailyRecoveryDayId));
        }
        ArgumentOutOfRangeException.ThrowIfNegative(baseVersion);
        var errors = new Dictionary<string, string>(StringComparer.Ordinal);
        if (values.SleepMinutes is < DailyRecoveryLimits.MinSleepMinutes or > DailyRecoveryLimits.MaxSleepMinutes)
        {
            errors[nameof(values.SleepMinutes)] =
                $"Sleep must be between {DailyRecoveryLimits.MinSleepMinutes} and {DailyRecoveryLimits.MaxSleepMinutes} minutes.";
        }
        if (values.RestingHeartRateBpm is < DailyRecoveryLimits.MinRestingHeartRateBpm or > DailyRecoveryLimits.MaxRestingHeartRateBpm)
        {
            errors[nameof(values.RestingHeartRateBpm)] =
                $"Resting heart rate must be between {DailyRecoveryLimits.MinRestingHeartRateBpm} and {DailyRecoveryLimits.MaxRestingHeartRateBpm} bpm.";
        }
        if (values.HrvSdnnMs is < DailyRecoveryLimits.MinHrvSdnnMs or > DailyRecoveryLimits.MaxHrvSdnnMs)
        {
            errors[nameof(values.HrvSdnnMs)] =
                $"HRV must be between {DailyRecoveryLimits.MinHrvSdnnMs} and {DailyRecoveryLimits.MaxHrvSdnnMs} ms.";
        }
        return errors.Count > 0
            ? throw new DailyRecoveryValidationException(errors)
            : new SetDailyRecoveryMutation(metadata, dailyRecoveryDayId, localDate, baseVersion, values);
    }
}

public interface IDailyRecoveryMutationHandler
{
    Task<DailyRecoveryDaySnapshot> SetAsync(
        SetDailyRecoveryMutation mutation,
        CancellationToken cancellationToken = default);
}

public sealed class DailyRecoveryValidationException(IReadOnlyDictionary<string, string> errors)
    : Exception("The daily recovery is invalid.")
{
    public IReadOnlyDictionary<string, string> Errors { get; } = errors;
}

public sealed class DailyRecoveryConflictException(string message) : Exception(message);

public sealed class DailyRecoveryNotFoundException : Exception;

/// <summary>Another id already holds this local date; see <see cref="DailyActivityDayExistsException"/>.</summary>
public sealed class DailyRecoveryDayExistsException : Exception;
