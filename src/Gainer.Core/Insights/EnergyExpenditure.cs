using System.Globalization;
using System.Text.Json;
using Gainer.Core.Nutrition;

namespace Gainer.Core.Insights;

/// <summary>
/// The intake of one local day, chosen once: the meal diary when it has entries, otherwise the kcal of the check-in.
/// <paramref name="Meals"/> counts the different meals of the diary entries; <paramref name="TargetKilocalories"/> is
/// the target of the day (rest-day target included), null without a target version.
/// </summary>
public sealed record EnergyIntakeDay(
    DateOnly Date,
    decimal Kilocalories,
    int Meals,
    string Source,
    decimal? TargetKilocalories);

/// <summary>Whether a day was logged completely enough to count, version <see cref="AlgorithmVersion"/>.</summary>
public static class NutritionCompleteDays
{
    public const string AlgorithmVersion = "nutrition-complete-day-v1";

    /// <summary>A diary day needs entries in at least this many different meals.</summary>
    public const int MinMeals = 2;

    public static bool IsComplete(EnergyIntakeDay day)
    {
        ArgumentNullException.ThrowIfNull(day);
        const decimal targetShare = 0.5m;
        const decimal withoutTargetKcal = 1200m;
        decimal minimum = day.TargetKilocalories is { } target ? target * targetShare : withoutTargetKcal;
        return day.Kilocalories >= minimum && (day.Source != NutritionSources.MealDiary || day.Meals >= MinMeals);
    }
}

/// <summary>Why no observed expenditure is given; several can apply.</summary>
public static class EnergyExpenditureReasons
{
    public const string NotEnoughCompleteDays = "notEnoughCompleteDays";
    public const string NotEnoughWeighIns = "notEnoughWeighIns";
    public const string InvalidObservedEstimate = "invalidObservedEstimate";
}

/// <summary>The inputs of one window; days and weights outside it are ignored.</summary>
public sealed record EnergyExpenditureInput(
    DateOnly Through,
    IReadOnlyCollection<EnergyIntakeDay> Days,
    IReadOnlyCollection<WeightPoint> Weights,
    decimal? FormulaTdeeKcal);

/// <summary>The unrounded result of one window; <see cref="ToFigures"/> rounds it for output.</summary>
public sealed record EnergyExpenditureEstimate(
    DateOnly WindowFrom,
    DateOnly WindowThrough,
    int CompleteDays,
    int WeighIns,
    decimal? AvgIntakeKcal,
    decimal? TrendKgPerDay,
    decimal? EnergyDensityKcalPerKg,
    decimal? ObservedTdeeKcal,
    decimal? FormulaTdeeKcal,
    decimal? ObservedWeight,
    decimal? BlendedTdeeKcal,
    IReadOnlyList<string> Reasons)
{
    /// <summary>kcal as whole numbers, trend per week and weight with two decimals, half away from zero.</summary>
    public EnergyExpenditureFigures ToFigures() => new(
        EnergyExpenditure.AlgorithmVersion,
        WindowFrom,
        WindowThrough,
        CompleteDays,
        WeighIns,
        Kcal(AvgIntakeKcal),
        TrendKgPerDay is { } perDay ? Hundredths(perDay * 7m) : null,
        Kcal(EnergyDensityKcalPerKg),
        Kcal(ObservedTdeeKcal),
        Kcal(FormulaTdeeKcal),
        ObservedWeight is { } weight ? Hundredths(weight) : null,
        Kcal(BlendedTdeeKcal),
        Reasons);

    private static int? Kcal(decimal? value) =>
        value is { } kcal ? (int)decimal.Round(kcal, 0, MidpointRounding.AwayFromZero) : null;

    private static decimal Hundredths(decimal value) => decimal.Round(value, 2, MidpointRounding.AwayFromZero);
}

/// <summary>One window as the API and the assistant return it.</summary>
public sealed record EnergyExpenditureFigures(
    string AlgorithmVersion,
    DateOnly WindowFrom,
    DateOnly WindowThrough,
    int CompleteDays,
    int WeighIns,
    int? AvgIntakeKcal,
    decimal? TrendKgPerWeek,
    int? EnergyDensityKcalPerKg,
    int? ObservedTdeeKcal,
    int? FormulaTdeeKcal,
    decimal? ObservedWeight,
    int? BlendedTdeeKcal,
    IReadOnlyList<string> Reasons);

/// <summary>The window up to the requested day and, computed on its own, the window that ends 7 days earlier.</summary>
public sealed record EnergyExpenditureResult(EnergyExpenditureEstimate Current, EnergyExpenditureEstimate PreviousWeek);

/// <summary>
/// Observed total energy expenditure <c>tdee-observed-v1</c>, a pure function: the average intake of the complete days
/// minus the energy of the weight trend, blended with the formula value. Rounding happens only in
/// <see cref="EnergyExpenditureEstimate.ToFigures"/>. Checked against contracts/fixtures/observed-tdee.json.
/// </summary>
public static class EnergyExpenditure
{
    public const string AlgorithmVersion = "tdee-observed-v1";
    public const int WindowDays = 28;

    /// <summary>The previous window ends this many days earlier.</summary>
    public const int PreviousWeekOffsetDays = 7;
    public const int MinCompleteDays = 14;
    public const int MinWeighIns = 8;

    /// <summary>Complete days beyond the minimum until the observed value reaches its full weight.</summary>
    public const int BlendRampDays = 14;

    /// <summary>The weight of the observed value once the ramp is complete.</summary>
    public const double MaxObservedWeight = 0.8;

    public static DateOnly WindowStart(DateOnly through) => through.AddDays(1 - WindowDays);

    public static EnergyExpenditureResult Calculate(EnergyExpenditureInput current, EnergyExpenditureInput previousWeek) =>
        new(Estimate(current), Estimate(previousWeek));

    public static EnergyExpenditureEstimate Estimate(EnergyExpenditureInput input)
    {
        ArgumentNullException.ThrowIfNull(input);
        const decimal lossDensity = 7700m;
        const decimal gainDensity = 5500m;
        DateOnly from = WindowStart(input.Through);
        decimal[] complete = input.Days
            .Where(day => day.Date >= from && day.Date <= input.Through)
            .GroupBy(day => day.Date)
            .Select(group => group.Last())
            .Where(NutritionCompleteDays.IsComplete)
            .Select(day => day.Kilocalories)
            .ToArray();
        (int weighIns, decimal? kgPerDay) = InsightAlgorithms.WeightTrend(input.Weights, from, input.Through);
        decimal? average = complete.Length == 0 ? null : complete.Sum() / complete.Length;
        decimal? density = null;
        if (kgPerDay is { } slope) density = slope > 0 ? gainDensity : lossDensity;
        var reasons = new List<string>();
        if (complete.Length < MinCompleteDays) reasons.Add(EnergyExpenditureReasons.NotEnoughCompleteDays);
        if (weighIns < MinWeighIns) reasons.Add(EnergyExpenditureReasons.NotEnoughWeighIns);
        decimal? observed = reasons.Count == 0 ? average!.Value - (kgPerDay!.Value * density!.Value) : null;
        if (observed <= 0)
        {
            reasons.Add(EnergyExpenditureReasons.InvalidObservedEstimate);
            observed = null;
        }

        (decimal? weight, decimal? blended) = Blend(observed, input.FormulaTdeeKcal, complete.Length);
        return new EnergyExpenditureEstimate(
            from,
            input.Through,
            complete.Length,
            weighIns,
            average,
            kgPerDay,
            density,
            observed,
            input.FormulaTdeeKcal,
            weight,
            blended,
            reasons);
    }

    /// <summary>
    /// The weight of the observed value by the number of complete days, as <see cref="Blend"/> uses it with a formula
    /// value, in double like the app's <c>ObservedExpenditures.weightFor</c>. The calculator blends with it when the
    /// estimate had no formula value (weight 1), because the calculator has its own formula.
    /// </summary>
    public static double ObservedWeightFor(int completeDays) =>
        Math.Clamp((completeDays - MinCompleteDays) / (double)BlendRampDays, 0.0, 1.0) * MaxObservedWeight;

    /// <summary>
    /// What the calculator blends with a window, as the app does (<c>ObservedExpenditures.blendInput</c>): null without
    /// an observed value or with another algorithm version. Without a formula value of the server (weight 1) the weight
    /// follows <see cref="ObservedWeightFor"/>, because the calculator has its own formula.
    /// </summary>
    public static EnergyObservedInput? BlendInput(EnergyExpenditureFigures window)
    {
        ArgumentNullException.ThrowIfNull(window);
        if (window.ObservedTdeeKcal is not { } observed || window.AlgorithmVersion != AlgorithmVersion) return null;
        double? weight = window.FormulaTdeeKcal is null ? ObservedWeightFor(window.CompleteDays) : (double?)window.ObservedWeight;
        return weight is { } used
            ? new EnergyObservedInput
            {
                AlgorithmVersion = window.AlgorithmVersion,
                WindowFrom = Iso(window.WindowFrom),
                WindowThrough = Iso(window.WindowThrough),
                CompleteDays = window.CompleteDays,
                WeighIns = window.WeighIns,
                ObservedTdeeKcal = observed,
                ObservedWeight = used,
            }
            : null;
    }

    private static string Iso(DateOnly date) => date.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);

    /// <summary>Without an observed value nothing is blended; without a formula value the observed one applies.</summary>
    private static (decimal? Weight, decimal? Blended) Blend(decimal? observed, decimal? formula, int completeDays)
    {
        const decimal maxObservedWeight = (decimal)MaxObservedWeight;
        if (observed is not { } value) return (null, null);
        if (formula is not { } basis) return (1m, value);
        decimal ramp = Math.Clamp((decimal)(completeDays - MinCompleteDays) / BlendRampDays, 0m, 1m);
        decimal weight = ramp * maxObservedWeight;
        return (weight, (basis * (1 - weight)) + (value * weight));
    }
}

/// <summary>Where the formula value of <see cref="EnergyExpenditure"/> comes from.</summary>
public static class EnergyExpenditureFormula
{
    private const string BlendedSource = "blended";
    private const string ObservedPrefix = "observed";

    /// <summary>
    /// The formula value of a calculated target phase: <c>results.formulaTdeeKcal</c>; for older derivations without it
    /// <c>results.tdeeKcal</c> unless the results were blended; otherwise recalculated from the stored inputs on
    /// <paramref name="onDate"/>. Null when nothing of that is usable.
    /// </summary>
    public static decimal? FromDerivation(JsonElement? derivation, DateOnly onDate)
    {
        if (derivation is not { ValueKind: JsonValueKind.Object } element) return null;
        if (element.TryGetProperty("results", out JsonElement results) && results.ValueKind == JsonValueKind.Object)
        {
            if (Positive(results, "formulaTdeeKcal") is { } formula) return formula;
            if (!IsBlended(results) && Positive(results, "tdeeKcal") is { } tdee) return tdee;
        }

        return FromInputs(element, onDate);
    }

    /// <summary>
    /// <c>kcal-calc-v1</c> in the detailed mode from the personal data, the newest weight and the activity suggestions,
    /// with the goal to maintain: the total expenditure does not depend on the goal. Null when something is missing or
    /// the calculator refuses.
    /// </summary>
    public static decimal? FromProfile(
        EnergySex? sex,
        DateOnly? birthDate,
        decimal? heightCm,
        decimal? weightKg,
        ActivitySuggestion suggestion,
        DateOnly onDate)
    {
        ArgumentNullException.ThrowIfNull(suggestion);
        return Formula(new EnergyCalculatorInput
        {
            Sex = sex,
            BirthDate = birthDate,
            OnDate = onDate,
            HeightCm = (double?)heightCm,
            WeightKg = (double?)weightKg,
            Mode = EnergyMode.Detailed,
            DailyActivityLevel = suggestion.DailyActivityLevel,
            Sessions = suggestion.Sessions,
            Goal = EnergyGoal.Maintain,
        });
    }

    private static decimal? FromInputs(JsonElement derivation, DateOnly onDate)
    {
        if (!derivation.TryGetProperty("inputs", out JsonElement stored)) return null;
        EnergyDerivationInputs? inputs;
        try
        {
            inputs = stored.Deserialize<EnergyDerivationInputs>(EnergyCalculator.JsonOptions);
        }
        catch (JsonException)
        {
            return null;
        }

        return inputs is null ? null : Formula(new EnergyCalculatorInput
        {
            Sex = inputs.Sex,
            // The stored age on the given day.
            BirthDate = onDate.AddYears(-inputs.AgeYears),
            OnDate = onDate,
            HeightCm = inputs.HeightCm,
            WeightKg = inputs.WeightKg,
            BodyFatPercent = inputs.BodyFatPercent,
            Mode = inputs.Mode,
            PalLevel = inputs.PalLevel,
            DailyActivityLevel = inputs.DailyActivityLevel,
            Sessions = inputs.Sessions,
            Goal = inputs.Goal,
            Rate = inputs.Rate,
            ProteinGPerKg = inputs.ProteinGPerKg,
        });
    }

    private static decimal? Formula(EnergyCalculatorInput input)
    {
        try
        {
            return EnergyCalculator.Calculate(input).Results.FormulaTdeeKcal;
        }
        catch (EnergyCalculationException)
        {
            return null;
        }
    }

    private static bool IsBlended(JsonElement results) =>
        (results.TryGetProperty("tdeeSource", out JsonElement source)
            && source.ValueKind == JsonValueKind.String
            && source.GetString() == BlendedSource)
        || results.EnumerateObject().Any(property =>
            property.Name.StartsWith(ObservedPrefix, StringComparison.Ordinal) && property.Value.ValueKind != JsonValueKind.Null);

    private static decimal? Positive(JsonElement results, string name) =>
        results.TryGetProperty(name, out JsonElement value)
            && value.ValueKind == JsonValueKind.Number
            && value.TryGetDecimal(out decimal number)
            && number > 0
            ? number
            : null;
}
