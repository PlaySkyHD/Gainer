using Gainer.Core.Mutations;
using Gainer.Core.Security;

namespace Gainer.Core.BodyTracking;

/// <summary>A circumference Gainer keeps, in the order the app lists them.</summary>
public enum BodyMeasure
{
    Waist,
    Hip,
    Chest,
    UpperArmLeft,
    UpperArmRight,
    ThighLeft,
    ThighRight,
}

/// <summary>Circumferences in cm; null means not measured, never zero.</summary>
public sealed record BodyMeasurementValues(
    decimal? WaistCm = null,
    decimal? HipCm = null,
    decimal? ChestCm = null,
    decimal? UpperArmLeftCm = null,
    decimal? UpperArmRightCm = null,
    decimal? ThighLeftCm = null,
    decimal? ThighRightCm = null)
{
    public decimal? this[BodyMeasure measure] => measure switch
    {
        BodyMeasure.Waist => WaistCm,
        BodyMeasure.Hip => HipCm,
        BodyMeasure.Chest => ChestCm,
        BodyMeasure.UpperArmLeft => UpperArmLeftCm,
        BodyMeasure.UpperArmRight => UpperArmRightCm,
        BodyMeasure.ThighLeft => ThighLeftCm,
        BodyMeasure.ThighRight => ThighRightCm,
        _ => throw new ArgumentOutOfRangeException(nameof(measure)),
    };

    public bool IsEmpty => Enum.GetValues<BodyMeasure>().All(measure => this[measure] is null);

    public BodyMeasurementValues With(BodyMeasure measure, decimal? value) => measure switch
    {
        BodyMeasure.Waist => this with { WaistCm = value },
        BodyMeasure.Hip => this with { HipCm = value },
        BodyMeasure.Chest => this with { ChestCm = value },
        BodyMeasure.UpperArmLeft => this with { UpperArmLeftCm = value },
        BodyMeasure.UpperArmRight => this with { UpperArmRightCm = value },
        BodyMeasure.ThighLeft => this with { ThighLeftCm = value },
        BodyMeasure.ThighRight => this with { ThighRightCm = value },
        _ => throw new ArgumentOutOfRangeException(nameof(measure)),
    };
}

/// <summary>Accepted range per measure, both ends included, with at most one decimal place; the app checks the same.</summary>
public static class BodyMeasurementLimits
{
    public static (int Minimum, int Maximum) Of(BodyMeasure measure) => measure switch
    {
        BodyMeasure.Waist or BodyMeasure.Hip or BodyMeasure.Chest => (40, 250),
        BodyMeasure.UpperArmLeft or BodyMeasure.UpperArmRight => (10, 100),
        BodyMeasure.ThighLeft or BodyMeasure.ThighRight => (20, 150),
        _ => throw new ArgumentOutOfRangeException(nameof(measure)),
    };

    /// <summary>One message per invalid measure, by the name of its field; empty when all are valid.</summary>
    public static IReadOnlyDictionary<string, string> Validate(BodyMeasurementValues values)
    {
        ArgumentNullException.ThrowIfNull(values);
        var errors = new Dictionary<string, string>(StringComparer.Ordinal);
        foreach (BodyMeasure measure in Enum.GetValues<BodyMeasure>())
        {
            (int minimum, int maximum) = Of(measure);
            if (values[measure] is { } value &&
                (value < minimum || value > maximum || decimal.Round(value, 1) != value))
            {
                errors[$"{measure}Cm"] = $"Must be between {minimum} and {maximum} cm with at most one decimal place.";
            }
        }
        return errors;
    }
}

/// <summary>
/// The circumferences measured on one local day, independent of a check-in. Deleting a measurement empties the day; a day
/// without values stays stored and is shown nowhere.
/// </summary>
public sealed class BodyMeasurementDay : UserOwnedEntity
{
    public Guid Id { get; init; }
    public DateOnly LocalDate { get; init; }
    public decimal? WaistCm { get; private set; }
    public decimal? HipCm { get; private set; }
    public decimal? ChestCm { get; private set; }
    public decimal? UpperArmLeftCm { get; private set; }
    public decimal? UpperArmRightCm { get; private set; }
    public decimal? ThighLeftCm { get; private set; }
    public decimal? ThighRightCm { get; private set; }
    public DateTime CreatedAtUtc { get; init; }
    public DateTime UpdatedAtUtc { get; set; }
    public long Version { get; set; }

    public BodyMeasurementValues Values() =>
        new(WaistCm, HipCm, ChestCm, UpperArmLeftCm, UpperArmRightCm, ThighLeftCm, ThighRightCm);

    public void Set(BodyMeasurementValues values)
    {
        ArgumentNullException.ThrowIfNull(values);
        WaistCm = values.WaistCm;
        HipCm = values.HipCm;
        ChestCm = values.ChestCm;
        UpperArmLeftCm = values.UpperArmLeftCm;
        UpperArmRightCm = values.UpperArmRightCm;
        ThighLeftCm = values.ThighLeftCm;
        ThighRightCm = values.ThighRightCm;
    }
}

public sealed record BodyMeasurementDaySnapshot(
    Guid BodyMeasurementDayId,
    DateOnly LocalDate,
    decimal? WaistCm,
    decimal? HipCm,
    decimal? ChestCm,
    decimal? UpperArmLeftCm,
    decimal? UpperArmRightCm,
    decimal? ThighLeftCm,
    decimal? ThighRightCm,
    DateTime CreatedAtUtc,
    DateTime UpdatedAtUtc,
    long Version) : IResourceSnapshot
{
    public ResourceKey Resource => ResourceKey.Create(ResourceKind.BodyMeasurementDay, BodyMeasurementDayId);

    public BodyMeasurementValues Values() =>
        new(WaistCm, HipCm, ChestCm, UpperArmLeftCm, UpperArmRightCm, ThighLeftCm, ThighRightCm);
}

/// <summary>Sets all values of one local day; creates the day from base version 0, like the daily recovery.</summary>
public sealed record SetBodyMeasurementsMutation : ITypedMutation
{
    private SetBodyMeasurementsMutation(
        MutationMetadata metadata,
        Guid bodyMeasurementDayId,
        DateOnly localDate,
        long baseVersion,
        BodyMeasurementValues values)
    {
        Metadata = metadata;
        BodyMeasurementDayId = bodyMeasurementDayId;
        LocalDate = localDate;
        BaseVersion = baseVersion;
        Values = values;
        Scope = AtomicMutationScope.Create(ResourceVersionExpectation.Create(
            ResourceKey.Create(ResourceKind.BodyMeasurementDay, bodyMeasurementDayId), baseVersion));
    }

    public MutationMetadata Metadata { get; }
    public AtomicMutationScope Scope { get; }
    public Guid BodyMeasurementDayId { get; }
    public DateOnly LocalDate { get; }
    public long BaseVersion { get; }
    public BodyMeasurementValues Values { get; }

    public static SetBodyMeasurementsMutation Create(
        MutationMetadata metadata,
        Guid bodyMeasurementDayId,
        DateOnly localDate,
        long baseVersion,
        BodyMeasurementValues values)
    {
        ArgumentNullException.ThrowIfNull(metadata);
        if (bodyMeasurementDayId == Guid.Empty)
        {
            throw new ArgumentException("The body measurement day identifier cannot be empty.", nameof(bodyMeasurementDayId));
        }
        ArgumentOutOfRangeException.ThrowIfNegative(baseVersion);
        IReadOnlyDictionary<string, string> errors = BodyMeasurementLimits.Validate(values);
        return errors.Count > 0
            ? throw new BodyMeasurementValidationException(errors)
            : new SetBodyMeasurementsMutation(metadata, bodyMeasurementDayId, localDate, baseVersion, values);
    }
}

public interface IBodyMeasurementMutationHandler
{
    Task<BodyMeasurementDaySnapshot> SetAsync(
        SetBodyMeasurementsMutation mutation,
        CancellationToken cancellationToken = default);
}

public interface IBodyMeasurementQueries
{
    /// <summary>The user's stored days, oldest first, including days emptied by a deletion.</summary>
    Task<IReadOnlyList<BodyMeasurementDaySnapshot>> GetDaysAsync(
        DateOnly from,
        DateOnly through,
        CancellationToken cancellationToken = default);
}

/// <summary>
/// A measure over a period: its last value against the one measured before it and against the first. Changes are null with
/// a single value.
/// </summary>
public sealed record BodyMeasureSummary(
    BodyMeasure Measure,
    int Count,
    DateOnly FirstDate,
    decimal FirstCm,
    DateOnly LatestDate,
    decimal LatestCm,
    DateOnly? PreviousDate,
    decimal? PreviousCm)
{
    public decimal? ChangeSincePreviousCm => LatestCm - PreviousCm;

    public decimal? ChangeSinceFirstCm => PreviousCm is null ? null : LatestCm - FirstCm;
}

/// <summary>Computed like the app (contracts/fixtures/body-measurements.json).</summary>
public static class BodyMeasurementSummaries
{
    /// <summary>One entry per measure with a value, in the order of <see cref="BodyMeasure"/>.</summary>
    public static IReadOnlyList<BodyMeasureSummary> Of(IEnumerable<(DateOnly Date, BodyMeasurementValues Values)> days)
    {
        (DateOnly Date, BodyMeasurementValues Values)[] ordered = [.. days.OrderBy(day => day.Date)];
        var summaries = new List<BodyMeasureSummary>();
        foreach (BodyMeasure measure in Enum.GetValues<BodyMeasure>())
        {
            (DateOnly Date, decimal Cm)[] series =
                [.. ordered.Where(day => day.Values[measure] is not null).Select(day => (day.Date, day.Values[measure]!.Value))];
            if (series.Length == 0) continue;
            (DateOnly Date, decimal Cm)? previous = series.Length > 1 ? series[^2] : null;
            summaries.Add(new BodyMeasureSummary(
                measure, series.Length, series[0].Date, series[0].Cm, series[^1].Date, series[^1].Cm,
                previous?.Date, previous?.Cm));
        }
        return summaries;
    }
}

public sealed class BodyMeasurementValidationException(IReadOnlyDictionary<string, string> errors)
    : Exception("The body measurements are invalid.")
{
    public IReadOnlyDictionary<string, string> Errors { get; } = errors;
}

public sealed class BodyMeasurementConflictException(string message) : Exception(message);

public sealed class BodyMeasurementNotFoundException : Exception;

/// <summary>Another id already holds this local date; see <see cref="DailyActivityDayExistsException"/>.</summary>
public sealed class BodyMeasurementDayExistsException : Exception;
