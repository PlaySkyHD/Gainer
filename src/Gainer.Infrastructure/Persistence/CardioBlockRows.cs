using Gainer.Core.Training;

namespace Gainer.Infrastructure.Persistence;

/// <summary>Maps cardio blocks of plans and workouts between rows and values; the list order is the position.</summary>
internal static class CardioBlockRows
{
    internal static IReadOnlyList<TrainingPlanCardioBlockValues> ToPlanValues(IEnumerable<TrainingPlanCardioBlock> rows) =>
        rows.OrderBy(item => item.Position)
            .Select(item => new TrainingPlanCardioBlockValues(
                item.Id, item.Placement, item.Kind, item.ActivityType, item.TargetMinutes, item.Intensity))
            .ToList();

    internal static IReadOnlyList<WorkoutCardioBlockValues> ToWorkoutValues(IEnumerable<WorkoutCardioBlock> rows) =>
        rows.OrderBy(item => item.Position)
            .Select(item => new WorkoutCardioBlockValues(
                item.Id, item.Placement, item.Kind, item.ActivityType, item.TargetMinutes, item.Intensity, item.Completed))
            .ToList();

    internal static IEnumerable<TrainingPlanCardioBlock> PlanRows(Guid planId, IReadOnlyList<TrainingPlanCardioBlockValues> blocks) =>
        blocks.Select((block, position) => new TrainingPlanCardioBlock
        {
            Id = block.CardioBlockId,
            PlanId = planId,
            Position = position,
            Placement = block.Placement,
            Kind = block.Kind,
            ActivityType = block.ActivityType,
            TargetMinutes = block.TargetMinutes,
            Intensity = block.Intensity,
        });

    internal static IEnumerable<WorkoutCardioBlock> WorkoutRows(Guid workoutId, IReadOnlyList<WorkoutCardioBlockValues> blocks) =>
        blocks.Select((block, position) => new WorkoutCardioBlock
        {
            Id = block.CardioBlockId,
            WorkoutId = workoutId,
            Position = position,
            Placement = block.Placement,
            Kind = block.Kind,
            ActivityType = block.ActivityType,
            TargetMinutes = block.TargetMinutes,
            Intensity = block.Intensity,
            Completed = block.Completed,
        });
}
