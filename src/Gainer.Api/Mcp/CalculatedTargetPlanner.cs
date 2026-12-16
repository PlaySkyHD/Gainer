using System.ComponentModel;
using System.Data.Common;
using Gainer.Core.BodyTracking;
using Gainer.Core.Insights;
using Gainer.Core.Nutrition;
using Gainer.Core.Profile;
using ModelContextProtocol;

namespace Gainer.Api.Mcp;

/// <summary>A recurring training session as an argument; all four values are required.</summary>
public sealed record EnergySessionArgument(
    [property: Description("strength, IndoorCycling, Running, Walking, Hiking, OutdoorCycling, Rowing, Elliptical, " +
        "SkiErgometer, StairStepper or Treadmill (Laufband).")]
    string? Kind = null,
    [property: Description("Sessions per week, 0 to 21 with at most two decimals.")] double? PerWeek = null,
    [property: Description("Minutes per session, 5 to 180.")] int? Minutes = null,
    [property: Description("light, moderate or high.")] EnergyIntensity? Intensity = null);

/// <summary>One pace to compare in preview_nutrition_targets: either rate or ratePercent.</summary>
public sealed record RateScenarioArgument(
    [property: Description("slow, moderate or fast.")] EnergyRate? Rate = null,
    [property: Description(CalculationArguments.RatePercentHelp)] int? RatePercent = null);

/// <summary>
/// The optional overrides of preview_nutrition_targets and apply_calculated_nutrition_targets, with their tool
/// descriptions.
/// </summary>
public sealed record CalculationArguments(
    EnergyMode? Mode = null,
    EnergyPalLevel? PalLevel = null,
    EnergyDailyActivityLevel? DailyActivityLevel = null,
    IReadOnlyList<EnergySessionArgument>? Sessions = null,
    EnergyRate? Rate = null,
    double? ProteinGPerKg = null,
    double? WeightKg = null,
    int? RatePercent = null,
    double? BodyFatPercent = null)
{
    public const string ModeHelp = "detailed (default: daily activity and sport apart) or quick (one activity level).";
    public const string PalLevelHelp =
        "Quick mode only and required there: activity including sport, sedentary, light, moderate, very or extreme. " +
        "Default is the level of the current calculated target if it used the quick mode.";
    public const string DailyActivityLevelHelp =
        "Detailed mode: daily activity without sport, sedentary, light, active or veryActive. Default is the " +
        "suggestion from the daily steps (Apple Health and check-ins), else the level of the current calculated target; " +
        "required without both.";
    public const string SessionsHelp =
        "Detailed mode: the regular training sessions; replaces the suggestion from the recorded workouts and cardio " +
        "sessions. An empty list means no sport.";
    public const string RateHelp =
        "Pace: slow, moderate (default) or fast, that is −10/−15/−20 % of the total expenditure to lose and " +
        "+5/+10/+15 % to gain; ignored when the body goal is to maintain. Not together with ratePercent.";
    public const string RatePercentHelp =
        "Own pace instead of rate: deficit or surplus in whole percent of the total expenditure, 1 to 40 to lose, 1 to " +
        "15 to gain; the direction comes from the body goal. A planned loss above 1 % of the body weight per week is " +
        "refused with the highest percent that fits.";
    public const string ProteinHelp = "Protein in g per kg body weight, 1.6 to 2.2, default 2.0.";
    public const string WeightHelp =
        "Body weight in kg for this calculation only; default is the newest check-in. It is not saved as a check-in.";
    public const string BodyFatHelp =
        "Body fat in percent (2 to 70) for this calculation only; default is the newest check-in with body fat of the " +
        "last 90 days (e.g. a smart scale through Apple Health). Adds the Katch-McArdle comparison and lean mass with " +
        "protein per kg lean mass; the targets still follow Mifflin-St Jeor.";
}

/// <summary>
/// A calculated target of today with everything it was derived from; nothing is saved yet. <paramref name="Observed"/>
/// is null when the observed expenditure could not be read.
/// </summary>
public sealed record CalculatedTargetPlan(
    DateOnly Today,
    BodyGoalSnapshot Goal,
    EnergyAdoption Adoption,
    ActivitySuggestion Suggestion,
    DateOnly? WeightCheckInDate,
    EnergyDerivation Derivation,
    DateOnly? BodyFatCheckInDate = null,
    ObservedExpenditurePlan? Observed = null);

/// <summary>
/// The observed expenditure up to yesterday (<paramref name="Window"/>), what the calculator blended with it
/// (<paramref name="BlendInput"/>, null without an observed value) and whether the blend went into the targets.
/// </summary>
public sealed record ObservedExpenditurePlan(
    EnergyExpenditureFigures Window,
    EnergyObservedInput? BlendInput,
    bool Applied);

/// <summary>One compared pace: its plan, or the reason why there is none.</summary>
public sealed record CalculatedScenarioPlan(EnergyRate? Rate, int? RatePercent, CalculatedTargetPlan? Plan, string? Error);

/// <summary>
/// Collects the inputs of the energy calculator for the signed-in user as the app does (personal data, newest
/// check-in, active body goal, activity suggestions, the current calculated target), calculates and turns every
/// missing or invalid input into a tool error that says what to do.
/// </summary>
public sealed class CalculatedTargetPlanner(
    IUserProfileQueries profiles,
    IBodyTrackingQueries bodyTracking,
    IActivitySuggestionQueries activities,
    ISmartNutritionQueries nutrition,
    IInsightQueries insights,
    TimeProvider timeProvider,
    ILogger<CalculatedTargetPlanner> logger)
{
    private const string ObservedField = "observed";

    private const int AdultAge = 18;

    /// <summary>An older body fat value is too stale to be a default.</summary>
    private const int BodyFatDays = 90;
    private const string UnderAge =
        "The calorie calculator is only for adults aged 18 or older; Gainer calculates no target.";

    public async Task<CalculatedTargetPlan> PlanAsync(CalculationArguments arguments, CancellationToken cancellationToken)
    {
        PlanContext context = await PrepareAsync(arguments, cancellationToken);
        return Plan(context, arguments.Rate, arguments.RatePercent);
    }

    /// <summary>
    /// The plan of <paramref name="arguments"/> and one plan per scenario with the same inputs. A scenario that cannot
    /// be calculated (for example above the loss limit) carries its error instead of failing the call.
    /// </summary>
    public async Task<(CalculatedTargetPlan Plan, IReadOnlyList<CalculatedScenarioPlan> Scenarios)> PreviewAsync(
        CalculationArguments arguments,
        IReadOnlyList<RateScenarioArgument> scenarios,
        CancellationToken cancellationToken)
    {
        PlanContext context = await PrepareAsync(arguments, cancellationToken);
        CalculatedTargetPlan plan = Plan(context, arguments.Rate, arguments.RatePercent);
        return (plan, [.. scenarios.Select(scenario => Scenario(context, scenario))]);
    }

    private static CalculatedScenarioPlan Scenario(PlanContext context, RateScenarioArgument scenario)
    {
        try
        {
            return new CalculatedScenarioPlan(
                scenario.Rate, scenario.RatePercent, Plan(context, scenario.Rate, scenario.RatePercent), null);
        }
        catch (McpException exception)
        {
            return new CalculatedScenarioPlan(scenario.Rate, scenario.RatePercent, null, exception.Message);
        }
    }

    private static CalculatedTargetPlan Plan(PlanContext context, EnergyRate? rate, int? ratePercent)
    {
        if (rate is not null && ratePercent is not null)
        {
            throw new McpException("Give either rate or ratePercent, not both.");
        }

        EnergyCalculatorInput input = Input(context, rate ?? (ratePercent is null ? EnergyRate.Moderate : null), ratePercent);
        EnergyObservedInput? blend = context.Window is { } figures ? EnergyExpenditure.BlendInput(figures) : null;
        (EnergyDerivation derivation, EnergyAdoption adoption) = Calculate(input, blend, context.Goal, Origins(context));
        return new CalculatedTargetPlan(
            context.Today,
            context.Goal,
            adoption,
            context.Suggestion,
            context.WeightCheckInDate,
            derivation,
            context.BodyFat.Date,
            context.Window is { } window
                ? new ObservedExpenditurePlan(window, blend, adoption.Record.Observed is not null)
                : null);
    }

    /// <summary>
    /// Reads everything the calculation needs and names every missing input in one error, each with the way to add it.
    /// </summary>
    private async Task<PlanContext> PrepareAsync(CalculationArguments arguments, CancellationToken cancellationToken)
    {
        DateOnly today = McpDates.Today(timeProvider);
        UserProfileValues profile = (await profiles.GetAsync(cancellationToken))?.Values ?? new UserProfileValues();
        if (profile.BirthDate is { } birthDate && UserProfileAge.On(birthDate, today) < AdultAge)
        {
            throw new McpException(UnderAge);
        }

        BodyGoalSnapshot? goal = await bodyTracking.GetActiveGoalAsync(cancellationToken);
        DailyCheckInSnapshot? checkIn = arguments.WeightKg is null
            ? await bodyTracking.GetLatestCheckInAsync(today, cancellationToken)
            : null;
        double? weight = arguments.WeightKg ?? (double?)checkIn?.Values.WeightKg;
        BodyFatChoice bodyFat = arguments.BodyFatPercent is { } given
            ? new BodyFatChoice(given, EnergyValueOrigin.Manual, null)
            : await StoredBodyFatAsync(today, cancellationToken);
        ActivitySuggestion suggestion = await activities.GetAsync(today, McpDates.TimeZone, cancellationToken);
        EnergyDerivationInputs? previous = await PreviousInputsAsync(today, cancellationToken);
        EnergyMode mode = arguments.Mode ?? EnergyMode.Detailed;
        Choice<EnergyDailyActivityLevel> daily = DailyLevel(mode, arguments, suggestion, previous);
        Choice<EnergyPalLevel> pal = PalLevel(mode, arguments, previous);
        List<string> missing = MissingInputs(profile, goal, weight, mode, daily, pal);
        if (missing.Count > 0)
        {
            throw new McpException("The calorie calculator is missing inputs; collect all of them before calling " +
                "again:\n- " + string.Join("\n- ", missing));
        }

        EnergyExpenditureFigures? window = await ObservedWindowAsync(today, cancellationToken);
        return new PlanContext(
            today, profile, goal!, weight!.Value, checkIn?.LocalDate, suggestion, mode, daily, pal, bodyFat, arguments,
            window);
    }

    /// <summary>
    /// The observed expenditure up to yesterday, the same window as the app's endpoint by default. A failure leaves the
    /// calculation with the pure formula instead of failing it.
    /// </summary>
    private async Task<EnergyExpenditureFigures?> ObservedWindowAsync(DateOnly today, CancellationToken cancellationToken)
    {
        try
        {
            EnergyExpenditureResult result = await insights.EnergyExpenditureAsync(
                today.AddDays(-1), today, McpDates.TimeZone, cancellationToken);
            return result.Current.ToFigures();
        }
        // A database error is not swallowed: during apply the read joins the write's transaction, which the error has
        // aborted, so continuing with the formula would only fail later with a misleading message.
        catch (Exception exception) when (exception is not (OperationCanceledException or DbException))
        {
            logger.ObservedExpenditureUnavailable(exception.GetType().Name);
            return null;
        }
    }

    /// <summary>The newest body fat of the check-ins of the last <see cref="BodyFatDays"/> days, or none.</summary>
    private async Task<BodyFatChoice> StoredBodyFatAsync(DateOnly today, CancellationToken cancellationToken)
    {
        IReadOnlyList<DailyCheckInSnapshot> checkIns = await bodyTracking.GetCheckInsBetweenAsync(
            today.AddDays(1 - BodyFatDays), today, cancellationToken);
        return checkIns.LastOrDefault(item => item.Values.BodyFatPercent is not null) is { } latest
            ? new BodyFatChoice((double)latest.Values.BodyFatPercent!.Value, EnergyValueOrigin.CheckIn, latest.LocalDate)
            : default;
    }

    /// <summary>The inputs of the calculated target that applies today, or null without a readable one.</summary>
    private async Task<EnergyDerivationInputs?> PreviousInputsAsync(DateOnly today, CancellationToken cancellationToken)
    {
        NutritionTargetScheduleSnapshot? schedule = await nutrition.GetNutritionTargetScheduleAsync(cancellationToken);
        return schedule?.GetEffective(today) is { Origin: NutritionTargetOrigin.Calculated } target
            ? RecalculationHints.TryParse(target.Derivation)?.Inputs
            : null;
    }

    /// <summary>The daily activity level of the detailed mode; none in the quick mode.</summary>
    private static Choice<EnergyDailyActivityLevel> DailyLevel(
        EnergyMode mode,
        CalculationArguments arguments,
        ActivitySuggestion suggestion,
        EnergyDerivationInputs? previous)
    {
        if (mode != EnergyMode.Detailed) return default;
        EnergyDailyActivityLevel? stored = previous is { Mode: EnergyMode.Detailed } ? previous.DailyActivityLevel : null;
        return Choose(arguments.DailyActivityLevel, suggestion.DailyActivityLevel, stored);
    }

    /// <summary>The PAL level of the quick mode, which has no suggestion; none in the detailed mode.</summary>
    private static Choice<EnergyPalLevel> PalLevel(
        EnergyMode mode,
        CalculationArguments arguments,
        EnergyDerivationInputs? previous)
    {
        if (mode != EnergyMode.Quick) return default;
        EnergyPalLevel? stored = previous is { Mode: EnergyMode.Quick } ? previous.PalLevel : null;
        return Choose(arguments.PalLevel, null, stored);
    }

    /// <summary>Every missing input with the way to add it, in the order of the error.</summary>
    private static List<string> MissingInputs(
        UserProfileValues profile,
        BodyGoalSnapshot? goal,
        double? weight,
        EnergyMode mode,
        Choice<EnergyDailyActivityLevel> daily,
        Choice<EnergyPalLevel> pal)
    {
        List<string> missing = [];
        IReadOnlyList<string> profileFields = UserProfileFieldRules.MissingRequired(profile);
        if (profileFields.Count > 0)
        {
            missing.Add($"Personal data incomplete, missing {string.Join(", ", profileFields)}: the user enters them in " +
                "the Gainer app under „Persönliche Daten“; with write permission set_profile saves the values the user " +
                "states.");
        }

        if (goal is null)
        {
            missing.Add("There is no active body goal; the direction (gain, lose or maintain) comes from it. The user " +
                "creates one in the Gainer app, or with set_body_goal on request.");
        }

        if (weight is null)
        {
            missing.Add("There is no body weight yet: the user logs a check-in (in the Gainer app, or with " +
                "save_check_in on request), or pass weightKg for this calculation.");
        }

        if (mode == EnergyMode.Detailed && daily.Value is null)
        {
            missing.Add("dailyActivityLevel is required because there are too few step days for a suggestion and no " +
                "calculated target to take it from; ask the user (sedentary, light, active or veryActive).");
        }

        if (mode == EnergyMode.Quick && pal.Value is null)
        {
            missing.Add("palLevel is required in quick mode; ask the user (sedentary, light, moderate, very or " +
                "extreme).");
        }

        return missing;
    }

    /// <summary>A given value is manual, else the suggestion, else the value of the previous calculated target.</summary>
    private static Choice<T> Choose<T>(T? given, T? suggested, T? previous)
        where T : struct
    {
        if (given is not null) return new Choice<T>(given, EnergyValueOrigin.Manual);
        if (suggested is not null) return new Choice<T>(suggested, EnergyValueOrigin.Suggested);
        return previous is not null ? new Choice<T>(previous, EnergyValueOrigin.PreviousTarget) : default;
    }

    private static EnergyCalculatorInput Input(PlanContext context, EnergyRate? rate, int? ratePercent) => new()
    {
        Sex = context.Profile.Sex == ProfileSex.Male ? EnergySex.Male : EnergySex.Female,
        BirthDate = context.Profile.BirthDate,
        OnDate = context.Today,
        HeightCm = (double)context.Profile.HeightCm!.Value,
        WeightKg = context.WeightKg,
        BodyFatPercent = context.BodyFat.Value,
        Mode = context.Mode,
        PalLevel = context.Pal.Value,
        DailyActivityLevel = context.Daily.Value,
        Sessions = context.Arguments.Sessions is { } given ? [.. given.Select(Session)] : context.Suggestion.Sessions,
        Goal = EnergyDerivationRecords.GoalFor(context.Goal.Kind),
        Rate = rate,
        CustomRatePercent = ratePercent,
        ProteinGPerKg = context.Arguments.ProteinGPerKg ?? new EnergyCalculatorInput().ProteinGPerKg,
    };

    private static EnergySession Session(EnergySessionArgument session) =>
        session is { Kind: { } kind, PerWeek: { } perWeek, Minutes: { } minutes, Intensity: { } intensity }
            ? new EnergySession(kind, perWeek, minutes, intensity)
            : throw new McpException("Invalid input: sessions. Each session needs kind, perWeek, minutes and intensity.");

    /// <summary>
    /// A given value is manual, an omitted one suggested or taken from the previous target. A given session that
    /// equals a suggested one stays suggested, because the list replaces all sessions. Sessions without a frequency
    /// are not part of the derivation.
    /// </summary>
    private static Func<EnergyDerivationInputs, EnergyInputOrigins> Origins(PlanContext context) => inputs =>
    {
        List<EnergySession> unmatched = [.. context.Suggestion.Sessions];
        return new EnergyInputOrigins(
            context.Arguments.WeightKg is null ? EnergyValueOrigin.CheckIn : EnergyValueOrigin.Manual,
            context.BodyFat.Origin,
            context.Daily.Origin,
            context.Pal.Origin,
            [.. inputs.Sessions.Select(session =>
                unmatched.Remove(session) ? EnergyValueOrigin.Suggested : EnergyValueOrigin.Manual)]);
    };

    private static (EnergyDerivation Derivation, EnergyAdoption Adoption) Calculate(
        EnergyCalculatorInput input,
        EnergyObservedInput? observed,
        BodyGoalSnapshot goal,
        Func<EnergyDerivationInputs, EnergyInputOrigins> origins)
    {
        try
        {
            EnergyDerivation derivation = Derive(input, observed);
            return (derivation, EnergyDerivationRecords.Create(new EnergyDerivationRecordRequest(
                derivation,
                new EnergyBodyGoalSnapshot(
                    goal.GoalId, goal.Kind, goal.StartWeightKg, goal.TargetWeightKg, goal.StartDate, goal.TargetDate),
                origins(derivation.Inputs))));
        }
        catch (EnergyCalculationException exception)
        {
            throw new McpException(Message(exception));
        }
    }

    /// <summary>An observed value outside the limits of the calculator is not blended; the pure formula applies.</summary>
    private static EnergyDerivation Derive(EnergyCalculatorInput input, EnergyObservedInput? observed)
    {
        try
        {
            return EnergyCalculator.Calculate(input, observed);
        }
        catch (EnergyCalculationException exception) when (observed is not null && exception.Fields is [ObservedField])
        {
            return EnergyCalculator.Calculate(input);
        }
    }

    private static string Message(EnergyCalculationException exception) => exception.Code switch
    {
        EnergyCalculationErrors.AgeBelow18 => UnderAge,
        EnergyCalculationErrors.MacrosExceedEnergy =>
            "No result: protein and fat leave no room for carbohydrates in the calorie target. Choose a slower rate " +
            "or less protein (proteinGPerKg).",
        EnergyCalculationErrors.RateAboveLimit => RateAboveLimit(exception.MaxCustomRatePercent ?? 0),
        EnergyCalculationErrors.MissingInput => $"Missing input: {FieldHints(exception.Fields)}",
        _ => $"Invalid input: {FieldHints(exception.Fields)}",
    };

    private static string RateAboveLimit(int maxPercent) =>
        "ratePercent would plan a loss of more than 1 % of the body weight per week, Gainer's limit for an own pace. " +
        (maxPercent > 0
            ? $"With these inputs at most ratePercent {maxPercent} fits; "
            : "No own pace fits with these inputs; ") +
        "or choose rate slow, moderate or fast.";

    private static string FieldHints(IReadOnlyList<string> fields) => string.Join(" ", fields.Select(FieldHint));

    private static string FieldHint(string field) => field switch
    {
        "palLevel" => "palLevel is required in quick mode; ask the user (sedentary, light, moderate, very or extreme).",
        "dailyActivityLevel" => "dailyActivityLevel is required because there are too few step days for a " +
            "suggestion; ask the user (sedentary, light, active or veryActive).",
        "weightKg" => "weightKg must be above 0 and at most 1000.",
        "bodyFatPercent" => "bodyFatPercent must lie between 2 and 70.",
        "customRatePercent" => "ratePercent must be a whole number, 1 to 40 to lose or 1 to 15 to gain.",
        "proteinGPerKg" => "proteinGPerKg must lie between 1.6 and 2.2.",
        "sessions" => "sessions: at most 16, each with a known kind, perWeek 0 to 21 with at most two decimals and " +
            "5 to 180 minutes.",
        "heightCm" => "heightCm in the personal data must lie between 100 and 250.",
        "birthDate" => "birthDate in the personal data must not be in the future.",
        _ => $"{field} is outside the limits of a nutrition target.",
    };

    /// <summary>The body fat of the calculation, its origin and the day of its check-in.</summary>
    private readonly record struct BodyFatChoice(double? Value, EnergyValueOrigin? Origin, DateOnly? Date);

    /// <summary>A chosen activity level and where it came from; both null without a value.</summary>
    private readonly record struct Choice<T>(T? Value, EnergyValueOrigin? Origin)
        where T : struct;

    /// <summary>Everything one calculation needs except the pace, read once for all scenarios.</summary>
    private sealed record PlanContext(
        DateOnly Today,
        UserProfileValues Profile,
        BodyGoalSnapshot Goal,
        double WeightKg,
        DateOnly? WeightCheckInDate,
        ActivitySuggestion Suggestion,
        EnergyMode Mode,
        Choice<EnergyDailyActivityLevel> Daily,
        Choice<EnergyPalLevel> Pal,
        BodyFatChoice BodyFat,
        CalculationArguments Arguments,
        EnergyExpenditureFigures? Window);
}

internal static partial class CalculatedTargetPlannerLog
{
    /// <summary>Only the type: the message of a database error can name values of the user.</summary>
    [LoggerMessage(
        EventId = 3101,
        Level = LogLevel.Warning,
        Message = "The observed expenditure could not be read for the calorie calculator ({ExceptionType}); the formula applies")]
    public static partial void ObservedExpenditureUnavailable(this ILogger logger, string exceptionType);
}
