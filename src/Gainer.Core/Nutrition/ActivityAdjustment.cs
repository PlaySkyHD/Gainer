using Gainer.Core.BodyTracking;

namespace Gainer.Core.Nutrition;

/// <summary>Outcome of the activity adjustment for a day.</summary>
public enum ActivityAdjustmentStatus
{
    /// <summary>The target version has the adjustment switched off.</summary>
    Off,

    /// <summary>The reference day has no active energy.</summary>
    NoData,

    /// <summary>Fewer than <see cref="ActivityAdjustmentRule.MinimumDays"/> matching days in the history.</summary>
    InsufficientHistory,

    /// <summary>The adjustment was computed (possibly 0).</summary>
    Applied,
}

/// <summary>
/// Activity adjustment of a day D under <c>activity-adjustment-v1</c>. <see cref="ReferenceDate"/> is the finished day
/// X = D − 1, <see cref="BaselineKcal"/> the unrounded mean of the matching days X − 28 to X − 1.
/// </summary>
public sealed record ActivityAdjustmentResult
{
    public static readonly ActivityAdjustmentResult Off = new() { Status = ActivityAdjustmentStatus.Off };

    public required ActivityAdjustmentStatus Status { get; init; }

    /// <summary>Whole kcal added to the target; 0 unless <see cref="ActivityAdjustmentStatus.Applied"/>.</summary>
    public int AdjustmentKcal { get; init; }

    /// <summary>Day X; null when off.</summary>
    public DateOnly? ReferenceDate { get; init; }

    /// <summary>Effective day kind of X; null when the version has no rest-day target and all days form one group.</summary>
    public NutritionDayKind? ReferenceKind { get; init; }

    public int? ActiveEnergyKcal { get; init; }

    public decimal? BaselineKcal { get; init; }

    public int? BaselineDays { get; init; }

    /// <summary>A(X) minus the mean, rounded half away from zero to whole kcal.</summary>
    public int? DeviationKcal { get; init; }

    /// <summary>The raw value was clamped to −250 or +1,000 kcal.</summary>
    public bool Limited { get; init; }

    /// <summary>Carbohydrate grams the target changes by: floor(adjustment / 4), so macro kcal never exceed the target.</summary>
    public int CarbohydrateGrams => (int)Math.Floor(AdjustmentKcal / 4m);

    /// <summary>
    /// <paramref name="target"/> with the adjustment: kcal plus the adjustment and carbohydrates plus
    /// <see cref="CarbohydrateGrams"/>, neither below 0; protein and fat stay. Without adjustment the target is returned
    /// unchanged.
    /// </summary>
    public DayTargetValues ApplyTo(DayTargetValues target)
    {
        ArgumentNullException.ThrowIfNull(target);
        if (AdjustmentKcal == 0) return target;
        return target with
        {
            Kilocalories = ApplyToKilocalories(target.Kilocalories),
            CarbohydrateGrams = Math.Max(0m, target.CarbohydrateGrams + CarbohydrateGrams),
        };
    }

    /// <summary>A kcal target with the adjustment, never below 0.</summary>
    public decimal ApplyToKilocalories(decimal kilocalories) =>
        AdjustmentKcal == 0 ? kilocalories : Math.Max(0m, kilocalories + AdjustmentKcal);
}

/// <summary>What the activity adjustment needs from the target version of a day.</summary>
/// <param name="Enabled">The version has the activity adjustment switched on.</param>
/// <param name="HasRestDayTarget">The version has a rest-day target, so the day kind selects the target.</param>
public sealed record ActivityAdjustmentVersion(bool Enabled, bool HasRestDayTarget);

/// <summary>
/// The inputs of <see cref="ActivityAdjustmentRule"/> per day: the version of a day, the day kinds the user chose, the
/// automatic day kind of the training schedule projection and the active energy from Apple Health. A day's effective
/// kind is the one that selects its target (<see cref="DayTarget.KindOn"/>), null for a version without rest-day
/// target or a day without version. Callers load these for the 29 days before their first day.
/// </summary>
public sealed class ActivityAdjustmentDays(
    Func<DateOnly, ActivityAdjustmentVersion?> versionOn,
    IReadOnlyDictionary<DateOnly, NutritionDayKind> chosenKinds,
    Func<DateOnly, NutritionDayKind> automaticDayKind,
    IReadOnlyDictionary<DateOnly, int> activeEnergyKcal)
{
    /// <summary>The adjustment on <paramref name="date"/>; off when no version applies or it has the switch off.</summary>
    public ActivityAdjustmentResult On(DateOnly date) =>
        ActivityAdjustmentRule.Compute(
            versionOn(date)?.Enabled ?? false,
            date,
            day => activeEnergyKcal.TryGetValue(day, out int value) ? value : null,
            KindOn);

    private NutritionDayKind? KindOn(DateOnly date)
    {
        if (versionOn(date) is not { } version)
        {
            return null;
        }

        NutritionDayKind? chosen = chosenKinds.TryGetValue(date, out NutritionDayKind kind) ? kind : null;
        return DayTarget.KindOn(version.HasRestDayTarget, chosen, () => automaticDayKind(date));
    }
}

/// <summary>
/// Port of the app's <c>computeActivityAdjustment</c> (activity_adjustment.dart) with the shared fixture
/// contracts/fixtures/activity-adjustment.json: 75 % of the deviation of yesterday's active energy from the mean of the
/// 28 days before it with the same effective day kind, clamped to −250 to +1,000 kcal. Never stored, always recomputed.
/// </summary>
public static class ActivityAdjustmentRule
{
    public const string Algorithm = "activity-adjustment-v1";
    public const int CreditPercent = 75;
    public const int WindowDays = 28;
    public const int MinimumDays = 7;
    public const int MinimumKcal = -250;
    public const int MaximumKcal = 1000;

    /// <summary>
    /// The adjustment for <paramref name="date"/> (D). <paramref name="activeEnergyKcal"/> returns a day's active energy
    /// (null without data), <paramref name="dayKind"/> a day's effective kind (null for a version without rest-day
    /// target). Both are only asked for D − 29 to D − 1; D itself never counts.
    /// </summary>
    public static ActivityAdjustmentResult Compute(
        bool enabled,
        DateOnly date,
        Func<DateOnly, int?> activeEnergyKcal,
        Func<DateOnly, NutritionDayKind?> dayKind)
    {
        ArgumentNullException.ThrowIfNull(activeEnergyKcal);
        ArgumentNullException.ThrowIfNull(dayKind);
        if (!enabled) return ActivityAdjustmentResult.Off;
        DateOnly reference = date.AddDays(-1);
        NutritionDayKind? kind = dayKind(reference);
        int? energy = activeEnergyKcal(reference);
        if (energy is not { } active)
        {
            return new ActivityAdjustmentResult
            {
                Status = ActivityAdjustmentStatus.NoData,
                ReferenceDate = reference,
                ReferenceKind = kind,
            };
        }

        (int count, long sum) = History(reference, kind, activeEnergyKcal, dayKind);
        if (count < MinimumDays)
        {
            return new ActivityAdjustmentResult
            {
                Status = ActivityAdjustmentStatus.InsufficientHistory,
                ReferenceDate = reference,
                ReferenceKind = kind,
                ActiveEnergyKcal = active,
                BaselineDays = count,
            };
        }

        // Integer arithmetic: 0.75 · (A − S/n) = 3·(n·A − S) / (4·n), so no x.5 tips over as it would in floating point.
        long difference = count * (long)active - sum;
        int raw = RoundHalfAwayFromZero(3 * difference, 4L * count);
        int adjustment = Math.Clamp(raw, MinimumKcal, MaximumKcal);
        return new ActivityAdjustmentResult
        {
            Status = ActivityAdjustmentStatus.Applied,
            AdjustmentKcal = adjustment,
            ReferenceDate = reference,
            ReferenceKind = kind,
            ActiveEnergyKcal = active,
            BaselineKcal = (decimal)sum / count,
            BaselineDays = count,
            DeviationKcal = RoundHalfAwayFromZero(difference, count),
            Limited = adjustment != raw,
        };
    }

    private static (int Count, long Sum) History(
        DateOnly reference,
        NutritionDayKind? kind,
        Func<DateOnly, int?> activeEnergyKcal,
        Func<DateOnly, NutritionDayKind?> dayKind)
    {
        int count = 0;
        long sum = 0;
        for (int offset = WindowDays; offset >= 1; offset--)
        {
            DateOnly day = reference.AddDays(-offset);
            if (activeEnergyKcal(day) is not { } value) continue;
            if (kind is not null && dayKind(day) != kind) continue;
            count++;
            sum += value;
        }
        return (count, sum);
    }

    /// <summary>Active energy per local day of the stored daily activity; days without active energy are missing.</summary>
    public static Dictionary<DateOnly, int> ActiveEnergy(IEnumerable<DailyActivityDaySnapshot> days)
    {
        ArgumentNullException.ThrowIfNull(days);
        Dictionary<DateOnly, int> energy = [];
        foreach (DailyActivityDaySnapshot day in days)
        {
            if (day.ActiveEnergyKcal is { } kcal) energy[day.LocalDate] = kcal;
        }
        return energy;
    }

    /// <summary><paramref name="numerator"/> / <paramref name="denominator"/> (&gt; 0) to a whole number, halves away from 0.</summary>
    private static int RoundHalfAwayFromZero(long numerator, long denominator)
    {
        long magnitude = (2 * Math.Abs(numerator) + denominator) / (2 * denominator);
        return (int)(numerator < 0 ? -magnitude : magnitude);
    }
}
