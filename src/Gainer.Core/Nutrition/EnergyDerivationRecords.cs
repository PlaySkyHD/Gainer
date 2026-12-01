using System.Text.Json;
using System.Text.Json.Nodes;
using Gainer.Core.BodyTracking;

namespace Gainer.Core.Nutrition;

/// <summary>
/// Builds the stored derivation of a calculated target from a calculator result, the body goal, the origins of the
/// inputs and optional changes of the user; a pure function. The app builds the same in
/// energy_derivation_record.dart; both are checked against contracts/fixtures/energy-derivation-record.json.
/// </summary>
public static class EnergyDerivationRecords
{
    private const string TrainingDay = "trainingDay";
    private const string RestDay = "restDay";
    private const string CarbsField = "carbsG";

    /// <summary>The calculator goal that belongs to the direction of a body goal.</summary>
    public static EnergyGoal GoalFor(BodyGoalKind kind) => kind switch
    {
        BodyGoalKind.Bulk => EnergyGoal.Gain,
        BodyGoalKind.Cut => EnergyGoal.Lose,
        _ => EnergyGoal.Maintain,
    };

    /// <exception cref="EnergyCalculationException">
    /// <c>invalidInput</c> for a body goal of another direction, wrong origins or values outside the limits of a target
    /// phase; <c>macrosExceedEnergy</c> when protein and fat leave no carbohydrates.
    /// </exception>
    public static EnergyAdoption Create(EnergyDerivationRecordRequest request)
    {
        ArgumentNullException.ThrowIfNull(request);
        EnergyDerivation derivation = request.Derivation;
        if (derivation.Inputs.Goal != GoalFor(request.BodyGoal.Kind)) throw Invalid("bodyGoal");
        EnergyInputOrigins origins = Origins(derivation.Inputs, request.Origins);
        EnergyAdoptedTargets original = Calculated(derivation.Results);
        EnergyAdoptedTargets adopted = Adopt(original, request.Adjustment);
        bool adjusted = adopted != original;
        var record = new EnergyDerivationRecord
        {
            AlgorithmVersion = derivation.AlgorithmVersion,
            Inputs = derivation.Inputs,
            FormulaResults = derivation.Results,
            Results = Results(derivation.Results, adopted),
            Warnings = derivation.Warnings,
            Sources = derivation.Sources,
            RateTargetKgPerWeek = RateTarget(derivation.Inputs.Goal, derivation.Results.AdjustmentKcal),
            InputOrigins = origins,
            BodyGoal = request.BodyGoal,
            AdjustedByUser = adjusted,
            UserAdjustment = adjusted ? new EnergyUserAdjustment(original, adopted) : null,
        };
        string reason = EnergyCalculator.ReasonText(derivation);
        return new EnergyAdoption(record, adopted, adjusted ? reason + AdjustmentText(original, adopted) : reason);
    }

    /// <summary>Weeks of 7 days; a kilogram gained counts 5,500 kcal, a kilogram lost 7,700 kcal.</summary>
    private static double RateTarget(EnergyGoal goal, int adjustmentKcal) => goal switch
    {
        EnergyGoal.Gain => adjustmentKcal * 7 / 5500.0,
        EnergyGoal.Lose => adjustmentKcal * 7 / 7700.0,
        _ => 0,
    };

    /// <summary>
    /// Every used value needs an origin, one per session; the origin of an unused value is dropped. Only the weight
    /// comes from a check-in.
    /// </summary>
    private static EnergyInputOrigins Origins(EnergyDerivationInputs inputs, EnergyInputOrigins given)
    {
        EnergyValueOrigin? bodyFat = inputs.BodyFatPercent is null ? null : given.BodyFatPercent;
        EnergyValueOrigin? daily = inputs.DailyActivityLevel is null ? null : given.DailyActivityLevel;
        EnergyValueOrigin? pal = inputs.PalLevel is null ? null : given.PalLevel;
        (string Field, bool Applies)[] checks =
        [
            ("inputOrigins.weightKg", given.WeightKg is not (EnergyValueOrigin.CheckIn or EnergyValueOrigin.Manual)),
            ("inputOrigins.bodyFatPercent", !FitsOverride(inputs.BodyFatPercent is not null, bodyFat)),
            ("inputOrigins.dailyActivityLevel", !FitsOverride(inputs.DailyActivityLevel is not null, daily)),
            ("inputOrigins.palLevel", !FitsOverride(inputs.PalLevel is not null, pal)),
            ("inputOrigins.sessions", given.Sessions.Count != inputs.Sessions.Count
                || !given.Sessions.All(origin => IsSuggestedOrManual(origin))),
        ];
        Require(checks.Where(check => check.Applies).Select(check => check.Field));
        return new EnergyInputOrigins(given.WeightKg, bodyFat, daily, pal, [.. given.Sessions]);
    }

    private static bool FitsOverride(bool used, EnergyValueOrigin? origin) =>
        !used || (origin is { } value && IsSuggestedOrManual(value));

    private static bool IsSuggestedOrManual(EnergyValueOrigin origin) =>
        origin is EnergyValueOrigin.Suggested or EnergyValueOrigin.Manual;

    private static EnergyAdoptedTargets Calculated(EnergyDerivationResults results) => new(
        new EnergyDayValues(results.TrainingDayKcal, results.ProteinG, results.TrainingDayCarbsG, results.FatG),
        results.RestDayKcal is { } restKcal
            ? new EnergyDayValues(restKcal, results.ProteinG, results.RestDayCarbsG!.Value, results.FatG)
            : null);

    /// <summary>
    /// Changed values are kept. Unchanged protein and fat stay as calculated, and carbohydrates that were not changed
    /// carry the difference to the kcal, as in the calculator.
    /// </summary>
    private static EnergyAdoptedTargets Adopt(EnergyAdoptedTargets original, EnergyTargetAdjustment? adjustment)
    {
        if (adjustment?.RestDay is not null && original.RestDay is null) throw Invalid(RestDay);
        List<Day> days = [Day.From(TrainingDay, original.TrainingDay, adjustment?.TrainingDay)];
        if (original.RestDay is { } rest) days.Add(Day.From(RestDay, rest, adjustment?.RestDay));
        CheckLimits(days);
        return new EnergyAdoptedTargets(days[0].Values, days.Count > 1 ? days[1].Values : null);
    }

    /// <summary>The rules of a target phase: every value above 0 and within the daily limits.</summary>
    private static void CheckLimits(List<Day> days)
    {
        Require(days.SelectMany(GivenOutOfRange));
        if (days.Any(day => day.Values.CarbsG <= 0))
        {
            throw new EnergyCalculationException(EnergyCalculationErrors.MacrosExceedEnergy);
        }

        Require(days
            .Where(day => !IsWithin(day.Values.CarbsG, NutritionLimits.MaxDailyMacroGrams))
            .Select(day => $"{day.Name}.{CarbsField}"));
    }

    private static IEnumerable<string> GivenOutOfRange(Day day)
    {
        (string Field, double Value, decimal Max, bool Given)[] checks =
        [
            ("kcal", day.Values.Kilocalories, NutritionLimits.MaxDailyKilocalories, true),
            ("proteinG", day.Values.ProteinG, NutritionLimits.MaxDailyMacroGrams, true),
            (CarbsField, day.Values.CarbsG, NutritionLimits.MaxDailyMacroGrams, day.CarbsGiven),
            ("fatG", day.Values.FatG, NutritionLimits.MaxDailyMacroGrams, true),
        ];
        return checks
            .Where(check => check.Given && !IsWithin(check.Value, check.Max))
            .Select(check => $"{day.Name}.{check.Field}");
    }

    // False for NaN, so only finite numbers pass.
    private static bool IsWithin(double value, decimal max) => value > 0 && value <= (double)max;

    /// <summary>The formula results with the adopted values; replaced fields keep their place.</summary>
    private static JsonObject Results(EnergyDerivationResults formula, EnergyAdoptedTargets adopted)
    {
        JsonObject results = JsonSerializer.SerializeToNode(formula, EnergyCalculator.JsonOptions)!.AsObject();
        results["restDayKcal"] = adopted.RestDay?.Kilocalories;
        results["trainingDayKcal"] = adopted.TrainingDay.Kilocalories;
        results["proteinG"] = adopted.TrainingDay.ProteinG;
        results["fatG"] = adopted.TrainingDay.FatG;
        results["restDayCarbsG"] = adopted.RestDay?.CarbsG;
        results["trainingDayCarbsG"] = adopted.TrainingDay.CarbsG;
        results["restDayProteinG"] = adopted.RestDay?.ProteinG;
        results["restDayFatG"] = adopted.RestDay?.FatG;
        return results;
    }

    /// <summary>Names the new kcal and whether grams were changed on their own.</summary>
    private static string AdjustmentText(EnergyAdoptedTargets original, EnergyAdoptedTargets adopted)
    {
        var parts = new List<string>();
        if (original.TrainingDay.Kilocalories != adopted.TrainingDay.Kilocalories
            || original.RestDay?.Kilocalories != adopted.RestDay?.Kilocalories)
        {
            parts.Add(KilocaloriesText(adopted));
        }

        if (MacrosChanged(original.TrainingDay, adopted.TrainingDay)
            || (original.RestDay is { } rest && MacrosChanged(rest, adopted.RestDay!)))
        {
            parts.Add("Makros");
        }

        return $" · angepasst: {string.Join(", ", parts)}";
    }

    private static string KilocaloriesText(EnergyAdoptedTargets adopted) =>
        adopted.RestDay is { } rest
            ? $"Trainingstag {EnergyCalculator.German(adopted.TrainingDay.Kilocalories)}, "
                + $"Ruhetag {EnergyCalculator.German(rest.Kilocalories)} kcal"
            : $"Ziel {EnergyCalculator.German(adopted.TrainingDay.Kilocalories)} kcal";

    /// <summary>Carbohydrates that only follow the new kcal do not count as changed.</summary>
    private static bool MacrosChanged(EnergyDayValues original, EnergyDayValues adopted) =>
        original.ProteinG != adopted.ProteinG
        || original.FatG != adopted.FatG
        || (adopted.CarbsG != original.CarbsG
            && adopted.CarbsG != RemainingCarbs(adopted.Kilocalories, adopted.ProteinG, adopted.FatG));

    private static double RemainingCarbs(double kilocalories, double proteinG, double fatG) =>
        Math.Floor((kilocalories - (4 * proteinG) - (9 * fatG)) / 4.0);

    private static void Require(IEnumerable<string> invalidFields)
    {
        string[] fields = [.. invalidFields];
        if (fields.Length > 0) throw new EnergyCalculationException(EnergyCalculationErrors.InvalidInput, fields);
    }

    private static EnergyCalculationException Invalid(string field) =>
        new(EnergyCalculationErrors.InvalidInput, [field]);

    /// <summary>One day with the user's values applied.</summary>
    private sealed record Day(string Name, EnergyDayValues Values, bool CarbsGiven)
    {
        public static Day From(string name, EnergyDayValues original, EnergyDayAdjustment? change)
        {
            double kilocalories = Entered(change?.Kilocalories) ?? original.Kilocalories;
            double protein = Entered(change?.ProteinG) ?? original.ProteinG;
            double fat = Entered(change?.FatG) ?? original.FatG;
            double? carbs = Entered(change?.CarbsG);
            return new Day(
                name,
                new EnergyDayValues(kilocalories, protein, carbs ?? RemainingCarbs(kilocalories, protein, fat), fat),
                carbs is not null);
        }

        /// <summary>Two decimals, as a target phase stores them.</summary>
        private static double? Entered(double? value) =>
            value is { } entered ? Math.Round(entered * 100, MidpointRounding.AwayFromZero) / 100 : null;
    }
}
