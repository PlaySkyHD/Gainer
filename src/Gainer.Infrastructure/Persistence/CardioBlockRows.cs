using Gainer.Core.Training;

namespace Gainer.Infrastructure.Persistence;

/// <summary>Maps cardio blocks of plans and workouts between rows and values; the list order is the position.</summary>
internal static class CardioBlockRows
{
    internal static IReadOnlyList<TrainingPlanCardioBlockValues> ToPlanValues(IEnumerable<TrainingPlanCardioBlock> rows) =>
        rows.OrderBy(item => item.Position)
            .Select(item => new TrainingPlanCardioBlockValues(
                item.Id, item.Placement, item.Kind, item.ActivityType, item.TargetMinutes, item.Intensity,
                item.Target))
            .ToList();

    internal static IReadOnlyList<WorkoutCardioBlockValues> ToWorkoutValues(IEnumerable<WorkoutCardioBlock> rows) =>
        rows.OrderBy(item => item.Position)
            .Select(item => new WorkoutCardioBlockValues(
                item.Id, item.Placement, item.Kind, item.ActivityType, item.TargetMinutes, item.Intensity,
                item.Completed, item.Target, item.PlanCardioBlockId))
            .ToList();

    /// <summary>
    /// The blocks to store: a block without target (older apps) keeps the stored one of its ID, "none" removes it.
    /// </summary>
    internal static IReadOnlyList<TrainingPlanCardioBlockValues> Merge(
        IReadOnlyList<TrainingPlanCardioBlockValues> blocks, IEnumerable<TrainingPlanCardioBlock> stored)
    {
        Dictionary<Guid, TrainingPlanCardioBlock> byId = stored.ToDictionary(item => item.Id);
        return [.. blocks.Select(block =>
            block with { Target = (block.Target ?? byId.GetValueOrDefault(block.CardioBlockId)?.Target)?.OrNull() })];
    }

    /// <summary>Like the plan's blocks; the reference to the plan block is kept the same way.</summary>
    internal static IReadOnlyList<WorkoutCardioBlockValues> Merge(
        IReadOnlyList<WorkoutCardioBlockValues> blocks, IEnumerable<WorkoutCardioBlock> stored)
    {
        Dictionary<Guid, WorkoutCardioBlock> byId = stored.ToDictionary(item => item.Id);
        return [.. blocks.Select(block =>
        {
            WorkoutCardioBlock? previous = byId.GetValueOrDefault(block.CardioBlockId);
            return block with
            {
                Target = (block.Target ?? previous?.Target)?.OrNull(),
                PlanCardioBlockId = block.PlanCardioBlockId ?? previous?.PlanCardioBlockId,
            };
        })];
    }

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
            Target = block.Target,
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
            Target = block.Target,
            PlanCardioBlockId = block.PlanCardioBlockId,
        });
}
