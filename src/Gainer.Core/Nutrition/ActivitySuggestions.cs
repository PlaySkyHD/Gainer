namespace Gainer.Core.Nutrition;

/// <summary>Steps of one check-in; null steps do not make the day a step day.</summary>
public sealed record ActivityStepDay(DateOnly LocalDate, int? Steps);

/// <summary>
/// One recorded training: strength workouts have the kind <see cref="EnergyActivityKinds.Strength"/>, cardio sessions
/// their activity type. <paramref name="EndedAtUtc"/> is null while it is not finished.
/// </summary>
public sealed record RecordedActivity(
    string Kind, DateTime StartedAtUtc, DateTime? EndedAtUtc, DateOnly LocalDate, long PausedSeconds = 0);

/// <summary>Suggested inputs of the energy calculator. The declaration order is the JSON field order of the app.</summary>
public sealed record ActivitySuggestion
{
    /// <summary>Null with too few step days.</summary>
    public required EnergyDailyActivityLevel? DailyActivityLevel { get; init; }

    /// <summary>Adjusted average steps; null with too few step days.</summary>
    public required int? AvgSteps { get; init; }
    public required int StepDays { get; init; }
    public required IReadOnlyList<EnergySession> Sessions { get; init; }

    /// <summary>Codes of <see cref="ActivitySuggestionNotes"/>.</summary>
    public required IReadOnlyList<string> Notes { get; init; }
}

public static class ActivitySuggestionNotes
{
    public const string NotEnoughStepDays = "notEnoughStepDays";

    /// <summary>The calculator does not know this kind, so it is not suggested.</summary>
    public static string UnknownKind(string kind) => $"unknownKind:{kind}";

    /// <summary>The frequency was limited to the maximum of the calculator.</summary>
    public static string PerWeekCapped(string kind) => $"perWeekCapped:{kind}";
}

/// <summary>
/// Suggests the daily activity level from the steps and the training sessions from the workouts and cardio sessions of
/// the last 28 local days up to yesterday, as a pure function. The app computes the same in
/// activity_suggestions.dart; both are checked against contracts/fixtures/activity-suggestions.json. Durations are
/// summed as whole ticks, so the order of the input never changes a result.
/// </summary>
public static class ActivitySuggestions
{
    public const int WindowDays = 28;
    private const int WeeksInWindow = WindowDays / 7;
    private const int MinStepDays = 14;

    private static readonly TimeSpan MinSessionDuration = TimeSpan.FromMinutes(10);
    private static readonly TimeSpan MaxSessionDuration = TimeSpan.FromMinutes(EnergyInputNormalization.MaxSessionMinutes);

    /// <summary>
    /// Steps per minute that a recorded session contributes to the steps of its day. The treadmill counts like walking:
    /// without the pace it is open whether the user ran (#937).
    /// </summary>
    private static readonly Dictionary<string, int> Cadence = new(StringComparer.Ordinal)
    {
        [EnergyActivityKinds.Walking] = 110,
        [EnergyActivityKinds.Running] = 160,
        [EnergyActivityKinds.Treadmill] = 110,
    };

    private static readonly Dictionary<string, (string One, string Many)> SessionNames = new(StringComparer.Ordinal)
    {
        [EnergyActivityKinds.Strength] = ("Krafttraining", "Krafttrainings"),
        [EnergyActivityKinds.IndoorCycling] = ("Rad-Ergometer-Einheit", "Rad-Ergometer-Einheiten"),
        [EnergyActivityKinds.Running] = ("Laufeinheit", "Laufeinheiten"),
        [EnergyActivityKinds.Walking] = ("Geheinheit", "Geheinheiten"),
        [EnergyActivityKinds.Hiking] = ("Wanderung", "Wanderungen"),
        [EnergyActivityKinds.OutdoorCycling] = ("Radtour", "Radtouren"),
        [EnergyActivityKinds.Rowing] = ("Rudereinheit", "Rudereinheiten"),
        [EnergyActivityKinds.Elliptical] = ("Crosstrainer-Einheit", "Crosstrainer-Einheiten"),
        [EnergyActivityKinds.SkiErgometer] = ("Skiergometer-Einheit", "Skiergometer-Einheiten"),
        [EnergyActivityKinds.StairStepper] = ("Stepper-Einheit", "Stepper-Einheiten"),
        [EnergyActivityKinds.Treadmill] = ("Laufband-Einheit", "Laufband-Einheiten"),
    };

    /// <summary>The first local day of the window that ends the day before <paramref name="onDate"/>.</summary>
    public static DateOnly WindowStart(DateOnly onDate) => onDate.AddDays(-WindowDays);

    /// <summary>Days and activities outside the window are ignored.</summary>
    public static ActivitySuggestion Suggest(
        IEnumerable<ActivityStepDay> stepDays,
        IEnumerable<RecordedActivity> activities,
        DateOnly onDate)
    {
        ArgumentNullException.ThrowIfNull(stepDays);
        ArgumentNullException.ThrowIfNull(activities);
        DateOnly from = WindowStart(onDate);
        bool InWindow(DateOnly day) => day >= from && day < onDate;

        // A null end compares as false, so unfinished activities drop out with the negative ones.
        RecordedActivity[] finished =
            [.. activities.Where(item => InWindow(item.LocalDate) && item.EndedAtUtc > item.StartedAtUtc)];
        long[] steps = AdjustedStepTicks(stepDays.Where(day => InWindow(day.LocalDate)), finished);
        int? average = steps.Length < MinStepDays
            ? null
            : Round(steps.Sum() / (double)(steps.Length * TimeSpan.TicksPerMinute));
        List<string> notes = average is null ? [ActivitySuggestionNotes.NotEnoughStepDays] : [];
        List<EnergySession> sessions = Sessions(finished, notes);
        return new ActivitySuggestion
        {
            DailyActivityLevel = average is { } value ? Level(value) : null,
            AvgSteps = average,
            StepDays = steps.Length,
            Sessions = sessions,
            Notes = notes,
        };
    }

    /// <summary>German derivation of the daily activity level; null without a suggestion.</summary>
    public static string? StepText(ActivitySuggestion suggestion)
    {
        ArgumentNullException.ThrowIfNull(suggestion);
        return suggestion is { AvgSteps: { } average, DailyActivityLevel: { } level }
            ? $"Ø {EnergyCalculator.German(average)} Schritte an {suggestion.StepDays} Tagen → {LevelName(level)}"
            : null;
    }

    /// <summary>German derivation of one session of <paramref name="suggestion"/>.</summary>
    public static string SessionText(ActivitySuggestion suggestion, EnergySession session)
    {
        ArgumentNullException.ThrowIfNull(suggestion);
        ArgumentNullException.ThrowIfNull(session);
        int count = Round(session.PerWeek * WeeksInWindow);
        (string one, string many) = SessionNames[session.Kind];
        string atLeast = suggestion.Notes.Contains(ActivitySuggestionNotes.PerWeekCapped(session.Kind))
            ? "Mehr als "
            : "";
        return $"{atLeast}{count} {(count == 1 ? one : many)} in {WeeksInWindow} Wochen, Ø {session.Minutes} min";
    }

    /// <summary>
    /// One entry per step day: the steps in tick units (steps · ticks per minute), less the steps of the walking,
    /// running and treadmill sessions of that day, never below 0. Several rows of a day count once with their highest value.
    /// </summary>
    private static long[] AdjustedStepTicks(IEnumerable<ActivityStepDay> days, RecordedActivity[] finished)
    {
        Dictionary<DateOnly, long> deductions = finished
            .Where(item => Cadence.ContainsKey(item.Kind))
            .GroupBy(item => item.LocalDate)
            .ToDictionary(day => day.Key, day => day.Sum(item => Duration(item).Ticks * Cadence[item.Kind]));
        return
        [
            .. days
                .Where(day => day.Steps is not null)
                .GroupBy(day => day.LocalDate)
                .Select(day => Math.Max(
                    0,
                    (day.Max(item => item.Steps!.Value) * TimeSpan.TicksPerMinute)
                        - deductions.GetValueOrDefault(day.Key))),
        ];
    }

    /// <summary>One session per kind, strength first; adds the notes of dropped and limited kinds.</summary>
    private static List<EnergySession> Sessions(RecordedActivity[] finished, List<string> notes)
    {
        List<EnergySession> sessions = [];
        IEnumerable<IGrouping<string, RecordedActivity>> kinds = finished
            .Where(item => Duration(item) >= MinSessionDuration)
            .GroupBy(item => item.Kind, StringComparer.Ordinal)
            .OrderBy(kind => kind.Key != EnergyActivityKinds.Strength)
            .ThenBy(kind => kind.Key, StringComparer.Ordinal);
        foreach (IGrouping<string, RecordedActivity> kind in kinds)
        {
            if (!EnergyActivityKinds.Met.ContainsKey(kind.Key))
            {
                notes.Add(ActivitySuggestionNotes.UnknownKind(kind.Key));
                continue;
            }

            sessions.Add(Session(kind.Key, [.. kind], notes));
        }

        return sessions;
    }

    private static EnergySession Session(string kind, RecordedActivity[] items, List<string> notes)
    {
        // Quarters are exact and have at most two decimals, as the calculator requires.
        double perWeek = items.Length / (double)WeeksInWindow;
        if (perWeek > EnergyInputNormalization.MaxPerWeek)
        {
            notes.Add(ActivitySuggestionNotes.PerWeekCapped(kind));
            perWeek = EnergyInputNormalization.MaxPerWeek;
        }

        long cappedTicks = items.Sum(item => Math.Min(Duration(item).Ticks, MaxSessionDuration.Ticks));
        int minutes = Round(cappedTicks / (double)(items.Length * TimeSpan.TicksPerMinute));
        return new EnergySession(kind, perWeek, minutes, EnergyIntensity.Moderate);
    }

    private static TimeSpan Duration(RecordedActivity item) =>
        item.EndedAtUtc!.Value - item.StartedAtUtc - TimeSpan.FromSeconds(item.PausedSeconds);

    private static EnergyDailyActivityLevel Level(int averageSteps) => averageSteps switch
    {
        < 5000 => EnergyDailyActivityLevel.Sedentary,
        < 7500 => EnergyDailyActivityLevel.Light,
        < 10000 => EnergyDailyActivityLevel.Active,
        _ => EnergyDailyActivityLevel.VeryActive,
    };

    private static string LevelName(EnergyDailyActivityLevel level) => level switch
    {
        EnergyDailyActivityLevel.Sedentary => "Überwiegend sitzend",
        EnergyDailyActivityLevel.Light => "Leicht aktiv",
        EnergyDailyActivityLevel.Active => "Aktiv",
        _ => "Sehr aktiv",
    };

    private static int Round(double value) => (int)Math.Round(value, MidpointRounding.AwayFromZero);
}
