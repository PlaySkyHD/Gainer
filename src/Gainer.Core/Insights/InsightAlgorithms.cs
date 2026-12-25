namespace Gainer.Core.Insights;

public static class InsightAlgorithmVersions
{
    public const string WeightAverage = "weight-average-v1";
    public const string WeightTrend = "weight-trend-ols-v1";
    public const string NutritionAverage = "nutrition-average-v2-diary-priority";
    public const string TrainingVolume = "training-volume-v2";
    public const string EstimatedOneRepMax = "e1rm-epley-v2";

    public const string RecoveryBaseline = "recovery-baseline-v1";

    /// <summary>
    /// v4: the recovery brake and sleep from Apple Health; v3: status and recommendation follow the active body goal (Holding, Hold); v2: deload rounded down to the step and
    /// the sleep brake; v1 was the unversioned behavior.
    /// </summary>
    public const string TrainingAnalysis = "training-analysis-v4";
}

public sealed record WeightPoint(DateOnly Date, decimal WeightKg);

public sealed record NutritionPoint(
    DateOnly Date,
    decimal? CaloriesKcal,
    decimal? ProteinGrams,
    decimal? CarbohydrateGrams,
    decimal? FatGrams,
    string Source = NutritionSources.LegacyCheckIn,
    decimal? FiberGrams = null);

public static class NutritionSources
{
    public const string MealDiary = "meal-diary";
    public const string LegacyCheckIn = "legacy-check-in";
}

public sealed record MetricAverage(decimal? Value, int ObservedDays);

public sealed record WeightInsights(
    string AverageAlgorithmVersion,
    string TrendAlgorithmVersion,
    string Unit,
    DateOnly From,
    DateOnly Through,
    int ExpectedDays,
    int ObservedDays,
    decimal Coverage,
    decimal? AverageKg,
    decimal? TrendKgPerWeek);

public sealed record NutritionInsights(
    string AlgorithmVersion,
    DateOnly From,
    DateOnly Through,
    int ExpectedDays,
    int ObservedDays,
    decimal Coverage,
    int MealDiaryDays,
    int LegacyCheckInDays,
    MetricAverage CaloriesKcal,
    MetricAverage ProteinGrams,
    MetricAverage CarbohydrateGrams,
    MetricAverage FatGrams,
    MetricAverage? FiberGrams = null);

public sealed record TrainingInsights(
    string VolumeAlgorithmVersion,
    string EstimatedOneRepMaxAlgorithmVersion,
    string VolumeUnit,
    int WorkoutCount,
    decimal VolumeKgRepetitions,
    BestSet? BestSet,
    bool BodyweightMissing);

public static class InsightAlgorithms
{
    public static WeightInsights Weight(
        IReadOnlyCollection<WeightPoint> source,
        DateOnly from,
        DateOnly through)
    {
        int expectedDays = PeriodDays(from, through);
        WeightPoint[] points = WeightDays(source, from, through);
        decimal? average = points.Length == 0
            ? null
            : Round(points.Average(item => item.WeightKg));
        decimal? trend = TrendKgPerDay(points) is { } perDay ? Round(perDay * 7m) : null;
        return new WeightInsights(
            InsightAlgorithmVersions.WeightAverage,
            InsightAlgorithmVersions.WeightTrend,
            "kg",
            from,
            through,
            expectedDays,
            points.Length,
            Coverage(points.Length, expectedDays),
            average,
            trend);
    }

    public static NutritionInsights Nutrition(
        IReadOnlyCollection<NutritionPoint> source,
        DateOnly from,
        DateOnly through)
    {
        int expectedDays = PeriodDays(from, through);
        NutritionPoint[] points = source
            .Where(item => item.Date >= from && item.Date <= through)
            .GroupBy(item => item.Date)
            .Select(group => group.Last())
            .OrderBy(item => item.Date)
            .ToArray();
        int observedDays = points.Count(item => item.CaloriesKcal is not null || item.ProteinGrams is not null ||
            item.CarbohydrateGrams is not null || item.FatGrams is not null);
        return new NutritionInsights(
            InsightAlgorithmVersions.NutritionAverage,
            from,
            through,
            expectedDays,
            observedDays,
            Coverage(observedDays, expectedDays),
            points.Count(item => item.Source == NutritionSources.MealDiary),
            points.Count(item => item.Source == NutritionSources.LegacyCheckIn &&
                (item.CaloriesKcal is not null || item.ProteinGrams is not null ||
                 item.CarbohydrateGrams is not null || item.FatGrams is not null)),
            Average(points.Select(item => item.CaloriesKcal)),
            Average(points.Select(item => item.ProteinGrams)),
            Average(points.Select(item => item.CarbohydrateGrams)),
            Average(points.Select(item => item.FatGrams)),
            Average(points.Select(item => item.FiberGrams)));
    }

    /// <summary>Aggregiert die Blöcke beendeter Trainings im Zeitraum; <paramref name="workoutCount"/> zählt die Trainings.</summary>
    public static TrainingInsights Training(IReadOnlyCollection<BlockStatistics> blocks, int workoutCount) => new(
        InsightAlgorithmVersions.TrainingVolume,
        InsightAlgorithmVersions.EstimatedOneRepMax,
        "kg·repetitions",
        workoutCount,
        blocks.Sum(block => block.VolumeKg),
        TrainingStatistics.BestOf(blocks.Select(block => block.Best)),
        blocks.Any(block => block.BodyweightMissing));

    /// <summary>
    /// The unrounded OLS slope of <see cref="InsightAlgorithmVersions.WeightTrend"/> in kg per day and the number of
    /// weigh-in days it uses: one weight per day, the highest; null with fewer than 3 days.
    /// </summary>
    public static (int WeighInDays, decimal? KgPerDay) WeightTrend(
        IReadOnlyCollection<WeightPoint> source,
        DateOnly from,
        DateOnly through)
    {
        WeightPoint[] points = WeightDays(source, from, through);
        return (points.Length, TrendKgPerDay(points));
    }

    private static WeightPoint[] WeightDays(IReadOnlyCollection<WeightPoint> source, DateOnly from, DateOnly through) =>
        source
            .Where(item => item.Date >= from && item.Date <= through && item.WeightKg > 0)
            .GroupBy(item => item.Date)
            .Select(group => group.OrderByDescending(item => item.WeightKg).First())
            .OrderBy(item => item.Date)
            .ToArray();

    private static decimal? TrendKgPerDay(WeightPoint[] points) => points.Length < 3 ? null : OlsSlopePerDay(points);

    private static decimal OlsSlopePerDay(WeightPoint[] points)
    {
        DateOnly origin = points[0].Date;
        decimal averageX = points.Average(item => (decimal)item.Date.DayNumber - origin.DayNumber);
        decimal averageY = points.Average(item => item.WeightKg);
        decimal numerator = points.Sum(item =>
        {
            decimal x = item.Date.DayNumber - origin.DayNumber;
            return (x - averageX) * (item.WeightKg - averageY);
        });
        decimal denominator = points.Sum(item =>
        {
            decimal x = item.Date.DayNumber - origin.DayNumber;
            return (x - averageX) * (x - averageX);
        });
        return denominator == 0 ? 0 : numerator / denominator;
    }

    private static MetricAverage Average(IEnumerable<decimal?> source)
    {
        decimal[] values = source.Where(item => item is not null).Select(item => item!.Value).ToArray();
        return new MetricAverage(values.Length == 0 ? null : Round(values.Average()), values.Length);
    }

    private static int PeriodDays(DateOnly from, DateOnly through) => through >= from
        ? through.DayNumber - from.DayNumber + 1
        : throw new ArgumentOutOfRangeException(nameof(through));

    private static decimal Coverage(int observedDays, int expectedDays) =>
        decimal.Round((decimal)observedDays / expectedDays, 4, MidpointRounding.AwayFromZero);

    private static decimal Round(decimal value) => decimal.Round(value, 2, MidpointRounding.AwayFromZero);
}
