namespace Gainer.Core.Nutrition;

/// <summary>
/// Planned weekly weight change of a calculation. <paramref name="KgPerWeek"/> and
/// <paramref name="PercentBodyWeightPerWeek"/> are signed like <paramref name="AdjustmentKcal"/>: negative to lose.
/// </summary>
public sealed record EnergyPace(
    int RatePercent,
    int AdjustmentKcal,
    double KgPerWeek,
    double PercentBodyWeightPerWeek);

/// <summary>
/// Weeks until the target weight of the body goal at the planned pace, as a range: <paramref name="MinWeeks"/> if the
/// real expenditure is 10 % above the estimate, <paramref name="MaxWeeks"/> if it is 10 % below; null (open) when the
/// deficit or surplus would then be gone or the target more than <see cref="EnergyPaces.MaxProjectedWeeks"/> weeks away.
/// <paramref name="RemainingKg"/> is signed (target minus weight).
/// </summary>
public sealed record EnergyGoalProjection(
    double TargetWeightKg,
    double RemainingKg,
    bool Reached,
    int? MinWeeks,
    int? MaxWeeks);

/// <summary>Pace and goal projection of a calculator result, as a pure function.</summary>
public static class EnergyPaces
{
    /// <summary>Kcal per kg, the same factors as <c>rateTargetKgPerWeek</c> of the derivation.</summary>
    public const double KcalPerKgLost = 7700;
    public const double KcalPerKgGained = 5500;

    /// <summary>No formula estimates one person's expenditure better than about ±10 %.</summary>
    public const double ExpenditureUncertainty = 0.10;

    /// <summary>Beyond two years a projection says nothing; the range stays open.</summary>
    public const int MaxProjectedWeeks = 104;

    public static EnergyPace Pace(EnergyDerivation derivation)
    {
        ArgumentNullException.ThrowIfNull(derivation);
        EnergyDerivationResults results = derivation.Results;
        double kgPerWeek = KgPerWeek(derivation.Inputs.Goal, results.AdjustmentKcal);
        return new EnergyPace(
            results.RatePercent,
            results.AdjustmentKcal,
            Math.Round(kgPerWeek, 3, MidpointRounding.AwayFromZero),
            Math.Round(kgPerWeek / derivation.Inputs.WeightKg * 100, 2, MidpointRounding.AwayFromZero));
    }

    /// <summary>Null when the goal is to maintain.</summary>
    public static EnergyGoalProjection? Project(EnergyDerivation derivation, double targetWeightKg)
    {
        ArgumentNullException.ThrowIfNull(derivation);
        EnergyGoal goal = derivation.Inputs.Goal;
        if (goal == EnergyGoal.Maintain) return null;
        double remaining = Math.Round(targetWeightKg - derivation.Inputs.WeightKg, 2, MidpointRounding.AwayFromZero);
        bool reached = goal == EnergyGoal.Lose ? remaining >= 0 : remaining <= 0;
        if (reached) return new EnergyGoalProjection(targetWeightKg, remaining, true, 0, 0);

        double daily = Math.Abs(derivation.Results.AdjustmentKcal);
        double uncertainty = ExpenditureUncertainty * derivation.Results.TdeeKcal;
        double fastest = Math.Abs(KgPerWeek(goal, daily + uncertainty));
        double slowest = KgPerWeek(goal, daily - uncertainty);
        return new EnergyGoalProjection(
            targetWeightKg,
            remaining,
            false,
            Weeks(remaining, fastest),
            Weeks(remaining, slowest));
    }

    private static double KgPerWeek(EnergyGoal goal, double dailyKcal) => goal switch
    {
        EnergyGoal.Lose => dailyKcal * 7 / KcalPerKgLost,
        EnergyGoal.Gain => dailyKcal * 7 / KcalPerKgGained,
        _ => 0,
    };

    private static int? Weeks(double remainingKg, double kgPerWeek)
    {
        double weeks = kgPerWeek > 0 ? Math.Ceiling(Math.Abs(remainingKg) / kgPerWeek) : double.PositiveInfinity;
        return weeks <= MaxProjectedWeeks ? (int)weeks : null;
    }
}
