using System.Text.Json;
using System.Text.Json.Serialization;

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
    public required IReadOnlyList<SharedWorkout> Workouts { get; init; }
    public SharedDay? Day { get; init; }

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
}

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
}

/// <summary>One set with its previous value of the same position within the set type.</summary>
public sealed record SharedSet
{
    /// <summary><c>normal</c>, <c>warmup</c> or <c>dropset</c>.</summary>
    public required string Type { get; init; }

    public decimal? WeightKg { get; init; }
    public int? Reps { get; init; }
    public decimal? Rir { get; init; }
    public decimal? OneRepMaxKg { get; init; }
    public SharedPreviousSet? Previous { get; init; }
    public bool Record { get; init; }
    public string? Notes { get; init; }
}

/// <summary>The entered weight and repetitions of the previous value.</summary>
public sealed record SharedPreviousSet(decimal? WeightKg, int? Reps);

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

    public SharedMacros? Target { get; init; }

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
public sealed record SharedMacros(decimal Kcal, decimal? ProteinGrams, decimal? CarbsGrams, decimal? FatGrams);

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
