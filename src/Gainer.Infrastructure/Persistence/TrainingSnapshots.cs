using Gainer.Core.Training;

namespace Gainer.Infrastructure.Persistence;

/// <summary>Maps stored plans and cardio sessions to their snapshots; shared by mutation handlers and queries.</summary>
internal static class TrainingSnapshots
{
    internal static TrainingPlanSnapshot Plan(
        TrainingPlan plan,
        IReadOnlyList<TrainingPlanEntryValues> entries,
        IReadOnlyList<TrainingPlanCardioBlockValues> cardioBlocks) => new(
        plan.Id,
        plan.Name,
        plan.Notes,
        PreviousValueSources.ToStorageValue(plan.PreviousValueSource),
        entries,
        plan.SortOrder,
        plan.IsArchived,
        plan.CreatedAtUtc,
        plan.UpdatedAtUtc,
        plan.Version,
        cardioBlocks);

    internal static TrainingPlanEntryValues PlanEntry(TrainingPlanEntry entry) => new(
        entry.Id, entry.ExerciseId, entry.WarmupSets, entry.WorkingSets, entry.Notes, entry.SupersetId, Target(entry));

    internal static RepetitionTarget? Target(TrainingPlanEntry entry) =>
        entry is { TargetRepetitionsLow: { } low, TargetRepetitionsHigh: { } high } ? RepetitionTarget.Range(low, high) : null;

    internal static CardioSessionSnapshot Cardio(CardioSession session) => new(
        session.Id,
        session.ActivityType,
        session.StartedAtUtc,
        session.EndedAtUtc,
        session.TargetZoneLowBpm is { } low && session.TargetZoneHighBpm is { } high
            ? new CardioTargetZone(low, high)
            : null,
        session.SampleIntervalSeconds,
        session.HeartRateBpm.ToArray(),
        session.RrIntervalsMs.ToArray(),
        session.SensorName,
        session.DistanceKm,
        session.AveragePowerWatts,
        session.EnergyKcal,
        session.Notes,
        session.CreatedAtUtc,
        session.UpdatedAtUtc,
        session.Version,
        session.RecoveryStartBpm,
        session.RecoveryEndBpm,
        session.TemplateName,
        session.Phases?.ToArray(),
        session.Source,
        session.SourceName,
        session.Pauses?.ToArray(),
        session.EnergyMethod,
        session.EnergyAlgorithm,
        session.AverageHeartRateBpm,
        session.TrackRecorded,
        session.ElevationGainM,
        session.ElevationLossM,
        session.Splits?.ToArray(),
        session.BestEfforts?.ToArray(),
        session.InclinePercent,
        session.CardioBlockId,
        session.CompletedPlanId);
}
