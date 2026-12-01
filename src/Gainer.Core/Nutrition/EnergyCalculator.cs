using System.Globalization;
using System.Text.Json;

namespace Gainer.Core.Nutrition;

/// <summary>
/// Energy requirement calculator <c>kcal-calc-v1</c>, a pure function. The app computes the same in
/// energy_calculator.dart; both are checked against contracts/fixtures/energy-calculator.json. It calculates in
/// double like Dart, with the same order of operations, and rounds only the kcal and grams it returns (half away from
/// zero).
/// </summary>
public static class EnergyCalculator
{
    public const string AlgorithmVersion = "kcal-calc-v1";
    private const string FormulaSource = "formula";
    private const string BlendedSource = "blended";

    /// <summary>The largest observed total expenditure, the daily limit of a target phase.</summary>
    private const double MaxObservedKcal = 20000;

    /// <summary>Planned loss at most 1 % of the body weight per week.</summary>
    private const double MaxLossPerWeekFraction = 0.01;

    private static readonly NumberFormatInfo GermanNumbers = new() { NumberDecimalSeparator = ",", NumberGroupSeparator = "." };

    /// <summary>Serializer options for <see cref="EnergyDerivation"/> as JSON.</summary>
    public static JsonSerializerOptions JsonOptions { get; } = new(JsonSerializerDefaults.Web);

    /// <summary>
    /// With <paramref name="observed"/> the total expenditure is blended: <c>formula · (1 − weight) + observed ·
    /// weight</c>. The rest-day expenditure shifts by the same amount, the net energy of a session stays. Adjustment,
    /// day targets and macros follow the blended value; <see cref="EnergyDerivation.FormulaResults"/> keep the pure
    /// results, with carbohydrates limited to 0 g when the pure formula leaves none.
    /// </summary>
    /// <exception cref="EnergyCalculationException">
    /// Missing or invalid input (<c>observed</c> for an observed value not above 0 or above 20,000 kcal or a weight
    /// outside 0 to 1), minor, or macros above the effective target.
    /// </exception>
    public static EnergyDerivation Calculate(EnergyCalculatorInput input, EnergyObservedInput? observed = null)
    {
        ArgumentNullException.ThrowIfNull(input);
        EnergyDerivationInputs inputs = EnergyInputNormalization.Normalize(input);
        if (observed is not null && !IsValid(observed))
        {
            throw new EnergyCalculationException(EnergyCalculationErrors.InvalidInput, ["observed"]);
        }

        // The targets follow the blended calculation when there is one: it alone checks the loss limit, first, and the
        // macros.
        Computed? blended = observed is null ? null : Compute(inputs, observed, effective: true);
        Computed formula = Compute(inputs, null, effective: blended is null);
        EnergyDerivationResults results = (blended ?? formula).Results;
        return new EnergyDerivation
        {
            AlgorithmVersion = AlgorithmVersion,
            Inputs = inputs,
            FormulaResults = blended is null ? null : formula.Results,
            Results = results,
            Warnings = Warnings(inputs, results.AdjustmentKcal),
            Sources = Sources(inputs),
            Observed = observed is null || blended is null ? null : new EnergyObservedBlend
            {
                AlgorithmVersion = observed.AlgorithmVersion,
                WindowFrom = observed.WindowFrom,
                WindowThrough = observed.WindowThrough,
                CompleteDays = observed.CompleteDays,
                WeighIns = observed.WeighIns,
                ObservedTdeeKcal = observed.ObservedTdeeKcal,
                ObservedWeight = observed.ObservedWeight,
                FormulaTdeeKcal = blended.FormulaTdee,
                BlendedTdeeKcal = blended.EffectiveTdee,
            },
        };
    }

    // False for NaN, so only finite numbers pass.
    private static bool IsValid(EnergyObservedInput observed) =>
        observed.ObservedTdeeKcal > 0
        && observed.ObservedTdeeKcal <= MaxObservedKcal
        && observed.ObservedWeight >= 0
        && observed.ObservedWeight <= 1;

    /// <summary>One German line for the reason of a target version.</summary>
    public static string ReasonText(EnergyDerivation derivation)
    {
        ArgumentNullException.ThrowIfNull(derivation);
        EnergyDerivationResults results = derivation.Results;
        string factor = German(results.Factor);
        string activity = derivation.Inputs.Mode == EnergyMode.Quick
            ? $"PAL ×{factor}"
            : $"Alltag ×{factor} + Sport {German(results.SportKcalPerDay ?? 0)}";
        string observed = derivation.Observed is { } blend
            ? $" · Verlauf {German(Round(blend.ObservedTdeeKcal))} kcal (Anteil {German(Round(blend.ObservedWeight * 100))} %)"
            : "";
        return $"Mifflin-St Jeor {German(results.BmrKcal)} · {activity} · "
            + $"{GoalText(derivation.Inputs, results.RatePercent)}{observed}";
    }

    private static string GoalText(EnergyDerivationInputs inputs, int ratePercent)
    {
        if (inputs.Goal == EnergyGoal.Maintain) return "±0 % (Halten)";
        string sign = ratePercent < 0 ? "−" : "+";
        string goal = inputs.Goal == EnergyGoal.Lose ? "Diät" : "Aufbau";
        string rate = inputs.Rate switch
        {
            _ when inputs.CustomRatePercent is not null => "eigenes Tempo",
            EnergyRate.Slow => "langsam",
            EnergyRate.Moderate => "moderat",
            _ => "schnell",
        };
        return $"{sign}{German(Math.Abs(ratePercent))} % ({goal}, {rate})";
    }

    internal static string German(double value) => value.ToString("#,0.###", GermanNumbers);

    /// <summary>
    /// The results of the formula, blended with <paramref name="observed"/>; rounding happens only here. The
    /// <paramref name="effective"/> results check the loss limit of an own pace before the macros, as the limit names
    /// the pace that fits; the pure formula next to a blend checks neither and limits its carbohydrates to 0 g.
    /// </summary>
    private static Computed Compute(EnergyDerivationInputs inputs, EnergyObservedInput? observed, bool effective)
    {
        double bmr = MifflinStJeor(inputs);
        Activity activity = inputs.Mode == EnergyMode.Quick ? QuickActivity(inputs, bmr) : DetailedActivity(inputs, bmr);
        double formulaTdee = activity.Tdee;
        double effectiveTdee = observed is null
            ? formulaTdee
            : (formulaTdee * (1 - observed.ObservedWeight)) + (observed.ObservedTdeeKcal * observed.ObservedWeight);
        double shift = effectiveTdee - formulaTdee;
        int ratePercent = RatePercent(inputs);
        int adjustment = Round(effectiveTdee * ratePercent / 100);
        if (effective) CheckLossLimit(inputs, effectiveTdee, adjustment);
        int tdee = Round(effectiveTdee);
        double? restTdee = activity.Detail is { } rest ? rest.RestTdee + shift : null;
        int? restDay = restTdee is { } restValue ? Round(restValue) + adjustment : null;
        int trainingDay = restTdee is { } trainingRest
            ? Round(trainingRest + activity.Detail!.SessionNet) + adjustment
            : tdee + adjustment;
        Macros macros = MacrosFor(inputs, restDay ?? trainingDay, effective);
        var results = new EnergyDerivationResults
        {
            BmrKcal = Round(bmr),
            Comparisons = Comparisons(inputs),
            Factor = activity.Factor,
            RestTdeeKcal = restTdee is { } restOutput ? Round(restOutput) : null,
            SportKcalPerDay = activity.Detail is { } sport ? Round(sport.SportPerDay) : null,
            SessionNetKcal = activity.Detail is { } session ? Round(session.SessionNet) : null,
            TdeeKcal = tdee,
            FormulaTdeeKcal = Round(formulaTdee),
            TdeeSource = observed is null ? FormulaSource : BlendedSource,
            RatePercent = ratePercent,
            AdjustmentKcal = adjustment,
            RestDayKcal = restDay,
            TrainingDayKcal = trainingDay,
            ProteinG = macros.Protein,
            FatG = macros.Fat,
            RestDayCarbsG = restDay is { } restKcal ? macros.CarbsFor(restKcal) : null,
            TrainingDayCarbsG = macros.CarbsFor(trainingDay),
        };
        return new Computed(results, formulaTdee, effectiveTdee);
    }

    private static double MifflinStJeor(EnergyDerivationInputs inputs) =>
        (10 * inputs.WeightKg) + (6.25 * inputs.HeightCm) - (5 * inputs.AgeYears)
        + (inputs.Sex == EnergySex.Male ? 5 : -161);

    private static EnergyComparisons Comparisons(EnergyDerivationInputs inputs)
    {
        double harrisBenedict = inputs.Sex == EnergySex.Male
            ? 66.47 + (13.7 * inputs.WeightKg) + (5 * inputs.HeightCm) - (6.8 * inputs.AgeYears)
            : 665.1 + (9.6 * inputs.WeightKg) + (1.8 * inputs.HeightCm) - (4.78 * inputs.AgeYears);
        return new EnergyComparisons
        {
            HarrisBenedictKcal = Round(harrisBenedict),
            KatchMcArdleKcal = inputs.BodyFatPercent is { } bodyFat
                ? Round(370 + (21.6 * (inputs.WeightKg * (1 - (bodyFat / 100)))))
                : null,
        };
    }

    private static Activity QuickActivity(EnergyDerivationInputs inputs, double bmr)
    {
        double factor = inputs.PalLevel switch
        {
            EnergyPalLevel.Sedentary => 1.2,
            EnergyPalLevel.Light => 1.375,
            EnergyPalLevel.Moderate => 1.55,
            EnergyPalLevel.Very => 1.725,
            _ => 1.9,
        };
        return new Activity(factor, bmr * factor, null);
    }

    private static Activity DetailedActivity(EnergyDerivationInputs inputs, double bmr)
    {
        double factor = inputs.DailyActivityLevel switch
        {
            EnergyDailyActivityLevel.Sedentary => 1.35,
            EnergyDailyActivityLevel.Light => 1.45,
            EnergyDailyActivityLevel.Active => 1.55,
            _ => 1.65,
        };
        double weeklySport = 0;
        double sessionsPerWeek = 0;
        foreach (EnergySession session in inputs.Sessions)
        {
            weeklySport += session.PerWeek * SessionNetKcal(session, inputs.WeightKg, bmr);
            sessionsPerWeek += session.PerWeek;
        }

        var detail = new SportDetail(bmr * factor, weeklySport / 7, sessionsPerWeek > 0 ? weeklySport / sessionsPerWeek : 0);
        return new Activity(factor, detail.RestTdee + detail.SportPerDay, detail);
    }

    /// <summary>Energy above the basal metabolic rate, so rest energy does not count twice.</summary>
    private static double SessionNetKcal(EnergySession session, double weightKg, double bmr) =>
        session.Minutes / 60.0
        * Math.Max(0, (EnergyActivityKinds.Met[session.Kind].For(session.Intensity) * weightKg) - (bmr / 24));

    /// <summary>
    /// An own pace to lose must not exceed 1 % of the body weight per week (the same calculation as the warning); the
    /// fixed steps keep their warning.
    /// </summary>
    private static void CheckLossLimit(EnergyDerivationInputs inputs, double tdee, int adjustmentKcal)
    {
        if (inputs.Goal != EnergyGoal.Lose || inputs.CustomRatePercent is not { } percent) return;
        if (!ExceedsLossLimit(adjustmentKcal, inputs.WeightKg)) return;
        int allowed = percent - 1;
        while (allowed > 0 && ExceedsLossLimit(Round(tdee * -allowed / 100), inputs.WeightKg)) allowed--;
        throw new EnergyCalculationException(EnergyCalculationErrors.RateAboveLimit, ["customRatePercent"], allowed);
    }

    private static bool ExceedsLossLimit(int adjustmentKcal, double weightKg) =>
        Math.Abs(adjustmentKcal) * 7.0 / 7700 > MaxLossPerWeekFraction * weightKg;

    /// <summary>Percent of the total expenditure of the fast step; from here an own pace warns too.</summary>
    private static int FastPercent(EnergyGoal goal) => goal == EnergyGoal.Lose ? 20 : 15;

    private static int RatePercent(EnergyDerivationInputs inputs) => (inputs.Goal, inputs.Rate) switch
    {
        (EnergyGoal.Lose, _) when inputs.CustomRatePercent is { } custom => -custom,
        (EnergyGoal.Gain, _) when inputs.CustomRatePercent is { } custom => custom,
        (EnergyGoal.Lose, EnergyRate.Slow) => -10,
        (EnergyGoal.Lose, EnergyRate.Moderate) => -15,
        (EnergyGoal.Lose, EnergyRate.Fast) => -20,
        (EnergyGoal.Gain, EnergyRate.Slow) => 5,
        (EnergyGoal.Gain, EnergyRate.Moderate) => 10,
        (EnergyGoal.Gain, EnergyRate.Fast) => 15,
        _ => 0,
    };

    /// <summary>Fat in grams: a quarter of the lower target, at least 0.8 g per kg.</summary>
    internal static int FatFor(double weightKg, double lowerKcal) =>
        Round(Math.Max(0.8 * weightKg, 0.25 * lowerKcal / 9));

    /// <summary>
    /// Protein and fat are the same on both days; fat follows the lower target. Only <paramref name="effective"/>
    /// targets must leave carbohydrates, the pure formula next to a blend names 0 g instead.
    /// </summary>
    private static Macros MacrosFor(EnergyDerivationInputs inputs, int lowerKcal, bool effective)
    {
        var macros = new Macros(
            Round(inputs.ProteinGPerKg * inputs.WeightKg), FatFor(inputs.WeightKg, lowerKcal), AtLeastZero: !effective);
        // The other day has at least as many kcal, so the lower target decides.
        if (macros.CarbsFor(lowerKcal) < 0) throw new EnergyCalculationException(EnergyCalculationErrors.MacrosExceedEnergy);
        return macros;
    }

    private static List<string> Warnings(EnergyDerivationInputs inputs, int adjustmentKcal)
    {
        var warnings = new List<string>();
        bool customFast = inputs.CustomRatePercent is { } custom && custom >= FastPercent(inputs.Goal);
        if (inputs.Rate == EnergyRate.Fast || customFast) warnings.Add(EnergyWarnings.FastRate);
        double weeklyKcal = Math.Abs(adjustmentKcal) * 7.0;
        if (inputs.Goal == EnergyGoal.Lose && weeklyKcal / 7700 > 0.01 * inputs.WeightKg)
        {
            warnings.Add(EnergyWarnings.CutAboveOnePercentPerWeek);
        }
        if (inputs.Goal == EnergyGoal.Gain && weeklyKcal / 5500 > 0.005 * inputs.WeightKg)
        {
            warnings.Add(EnergyWarnings.GainAboveHalfPercentPerWeek);
        }
        return warnings;
    }

    private static List<string> Sources(EnergyDerivationInputs inputs)
    {
        var sources = new List<string> { "Mifflin 1990" };
        if (inputs.Mode == EnergyMode.Detailed) sources.AddRange(["NASEM 2023", "Herrmann 2024"]);
        if (inputs.Goal == EnergyGoal.Gain) sources.AddRange(["Iraki 2019", "Helms 2023"]);
        if (inputs.Goal == EnergyGoal.Lose) sources.AddRange(["Helms 2014", "Garthe 2011"]);
        if (inputs.BodyFatPercent is not null) sources.Add("Katch-McArdle");
        return sources;
    }

    private static int Round(double value) => (int)Math.Round(value, MidpointRounding.AwayFromZero);

    /// <summary>Rounded results with the unrounded pure and effective total expenditure.</summary>
    private sealed record Computed(EnergyDerivationResults Results, double FormulaTdee, double EffectiveTdee);

    /// <summary>Unrounded activity; <paramref name="Detail"/> is null in the quick mode.</summary>
    private sealed record Activity(double Factor, double Tdee, SportDetail? Detail);

    private sealed record SportDetail(double RestTdee, double SportPerDay, double SessionNet);

    private sealed record Macros(int Protein, int Fat, bool AtLeastZero)
    {
        public int CarbsFor(int kilocalories)
        {
            int carbs = (int)Math.Floor((kilocalories - (4 * Protein) - (9 * Fat)) / 4.0);
            return AtLeastZero ? Math.Max(0, carbs) : carbs;
        }
    }
}
