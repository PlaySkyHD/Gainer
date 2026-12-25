namespace Gainer.Contracts.Insights;

public sealed record MetricAverageResponse(decimal? Value, int ObservedDays);

public sealed record WeightInsightsResponse(
    string AverageAlgorithmVersion,
    string TrendAlgorithmVersion,
    string Unit,
    DateOnly From,
    DateOnly Through,
    int ExpectedDays,
    int ObservedDays,
    decimal Coverage,
    decimal? AverageKg,
    decimal? TrendKgPerWeek);

public sealed record NutritionInsightsResponse(
    string AlgorithmVersion,
    int ExpectedDays,
    int ObservedDays,
    decimal Coverage,
    int MealDiaryDays,
    int LegacyCheckInDays,
    MetricAverageResponse CaloriesKcal,
    MetricAverageResponse ProteinGrams,
    MetricAverageResponse CarbohydrateGrams,
    MetricAverageResponse FatGrams);

/// <summary>Bester Satz; <c>EffectiveWeightKg</c> enthält Zusatz-, Körpergewichtsanteil bzw. Unterstützung.</summary>
public sealed record BestSetResponse(
    Guid WorkoutId,
    Guid ExerciseId,
    DateTime CompletedAtUtc,
    decimal EffectiveWeightKg,
    int Repetitions,
    decimal EstimatedOneRepMaxKg);

public sealed record TrainingInsightsResponse(
    string VolumeAlgorithmVersion,
    string EstimatedOneRepMaxAlgorithmVersion,
    string VolumeUnit,
    int WorkoutCount,
    decimal VolumeKgRepetitions,
    BestSetResponse? BestSet,
    bool BodyweightMissing);

public sealed record ActiveGoalInsightResponse(
    Guid GoalId,
    string Kind,
    decimal StartWeightKg,
    decimal TargetWeightKg,
    DateOnly StartDate,
    DateOnly? TargetDate);

public sealed record WeightPointResponse(DateOnly Date, decimal WeightKg);

public sealed record DashboardInsightsResponse(
    long AsOfRevision,
    DateOnly From,
    DateOnly Through,
    ActiveGoalInsightResponse? ActiveGoal,
    WeightPointResponse? LatestWeight,
    IReadOnlyList<WeightPointResponse> WeightSeries,
    WeightInsightsResponse SevenDayWeight,
    WeightInsightsResponse Weight,
    NutritionInsightsResponse Nutrition,
    TrainingInsightsResponse Training,
    int WorkoutsLast7Days,
    BodyCompositionInsightsResponse? BodyComposition = null);

/// <summary>
/// Body fat and lean body mass of the period's check-ins; null without any value in the period. The series holds only
/// days with at least one of the two values.
/// </summary>
public sealed record BodyCompositionInsightsResponse(
    BodyCompositionValueResponse? BodyFatPercent,
    BodyCompositionValueResponse? LeanBodyMassKg,
    IReadOnlyList<BodyCompositionPointResponse> Series);

/// <summary>Newest value of the period with its day; the change is newest minus first value, null with one value.</summary>
public sealed record BodyCompositionValueResponse(DateOnly Date, decimal Latest, decimal? ChangeInPeriod);

public sealed record BodyCompositionPointResponse(DateOnly Date, decimal? BodyFatPercent, decimal? LeanBodyMassKg);

public sealed record ExerciseProgressPointResponse(
    Guid WorkoutId,
    DateTime CompletedAtUtc,
    decimal VolumeKgRepetitions,
    decimal? MaxWeightKg,
    int MaxRepetitions,
    decimal? EstimatedOneRepMaxKg,
    bool BodyweightMissing,
    decimal? MaxLoadKg = null,
    int? MaxDurationSeconds = null,
    int? MaxDistanceMeters = null);

public sealed record RecordEventResponse(Guid WorkoutId, decimal Value);

public sealed record RepetitionRecordResponse(int Repetitions, decimal? MaxWeightKg);

/// <summary>Aktuelle Rekorde je Übung über die gesamte Historie; <c>null</c> ohne erfassten Satz.</summary>
public sealed record ExerciseRecordsResponse(
    RecordEventResponse? MaxWeightKg,
    RecordEventResponse? EstimatedOneRepMaxKg,
    RecordEventResponse? VolumeKgRepetitions,
    RecordEventResponse? MaxRepetitions,
    IReadOnlyList<RepetitionRecordResponse> RepetitionRecords,
    RecordEventResponse? MaxLoadKg = null,
    RecordEventResponse? MaxDurationSeconds = null,
    RecordEventResponse? MaxDistanceMeters = null);

public sealed record ExerciseProgressResponse(
    long AsOfRevision,
    Guid ExerciseId,
    int? WindowDays,
    DateTime FromUtc,
    DateTime ThroughUtc,
    string VolumeAlgorithmVersion,
    string EstimatedOneRepMaxAlgorithmVersion,
    IReadOnlyList<ExerciseProgressPointResponse> Points,
    BestSetResponse? BestSet,
    ExerciseRecordsResponse Records);

/// <summary>
/// Beobachteter Gesamtumsatz <c>tdee-observed-v1</c> eines 28-Tage-Fensters. kcal sind ganzzahlig, Trend (kg je Woche)
/// und Gewichtung des beobachteten Werts auf zwei Stellen gerundet. Beobachteter und gemischter Wert fehlen mit Grund
/// in <c>reasons</c> (<c>notEnoughCompleteDays</c>, <c>notEnoughWeighIns</c>, <c>invalidObservedEstimate</c>).
/// </summary>
public sealed record EnergyExpenditureWindowResponse(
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

/// <summary>Das Fenster bis <c>windowThrough</c> und, unabhängig berechnet, das 7 Tage früher endende Fenster.</summary>
public sealed record EnergyExpenditureResponse(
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
    EnergyExpenditureWindowResponse PreviousWeek);
