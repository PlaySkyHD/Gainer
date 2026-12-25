using System.Text.Json;
using System.Text.Json.Serialization;
using Gainer.Core.Training;

namespace Gainer.Core.Sharing;

/// <summary>
/// The stored snapshot of a share link (<c>schemaVersion: 1</c>). It holds exactly what the page shows: hidden content
/// is not in it. Values are computed when the link is created; the page only formats them. Times are local times in
/// Europe/Berlin without offset.
/// </summary>
public sealed record ShareSnapshot
{
    public required int SchemaVersion { get; init; }
    public required string Kind { get; init; }
    public required DateTime CreatedAtUtc { get; init; }
    public required ShareLinkInclude Include { get; init; }
    public required string Headline { get; init; }
    /// <summary>The workout of a workout link and the workouts of a day; empty for weeks, months and cardio sessions.</summary>
    public required IReadOnlyList<SharedWorkout> Workouts { get; init; }

    public SharedDay? Day { get; init; }
    public SharedWeek? Week { get; init; }
    public SharedMonth? Month { get; init; }

    /// <summary>The cardio session of a cardio link (#844).</summary>
    public SharedCardioSession? Cardio { get; init; }

    private static readonly JsonSerializerOptions Json = new(JsonSerializerDefaults.Web)
    {
        DefaultIgnoreCondition = JsonIgnoreCondition.WhenWritingNull,
    };

    public static string Serialize(ShareSnapshot snapshot) => JsonSerializer.Serialize(snapshot, Json);

    public static ShareSnapshot Deserialize(string json) =>
        JsonSerializer.Deserialize<ShareSnapshot>(json, Json)
        ?? throw new JsonException("The share snapshot is empty.");
}

/// <summary>One completed strength workout as the page shows it.</summary>
public sealed record SharedWorkout
{
    public required string Title { get; init; }
    public required DateTime StartLocal { get; init; }
    public required DateTime EndLocal { get; init; }
    public required int DurationMinutes { get; init; }
    public required int WorkingSets { get; init; }
    public required int WarmupSets { get; init; }

    /// <summary>Volume of the counted working sets in kg × repetitions; null when no exercise counts.</summary>
    public decimal? VolumeKg { get; init; }

    /// <summary>Body weight is hidden and at least one exercise with a body weight share is left out of the volume.</summary>
    public bool VolumeWithoutBodyweight { get; init; }

    public required IReadOnlyList<SharedRecord> Records { get; init; }
    public required IReadOnlyList<SharedMuscle> Muscles { get; init; }
    public required IReadOnlyList<SharedExercise> Exercises { get; init; }
    public SharedComparison? Comparison { get; init; }
    public string? Notes { get; init; }

    /// <summary>
    /// The stored energy of the workout (#820); null without energy and for an estimate with body weight hidden, see
    /// <see cref="SharedEnergy.Visible" />.
    /// </summary>
    public SharedEnergy? Energy { get; init; }

    /// <summary>An estimated energy is left out because body weight is hidden (#930).</summary>
    public bool EnergyHidden { get; init; }

    /// <summary>Heart rate of the workout; null unless switched on and recorded (#843).</summary>
    public SharedWorkoutHeartRate? HeartRate { get; init; }
}

/// <summary>Active energy of a unit in kcal and its method, one of the unit energy methods.</summary>
public sealed record SharedEnergy(decimal Kcal, string Method)
{
    /// <summary>
    /// The stored energy as a share page may show it: null without energy and, with body weight hidden, for an
    /// estimate, because <see cref="UnitEnergy" /> estimates grow linearly with the body weight and would reveal it
    /// (#930). Measured and entered energy stays.
    /// </summary>
    public static SharedEnergy? Visible(decimal? kcal, string? method, bool withBodyWeight) =>
        kcal is { } value && method is { } name && !IsHidden(kcal, method, withBodyWeight)
            ? new SharedEnergy(value, name)
            : null;

    /// <summary>
    /// The stored energy is one that <see cref="Visible" /> leaves out: without body weight only measured or entered
    /// energy stays, any other method counts as an estimate (#943).
    /// </summary>
    public static bool IsHidden(decimal? kcal, string? method, bool withBodyWeight) =>
        kcal is not null && !withBodyWeight && !UnitEnergyMethods.IsMeasured(method);
}

/// <summary>
/// Heart rate of a shared workout from <c>WorkoutHeartRate.Analyze</c>: mean and maximum as in get_workout_summary, the
/// source, the interval of the recorded series, the curve for the chart and the working set with the highest peak.
/// </summary>
public sealed record SharedWorkoutHeartRate
{
    public int? AverageBpm { get; init; }
    public int? MaximumBpm { get; init; }
    public string? SensorName { get; init; }

    /// <summary>Interval of the recorded series and of the set windows in seconds.</summary>
    public required int SampleIntervalSeconds { get; init; }

    public required SharedHeartRateCurve Curve { get; init; }

    /// <summary>The working set with the highest peak; null without a peak value.</summary>
    public SharedHeartRatePeak? Peak { get; init; }
}

/// <summary>
/// The series from the workout start to its end for the chart: one value per <see cref="IntervalSeconds" />, the largest
/// value above 0 of the recorded values it covers, 0 without signal.
/// </summary>
public sealed record SharedHeartRateCurve(int IntervalSeconds, IReadOnlyList<int> Bpm);

/// <summary>Position of a set: index of the exercise in the workout and of the set in its exercise.</summary>
public sealed record SharedHeartRatePeak(int Exercise, int Set);

/// <summary>
/// Heart rate of one working set with a completion time. <see cref="CompletedSecond" /> counts from the workout start.
/// The window holds the recorded values from 40 s before to 90 s after the completion; its first value starts
/// <see cref="WindowOffsetSeconds" /> (negative) relative to the completion.
/// </summary>
public sealed record SharedSetHeartRate
{
    public required int CompletedSecond { get; init; }
    public int? StartBpm { get; init; }
    public int? PeakBpm { get; init; }
    public int? RiseBpm { get; init; }
    public int? Recovery60Bpm { get; init; }

    /// <summary>The next set was completed less than 60 s later, so there is no recovery value.</summary>
    public bool ShortRest { get; init; }

    public required int WindowOffsetSeconds { get; init; }
    public required IReadOnlyList<int> Window { get; init; }
}

/// <summary>Means of the set values of one exercise as in get_workout_summary.</summary>
public sealed record SharedExerciseHeartRate(int? AveragePeakBpm, int? AverageRecovery60Bpm);

/// <summary>A personal record first set in this workout; <see cref="Kind" /> is the wire name of the record kind.</summary>
public sealed record SharedRecord(string Exercise, string Kind, decimal Value);

/// <summary>A muscle with weighted sets (secondary muscles count half), its level and the exercises that trained it.</summary>
public sealed record SharedMuscle(string Key, decimal Sets, string Level, IReadOnlyList<SharedMuscleExercise> Exercises);

/// <summary>An exercise's share of a muscle; <see cref="Role" /> is <c>primary</c> or <c>secondary</c>.</summary>
public sealed record SharedMuscleExercise(string Name, string Role, decimal Sets);

/// <summary>One exercise block of the workout.</summary>
public sealed record SharedExercise
{
    public required string Name { get; init; }

    /// <summary>The exercise moves a share of the body weight.</summary>
    public bool BodyweightShare { get; init; }

    /// <summary>Body weight is hidden: the sets show the entered values only, without volume and 1RM.</summary>
    public bool WithoutBodyweight { get; init; }

    public decimal? VolumeKg { get; init; }
    public string? Notes { get; init; }
    public required IReadOnlyList<SharedSet> Sets { get; init; }

    /// <summary>
    /// Mean time from one completed working set to the next in whole seconds; null with fewer than two completion times.
    /// </summary>
    public int? SetSpacingSeconds { get; init; }

    /// <summary>Peak and recovery means of the exercise; null without heart rate or without a value.</summary>
    public SharedExerciseHeartRate? HeartRate { get; init; }
}

/// <summary>One set with its previous value of the same position within the set type.</summary>
public sealed record SharedSet
{
    /// <summary><c>normal</c>, <c>warmup</c> or <c>dropset</c>.</summary>
    public required string Type { get; init; }

    public decimal? WeightKg { get; init; }
    public int? Reps { get; init; }
    public decimal? Rir { get; init; }

    /// <summary>Held or carried time; null in snapshots before #1189 and for sets in repetitions.</summary>
    public int? DurationSeconds { get; init; }

    /// <summary>Carried distance; null in snapshots before #1189 and for other sets.</summary>
    public int? DistanceMeters { get; init; }
    public decimal? OneRepMaxKg { get; init; }
    public SharedPreviousSet? Previous { get; init; }
    public bool Record { get; init; }
    public string? Notes { get; init; }

    /// <summary>Heart rate of a working set with a completion time; null otherwise or without heart rate.</summary>
    public SharedSetHeartRate? HeartRate { get; init; }
}

/// <summary>The entered values of the previous value.</summary>
public sealed record SharedPreviousSet(
    decimal? WeightKg,
    int? Reps,
    int? DurationSeconds = null,
    int? DistanceMeters = null);

/// <summary>Working-set volume per exercise in the last earlier completed workout of the same plan and today.</summary>
public sealed record SharedComparison
{
    public required DateTime PreviousStartLocal { get; init; }
    public required decimal PreviousVolumeKg { get; init; }
    public required decimal VolumeKg { get; init; }

    /// <summary>Body weight is hidden and exercises with a body weight share are left out of both totals.</summary>
    public bool WithoutBodyweight { get; init; }

    public required IReadOnlyList<SharedComparisonRow> Rows { get; init; }
}

/// <summary>One exercise of the comparison; a side without the exercise is null.</summary>
public sealed record SharedComparisonRow(string Exercise, decimal? PreviousVolumeKg, decimal? VolumeKg);

/// <summary>The nutrition, activity and target of one local day.</summary>
public sealed record SharedDay
{
    public required DateOnly Date { get; init; }

    /// <summary><c>training</c>, <c>rest</c> or null when the target has no rest day.</summary>
    public string? DayKind { get; init; }

    /// <summary>The applied target; without body weight only its kcal (#931, #935).</summary>
    public SharedMacros? Target { get; init; }

    /// <summary>The macro targets are left out because body weight is hidden (#931).</summary>
    public bool TargetMacrosHidden { get; init; }

    /// <summary>Kcal of the activity adjustment in the target; null when it is off.</summary>
    public int? ActivityAdjustmentKcal { get; init; }

    /// <summary>Totals of the logged entries; null without entries.</summary>
    public SharedMacros? Totals { get; init; }

    public required IReadOnlyList<SharedCurvePoint> Curve { get; init; }

    /// <summary>Only with meals.</summary>
    public IReadOnlyList<SharedMeal>? Meals { get; init; }

    /// <summary>0.4 g protein per kg body weight; only with meals and body weight.</summary>
    public decimal? ProteinGuideGrams { get; init; }

    public int? WaterMl { get; init; }
    public SharedCaffeine? Caffeine { get; init; }
    public int? Steps { get; init; }
    public int? ActiveEnergyKcal { get; init; }

    /// <summary>Only with body weight.</summary>
    public decimal? WeightKg { get; init; }

    /// <summary>Only with body weight and a target.</summary>
    public SharedTargetComposition? Composition { get; init; }

    public required IReadOnlyList<SharedCardio> Cardio { get; init; }
}

/// <summary>Kcal and macros in grams; a macro without value is null.</summary>
public sealed record SharedMacros(decimal Kcal, decimal? ProteinGrams, decimal? CarbsGrams, decimal? FatGrams)
{
    /// <summary>
    /// Without body weight the macro targets are left out whatever the target's origin: those of a calculated target
    /// follow the body weight (fat 0.8 g per kg in its weight branch) and would reveal it (#931), and a calculated target
    /// changed in the editor only in kcal, salt, fibre or rest day is saved as manual and keeps them (#935).
    /// </summary>
    public static bool TargetMacrosHidden(bool withBodyWeight) => !withBodyWeight;

    /// <summary>The target as a share page may show it: only its kcal when <see cref="TargetMacrosHidden" /> says so.</summary>
    public static SharedMacros VisibleTarget(SharedMacros target, bool withBodyWeight)
    {
        ArgumentNullException.ThrowIfNull(target);
        return TargetMacrosHidden(withBodyWeight) ? target.KcalOnly() : target;
    }

    /// <summary>The kcal without macros.</summary>
    public SharedMacros KcalOnly() => this with { ProteinGrams = null, CarbsGrams = null, FatGrams = null };
}

/// <summary>The cumulative kcal after an entry at a local time; <see cref="Meal" /> only with meals.</summary>
public sealed record SharedCurvePoint(string Time, decimal Kcal, string? Meal = null);

/// <summary>A meal of the day with its entries and totals.</summary>
public sealed record SharedMeal(string Meal, string Time, SharedMacros Totals, IReadOnlyList<SharedFood> Foods);

/// <summary>A logged food; <see cref="Pieces" /> is set when the amount was logged in pieces.</summary>
public sealed record SharedFood(string Name, decimal Grams, decimal? Pieces, decimal Kcal);

/// <summary>The caffeine of the day; <see cref="Entries" /> only with meals.</summary>
public sealed record SharedCaffeine(
    int TotalMilligrams,
    int BedtimeMilligrams,
    string Bedtime,
    IReadOnlyList<SharedCaffeineEntry>? Entries);

public sealed record SharedCaffeineEntry(string Name, string Time, decimal Milligrams);

/// <summary>
/// How the day's target is made up, as in the app's derivation sheet. A manual target has only
/// <see cref="Manual" /> set.
/// </summary>
public sealed record SharedTargetComposition
{
    public bool Manual { get; init; }
    public int? BmrKcal { get; init; }

    /// <summary>Everyday activity (detailed mode) or the whole activity factor (quick mode).</summary>
    public int? EverydayKcal { get; init; }

    public int? SportKcal { get; init; }
    public decimal? Factor { get; init; }
    public bool QuickMode { get; init; }
    public int? GoalAdjustmentKcal { get; init; }
    public int? ActivityAdjustmentKcal { get; init; }
    public int? TargetKcal { get; init; }
}

/// <summary>A cardio session of the day as a short line.</summary>
public sealed record SharedCardio(string Activity, string Start, int DurationMinutes, decimal? DistanceKm);

/// <summary>
/// A completed week from Monday to Sunday as the page shows it. Sentences are built by the page from these values; a
/// missing value is null, never zero.
/// </summary>
public sealed record SharedWeek
{
    /// <summary>The Monday.</summary>
    public required DateOnly Start { get; init; }

    /// <summary>The ISO week number.</summary>
    public required int Number { get; init; }

    public required int StrengthWorkouts { get; init; }
    public required int StrengthMinutes { get; init; }

    /// <summary>Working-set volume; without body weight exercises with a body weight share are left out.</summary>
    public decimal? VolumeKg { get; init; }

    public decimal? PreviousVolumeKg { get; init; }
    public int? VolumeChangePercent { get; init; }
    public bool VolumeWithoutBodyweight { get; init; }
    public required SharedCardioTotals Cardio { get; init; }
    public int? AverageSteps { get; init; }
    public SharedPeriodNutrition? Nutrition { get; init; }
    public required IReadOnlyList<SharedRecord> Records { get; init; }

    /// <summary>Seven days, Monday to Sunday, also without data.</summary>
    public required IReadOnlyList<SharedWeekDay> Days { get; init; }

    /// <summary>The sentences of "Kurz erklärt"; null without nutrition.</summary>
    public SharedWeekExplained? Explained { get; init; }

    public required IReadOnlyList<SharedMuscle> Muscles { get; init; }

    /// <summary>Only with the protein sources switch (stored as meals).</summary>
    public SharedProteinSources? ProteinSources { get; init; }

    public required IReadOnlyList<SharedUnit> Units { get; init; }
}

/// <summary>Cardio sessions of a period; <see cref="OnlyRunning" /> picks the word "Läufe".</summary>
public sealed record SharedCardioTotals(int Sessions, int Minutes, decimal? DistanceKm, bool OnlyRunning);

/// <summary>
/// Nutrition over the logged days of a period. Averages count only logged days; <see cref="ProteinPerKg" /> only with
/// body weight.
/// </summary>
public sealed record SharedPeriodNutrition
{
    public required int LoggedDays { get; init; }
    public required int Days { get; init; }
    public required SharedMacros Average { get; init; }

    /// <summary>The average target of the logged days with a target; only kcal with <see cref="TargetMacrosHidden" />.</summary>
    public SharedMacros? AverageTarget { get; init; }

    /// <summary>The macro targets of at least one logged day are left out because body weight is hidden (#931).</summary>
    public bool TargetMacrosHidden { get; init; }

    /// <summary>Logged days with at least 90 % of the protein target.</summary>
    public required int ProteinHitDays { get; init; }

    /// <summary>Logged days with a protein target.</summary>
    public required int ProteinTargetDays { get; init; }

    public decimal? ProteinPerKg { get; init; }
}

/// <summary>One day of the week with its values; <see cref="Status" /> is <c>within</c>, <c>below</c> or <c>above</c>.</summary>
public sealed record SharedWeekDay
{
    public required DateOnly Date { get; init; }
    public required int Workouts { get; init; }
    public int? CardioMinutes { get; init; }

    /// <summary>Totals of the logged entries; null without entries.</summary>
    public SharedMacros? Intake { get; init; }

    public SharedMacros? Target { get; init; }

    /// <summary>Kcal within ±5 % of the target; null without entries or target.</summary>
    public string? Status { get; init; }

    /// <summary>At least 90 % of the protein target; null without entries or protein target.</summary>
    public bool? ProteinHit { get; init; }

    public int? Steps { get; init; }
}

/// <summary>The lines of "Kurz erklärt"; a line without data is null.</summary>
public sealed record SharedWeekExplained
{
    public SharedCaloriesNote? Calories { get; init; }
    public SharedProteinNote? Protein { get; init; }
    public SharedCarbsNote? Carbs { get; init; }
    public SharedFatNote? Fat { get; init; }
    public SharedLoggedNote? Logged { get; init; }
}

/// <summary>
/// Average kcal of the logged days; <see cref="DeviationKcal" /> sums intake minus target over the logged days with a
/// target, <see cref="BodyFatGrams" /> is its absolute value at 7,700 kcal per kg, rounded to 10 g.
/// </summary>
public sealed record SharedCaloriesNote(decimal AverageKcal, decimal? AverageTargetKcal, decimal? DeviationKcal, int? BodyFatGrams);

/// <summary>Average protein with the logged days below 90 % of their target.</summary>
public sealed record SharedProteinNote(decimal AverageGrams, decimal? AverageTargetGrams, IReadOnlyList<SharedDayValue> MissedDays);

/// <summary>Average carbohydrates with the day of the highest value and its workouts.</summary>
public sealed record SharedCarbsNote(decimal AverageGrams, SharedDayValue Peak, IReadOnlyList<string> PeakWorkouts);

public sealed record SharedFatNote(decimal AverageGrams, decimal? AverageTargetGrams);

/// <summary>Logged days, average meals per logged day and the median first and last time of a logged day.</summary>
public sealed record SharedLoggedNote(int Days, decimal AverageMeals, string FirstTime, string LastTime);

public sealed record SharedDayValue(DateOnly Date, decimal Value);

/// <summary>The largest protein sources of the period, the rest as other, and the total protein.</summary>
public sealed record SharedProteinSources(
    IReadOnlyList<SharedProteinSource> Items,
    decimal OtherGrams,
    int OtherMeals,
    decimal TotalGrams);

/// <summary>Protein of one food name over the period and the number of meals it was in.</summary>
public sealed record SharedProteinSource(string Name, decimal Grams, int Meals);

/// <summary>
/// One strength workout or cardio session; <see cref="Kind" /> is <c>strength</c> or <c>cardio</c>,
/// <see cref="EnergyMethod" /> one of the unit energy methods.
/// </summary>
public sealed record SharedUnit
{
    public required string Kind { get; init; }
    public required DateOnly Date { get; init; }
    public required string Start { get; init; }
    public required string Name { get; init; }
    public required int DurationMinutes { get; init; }
    public decimal? VolumeKg { get; init; }
    public bool VolumeWithoutBodyweight { get; init; }
    public decimal? DistanceKm { get; init; }
    public decimal? EnergyKcal { get; init; }
    public string? EnergyMethod { get; init; }

    /// <summary>An estimated energy is left out because body weight is hidden (#930).</summary>
    public bool EnergyHidden { get; init; }
}

/// <summary>A completed calendar month as the page shows it; a missing value is null, never zero.</summary>
public sealed record SharedMonth
{
    /// <summary>The first day.</summary>
    public required DateOnly Start { get; init; }

    public required int Workouts { get; init; }
    public decimal? VolumeKg { get; init; }
    public bool VolumeWithoutBodyweight { get; init; }
    public required SharedCardioTotals Cardio { get; init; }

    /// <summary>Strength workouts and cardio sessions per week of the month, one decimal.</summary>
    public required decimal UnitsPerWeek { get; init; }

    /// <summary>Days with a workout or a cardio session.</summary>
    public required IReadOnlyList<SharedCalendarDay> Calendar { get; init; }

    /// <summary>Calendar weeks touching the month with the values of their days inside the month.</summary>
    public required IReadOnlyList<SharedWeekVolume> Weeks { get; init; }

    public required IReadOnlyList<SharedLift> Lifts { get; init; }

    /// <summary>Only with body weight and at least one weigh-in in the month.</summary>
    public SharedMonthWeight? Weight { get; init; }

    public SharedPeriodNutrition? Nutrition { get; init; }

    /// <summary>Only with the protein sources switch (stored as meals).</summary>
    public SharedProteinSources? ProteinSources { get; init; }
}

/// <summary>
/// A day of the month calendar: <see cref="Level" /> 1 to 4 for strength by volume (quartiles of the month), 0 without
/// strength.
/// </summary>
public sealed record SharedCalendarDay(DateOnly Date, int Level, decimal? VolumeKg, bool Cardio, decimal? DistanceKm);

/// <summary>A calendar week of the month: its Monday, ISO number, volume and distance inside the month.</summary>
public sealed record SharedWeekVolume(DateOnly Start, int Number, decimal VolumeKg, decimal? DistanceKm);

/// <summary>
/// A main lift of the month: working sets and the estimated 1RM of the best set in the first and the last session;
/// <see cref="ChangePercent" /> null with one session.
/// </summary>
public sealed record SharedLift(
    string Exercise,
    int WorkingSets,
    int Sessions,
    SharedDayValue First,
    SharedDayValue Last,
    int? ChangePercent);

/// <summary>
/// Weigh-ins of the month, the 7-day average at each weigh-in, its last value and its change over the month, and the
/// goal active on the last day.
/// </summary>
public sealed record SharedMonthWeight
{
    public required IReadOnlyList<SharedDayValue> Points { get; init; }
    public required IReadOnlyList<SharedDayValue> Average { get; init; }
    public required decimal AverageKg { get; init; }
    public required decimal ChangeKg { get; init; }
    public SharedWeightGoal? Goal { get; init; }
}

/// <summary>
/// The body goal of the month; <see cref="Kind" /> is <c>bulk</c>, <c>cut</c> or <c>maintain</c>, <see cref="Pace" />
/// one of <c>onTrack</c>, <c>tooSlow</c>, <c>wrongDirection</c>, <c>reached</c>, <c>insufficientData</c>.
/// </summary>
public sealed record SharedWeightGoal(
    string Kind,
    DateOnly StartDate,
    decimal StartKg,
    decimal TargetKg,
    DateOnly? TargetDate,
    string Pace);

/// <summary>
/// One cardio session as the page shows it (#844). Distance, splits and times are those of the whole session; the route
/// is cut around start and finish and holds no coordinates. Without effective heart rate no bpm value is in it.
/// </summary>
public sealed record SharedCardioSession
{
    /// <summary>Wire name of the activity type, for the tempo unit (km/h on the bike).</summary>
    public required string ActivityType { get; init; }

    /// <summary>German name of the activity type.</summary>
    public required string Activity { get; init; }

    public required DateTime StartLocal { get; init; }
    public required DateTime EndLocal { get; init; }

    /// <summary>Duration without pauses in whole seconds.</summary>
    public required int ActiveSeconds { get; init; }

    public decimal? DistanceKm { get; init; }

    /// <summary>The distance was measured by GPS (the session recorded a track).</summary>
    public bool DistanceFromGps { get; init; }

    public int? ElevationGainM { get; init; }
    public int? ElevationLossM { get; init; }
    /// <summary>Measured or entered energy; an estimate is never in it, as the page shows no body weight (#930).</summary>
    public SharedEnergy? Energy { get; init; }

    /// <summary>The session has an estimated energy that is left out (#930).</summary>
    public bool EnergyHidden { get; init; }

    public required IReadOnlyList<SharedSplit> Splits { get; init; }

    /// <summary>Smoothed altitude over the distance; null without a track with altitudes.</summary>
    public SharedElevationProfile? Elevation { get; init; }

    public required IReadOnlyList<SharedBestEffort> BestEfforts { get; init; }

    /// <summary>The cut and simplified route; null without a stored track.</summary>
    public SharedRoute? Route { get; init; }

    /// <summary>Heart rate of the session; null unless switched on and recorded.</summary>
    public SharedCardioHeartRate? HeartRate { get; init; }

    public string? Notes { get; init; }
}

/// <summary>One split: a full kilometre or the rest; the heart rate only with effective heart rate.</summary>
public sealed record SharedSplit(int Index, int DistanceM, int ActiveSeconds, int? ElevationGainM, int? ElevationLossM, int? AverageBpm);

/// <summary>Points of the elevation chart: distance from the start in metres and smoothed altitude in decimetres.</summary>
public sealed record SharedElevationProfile(IReadOnlyList<int> DistanceM, IReadOnlyList<int> AltitudeDm);

/// <summary>Fastest time over a distance within the session; new when no earlier session of the type was faster.</summary>
public sealed record SharedBestEffort(int DistanceM, int Seconds, bool IsPersonalBest);

/// <summary>
/// The route without the parts within 200 m of start and finish, in whole metres relative to the lower left corner of
/// its bounding box (x to the east, y to the north). Empty pieces mean the whole route lies in the hidden areas.
/// </summary>
public sealed record SharedRoute
{
    public required int WidthM { get; init; }
    public required int HeightM { get; init; }
    public required IReadOnlyList<SharedRoutePiece> Pieces { get; init; }
    public required IReadOnlyList<SharedRouteMarker> Markers { get; init; }
}

/// <summary>A connected part of the route; <see cref="Tempo" /> is the tempo step per point, 0 (slow) to 4 (fast).</summary>
public sealed record SharedRoutePiece(IReadOnlyList<int> X, IReadOnlyList<int> Y, IReadOnlyList<int> Tempo);

/// <summary>A kilometre mark outside the hidden areas.</summary>
public sealed record SharedRouteMarker(int Kilometer, int X, int Y);

/// <summary>
/// Heart rate of a shared cardio session from <c>CardioAnalysis</c>: mean and maximum, the curve over the active time,
/// the target zone or the phases and the time in the target. A session with only an average has no curve.
/// </summary>
public sealed record SharedCardioHeartRate
{
    public int? AverageBpm { get; init; }
    public int? MaximumBpm { get; init; }
    public string? SensorName { get; init; }

    /// <summary>The series over the active time, paused samples left out; null without a series.</summary>
    public SharedHeartRateCurve? Curve { get; init; }

    public SharedTargetZone? TargetZone { get; init; }
    public IReadOnlyList<SharedPhase>? Phases { get; init; }
    public int? TimeInZoneSeconds { get; init; }

    /// <summary>Share of the targeted samples in the target, 0 to 1; null without a target.</summary>
    public decimal? ZoneShare { get; init; }
}

/// <summary>The fixed target zone of a session.</summary>
public sealed record SharedTargetZone(int LowBpm, int HighBpm);

/// <summary>A planned phase on the active time axis, with its zone when it has one.</summary>
public sealed record SharedPhase(int StartSeconds, int DurationSeconds, string Name, int? LowBpm, int? HighBpm);
