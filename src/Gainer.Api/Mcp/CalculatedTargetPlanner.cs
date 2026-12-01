using System.ComponentModel;
using Gainer.Core.BodyTracking;
using Gainer.Core.Nutrition;
using Gainer.Core.Profile;
using ModelContextProtocol;

namespace Gainer.Api.Mcp;

/// <summary>A recurring training session as an argument; all four values are required.</summary>
public sealed record EnergySessionArgument(
    [property: Description("strength, IndoorCycling, Running, Walking, Rowing, Elliptical, SkiErgometer or StairStepper.")]
    string? Kind = null,
    [property: Description("Sessions per week, 0 to 21 with at most two decimals.")] double? PerWeek = null,
    [property: Description("Minutes per session, 5 to 180.")] int? Minutes = null,
    [property: Description("light, moderate or high.")] EnergyIntensity? Intensity = null);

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
    double? WeightKg = null)
{
    public const string ModeHelp = "detailed (default: daily activity and sport apart) or quick (one activity level).";
    public const string PalLevelHelp =
        "Quick mode only and required there: activity including sport, sedentary, light, moderate, very or extreme.";
    public const string DailyActivityLevelHelp =
        "Detailed mode: daily activity without sport, sedentary, light, active or veryActive. Default is the " +
        "suggestion from the steps of the check-ins; required without one.";
    public const string SessionsHelp =
        "Detailed mode: the regular training sessions; replaces the suggestion from the recorded workouts and cardio " +
        "sessions. An empty list means no sport.";
    public const string RateHelp = "slow, moderate (default) or fast; ignored when the body goal is to maintain.";
    public const string ProteinHelp = "Protein in g per kg body weight, 1.6 to 2.2, default 2.0.";
    public const string WeightHelp =
        "Body weight in kg for this calculation only; default is the newest check-in. It is not saved as a check-in.";
}

/// <summary>A calculated target of today with everything it was derived from; nothing is saved yet.</summary>
public sealed record CalculatedTargetPlan(
    DateOnly Today,
    BodyGoalSnapshot Goal,
    EnergyAdoption Adoption,
    ActivitySuggestion Suggestion,
    DateOnly? WeightCheckInDate,
    DateOnly? BodyFatCheckInDate = null);

/// <summary>
/// Collects the inputs of the energy calculator for the signed-in user as the app does (personal data, newest
/// check-in, body fat of a recent check-in, active body goal, activity suggestions), calculates and turns every missing
/// or invalid input into a tool error that says what to do.
/// </summary>
public sealed class CalculatedTargetPlanner(
    IUserProfileQueries profiles,
    IBodyTrackingQueries bodyTracking,
    IActivitySuggestionQueries activities,
    TimeProvider timeProvider)
{
    private const int AdultAge = 18;
    private const string UnderAge =
        "The calorie calculator is only for adults aged 18 or older; Gainer calculates no target.";

    public async Task<CalculatedTargetPlan> PlanAsync(CalculationArguments arguments, CancellationToken cancellationToken)
    {
        DateOnly today = McpDates.Today(timeProvider);
        UserProfileValues profile = await RequireProfileAsync(today, cancellationToken);
        BodyGoalSnapshot goal = await bodyTracking.GetActiveGoalAsync(cancellationToken)
            ?? throw new McpException("There is no active body goal; the direction (gain, lose or maintain) comes from it. " +
                "The user creates one in the Gainer app, or with set_body_goal on request.");
        DailyCheckInSnapshot? checkIn = arguments.WeightKg is null
            ? await bodyTracking.GetLatestCheckInAsync(today, cancellationToken)
            : null;
        double weight = arguments.WeightKg ?? (double?)checkIn?.Values.WeightKg
            ?? throw new McpException("There is no body weight yet. The user logs a check-in (in the Gainer app, or with " +
                "save_check_in on request), or pass weightKg for this calculation.");
        DailyCheckInSnapshot? bodyFat = await BodyFatCheckInAsync(today, cancellationToken);
        ActivitySuggestion suggestion = await activities.GetAsync(today, McpDates.TimeZone, cancellationToken);
        EnergyCalculatorInput input = Input(profile, today, weight, goal, arguments, suggestion) with
        {
            BodyFatPercent = (double?)bodyFat?.Values.BodyFatPercent,
        };
        EnergyAdoption adoption = Calculate(input, goal, Origins(arguments, suggestion));
        return new CalculatedTargetPlan(today, goal, adoption, suggestion, checkIn?.LocalDate, bodyFat?.LocalDate);
    }

    /// <summary>
    /// The newest check-in of today or the 30 days before that has a body fat value, as the app takes it; older values
    /// are too stale for the Katch-McArdle comparison. When that value lies outside the calculator's limits (2 to 70 %)
    /// no body fat is used, without falling back to an older check-in.
    /// </summary>
    private async Task<DailyCheckInSnapshot?> BodyFatCheckInAsync(DateOnly today, CancellationToken cancellationToken)
    {
        const int maximumBodyFatAgeDays = 30;
        IReadOnlyList<DailyCheckInSnapshot> recent = await bodyTracking.GetCheckInsBetweenAsync(
            today.AddDays(-maximumBodyFatAgeDays), today, cancellationToken);
        DailyCheckInSnapshot? newest = recent
            .Where(item => item.Values.BodyFatPercent is not null)
            .MaxBy(item => item.LocalDate);
        return newest?.Values.BodyFatPercent is { } value && EnergyCalculator.AcceptsBodyFatPercent((double)value)
            ? newest
            : null;
    }

    /// <summary>The personal data with every field the calculator needs, of an adult.</summary>
    private async Task<UserProfileValues> RequireProfileAsync(DateOnly today, CancellationToken cancellationToken)
    {
        UserProfileValues values = (await profiles.GetAsync(cancellationToken))?.Values ?? new UserProfileValues();
        IReadOnlyList<string> missing = UserProfileFieldRules.MissingRequired(values);
        if (missing.Count > 0)
        {
            throw new McpException($"The personal data are incomplete for the calorie calculator, missing: " +
                $"{string.Join(", ", missing)}. The user enters them in the Gainer app under „Persönliche Daten“; with " +
                "write permission set_profile saves the values the user states.");
        }

        return UserProfileAge.On(values.BirthDate!.Value, today) >= AdultAge ? values : throw new McpException(UnderAge);
    }

    private static EnergyCalculatorInput Input(
        UserProfileValues profile,
        DateOnly today,
        double weightKg,
        BodyGoalSnapshot goal,
        CalculationArguments arguments,
        ActivitySuggestion suggestion) => new()
        {
            Sex = profile.Sex == ProfileSex.Male ? EnergySex.Male : EnergySex.Female,
            BirthDate = profile.BirthDate,
            OnDate = today,
            HeightCm = (double)profile.HeightCm!.Value,
            WeightKg = weightKg,
            Mode = arguments.Mode ?? EnergyMode.Detailed,
            PalLevel = arguments.PalLevel,
            DailyActivityLevel = arguments.DailyActivityLevel ?? suggestion.DailyActivityLevel,
            Sessions = arguments.Sessions is { } given ? [.. given.Select(Session)] : suggestion.Sessions,
            Goal = EnergyDerivationRecords.GoalFor(goal.Kind),
            Rate = arguments.Rate ?? EnergyRate.Moderate,
            ProteinGPerKg = arguments.ProteinGPerKg ?? new EnergyCalculatorInput().ProteinGPerKg,
        };

    private static EnergySession Session(EnergySessionArgument session) =>
        session is { Kind: { } kind, PerWeek: { } perWeek, Minutes: { } minutes, Intensity: { } intensity }
            ? new EnergySession(kind, perWeek, minutes, intensity)
            : throw new McpException("Invalid input: sessions. Each session needs kind, perWeek, minutes and intensity.");

    /// <summary>
    /// A given value is manual, an omitted one suggested. A given session that equals a suggested one stays suggested,
    /// because the list replaces all sessions. Sessions without a frequency are not part of the derivation.
    /// </summary>
    private static Func<EnergyDerivationInputs, EnergyInputOrigins> Origins(
        CalculationArguments arguments,
        ActivitySuggestion suggestion) => inputs =>
    {
        List<EnergySession> unmatched = [.. suggestion.Sessions];
        return new EnergyInputOrigins(
            arguments.WeightKg is null ? EnergyValueOrigin.CheckIn : EnergyValueOrigin.Manual,
            // Body fat only ever comes from a recent check-in; the record drops the origin when it is unused.
            EnergyValueOrigin.CheckIn,
            arguments.DailyActivityLevel is null ? EnergyValueOrigin.Suggested : EnergyValueOrigin.Manual,
            EnergyValueOrigin.Manual,
            [.. inputs.Sessions.Select(session =>
                unmatched.Remove(session) ? EnergyValueOrigin.Suggested : EnergyValueOrigin.Manual)]);
    };

    private static EnergyAdoption Calculate(
        EnergyCalculatorInput input,
        BodyGoalSnapshot goal,
        Func<EnergyDerivationInputs, EnergyInputOrigins> origins)
    {
        try
        {
            EnergyDerivation derivation = EnergyCalculator.Calculate(input);
            return EnergyDerivationRecords.Create(new EnergyDerivationRecordRequest(
                derivation,
                new EnergyBodyGoalSnapshot(
                    goal.GoalId, goal.Kind, goal.StartWeightKg, goal.TargetWeightKg, goal.StartDate, goal.TargetDate),
                origins(derivation.Inputs)));
        }
        catch (EnergyCalculationException exception)
        {
            throw new McpException(Message(exception));
        }
    }

    private static string Message(EnergyCalculationException exception) => exception.Code switch
    {
        EnergyCalculationErrors.AgeBelow18 => UnderAge,
        EnergyCalculationErrors.MacrosExceedEnergy =>
            "No result: protein and fat leave no room for carbohydrates in the calorie target. Choose a slower rate " +
            "or less protein (proteinGPerKg).",
        EnergyCalculationErrors.MissingInput => $"Missing input: {FieldHints(exception.Fields)}",
        _ => $"Invalid input: {FieldHints(exception.Fields)}",
    };

    private static string FieldHints(IReadOnlyList<string> fields) => string.Join(" ", fields.Select(FieldHint));

    private static string FieldHint(string field) => field switch
    {
        "palLevel" => "palLevel is required in quick mode; ask the user (sedentary, light, moderate, very or extreme).",
        "dailyActivityLevel" => "dailyActivityLevel is required because the check-ins hold too few step days for a " +
            "suggestion; ask the user (sedentary, light, active or veryActive).",
        "weightKg" => "weightKg must be above 0 and at most 1000.",
        "proteinGPerKg" => "proteinGPerKg must lie between 1.6 and 2.2.",
        "sessions" => "sessions: at most 16, each with a known kind, perWeek 0 to 21 with at most two decimals and " +
            "5 to 180 minutes.",
        "heightCm" => "heightCm in the personal data must lie between 100 and 250.",
        "birthDate" => "birthDate in the personal data must not be in the future.",
        _ => $"{field} is outside the limits of a nutrition target.",
    };
}
