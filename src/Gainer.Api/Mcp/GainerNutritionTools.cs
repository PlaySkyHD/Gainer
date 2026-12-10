using System.ComponentModel;
using System.Text.Json;
using Gainer.Core.BodyTracking;
using Gainer.Core.Insights;
using Gainer.Core.Nutrition;
using Gainer.Core.Training;
using ModelContextProtocol;
using ModelContextProtocol.Server;

namespace Gainer.Api.Mcp;

/// <summary>Logged nutrition days, nutrition targets and saved meals.</summary>
[McpServerToolType]
public sealed class GainerNutritionTools(
    INutritionQueries nutrition,
    ISmartNutritionQueries smartNutrition,
    IInsightQueries insights,
    IWaterIntakeQueries water,
    INutritionDayTemplateQueries dayTemplates,
    ITrainingScheduleQueries schedules,
    IDailyActivityQueries dailyActivity,
    CalculatedTargetPlanner planner,
    RecalculationHintReader recalculation,
    TimeProvider timeProvider)
{
    private const int MaximumNutritionDays = 31;
    private const int MaximumWaterDays = 366;
    private const int MaximumScenarios = 6;

    /// <summary>About 100 years, as the app's endpoint allows.</summary>
    private const int MaximumThroughAgeDays = 36_525;

    [McpServerTool(Name = "get_nutrition_days", Title = "Ernährungstage", ReadOnly = true, Idempotent = true,
        OpenWorld = false, UseStructuredContent = true)]
    [Description("Logged nutrition per local day: every entry (entry ID, meal, local time HH:mm, product, brand, grams, pieces, kcal and macros), " +
        "the day totals, the day type the user chose (DayKind: Training or Rest, if set), the nutrition target version " +
        "in effect that day, the AutomaticDayKind from the training schedule (Training when a strength workout was " +
        "finished that day or a workout of the rhythm is due, done, missed or moved in there; otherwise Rest, also " +
        "without rhythm; omitted when no target version has a rest-day target) and AppliedTarget, the kcal and macros that apply as in the app: the rest-day target when the " +
        "version has one and the day counts as rest day (chosen DayKind, else AutomaticDayKind), otherwise the " +
        "version's target; AppliedTarget.DayKind is omitted when the version has no rest-day target. When the version " +
        "has the activity adjustment on (activity-adjustment-v1), AppliedTarget kcal and carbohydrates include it and " +
        "AppliedTarget.ActivityAdjustment explains it: 75 % of how far yesterday's active energy from Apple Health " +
        "(ReferenceDate) was above or below the mean of the up to 28 days before it with data and the same day type, " +
        "limited to -250..+1000 kcal (Limited), carbohydrates change by a quarter of it rounded down; Status NoData " +
        "(no active energy yesterday) or InsufficientHistory (fewer than 7 such days) add nothing. It is omitted when " +
        "the adjustment is off. " +
        "Days without entries have empty entries and zero totals. Defaults to today; at most 31 days.")]
    public async Task<NutritionDaysResult> GetNutritionDays(
        [Description("First local day (YYYY-MM-DD); default through.")] DateOnly? from = null,
        [Description("Last local day (YYYY-MM-DD); default today.")] DateOnly? through = null,
        CancellationToken cancellationToken = default)
    {
        (DateOnly start, DateOnly end) = McpDates.Range(timeProvider, from, through, 1, MaximumNutritionDays);
        IReadOnlyList<NutritionTargetVersionDraft> versions =
            (await smartNutrition.GetNutritionTargetScheduleAsync(cancellationToken))?.Versions ?? [];
        bool adjusts = versions.Any(version => version.ActivityAdjustment == true);
        // The activity adjustment of the first day reads the 29 days before it.
        DateOnly history = adjusts ? start.AddDays(-ActivityAdjustmentRule.WindowDays - 1) : start;
        IReadOnlyList<NutritionDaySnapshot> loaded = await nutrition.GetDaysAsync(history, end, cancellationToken);
        Dictionary<DateOnly, NutritionDaySnapshot> logged = loaded.ToDictionary(day => day.LocalDate);
        // The day kind only matters for versions with a rest-day target.
        TrainingScheduleProjection? projection = versions.Any(version => version.RestDay is not null)
            ? await schedules.ProjectionAsync(history, end, McpDates.Today(timeProvider), McpDates.TimeZone, cancellationToken)
            : null;
        NutritionDayKind AutomaticOn(DateOnly day) => projection?.AutomaticDayKind(day) ?? NutritionDayKind.Training;
        ActivityAdjustmentDays activity = NutritionAverages.AdjustmentDays(
            versions.Select(NutritionAverageTargets.Of).ToArray(),
            loaded.Select(day => new NutritionAverageDayInput(day.LocalDate, null, day.DayKind)),
            AutomaticOn,
            adjusts ? ActivityAdjustmentRule.ActiveEnergy(await dailyActivity.GetDaysAsync(history, end, cancellationToken)) : null);
        var days = new List<NutritionDayResult>();
        for (DateOnly day = start; day <= end; day = day.AddDays(1))
        {
            NutritionDaySnapshot? log = logged.GetValueOrDefault(day);
            NutritionTargetVersionDraft? target = EffectiveOn(versions, day);
            DateOnly date = day;
            days.Add(new NutritionDayResult(
                day,
                log?.DayKind,
                log?.Totals ?? NutritionTotals.Empty,
                (log?.Entries ?? []).Select(Entry).ToList(),
                target is null ? null : Target(target),
                projection?.AutomaticDayKind(day),
                target is null
                    ? null
                    : AppliedTarget(DayTarget.On(target, log?.DayKind, () => AutomaticOn(date)), activity.On(day))));
        }

        return new NutritionDaysResult(days);
    }

    [McpServerTool(Name = "get_nutrition_averages", Title = "Ernährungsdurchschnitt", ReadOnly = true,
        Idempotent = true, OpenWorld = false, UseStructuredContent = true)]
    [Description("The app's nutrition averages for the last 7 or 30 local days: the window ends today when today " +
        "has entries, otherwise yesterday, so an unstarted day does not lower the averages. Averages per logged day " +
        "(days with entries; empty days do not count) of kcal and of protein, carbohydrates, fat, fiber and salt in " +
        "grams (each over the logged days that have a value), how many logged days were within ±10 % of that day's " +
        "kcal target (inclusive) out of the logged days with a target, the average target, and the kcal per day " +
        "(omitted for days without entries). The target of a day is the target version in effect; its rest-day " +
        "target applies when the day counts as rest day: the day type the user chose, otherwise the AutomaticDayKind " +
        "of get_training_schedule (Training when a strength workout was finished that day or a workout of the rhythm " +
        "is due, done, missed or moved in there; otherwise Rest), as in the app. When the version has the activity " +
        "adjustment on, the kcal target includes it (AppliedTarget of get_nutrition_days).")]
    public async Task<NutritionAveragesResult> GetNutritionAverages(
        [Description("Window length in days: 7 or 30.")] int days = 7,
        CancellationToken cancellationToken = default)
    {
        if (days is not (7 or 30))
        {
            throw new McpException("days must be 7 or 30.");
        }

        DateOnly today = McpDates.Today(timeProvider);
        // The activity adjustment of the oldest day reads the 29 days before it.
        DateOnly from = today.AddDays(-days - ActivityAdjustmentRule.WindowDays - 1);
        NutritionAverageDayInput[] logged = (await nutrition.GetDaysAsync(from, today, cancellationToken))
            .Select(day => new NutritionAverageDayInput(day.LocalDate, day.Entries.Count > 0 ? day.Totals : null, day.DayKind))
            .ToArray();
        NutritionAverageTargetInput[] targets =
            ((await smartNutrition.GetNutritionTargetScheduleAsync(cancellationToken))?.Versions ?? [])
            .Select(NutritionAverageTargets.Of)
            .ToArray();
        // Without a rest-day target the day kind is never asked for, so the projection is not loaded.
        Func<DateOnly, NutritionDayKind> automaticDayKind = targets.Any(target => target.RestDayKilocalories is not null)
            ? (await schedules.ProjectionAsync(from, today, today, McpDates.TimeZone, cancellationToken)).AutomaticDayKind
            : _ => NutritionDayKind.Training;
        Dictionary<DateOnly, int>? activeEnergy = targets.Any(target => target.ActivityAdjustment)
            ? ActivityAdjustmentRule.ActiveEnergy(await dailyActivity.GetDaysAsync(from, today, cancellationToken))
            : null;
        NutritionAveragesSnapshot averages = NutritionAverages.Compute(
            logged, targets, today, days, automaticDayKind, activeEnergy);
        return new NutritionAveragesResult(
            averages.WindowDays,
            averages.From,
            averages.Through,
            averages.IncludesToday,
            averages.LoggedDays,
            Round(averages.AverageKilocalories),
            Round(averages.AverageProteinGrams),
            Round(averages.AverageCarbohydrateGrams),
            Round(averages.AverageFatGrams),
            Round(averages.AverageFiberGrams),
            Round(averages.AverageSaltGrams),
            Round(averages.AverageTargetKilocalories),
            averages.DaysWithinTarget,
            averages.DaysWithTarget,
            averages.Days
                .Select(day => new NutritionAverageDayResult(day.Date, Round(day.Kilocalories), Round(day.TargetKilocalories),
                    day.Kilocalories is null ? null : day.WithinTarget))
                .ToList());
    }

    [McpServerTool(Name = "get_energy_expenditure", Title = "Gesamtumsatz", ReadOnly = true, Idempotent = true,
        OpenWorld = false, UseStructuredContent = true)]
    [Description("How much the user really burns: the observed total energy expenditure (tdee-observed-v1) of the 28 " +
        "local days up to through (default yesterday), the same as the app's server. Only complete days count " +
        "(diary entries in at least 2 meals and at least 50 % of that day's kcal target, or 1200 kcal without a " +
        "target; check-in kcal only without diary entries; days without data are missing, not zero). observedTdeeKcal = " +
        "average kcal of the complete days minus the weight trend (kg per day) times 7700 kcal/kg (loss or flat) or " +
        "5500 kcal/kg (gain). blendedTdeeKcal mixes it with formulaTdeeKcal (the formula value of the calculated " +
        "target, otherwise of the calorie calculator from personal data and activity) with observedWeight up to " +
        "0.8. Below 14 complete days or 8 weigh-in days, or for a value of 0 or less, observedTdeeKcal and " +
        "blendedTdeeKcal are null and reasons says why. previousWeek is the window ending 7 days earlier. " +
        "An estimate, not a measurement; name the period.")]
    public async Task<EnergyExpenditureToolResult> GetEnergyExpenditure(
        [Description("Last local day of the window (YYYY-MM-DD); default yesterday, not after today.")] DateOnly? through = null,
        CancellationToken cancellationToken = default)
    {
        DateOnly today = McpDates.Today(timeProvider);
        if (through > today)
        {
            throw new McpException("through must not be after today.");
        }

        if (through is { } requested && today.DayNumber - requested.DayNumber > MaximumThroughAgeDays)
        {
            throw new McpException("through must be within 100 years of today.");
        }

        EnergyExpenditureResult result = await insights.EnergyExpenditureAsync(
            through ?? today.AddDays(-1), today, McpDates.TimeZone, cancellationToken);
        return EnergyExpenditureToolResult.From(result.Current.ToFigures(), result.PreviousWeek.ToFigures());
    }

    [McpServerTool(Name = "get_nutrition_targets", Title = "Ernährungsziele", ReadOnly = true, Idempotent = true,
        OpenWorld = false, UseStructuredContent = true)]
    [Description("All versions of the nutrition target schedule, oldest first: kcal, protein, carbohydrates and fat " +
        "in grams (and percent when entered so), fiber, salt, the separate rest-day target and the dates each version " +
        "applies. ActivityAdjustment is true when the version adjusts each day's kcal target to yesterday's active " +
        "energy from Apple Health (details per day in get_nutrition_days). Which of the two targets applies on a day is " +
        "in get_nutrition_days (AppliedTarget). Origin " +
        "Calculated means the user saved the target from the calorie calculator; Reason and Derivation explain it. " +
        "RecalculationHint is set when the app suggests recalculating today's calculated target, with the first " +
        "reason: BodyGoal (the active body goal differs from the one calculated for), Weight (7-day average at least " +
        "2 kg or 2.5 % from the calculation), Expenditure (recalculated total expenditure at least 75 kcal or 3 % " +
        "off), DailyActivity (suggested daily activity level changed), Step (the target was limited to ±200 kcal " +
        "and the next step is due) or Age (28 days or older); none in the first 14 days except BodyGoal. The app may " +
        "hide it on the device. Recalculate only when the user asks.")]
    public async Task<NutritionTargetsResult> GetNutritionTargets(CancellationToken cancellationToken = default)
    {
        NutritionTargetScheduleSnapshot? schedule = await smartNutrition.GetNutritionTargetScheduleAsync(cancellationToken);
        return new NutritionTargetsResult((schedule?.Versions ?? [])
            .OrderBy(version => version.EffectiveFrom)
            .Select(Target)
            .ToList())
        {
            RecalculationHint = await recalculation.ReadAsync(schedule, cancellationToken),
        };
    }

    [McpServerTool(Name = "preview_nutrition_targets", Title = "Kalorienziel berechnen (Vorschau)", ReadOnly = true,
        Idempotent = true, OpenWorld = false, UseStructuredContent = true)]
    [Description("Calculates calorie and macro targets with Gainer's calorie calculator (kcal-calc-v1) as the app does " +
        "and saves nothing. Only when the user explicitly asks for a calculation or recalculation. Inputs: the " +
        "personal data (birth date, height, sex), the newest check-in weight, the active body goal (its kind gives the " +
        "direction) and, in the detailed mode, the activity suggestions from the steps, workouts and cardio sessions " +
        "of the last 28 days up to yesterday; every argument overrides one of them. Derivation is exactly what " +
        "apply_calculated_nutrition_targets would store: formulaResults (pure calculation), results (the targets; " +
        "trainingDay fields are the main target, in the quick mode the only one), inputs and where they came from. " +
        "ActivitySuggestion explains the suggested values; inputOrigins says where each value came from (checkIn, " +
        "suggested, manual, or previousTarget: taken from the current calculated target because there was no " +
        "suggestion). As in the app, the total expenditure is blended with the observed one of the 28 days up to " +
        "yesterday (get_energy_expenditure) once there are enough complete days and weigh-ins: then " +
        "results.tdeeSource is blended, formulaResults stay the pure formula and derivation.observed names value, " +
        "window and weight. ObservedExpenditure says whether it was applied (Applied), with which weight, or why not " +
        "(Reasons, e.g. notEnoughCompleteDays); it is omitted when the estimate could not be read. Pace gives the " +
        "kcal adjustment, kg and % body weight per week (signed); goalProjection the weeks " +
        "to the target weight of the body goal as a range (min if the real expenditure is 10 % above the estimate, " +
        "max if 10 % below, null when the pace could then be zero): never promise a date. leanMass appears with " +
        "bodyFatPercent or a stored body fat (bodyFatCheckInDate names its check-in). scenarios compares further paces with the same inputs, each with its own error if it is not " +
        "possible. Every missing input is named in one tool error with how to add it; the calculator is only for " +
        "adults. An estimate, no measurement and no medical advice.")]
    public async Task<CalculatedTargetsPreview> PreviewNutritionTargets(
        [Description(CalculationArguments.ModeHelp)] EnergyMode? mode = null,
        [Description(CalculationArguments.PalLevelHelp)] EnergyPalLevel? palLevel = null,
        [Description(CalculationArguments.DailyActivityLevelHelp)] EnergyDailyActivityLevel? dailyActivityLevel = null,
        [Description(CalculationArguments.SessionsHelp)] IReadOnlyList<EnergySessionArgument>? sessions = null,
        [Description(CalculationArguments.RateHelp)] EnergyRate? rate = null,
        [Description(CalculationArguments.ProteinHelp)] double? proteinGPerKg = null,
        [Description(CalculationArguments.WeightHelp)] double? weightKg = null,
        [Description(CalculationArguments.RatePercentHelp)] int? ratePercent = null,
        [Description(CalculationArguments.BodyFatHelp)] double? bodyFatPercent = null,
        [Description("Further paces to compare with the same inputs, at most 6, each with rate or ratePercent, e.g. " +
            "[{rate: fast}, {ratePercent: 25}]. The main result keeps rate/ratePercent above.")]
        IReadOnlyList<RateScenarioArgument>? scenarios = null,
        CancellationToken cancellationToken = default)
    {
        if (scenarios is { Count: > MaximumScenarios })
        {
            throw new McpException($"At most {MaximumScenarios} scenarios per call.");
        }

        (CalculatedTargetPlan plan, IReadOnlyList<CalculatedScenarioPlan> compared) = await planner.PreviewAsync(
            new CalculationArguments(
                mode, palLevel, dailyActivityLevel, sessions, rate, proteinGPerKg, weightKg, ratePercent, bodyFatPercent),
            scenarios ?? [],
            cancellationToken);
        return CalculatedTargetsPreview.From(plan, scenarios is null ? null : compared);
    }

    [McpServerTool(Name = "list_saved_meals", Title = "Gespeicherte Gerichte", ReadOnly = true, Idempotent = true,
        OpenWorld = false, UseStructuredContent = true)]
    [Description("Saved (reusable) meals with their ID, components, standard portion, nutrition per component and " +
        "preparation notes (multi-line text such as oven temperature and time; null when empty).")]
    public async Task<SavedMealsResult> ListSavedMeals(
        [Description("Include archived meals.")] bool includeArchived = false,
        CancellationToken cancellationToken = default) =>
        new((await smartNutrition.GetReusableMealsAsync(includeArchived, cancellationToken))
            .Select(meal => new SavedMealResult(
                meal.ReusableMealId,
                meal.Name,
                meal.Description,
                meal.StandardPortion,
                meal.Status == ReusableMealStatus.Archived,
                meal.Components
                    .OrderBy(component => component.Position)
                    .Select(component => new SavedMealComponentResult(
                        component.Name, component.Brand, component.AmountGrams, component.Totals))
                    .ToList(),
                meal.PreparationNotes))
            .ToList());

    [McpServerTool(Name = "get_water", Title = "Wasser", ReadOnly = true, Idempotent = true, OpenWorld = false,
        UseStructuredContent = true)]
    [Description("Water drunk per local day in milliliters, oldest first; only days with a stored value are listed. " +
        "Defaults to today; at most 366 days. The daily water goal is stored only on the phone and is not available.")]
    public async Task<WaterResult> GetWater(
        [Description("First local day (YYYY-MM-DD); default through.")] DateOnly? from = null,
        [Description("Last local day (YYYY-MM-DD); default today.")] DateOnly? through = null,
        CancellationToken cancellationToken = default)
    {
        (DateOnly start, DateOnly end) = McpDates.Range(timeProvider, from, through, 1, MaximumWaterDays);
        return new WaterResult(start, end, (await water.GetDaysAsync(start, end, cancellationToken))
            .Select(day => new WaterDayResult(day.LocalDate, day.AmountMl))
            .ToList());
    }

    [McpServerTool(Name = "list_day_templates", Title = "Tagesvorlagen", ReadOnly = true, Idempotent = true,
        OpenWorld = false, UseStructuredContent = true)]
    [Description("Nutrition day templates (saved full days that can be applied to a day), by name: ID, day type the " +
        "template is meant for (training or rest day, if set), the entries (meal, product, brand, grams, pieces, " +
        "kcal and macros) and the template totals.")]
    public async Task<DayTemplatesResult> ListDayTemplates(CancellationToken cancellationToken = default) =>
        new((await dayTemplates.ListAsync(cancellationToken))
            .Select(template => new DayTemplateResult(
                template.TemplateId,
                template.Name,
                template.DayKind,
                template.Totals,
                template.Entries.Select(Entry).ToList()))
            .ToList());

    /// <summary>The version in effect on a day: the latest start on or before it, still running then.</summary>
    private static NutritionTargetVersionDraft? EffectiveOn(IReadOnlyList<NutritionTargetVersionDraft> versions, DateOnly day) =>
        versions
            .Where(version => version.EffectiveFrom <= day && (version.EffectiveUntil is null || version.EffectiveUntil >= day))
            .OrderByDescending(version => version.EffectiveFrom)
            .FirstOrDefault();

    private static AppliedTargetResult AppliedTarget(DayTargetValues baseTarget, ActivityAdjustmentResult adjustment)
    {
        DayTargetValues target = adjustment.ApplyTo(baseTarget);
        return new AppliedTargetResult(
            target.DayKind, target.DayKindChosen, target.Kilocalories, target.ProteinGrams, target.CarbohydrateGrams, target.FatGrams)
        {
            ActivityAdjustment = AppliedActivityAdjustmentResult.From(adjustment),
        };
    }

    private static decimal? Round(decimal? value) => TrainingStatistics.RoundForOutput(value);

    internal static NutritionEntryResult Entry(NutritionEntrySnapshot entry) => new(
        entry.Meal,
        entry.ProductName,
        entry.Brand,
        entry.AmountGrams,
        entry.Portion?.PieceCount,
        entry.Totals,
        entry.EntryId,
        entry.LocalTime is { } time ? NutritionMealTimes.Format(time) : null);

    internal static NutritionTargetResult Target(NutritionTargetVersionDraft target) => new(
        target.Name,
        target.Category,
        target.EffectiveFrom,
        target.EffectiveUntil,
        target.Kilocalories,
        target.ProteinGrams,
        target.CarbohydrateGrams,
        target.FatGrams,
        target.FiberGrams,
        target.SaltGrams,
        target.RestDay is { } rest
            ? new RestDayTargetResult(rest.Kilocalories, rest.ProteinGrams, rest.CarbohydrateGrams, rest.FatGrams)
            : null)
    {
        Origin = target.Origin,
        AlgorithmVersion = target.AlgorithmVersion,
        Reason = target.Reason,
        BodyGoalId = target.BodyGoalId,
        Derivation = target.Derivation,
        ActivityAdjustment = target.ActivityAdjustment ?? false,
    };
}

public sealed record NutritionDaysResult(IReadOnlyList<NutritionDayResult> Days);

public sealed record NutritionDayResult(
    DateOnly Date,
    NutritionDayKind? DayKind,
    NutritionTotals Totals,
    IReadOnlyList<NutritionEntryResult> Entries,
    NutritionTargetResult? Target,
    NutritionDayKind? AutomaticDayKind,
    AppliedTargetResult? AppliedTarget);

/// <summary>
/// Kcal and macros that apply on a day, including the activity adjustment; <paramref name="DayKind"/> is null when the
/// version has no rest-day target.
/// </summary>
public sealed record AppliedTargetResult(
    NutritionDayKind? DayKind,
    bool DayKindChosen,
    decimal Kilocalories,
    decimal ProteinGrams,
    decimal CarbohydrateGrams,
    decimal FatGrams)
{
    /// <summary>How the activity adjustment changed the target; null when the version has it off.</summary>
    public AppliedActivityAdjustmentResult? ActivityAdjustment { get; init; }
}

/// <summary>
/// The activity adjustment (activity-adjustment-v1) of a day as the app's day card shows it: <paramref name="AdjustmentKcal"/>
/// is added to the kcal target, <paramref name="CarbohydrateGrams"/> to the carbohydrates.
/// </summary>
/// <param name="ReferenceDate">Yesterday, the finished day whose active energy counts.</param>
/// <param name="ReferenceDayKind">Day type of the reference day; null when the version has no rest-day target.</param>
/// <param name="BaselineKcal">Mean active energy of the history days, whole kcal.</param>
/// <param name="BaselineDays">History days with data and the same day type, at most 28.</param>
/// <param name="DeviationKcal">Active energy of the reference day minus the mean.</param>
/// <param name="CreditPercent">Share of the deviation that counts.</param>
/// <param name="Limited">The adjustment was limited to -250 or +1000 kcal.</param>
public sealed record AppliedActivityAdjustmentResult(
    string AlgorithmVersion,
    ActivityAdjustmentStatus Status,
    int AdjustmentKcal,
    int CarbohydrateGrams,
    DateOnly? ReferenceDate,
    NutritionDayKind? ReferenceDayKind,
    int? ActiveEnergyKcal,
    int? BaselineKcal,
    int? BaselineDays,
    int? DeviationKcal,
    int CreditPercent,
    bool Limited)
{
    public static AppliedActivityAdjustmentResult? From(ActivityAdjustmentResult adjustment)
    {
        ArgumentNullException.ThrowIfNull(adjustment);
        if (adjustment.Status == ActivityAdjustmentStatus.Off) return null;
        return new AppliedActivityAdjustmentResult(
            ActivityAdjustmentRule.Algorithm,
            adjustment.Status,
            adjustment.AdjustmentKcal,
            adjustment.CarbohydrateGrams,
            adjustment.ReferenceDate,
            adjustment.ReferenceKind,
            adjustment.ActiveEnergyKcal,
            adjustment.BaselineKcal is { } baseline ? (int)Math.Round(baseline, MidpointRounding.AwayFromZero) : null,
            adjustment.BaselineDays,
            adjustment.DeviationKcal,
            ActivityAdjustmentRule.CreditPercent,
            adjustment.Limited);
    }
}

/// <summary>
/// A logged entry; <paramref name="EntryId"/> identifies it for update_nutrition_entry and delete_nutrition_entry,
/// <paramref name="LocalTime"/> is the local time of day ("HH:mm") of diary entries and empty for templates.
/// </summary>
public sealed record NutritionEntryResult(
    MealType Meal,
    string Product,
    string? Brand,
    decimal Grams,
    decimal? Pieces,
    NutritionTotals Nutrition,
    Guid? EntryId = null,
    string? LocalTime = null);

/// <summary>The observed total energy expenditure of one window and of the window 7 days earlier.</summary>
public sealed record EnergyExpenditureToolResult(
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
    IReadOnlyList<string> Reasons,
    EnergyExpenditureFigures PreviousWeek)
{
    public static EnergyExpenditureToolResult From(EnergyExpenditureFigures current, EnergyExpenditureFigures previousWeek) => new(
        current.AlgorithmVersion, current.WindowFrom, current.WindowThrough, current.CompleteDays, current.WeighIns,
        current.AvgIntakeKcal, current.TrendKgPerWeek, current.EnergyDensityKcalPerKg, current.ObservedTdeeKcal,
        current.FormulaTdeeKcal, current.ObservedWeight, current.BlendedTdeeKcal, current.Reasons, previousWeek);
}

public sealed record NutritionAveragesResult(
    int Days,
    DateOnly From,
    DateOnly Through,
    bool IncludesToday,
    int LoggedDays,
    decimal? AverageKilocalories,
    decimal? AverageProteinGrams,
    decimal? AverageCarbohydrateGrams,
    decimal? AverageFatGrams,
    decimal? AverageFiberGrams,
    decimal? AverageSaltGrams,
    decimal? AverageTargetKilocalories,
    int DaysWithinTarget,
    int DaysWithTarget,
    IReadOnlyList<NutritionAverageDayResult> DailyKilocalories);

public sealed record NutritionAverageDayResult(DateOnly Date, decimal? Kilocalories, decimal? TargetKilocalories, bool? WithinTarget);

public sealed record NutritionTargetsResult(IReadOnlyList<NutritionTargetResult> Versions)
{
    /// <summary>Why the app suggests recalculating today's calculated target; null without a suggestion.</summary>
    public RecalculationHintResult? RecalculationHint { get; init; }
}

/// <summary>
/// A calculated target that is not saved: it would apply from <paramref name="EffectiveFrom"/> with this reason and
/// derivation. <paramref name="WeightCheckInDate"/> is null when the weight was given;
/// <paramref name="ObservedExpenditure"/> is null when the observed expenditure could not be read.
/// </summary>
public sealed record CalculatedTargetsPreview(
    DateOnly EffectiveFrom,
    string Reason,
    JsonElement Derivation,
    ActivitySuggestionResult ActivitySuggestion,
    DateOnly? WeightCheckInDate,
    ObservedExpenditurePreview? ObservedExpenditure)
{
    /// <summary>The planned weekly change; signed, negative to lose.</summary>
    public required EnergyPace Pace { get; init; }

    /// <summary>Weeks to the target weight as a range; null to maintain.</summary>
    public EnergyGoalProjection? GoalProjection { get; init; }

    /// <summary>Only with a body fat value.</summary>
    public LeanMassResult? LeanMass { get; init; }

    /// <summary>Only when scenarios were asked for.</summary>
    public IReadOnlyList<RateScenarioResult>? Scenarios { get; init; }

    /// <summary>The day of the check-in whose body fat was used by default; null without one or when given.</summary>
    public DateOnly? BodyFatCheckInDate { get; init; }

    internal static CalculatedTargetsPreview From(
        CalculatedTargetPlan plan,
        IReadOnlyList<CalculatedScenarioPlan>? scenarios = null) =>
        new(
            plan.Today,
            plan.Adoption.Reason,
            plan.Adoption.ToJson(),
            ActivitySuggestionResult.From(plan.Suggestion, plan.Today),
            plan.WeightCheckInDate,
            plan.Observed is { } observed ? ObservedExpenditurePreview.From(observed) : null)
        {
            Pace = EnergyPaces.Pace(plan.Derivation),
            GoalProjection = Projection(plan),
            LeanMass = LeanMassResult.From(plan.Derivation),
            Scenarios = scenarios?.Select(RateScenarioResult.From).ToList(),
            BodyFatCheckInDate = plan.BodyFatCheckInDate,
        };

    internal static EnergyGoalProjection? Projection(CalculatedTargetPlan plan) =>
        EnergyPaces.Project(plan.Derivation, (double)plan.Goal.TargetWeightKg);
}

/// <summary>
/// The observed total expenditure of the window up to yesterday as the calculator used it.
/// <paramref name="ObservedWeight"/> is the weight of the blend (null when not applied); <paramref name="Reasons"/>
/// say why there is no observed value, invalidObservedEstimate also when the value lies outside the calculator's limits.
/// </summary>
public sealed record ObservedExpenditurePreview(
    int? ObservedTdeeKcal,
    DateOnly WindowFrom,
    DateOnly WindowThrough,
    int CompleteDays,
    int WeighIns,
    double? ObservedWeight,
    bool Applied,
    IReadOnlyList<string> Reasons)
{
    internal static ObservedExpenditurePreview From(ObservedExpenditurePlan plan)
    {
        EnergyExpenditureFigures window = plan.Window;
        bool refused = plan.BlendInput is not null && !plan.Applied
            && !window.Reasons.Contains(EnergyExpenditureReasons.InvalidObservedEstimate);
        return new ObservedExpenditurePreview(
            window.ObservedTdeeKcal,
            window.WindowFrom,
            window.WindowThrough,
            window.CompleteDays,
            window.WeighIns,
            plan.Applied ? plan.BlendInput!.ObservedWeight : null,
            plan.Applied,
            refused ? [.. window.Reasons, EnergyExpenditureReasons.InvalidObservedEstimate] : window.Reasons);
    }
}

/// <summary>
/// Lean mass from the given body fat and the protein target per kg of it; Katch-McArdle is the BMR estimate from lean
/// mass, a comparison only.
/// </summary>
public sealed record LeanMassResult(
    double BodyFatPercent,
    double LeanMassKg,
    double ProteinGPerKgLeanMass,
    int? KatchMcArdleKcal)
{
    internal static LeanMassResult? From(EnergyDerivation derivation)
    {
        if (derivation.Inputs.BodyFatPercent is not { } bodyFat) return null;
        double lean = derivation.Inputs.WeightKg * (1 - (bodyFat / 100));
        return new LeanMassResult(
            bodyFat,
            Math.Round(lean, 1, MidpointRounding.AwayFromZero),
            Math.Round(derivation.Results.ProteinG / lean, 2, MidpointRounding.AwayFromZero),
            derivation.Results.Comparisons.KatchMcArdleKcal);
    }
}

/// <summary>One compared pace: the targets it gives, or <see cref="Error"/> when it is not possible.</summary>
public sealed record RateScenarioResult(
    EnergyRate? Rate,
    int? RatePercent,
    EnergyAdoptedTargets? Targets,
    EnergyPace? Pace,
    EnergyGoalProjection? GoalProjection,
    IReadOnlyList<string> Warnings,
    string? Error)
{
    internal static RateScenarioResult From(CalculatedScenarioPlan scenario) => scenario.Plan is { } plan
        ? new RateScenarioResult(
            scenario.Rate,
            scenario.RatePercent,
            plan.Adoption.Targets,
            EnergyPaces.Pace(plan.Derivation),
            CalculatedTargetsPreview.Projection(plan),
            plan.Derivation.Warnings,
            null)
        : new RateScenarioResult(scenario.Rate, scenario.RatePercent, null, null, null, [], scenario.Error);
}

/// <summary>
/// What the app suggests as activity inputs, from the local days <paramref name="WindowFrom"/> to
/// <paramref name="WindowThrough"/>, with the German explanations the app shows. Notes are codes such as
/// notEnoughStepDays, unknownKind:… or perWeekCapped:….
/// </summary>
public sealed record ActivitySuggestionResult(
    DateOnly WindowFrom,
    DateOnly WindowThrough,
    EnergyDailyActivityLevel? DailyActivityLevel,
    int? AverageSteps,
    int StepDays,
    string? DailyActivityText,
    IReadOnlyList<SuggestedSessionResult> Sessions,
    IReadOnlyList<string> Notes)
{
    internal static ActivitySuggestionResult From(ActivitySuggestion suggestion, DateOnly today) => new(
        ActivitySuggestions.WindowStart(today),
        today.AddDays(-1),
        suggestion.DailyActivityLevel,
        suggestion.AvgSteps,
        suggestion.StepDays,
        ActivitySuggestions.StepText(suggestion),
        suggestion.Sessions
            .Select(session => new SuggestedSessionResult(session.Kind, session.PerWeek, session.Minutes,
                session.Intensity, ActivitySuggestions.SessionText(suggestion, session)))
            .ToList(),
        suggestion.Notes);
}

public sealed record SuggestedSessionResult(
    string Kind,
    double PerWeek,
    int Minutes,
    EnergyIntensity Intensity,
    string Text);

public sealed record NutritionTargetResult(
    string Name,
    NutritionGoalCategory Category,
    DateOnly EffectiveFrom,
    DateOnly? EffectiveUntil,
    decimal Kilocalories,
    decimal ProteinGrams,
    decimal CarbohydrateGrams,
    decimal FatGrams,
    decimal? FiberGrams,
    decimal? SaltGrams,
    RestDayTargetResult? RestDay)
{
    /// <summary>Manual, or Calculated when the user saved the target from the calorie calculator.</summary>
    public NutritionTargetOrigin Origin { get; init; } = NutritionTargetOrigin.Manual;

    /// <summary>Calculator version of a calculated target.</summary>
    public string? AlgorithmVersion { get; init; }

    /// <summary>Short explanation of a calculated target, as the app shows it.</summary>
    public string? Reason { get; init; }

    /// <summary>Body goal a calculated target was derived for.</summary>
    public Guid? BodyGoalId { get; init; }

    /// <summary>Inputs and intermediate results of the calculation as a JSON object.</summary>
    public JsonElement? Derivation { get; init; }

    /// <summary>The kcal target of each day follows yesterday's active energy (activity-adjustment-v1).</summary>
    public bool ActivityAdjustment { get; init; }
}

public sealed record RestDayTargetResult(
    decimal Kilocalories,
    decimal ProteinGrams,
    decimal CarbohydrateGrams,
    decimal FatGrams);

public sealed record SavedMealsResult(IReadOnlyList<SavedMealResult> Meals);

public sealed record SavedMealResult(
    Guid Id,
    string Name,
    string? Description,
    decimal StandardPortion,
    bool Archived,
    IReadOnlyList<SavedMealComponentResult> Components,
    string? PreparationNotes = null);

public sealed record SavedMealComponentResult(string Name, string? Brand, decimal Grams, NutritionTotals Nutrition);

public sealed record WaterResult(DateOnly From, DateOnly Through, IReadOnlyList<WaterDayResult> Days);

public sealed record WaterDayResult(DateOnly Date, int Milliliters);

public sealed record DayTemplatesResult(IReadOnlyList<DayTemplateResult> Templates);

public sealed record DayTemplateResult(
    Guid Id,
    string Name,
    NutritionDayKind? DayKind,
    NutritionTotals Totals,
    IReadOnlyList<NutritionEntryResult> Entries);
