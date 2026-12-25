namespace Gainer.Core.Mutations;

/// <summary>Identifies one synchronizable aggregate without carrying an owner identifier.</summary>
public sealed record ResourceKey
{
    private ResourceKey(ResourceKind kind, Guid resourceId)
    {
        Kind = kind;
        ResourceId = resourceId;
    }

    public ResourceKind Kind { get; }
    public Guid ResourceId { get; }

    /// <summary>Creates a validated resource key.</summary>
    public static ResourceKey Create(ResourceKind kind, Guid resourceId)
    {
        if (!Enum.IsDefined(kind))
        {
            throw new ArgumentOutOfRangeException(nameof(kind));
        }

        return resourceId != Guid.Empty
            ? new ResourceKey(kind, resourceId)
            : throw new ArgumentException("A resource identifier cannot be empty.", nameof(resourceId));
    }
}

/// <summary>Lists the aggregate categories accepted by typed mutations.</summary>
public enum ResourceKind
{
    BodyGoal = 1,
    DailyCheckIn = 2,
    CustomExercise = 3,
    TrainingPlan = 4,
    Workout = 6,
    NutritionDay = 7,
    ReusableMeal = 8,
    NutritionTargetSchedule = 9,

    // 10 was the removed exercise category and stays unused.
    CardioSession = 11,

    /// <summary>Replaces the removed workout rotation (formerly 5, which stays unused).</summary>
    TrainingSchedule = 12,
    NutritionDayTemplate = 13,
    WaterIntakeDay = 14,

    /// <summary>The personal data of a user, one per user (sync protocol 8).</summary>
    UserProfile = 15,

    /// <summary>Daily activity totals (steps, active energy) from Apple Health, one per local day (sync protocol 10).</summary>
    DailyActivityDay = 16,

    /// <summary>The rest timer presets for warm-up and normal sets, one per user (sync protocol 12).</summary>
    TrainingRestSettings = 17,
    SavedFood = 18,

    /// <summary>An own cardio interval template (sync protocol 19).</summary>
    CardioTemplate = 19,

    /// <summary>Sleep, resting heart rate and HRV (SDNN) from Apple Health, one per local day (sync protocol 21).</summary>
    DailyRecoveryDay = 20,

    /// <summary>Circumferences such as waist and upper arm, one per local day (sync protocol 24).</summary>
    BodyMeasurementDay = 21,
}
