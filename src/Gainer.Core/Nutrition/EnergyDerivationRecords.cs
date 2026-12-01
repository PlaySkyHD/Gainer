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

    /// <summary>
    /// With a <see cref="EnergyDerivationRecordRequest.Limit"/> the limit of a recalculation applies first; values of
    /// the adjustment take precedence over it.
    /// </summary>
    /// <exception cref="EnergyCalculationException">
    /// <c>invalidInput</c> for a body goal of another direction, wrong origins, an invalid previous target or values
    /// outside the limits of a target phase; <c>macrosExceedEnergy</c> when protein and fat leave no carbohydrates.
    /// </exception>
    public static EnergyAdoption Create(EnergyDerivationRecordRequest request)
    {
        ArgumentNullException.ThrowIfNull(request);
        EnergyDerivation derivation = request.Derivation;
        if (derivation.Inputs.Goal != GoalFor(request.BodyGoal.Kind)) throw Invalid("bodyGoal");
        EnergyInputOrigins origins = Origins(derivation.Inputs, request.Origins);
        EnergyAdoptedTargets original = Calculated(derivation.Results);
        double weightKg = derivation.Inputs.WeightKg;
        LimitStep? limit = Limit(weightKg, original, request.Limit);
        EnergyTargetAdjustment? combined = Combine(limit?.Adjustment, request.Adjustment);
        double followingFatG = FollowingFat(weightKg, original, combined);
        EnergyAdoptedTargets adopted = Adopt(original, combined, followingFatG);
        EnergyAdoptedTargets proposed = limit?.Applied.Final ?? original;
        bool adjusted = adopted != proposed;
        var record = new EnergyDerivationRecord
        {
            AlgorithmVersion = derivation.AlgorithmVersion,
            Inputs = derivation.Inputs,
            FormulaResults = derivation.FormulaResults ?? derivation.Results,
            Results = Results(derivation.Results, adopted),
            Warnings = derivation.Warnings,
            Sources = derivation.Sources,
            RateTargetKgPerWeek = RateTarget(derivation.Inputs.Goal, derivation.Results.AdjustmentKcal),
            Observed = derivation.Observed,
            InputOrigins = origins,
            BodyGoal = request.BodyGoal,
            RecalculationLimit = limit?.Applied,
            AdjustedByUser = adjusted,
            UserAdjustment = adjusted ? new EnergyUserAdjustment(proposed, adopted) : null,
        };
        string reason = EnergyCalculator.ReasonText(derivation)
            + (limit is null ? "" : LimitText(limit.Applied))
            + (adjusted ? AdjustmentText(proposed, adopted, followingFatG) : "");
        return new EnergyAdoption(record, adopted, reason);
    }

    /// <summary>
    /// The limit as a pure kcal change of both days; null when the new main target differs from the previous one by
    /// at most <see cref="EnergyRecalculationLimit.MaxChangeKcal"/>. Compares whole hundredths.
    /// </summary>
    private static LimitStep? Limit(double weightKg, EnergyAdoptedTargets calculated, EnergyRecalculationLimit? limit)
    {
        if (limit is null) return null;
        if (!IsWithin(limit.PreviousKcal, NutritionLimits.MaxDailyKilocalories))
        {
            throw Invalid("recalculationLimit.previousKcal");
        }

        const long maxChange = EnergyRecalculationLimit.MaxChangeKcal * 100L;
        long previous = WholeHundredths(limit.PreviousKcal);
        long calculatedMain = WholeHundredths(calculated.TrainingDay.Kilocalories);
        long delta = calculatedMain - previous;
        if (Math.Abs(delta) <= maxChange) return null;
        long capped = delta > 0 ? previous + maxChange : previous - maxChange;
        double correction = (capped - calculatedMain) / 100.0;
        var adjustment = new EnergyTargetAdjustment(
            new EnergyDayAdjustment(calculated.TrainingDay.Kilocalories + correction),
            calculated.RestDay is { } rest ? new EnergyDayAdjustment(rest.Kilocalories + correction) : null);
        EnergyAdoptedTargets limited = Adopt(calculated, adjustment, FollowingFat(weightKg, calculated, adjustment));
        return new LimitStep(
            new EnergyAppliedLimit(
                EnergyRecalculationLimit.MaxChangeKcal, limit.PreviousKcal, correction, calculated, limited),
            adjustment);
    }

    /// <summary>Values of the user take precedence over the limited kcal.</summary>
    private static EnergyTargetAdjustment? Combine(EnergyTargetAdjustment? limited, EnergyTargetAdjustment? user) =>
        limited is null
            ? user
            : new EnergyTargetAdjustment(
                CombineDay(limited.TrainingDay, user?.TrainingDay),
                CombineDay(limited.RestDay, user?.RestDay));

    private static EnergyDayAdjustment? CombineDay(EnergyDayAdjustment? limited, EnergyDayAdjustment? user) =>
        limited is null || user is null
            ? user ?? limited
            : user with { Kilocalories = user.Kilocalories ?? limited.Kilocalories };

    /// <summary>„ · begrenzt auf ±200 kcal, berechnet: Trainingstag 3.138, Ruhetag 2.730 kcal“.</summary>
    private static string LimitText(EnergyAppliedLimit limit) =>
        $" · begrenzt auf ±{limit.MaxChangeKcal} kcal, berechnet: {KilocaloriesText(limit.Original)}";

    /// <summary>Weeks of 7 days; a kilogram gained counts 5,500 kcal, a kilogram lost 7,700 kcal.</summary>
    private static double RateTarget(EnergyGoal goal, int adjustmentKcal) => goal switch
    {
        EnergyGoal.Gain => adjustmentKcal * 7 / 5500.0,
        EnergyGoal.Lose => adjustmentKcal * 7 / 7700.0,
        _ => 0,
    };

    /// <summary>
    /// Every used value needs an origin, one per session; the origin of an unused value is dropped. Only the weight
    /// and the body fat come from a check-in.
    /// </summary>
    private static EnergyInputOrigins Origins(EnergyDerivationInputs inputs, EnergyInputOrigins given)
    {
        EnergyValueOrigin? bodyFat = inputs.BodyFatPercent is null ? null : given.BodyFatPercent;
        EnergyValueOrigin? daily = inputs.DailyActivityLevel is null ? null : given.DailyActivityLevel;
        EnergyValueOrigin? pal = inputs.PalLevel is null ? null : given.PalLevel;
        (string Field, bool Applies)[] checks =
        [
            ("inputOrigins.weightKg", given.WeightKg is not (EnergyValueOrigin.CheckIn or EnergyValueOrigin.Manual)),
            ("inputOrigins.bodyFatPercent", !FitsBodyFat(inputs.BodyFatPercent is not null, bodyFat)),
            ("inputOrigins.dailyActivityLevel", !FitsLevel(inputs.DailyActivityLevel is not null, daily)),
            ("inputOrigins.palLevel", !FitsLevel(inputs.PalLevel is not null, pal)),
            ("inputOrigins.sessions", given.Sessions.Count != inputs.Sessions.Count
                || !given.Sessions.All(origin => IsSuggestedOrManual(origin))),
        ];
        Require(checks.Where(check => check.Applies).Select(check => check.Field));
        return new EnergyInputOrigins(given.WeightKg, bodyFat, daily, pal, [.. given.Sessions]);
    }

    private static bool FitsOverride(bool used, EnergyValueOrigin? origin) =>
        !used || (origin is { } value && IsSuggestedOrManual(value));

    /// <summary>Body fat may also come from a check-in (a smart scale through Apple Health).</summary>
    private static bool FitsBodyFat(bool used, EnergyValueOrigin? origin) =>
        FitsOverride(used, origin) || (used && origin == EnergyValueOrigin.CheckIn);

    /// <summary>A level may also come from the previous calculated target.</summary>
    private static bool FitsLevel(bool used, EnergyValueOrigin? origin) =>
        FitsOverride(used, origin) || (used && origin == EnergyValueOrigin.PreviousTarget);

    private static bool IsSuggestedOrManual(EnergyValueOrigin origin) =>
        origin is EnergyValueOrigin.Suggested or EnergyValueOrigin.Manual;

    private static EnergyAdoptedTargets Calculated(EnergyDerivationResults results) => new(
        new EnergyDayValues(results.TrainingDayKcal, results.ProteinG, results.TrainingDayCarbsG, results.FatG),
        results.RestDayKcal is { } restKcal
            ? new EnergyDayValues(restKcal, results.ProteinG, results.RestDayCarbsG!.Value, results.FatG)
            : null);

    /// <summary>
    /// The fat that follows the adopted kcal, the same on both days: as in the calculator it comes from the rest-day
    /// target, in the quick mode from the only one. Unchanged kcal give the calculated fat. A target outside the limits
    /// keeps the calculated fat, so only its kcal are named as invalid.
    /// </summary>
    private static double FollowingFat(double weightKg, EnergyAdoptedTargets original, EnergyTargetAdjustment? adjustment)
    {
        (EnergyDayValues lower, EnergyDayAdjustment? change) = original.RestDay is { } rest
            ? (rest, adjustment?.RestDay)
            : (original.TrainingDay, adjustment?.TrainingDay);
        double kilocalories = Day.AdoptedKilocalories(lower, change);
        return IsWithin(kilocalories, NutritionLimits.MaxDailyKilocalories)
            ? EnergyCalculator.FatFor(weightKg, kilocalories)
            : lower.FatG;
    }

    /// <summary>
    /// Changed values are kept. Unchanged protein stays as calculated, unchanged fat follows the adopted kcal, and
    /// carbohydrates that were not changed carry the rest of the kcal, as in the calculator.
    /// </summary>
    private static EnergyAdoptedTargets Adopt(
        EnergyAdoptedTargets original, EnergyTargetAdjustment? adjustment, double followingFatG)
    {
        if (adjustment?.RestDay is not null && original.RestDay is null) throw Invalid(RestDay);
        List<Day> days = [Day.From(TrainingDay, original.TrainingDay, adjustment?.TrainingDay, followingFatG)];
        if (original.RestDay is { } rest) days.Add(Day.From(RestDay, rest, adjustment?.RestDay, followingFatG));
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

    /// <summary>
    /// The calculator results (blended when the derivation is) with the adopted values; replaced fields keep their place.
    /// </summary>
    private static JsonObject Results(EnergyDerivationResults calculated, EnergyAdoptedTargets adopted)
    {
        JsonObject results = JsonSerializer.SerializeToNode(calculated, EnergyCalculator.JsonOptions)!.AsObject();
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
    private static string AdjustmentText(
        EnergyAdoptedTargets original, EnergyAdoptedTargets adopted, double followingFatG)
    {
        var parts = new List<string>();
        if (!SameHundredths(original.TrainingDay.Kilocalories, adopted.TrainingDay.Kilocalories)
            || !SameHundredths(original.RestDay?.Kilocalories, adopted.RestDay?.Kilocalories))
        {
            parts.Add(KilocaloriesText(adopted));
        }

        if (MacrosChanged(original.TrainingDay, adopted.TrainingDay, followingFatG)
            || (original.RestDay is { } rest && MacrosChanged(rest, adopted.RestDay!, followingFatG)))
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

    /// <summary>Fat and carbohydrates that only follow the new kcal do not count as changed.</summary>
    private static bool MacrosChanged(EnergyDayValues original, EnergyDayValues adopted, double followingFatG) =>
        !SameHundredths(original.ProteinG, adopted.ProteinG)
        || ChangedOnItsOwn(original.FatG, adopted.FatG, followingFatG)
        || ChangedOnItsOwn(
            original.CarbsG, adopted.CarbsG, RemainingCarbs(adopted.Kilocalories, adopted.ProteinG, adopted.FatG));

    private static bool ChangedOnItsOwn(double original, double adopted, double following) =>
        !SameHundredths(adopted, original) && !SameHundredths(adopted, following);

    /// <summary>
    /// Compares exactly, as whole hundredths: the precision a target phase stores. Null equals only null.
    /// </summary>
    private static bool SameHundredths(double? left, double? right) => Hundredths(left) == Hundredths(right);

    private static long? Hundredths(double? value) => value is { } given ? WholeHundredths(given) : null;

    private static long WholeHundredths(double value) => (long)Math.Round(value * 100, MidpointRounding.AwayFromZero);

    private static double RemainingCarbs(double kilocalories, double proteinG, double fatG) =>
        Math.Floor((kilocalories - (4 * proteinG) - (9 * fatG)) / 4.0);

    private static void Require(IEnumerable<string> invalidFields)
    {
        string[] fields = [.. invalidFields];
        if (fields.Length > 0) throw new EnergyCalculationException(EnergyCalculationErrors.InvalidInput, fields);
    }

    private static EnergyCalculationException Invalid(string field) =>
        new(EnergyCalculationErrors.InvalidInput, [field]);

    /// <summary>An applied limit and the kcal change that produced it.</summary>
    private sealed record LimitStep(EnergyAppliedLimit Applied, EnergyTargetAdjustment Adjustment);

    /// <summary>One day with the user's values applied.</summary>
    private sealed record Day(string Name, EnergyDayValues Values, bool CarbsGiven)
    {
        public static double AdoptedKilocalories(EnergyDayValues original, EnergyDayAdjustment? change) =>
            Entered(change?.Kilocalories) ?? original.Kilocalories;

        public static Day From(
            string name, EnergyDayValues original, EnergyDayAdjustment? change, double followingFatG)
        {
            double kilocalories = AdoptedKilocalories(original, change);
            double protein = Entered(change?.ProteinG) ?? original.ProteinG;
            double fat = Entered(change?.FatG) ?? followingFatG;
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
