namespace Gainer.Core.Sync;

/// <summary>Names of the mutations the server executes. Any other name is text from a client.</summary>
public static class SyncOperations
{
    public static IReadOnlySet<string> All { get; } = new HashSet<string>(StringComparer.Ordinal)
    {
        "createDailyCheckIn",
        "correctDailyCheckIn",
        "createCustomExercise",
        "updateCustomExercise",
        "archiveCustomExercise",
        "activateBodyGoal",
        "createWorkout",
        "saveWorkout",
        "deleteWorkout",
        "createTrainingPlan",
        "updateTrainingPlan",
        "archiveTrainingPlan",
        "reorderTrainingPlans",
        "saveTrainingSchedule",
        "deleteTrainingSchedule",
        "mergeExercises",
        "saveNutritionDay",
        "saveNutritionDayTemplate",
        "deleteNutritionDayTemplate",
        "deleteNutritionDay",
        "setWaterIntake",
        "setDailyActivity",
        "saveUserProfile",
        "saveTrainingRestSettings",
        "saveCardioSession",
        "deleteCardioSession",
        "saveReusableMeal",
        "archiveReusableMeal",
        "saveNutritionTargetSchedule",
        "setDailyRecovery",
        "setBodyMeasurements",
        "saveSavedFood",
        "archiveSavedFood",
        "saveCardioTemplate",
        "deleteCardioTemplate",
    };
}
