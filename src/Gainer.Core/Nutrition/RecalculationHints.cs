using System.Globalization;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace Gainer.Core.Nutrition;

/// <summary>
/// Why a recalculation is suggested, in the order of the checks; the first that applies is named. <see cref="Step"/>:
/// the target was limited to ±200 kcal and the next step is due.
/// </summary>
[JsonConverter(typeof(EnergyEnumConverter<RecalculationReason>))]
public enum RecalculationReason { BodyGoal, Weight, Expenditure, DailyActivity, Step, Age }

/// <summary>The weight of the check-in of one local day.</summary>
public sealed record RecalculationWeight(DateOnly LocalDate, double WeightKg);

/// <summary>Personal data; when something is missing, the expenditure comparison is skipped.</summary>
public sealed record RecalculationPerson(EnergySex? Sex, DateOnly? BirthDate, double? HeightCm);

/// <summary>The target phase that applies today, as far as the check needs it.</summary>
public sealed record RecalculationTarget(DateOnly EffectiveFrom, NutritionTargetOrigin Origin, JsonElement? Derivation);

/// <summary>Everything the check needs, as plain values.</summary>
/// <param name="Weights">Check-in weights; per day the first entry counts.</param>
/// <param name="Suggestion">Current activity suggestions; null when they cannot be read.</param>
public sealed record RecalculationState(
    DateOnly Today,
    RecalculationTarget? Target,
    EnergyBodyGoalSnapshot? ActiveGoal,
    IReadOnlyList<RecalculationWeight> Weights,
    ActivitySuggestion? Suggestion,
    RecalculationPerson Person);

/// <summary>The suggestion to recalculate the calorie target, the same as in the app.</summary>
/// <param name="AgeDays">Days since the target phase started.</param>
/// <param name="WeightChangeKg">
/// Average minus calculated weight in hundredths; only for <see cref="RecalculationReason.Weight"/>.
/// </param>
/// <param name="ExpenditureChangeKcal">
/// New minus stored expenditure; only for <see cref="RecalculationReason.Expenditure"/>.
/// </param>
/// <param name="DailyActivityLevel">
/// The suggested daily level; only for <see cref="RecalculationReason.DailyActivity"/>.
/// </param>
public sealed record RecalculationHint(
    RecalculationReason Reason,
    int AgeDays,
    double? WeightChangeKg = null,
    int? ExpenditureChangeKcal = null,
    EnergyDailyActivityLevel? DailyActivityLevel = null);

/// <summary>
/// Whether and why the app suggests recalculating a calculated calorie target; a pure function. The app checks the
/// same in recalculation_hint.dart; both are checked against contracts/fixtures/recalculation-hint.json. Snoozing is
/// local to the device and not part of it.
/// </summary>
public static class RecalculationHints
{
    /// <summary>In the first days of a phase only a changed body goal counts.</summary>
    public const int QuietDays = 14;

    /// <summary>From this age the routine check suggests a recalculation.</summary>
    public const int RoutineDays = 28;

    /// <summary>Days up to and including today whose check-ins form the average weight.</summary>
    public const int WeightWindowDays = 7;

    /// <summary>Weight change in hundredths of a kilogram (2 kg) or per mille of the weight (2.5 %).</summary>
    public const int MinWeightChangeHundredths = 200;
    public const int MinWeightChangePermille = 25;

    /// <summary>Change of the expenditure, absolute or in percent, whichever is reached first.</summary>
    public const int MinExpenditureChangeKcal = 75;
    public const int MinExpenditureChangePercent = 3;

    private const string TrainingDayKcal = "trainingDayKcal";

    /// <summary>
    /// The first day of the calculated target phase <paramref name="target"/> belongs to. A calculated version that
    /// only switches the activity adjustment of the calculated version the day before, with the same derivation,
    /// continues its phase, so switching does not restart the age. A recalculation keeps the switch and starts a new
    /// phase. The app does the same in recalculation_hint.dart (<c>calculatedSince</c>).
    /// </summary>
    public static DateOnly CalculatedSince(NutritionTargetScheduleSnapshot schedule, NutritionTargetVersionDraft target)
    {
        ArgumentNullException.ThrowIfNull(schedule);
        ArgumentNullException.ThrowIfNull(target);
        NutritionTargetVersionDraft start = target;
        for (int step = 0; step < schedule.Versions.Count; step++)
        {
            if (schedule.GetEffective(start.EffectiveFrom.AddDays(-1)) is not { } previous
                || !ContinuesPhase(previous, start))
            {
                break;
            }

            start = previous;
        }

        return start.EffectiveFrom;
    }

    private static bool ContinuesPhase(NutritionTargetVersionDraft previous, NutritionTargetVersionDraft next) =>
        previous.Origin == NutritionTargetOrigin.Calculated
        && previous.ActivityAdjustment != next.ActivityAdjustment
        && previous.Derivation is { } before
        && next.Derivation is { } after
        && JsonElement.DeepEquals(before, after);

    /// <summary>Null for a manual target, without an active body goal or without a readable derivation.</summary>
    public static RecalculationHint? Evaluate(RecalculationState state)
    {
        ArgumentNullException.ThrowIfNull(state);
        if (state.Target is not { Origin: NutritionTargetOrigin.Calculated } target
            || state.ActiveGoal is not { } goal
            || TryParse(target.Derivation) is not { } record)
        {
            return null;
        }

        var context = new Context(state, record, state.Today.DayNumber - target.EffectiveFrom.DayNumber);
        if (GoalKey(goal) != GoalKey(record.BodyGoal)) return context.Hint(RecalculationReason.BodyGoal);
        if (context.AgeDays < QuietDays) return null;
        return WeightHint(context) ?? ActivityHint(context) ?? StepHint(context) ?? AgeHint(context);
    }

    /// <summary>
    /// Kind and target parameters of a body goal; the weight in hundredths. Id, start weight and start date do not
    /// count, so a goal created again with the same kind and target is no change.
    /// </summary>
    public static string GoalKey(EnergyBodyGoalSnapshot goal)
    {
        ArgumentNullException.ThrowIfNull(goal);
        return string.Join('|',
            goal.Kind.ToString(),
            Hundredths((double)goal.TargetWeightKg).ToString(CultureInfo.InvariantCulture),
            goal.TargetDate?.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture) ?? "");
    }

    /// <summary>Whether the weight changed enough; whole hundredths, so the limits apply exactly.</summary>
    public static bool WeightChanged(double calculatedKg, double averageKg)
    {
        long change = Math.Abs(Hundredths(averageKg - calculatedKg));
        return change >= MinWeightChangeHundredths
            || change * 1000 >= Hundredths(calculatedKg) * MinWeightChangePermille;
    }

    /// <summary>Whether the expenditure changed enough.</summary>
    public static bool ExpenditureChanged(int calculatedKcal, int currentKcal)
    {
        int change = Math.Abs(currentKcal - calculatedKcal);
        return change >= MinExpenditureChangeKcal || change * 100 >= calculatedKcal * MinExpenditureChangePercent;
    }

    /// <summary>Average check-in weight of the last days up to and including today, one value per day.</summary>
    public static double? AverageWeight(IReadOnlyList<RecalculationWeight> weights, DateOnly today)
    {
        ArgumentNullException.ThrowIfNull(weights);
        DateOnly from = today.AddDays(1 - WeightWindowDays);
        var byDay = new Dictionary<DateOnly, double>();
        foreach (RecalculationWeight weight in weights.Where(item => item.LocalDate >= from && item.LocalDate <= today))
        {
            byDay.TryAdd(weight.LocalDate, weight.WeightKg);
        }

        return byDay.Count == 0 ? null : byDay.Values.Sum() / byDay.Count;
    }

    /// <summary>The newest check-in weight up to today, as in the calculator; without one the stored weight.</summary>
    public static double CurrentWeight(IReadOnlyList<RecalculationWeight> weights, DateOnly today, double savedKg)
    {
        ArgumentNullException.ThrowIfNull(weights);
        RecalculationWeight? newest = null;
        foreach (RecalculationWeight weight in weights.Where(item => item.LocalDate <= today))
        {
            if (newest is null || weight.LocalDate > newest.LocalDate) newest = weight;
        }

        return newest?.WeightKg ?? savedKg;
    }

    /// <summary>
    /// The input of a recalculation: current personal data and <paramref name="weightKg"/>, without body fat. The stored
    /// activity with current suggestions: a suggested daily level follows the current suggestion, a suggested session
    /// the current suggestion of its kind. Manual values stay and new kinds are not added. Without a readable
    /// suggestion everything stays. Direction, rate or own pace and protein as stored.
    /// </summary>
    public static EnergyCalculatorInput Input(
        EnergyDerivationRecord saved,
        RecalculationPerson person,
        double weightKg,
        ActivitySuggestion? suggestion,
        DateOnly today)
    {
        ArgumentNullException.ThrowIfNull(saved);
        ArgumentNullException.ThrowIfNull(person);
        EnergyDerivationInputs inputs = saved.Inputs;
        bool detailed = inputs.Mode == EnergyMode.Detailed;
        return new EnergyCalculatorInput
        {
            Sex = person.Sex,
            BirthDate = person.BirthDate,
            OnDate = today,
            HeightCm = person.HeightCm,
            WeightKg = weightKg,
            Mode = inputs.Mode,
            PalLevel = detailed ? null : inputs.PalLevel,
            DailyActivityLevel = detailed ? DailyLevel(saved, suggestion) : null,
            Sessions = detailed ? Sessions(saved, suggestion) : [],
            Goal = inputs.Goal,
            Rate = inputs.Rate,
            CustomRatePercent = inputs.CustomRatePercent,
            ProteinGPerKg = inputs.ProteinGPerKg,
        };
    }

    /// <summary>A stored derivation, or null for another format.</summary>
    public static EnergyDerivationRecord? TryParse(JsonElement? derivation)
    {
        if (derivation is not { ValueKind: JsonValueKind.Object } element) return null;
        try
        {
            EnergyDerivationRecord? record = element.Deserialize<EnergyDerivationRecord>(EnergyCalculator.JsonOptions);
            return record is not null && record.InputOrigins.Sessions.Count == record.Inputs.Sessions.Count
                ? record
                : null;
        }
        catch (JsonException)
        {
            return null;
        }
    }

    private static EnergyDailyActivityLevel? DailyLevel(EnergyDerivationRecord saved, ActivitySuggestion? suggestion) =>
        saved.InputOrigins.DailyActivityLevel == EnergyValueOrigin.Suggested
            && suggestion?.DailyActivityLevel is { } level
            ? level
            : saved.Inputs.DailyActivityLevel;

    /// <summary>
    /// Manual sessions stay. A suggested session follows the current suggestion of its kind and drops out without one.
    /// Kinds the derivation does not hold as a suggestion are not added: a deleted session stays deleted.
    /// </summary>
    private static List<EnergySession> Sessions(EnergyDerivationRecord saved, ActivitySuggestion? suggestion)
    {
        IReadOnlyList<EnergySession> stored = saved.Inputs.Sessions;
        if (suggestion is null) return [.. stored];
        var current = new Dictionary<string, EnergySession>();
        foreach (EnergySession session in suggestion.Sessions) current.TryAdd(session.Kind, session);
        var sessions = new List<EnergySession>();
        for (int index = 0; index < stored.Count; index++)
        {
            EnergySession session = stored[index];
            if (saved.InputOrigins.Sessions[index] == EnergyValueOrigin.Manual) sessions.Add(session);
            else if (current.TryGetValue(session.Kind, out EnergySession? refreshed)) sessions.Add(refreshed);
        }

        return sessions;
    }

    private static RecalculationHint? WeightHint(Context context)
    {
        double? average = AverageWeight(context.State.Weights, context.State.Today);
        double calculated = context.Record.Inputs.WeightKg;
        return average is { } value && WeightChanged(calculated, value)
            ? context.Hint(RecalculationReason.Weight, weightChangeKg: Hundredths(value - calculated) / 100.0)
            : null;
    }

    /// <summary>Expenditure and daily level from the same recalculation.</summary>
    private static RecalculationHint? ActivityHint(Context context)
    {
        RecalculationState state = context.State;
        EnergyDerivationRecord record = context.Record;
        // The formula basis, also when the target was blended with the observed expenditure.
        int saved = record.FormulaResults.FormulaTdeeKcal;
        if (Expenditure(context) is { } current && ExpenditureChanged(saved, current))
        {
            return context.Hint(RecalculationReason.Expenditure, expenditureChangeKcal: current - saved);
        }

        EnergyDailyActivityLevel? level = record.Inputs.Mode == EnergyMode.Detailed
            ? DailyLevel(record, state.Suggestion)
            : null;
        return level == record.Inputs.DailyActivityLevel
            ? null
            : context.Hint(RecalculationReason.DailyActivity, dailyActivityLevel: level);
    }

    /// <summary>The recalculated expenditure; null when the calculation is not possible.</summary>
    private static int? Expenditure(Context context)
    {
        RecalculationState state = context.State;
        EnergyDerivationRecord record = context.Record;
        double weightKg = CurrentWeight(state.Weights, state.Today, record.Inputs.WeightKg);
        try
        {
            return EnergyCalculator
                .Calculate(Input(record, state.Person, weightKg, state.Suggestion, state.Today))
                .Results.TdeeKcal;
        }
        catch (EnergyCalculationException)
        {
            return null;
        }
    }

    /// <summary>
    /// A limited phase whose main target is not the calculated one yet: „Große Sprünge schrittweise, nächste Prüfung in
    /// 2 Wochen“.
    /// </summary>
    private static RecalculationHint? StepHint(Context context)
    {
        EnergyDerivationRecord record = context.Record;
        if (record.RecalculationLimit is not { } limit
            || record.Results[TrainingDayKcal]?.GetValue<double>() is not { } adopted)
        {
            return null;
        }

        return Hundredths(adopted) == Hundredths(limit.Original.TrainingDay.Kilocalories)
            ? null
            : context.Hint(RecalculationReason.Step);
    }

    private static RecalculationHint? AgeHint(Context context) =>
        context.AgeDays >= RoutineDays ? context.Hint(RecalculationReason.Age) : null;

    private static long Hundredths(double value) => (long)Math.Round(value * 100, MidpointRounding.AwayFromZero);

    /// <summary>What all triggers of one check share.</summary>
    private sealed record Context(RecalculationState State, EnergyDerivationRecord Record, int AgeDays)
    {
        public RecalculationHint Hint(
            RecalculationReason reason,
            double? weightChangeKg = null,
            int? expenditureChangeKcal = null,
            EnergyDailyActivityLevel? dailyActivityLevel = null) =>
            new(reason, AgeDays, weightChangeKg, expenditureChangeKcal, dailyActivityLevel);
    }
}
