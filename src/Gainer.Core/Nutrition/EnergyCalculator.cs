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

    /// <summary>Planned loss at most 1 % of the body weight per week.</summary>
    private const double MaxLossPerWeekFraction = 0.01;

    private static readonly NumberFormatInfo GermanNumbers = new() { NumberDecimalSeparator = ",", NumberGroupSeparator = "." };

    /// <summary>Serializer options for <see cref="EnergyDerivation"/> as JSON.</summary>
    public static JsonSerializerOptions JsonOptions { get; } = new(JsonSerializerDefaults.Web);

    /// <exception cref="EnergyCalculationException">Missing or invalid input, minor, or macros above the target.</exception>
    public static EnergyDerivation Calculate(EnergyCalculatorInput input)
    {
        ArgumentNullException.ThrowIfNull(input);
        EnergyDerivationInputs inputs = EnergyInputNormalization.Normalize(input);
        EnergyDerivationResults results = Results(inputs);
        return new EnergyDerivation
        {
            AlgorithmVersion = AlgorithmVersion,
            Inputs = inputs,
            Results = results,
            Warnings = Warnings(inputs, results.AdjustmentKcal),
            Sources = Sources(inputs),
        };
    }

    /// <summary>One German line for the reason of a target version.</summary>
    public static string ReasonText(EnergyDerivation derivation)
    {
        ArgumentNullException.ThrowIfNull(derivation);
        EnergyDerivationResults results = derivation.Results;
        string factor = German(results.Factor);
        string activity = derivation.Inputs.Mode == EnergyMode.Quick
            ? $"PAL ×{factor}"
            : $"Alltag ×{factor} + Sport {German(results.SportKcalPerDay ?? 0)}";
        return $"Mifflin-St Jeor {German(results.BmrKcal)} · {activity} · {GoalText(derivation.Inputs, results.RatePercent)}";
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

    private static EnergyDerivationResults Results(EnergyDerivationInputs inputs)
    {
        double bmr = MifflinStJeor(inputs);
        Activity activity = inputs.Mode == EnergyMode.Quick ? QuickActivity(inputs, bmr) : DetailedActivity(inputs, bmr);
        int ratePercent = RatePercent(inputs);
        int adjustment = Round(activity.Tdee * ratePercent / 100);
        CheckLossLimit(inputs, activity.Tdee, adjustment);
        int tdee = Round(activity.Tdee);
        int? restDay = activity.Detail is { } rest ? Round(rest.RestTdee) + adjustment : null;
        int trainingDay = activity.Detail is { } training
            ? Round(training.RestTdee + training.SessionNet) + adjustment
            : tdee + adjustment;
        Macros macros = MacrosFor(inputs, restDay ?? trainingDay);
        return new EnergyDerivationResults
        {
            BmrKcal = Round(bmr),
            Comparisons = Comparisons(inputs),
            Factor = activity.Factor,
            RestTdeeKcal = activity.Detail is { } detail ? Round(detail.RestTdee) : null,
            SportKcalPerDay = activity.Detail is { } sport ? Round(sport.SportPerDay) : null,
            SessionNetKcal = activity.Detail is { } session ? Round(session.SessionNet) : null,
            TdeeKcal = tdee,
            FormulaTdeeKcal = tdee,
            TdeeSource = FormulaSource,
            RatePercent = ratePercent,
            AdjustmentKcal = adjustment,
            RestDayKcal = restDay,
            TrainingDayKcal = trainingDay,
            ProteinG = macros.Protein,
            FatG = macros.Fat,
            RestDayCarbsG = restDay is { } restKcal ? macros.CarbsFor(restKcal) : null,
            TrainingDayCarbsG = macros.CarbsFor(trainingDay),
        };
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

    /// <summary>Protein and fat are the same on both days; fat follows the lower target.</summary>
    private static Macros MacrosFor(EnergyDerivationInputs inputs, int lowerKcal)
    {
        var macros = new Macros(Round(inputs.ProteinGPerKg * inputs.WeightKg), FatFor(inputs.WeightKg, lowerKcal));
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

    /// <summary>Unrounded activity; <paramref name="Detail"/> is null in the quick mode.</summary>
    private sealed record Activity(double Factor, double Tdee, SportDetail? Detail);

    private sealed record SportDetail(double RestTdee, double SportPerDay, double SessionNet);

    private sealed record Macros(int Protein, int Fat)
    {
        public int CarbsFor(int kilocalories) => (int)Math.Floor((kilocalories - (4 * Protein) - (9 * Fat)) / 4.0);
    }
}
