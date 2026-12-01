namespace Gainer.Core.Insights;

/// <summary>One check-in day with at least one body composition value; a value the day did not measure is null.</summary>
public sealed record BodyCompositionPoint(DateOnly Date, decimal? BodyFatPercent, decimal? LeanBodyMassKg);

/// <summary>
/// The newest value of one metric in a period with its day, and the change from the period's first to its newest
/// value; the change is null with only one measurement.
/// </summary>
public sealed record BodyCompositionValue(DateOnly Date, decimal Latest, decimal? ChangeInPeriod);

/// <summary>Body fat and lean body mass of a period; days without a measurement are not in the series.</summary>
public sealed record BodyCompositionInsights(
    BodyCompositionValue? BodyFatPercent,
    BodyCompositionValue? LeanBodyMassKg,
    IReadOnlyList<BodyCompositionPoint> Series);

public static class BodyCompositionAlgorithms
{
    /// <summary>
    /// Summarizes the body composition of the check-ins between <paramref name="from"/> and <paramref name="through"/>;
    /// null when the period holds no value at all. One point per day (the last one given for a day).
    /// </summary>
    public static BodyCompositionInsights? Summarize(
        IEnumerable<BodyCompositionPoint> source,
        DateOnly from,
        DateOnly through)
    {
        BodyCompositionPoint[] series = source
            .Where(item => item.Date >= from && item.Date <= through)
            .Where(item => item.BodyFatPercent is not null || item.LeanBodyMassKg is not null)
            .GroupBy(item => item.Date)
            .Select(group => group.Last())
            .OrderBy(item => item.Date)
            .ToArray();
        return series.Length == 0
            ? null
            : new BodyCompositionInsights(
                Value(series, item => item.BodyFatPercent),
                Value(series, item => item.LeanBodyMassKg),
                series);
    }

    private static BodyCompositionValue? Value(
        IReadOnlyList<BodyCompositionPoint> series,
        Func<BodyCompositionPoint, decimal?> select)
    {
        (DateOnly Date, decimal Value)[] measured = series
            .Where(item => select(item) is not null)
            .Select(item => (item.Date, select(item)!.Value))
            .ToArray();
        if (measured.Length == 0)
        {
            return null;
        }

        (DateOnly date, decimal latest) = measured[^1];
        decimal? change = measured.Length > 1 ? latest - measured[0].Value : null;
        return new BodyCompositionValue(date, latest, change);
    }
}
